--[[
MZTL10n - runtime localization layer for names that cannot come from Translate/*.json.

Why it exists
  B42 bakes some item names (generated magazines, picked-up furniture, evolved meals,
  fish, newspapers ...) into InventoryItem.name when the item is created, often on a
  server running in another language. A translation pack cannot reach those strings,
  so they have to be rewritten at runtime. Doing that ad hoc caused three problems:
  the rewrite ran after ISInventoryPane had already grouped its rows (English flashed
  and was "replaced later"), every fixer carried its own scan/throttle/cache copy, and
  nothing was cached or preloaded.

Layers
  1. Provider  one per MOD / patch / vanilla feature. It only says WHAT to translate:
                 register{
                   id        = "literature",          -- unique
                   source    = "vanilla",             -- "vanilla" | "mod:<id>" | "patch:<name>" (docs/stats only)
                   priority  = 10,                    -- lower runs first, default 50
                   enabled   = function() ... end,    -- optional, evaluated once at register time
                   cacheLimit= 2000,                  -- optional, entries before the memo is reset
                   match     = function(item, name) -> key | nil,
                   translate = function(item, name, key) -> text | nil,
                   preload   = function() ... end,    -- optional, run once at game start
                 }
               `name` is item:getName() and never contains CJK bytes (except for
               allowCJK providers). `match` must be cheap and must return a key that fully determines the result of `translate` (item type,
               title key, kind ...). `translate` is only called on a cache miss.
  2. Core      (this file) owns what makes it fast and safe: per-provider bounded memo with
               negative caching, CJK short-circuit, pcall isolation, per-call item budget,
               stats, preload. Providers never loop over containers themselves.
  3. Surface   (client/MZTL10nHook.lua) decides WHEN it runs: when the engine writes a name (the Java
               agent hands over every (item type, English name) it has not seen and remembers the
               answer, so the next item is Chinese from the start), before ISInventoryPane builds its
               rows (first draw is already final), at game start / player creation, and as a
               throttled fallback scan that redraws containers it changed.

Rules for providers
  * Display only: change item:setName(), never modData, item data or network data.
  * Chinese text comes from Translate JSON via MZTL10n.tr()/getText; never from Lua strings
    (static word tables in older fixers use escaped bytes and are the only exception).
  * Never rewrite a name that already contains CJK (the core enforces this), unless the provider
    sets allowCJK = true: Food:getName() appends a translated state "(...)" to an English baked
    name, so such a provider must itself reject names whose base is already Chinese.
  * Same output for the same key; anything the result depends on must be in the key.
  * The Java agent remembers results per (item type, English name). A provider whose result depends on
    anything else (modData that does not show in the name, condition ...) must set memo = false,
     and must be registered while its file loads (names solved before that are already remembered).

Performance contract: after a key was seen once, a name costs one match() call and one table
lookup per provider; no getText / Translator call is made again until the memo is reset.
]]--

MZTL10n = MZTL10n or {}
local M = MZTL10n

M.VERSION = "0.3.48"
M.MAX_ITEMS = 1500
M.DEFAULT_CACHE_LIMIT = 2000

M.providers = M.providers or {}
M.stats = M.stats or { containers = 0, items = 0, renamed = 0, capped = 0 }
-- M.onRenamed(item, englishName, text): set by the client surface when the Java agent is present.
-- M.memoSafe turns false as soon as one provider declares memo = false.
if M.memoSafe == nil then M.memoSafe = true end

local preloaded = false
local cappedLogged = false

-- Whole characters U+4E00-U+9FFF: Kahlua decodes "\ddd" escapes as UTF-8, so a range of lone lead bytes
-- ("[\228-\233]", used until 0.3.47) never matched in the game.
function M.hasCJK(text)
    return type(text) == "string" and text:find("[\228\184\128-\233\191\191]") ~= nil
end

function M.active()
    return not (isServer() and not isClient())
end

-- Memoised getTextOrNull: nil when the key is missing or untranslated.
local trCache = {}
local trCount = 0

function M.tr(key)
    if not key or key == "" then return nil end
    local cached = trCache[key]
    if cached == nil then
        local text
        if getTextOrNull then
            text = getTextOrNull(key)
        else
            text = getText(key)
        end
        if text and text ~= "" and text ~= key then
            cached = text
        else
            cached = false
        end
        if trCount >= 4000 then
            trCache = {}
            trCount = 0
        end
        trCache[key] = cached
        trCount = trCount + 1
    end
    return cached or nil
end

-- English fragment -> client text, answered by the Java agent from the game's own translation files; nil without
-- the agent. itemsOnly: look the fragment up as an item name, otherwise as a title / place / job / recipe text.
function M.lookup(text, itemsOnly)
    local native = MZTNative
    if type(native) ~= "table" or not native.text or type(text) ~= "string" then return nil end
    return native.text(text, itemsOnly == true)
end

-- English default name of the item's type, nil without the agent.
function M.englishName(item)
    local native = MZTNative
    if type(native) ~= "table" or not native.englishName then return nil end
    return native.englishName(item)
end

local function sortProviders()
    table.sort(M.providers, function(a, b)
        if a.priority ~= b.priority then return a.priority < b.priority end
        return a.id < b.id
    end)
end

function M.register(def)
    if type(def) ~= "table" or type(def.id) ~= "string" or def.id == "" then return nil end
    if type(def.match) ~= "function" or type(def.translate) ~= "function" then return nil end
    if def.enabled and not def.enabled() then return nil end
    if def.memo == false then M.memoSafe = false end
    local provider = {
        id = def.id,
        source = def.source or "unknown",
        priority = def.priority or 50,
        match = def.match,
        translate = def.translate,
        preloadFn = def.preload,
        allowCJK = def.allowCJK == true,
        limit = def.cacheLimit or M.DEFAULT_CACHE_LIMIT,
        cache = {},
        count = 0,
        stats = { hit = 0, miss = 0, negative = 0, renamed = 0 },
    }
    local replaced = false
    for i = 1, #M.providers do
        if M.providers[i].id == def.id then
            M.providers[i] = provider
            replaced = true
            break
        end
    end
    if not replaced then M.providers[#M.providers + 1] = provider end
    sortProviders()
    -- A provider that registers after the game-start preload still gets its preload.
    if preloaded and provider.preloadFn then pcall(provider.preloadFn) end
    return provider
end

local function remember(provider, key, value)
    if provider.count >= provider.limit then
        provider.cache = {}
        provider.count = 0
    end
    provider.cache[key] = value
    provider.count = provider.count + 1
end

-- Rewrites one item. Returns 1 when the name changed, 0 otherwise.
function M.fixItem(item, name)
    if not item then return 0 end
    if name == nil then
        local ok, current = pcall(function() return item:getName() end)
        if not ok then return 0 end
        name = current
    end
    if type(name) ~= "string" or name == "" then return 0 end
    local cjk = M.hasCJK(name)
    for i = 1, #M.providers do
        local provider = M.providers[i]
        local okKey, key = false, nil
        if not cjk or provider.allowCJK then
            okKey, key = pcall(provider.match, item, name)
        end
        if okKey and key ~= nil then
            local value = provider.cache[key]
            if value == nil then
                provider.stats.miss = provider.stats.miss + 1
                local okTr, text = pcall(provider.translate, item, name, key)
                if okTr and type(text) == "string" and text ~= "" then
                    value = text
                else
                    value = false
                    provider.stats.negative = provider.stats.negative + 1
                end
                remember(provider, key, value)
            else
                provider.stats.hit = provider.stats.hit + 1
            end
            if value and value ~= name then
                if pcall(function() item:setName(value) end) then
                    provider.stats.renamed = provider.stats.renamed + 1
                    if M.onRenamed and M.memoSafe and not cjk then
                        pcall(M.onRenamed, item, name, value)
                    end
                    return 1
                end
            end
        end
    end
    return 0
end

function M.markDirty(container)
    if not container then return end
    pcall(function() container:setDrawDirty(true) end)
end

-- Direct items of one container (what an inventory pane lists). Callers wrap this in
-- pcall: the per-item Java calls below are made without a closure on purpose, a pane can
-- list thousands of items on every refresh.
function M.fixContainer(container)
    if not container or #M.providers == 0 then return 0 end
    local items = container:getItems()
    if not items then return 0 end
    local count = items:size()
    if count > M.MAX_ITEMS then
        count = M.MAX_ITEMS
        M.stats.capped = M.stats.capped + 1
        if not cappedLogged then
            cappedLogged = true
            print("[MyZombieTweaks:L10n] container larger than " .. M.MAX_ITEMS .. " items: only the first " .. M.MAX_ITEMS .. " are checked per refresh")
        end
    end
    local renamed = 0
    for i = 0, count - 1 do
        local item = items:get(i)
        if item then renamed = renamed + M.fixItem(item, item:getName()) end
    end
    M.stats.containers = M.stats.containers + 1
    M.stats.items = M.stats.items + count
    M.stats.renamed = M.stats.renamed + renamed
    return renamed
end

-- Container plus nested bags, bounded by budget.left. A container whose own rows
-- changed is marked dirty so an already built pane redraws. Callers wrap this in pcall.
function M.scanContainer(container, depth, budget)
    if not container or (depth or 0) > 4 or budget.left <= 0 then return 0 end
    local items = container:getItems()
    if not items then return 0 end
    local nested = 0
    local direct = 0
    for i = 0, items:size() - 1 do
        if budget.left <= 0 then break end
        budget.left = budget.left - 1
        local item = items:get(i)
        if item then
            direct = direct + M.fixItem(item, item:getName())
            if item:IsInventoryContainer() then
                local inv = item:getInventory()
                if inv then
                    nested = nested + M.scanContainer(inv, (depth or 0) + 1, budget)
                end
            end
        end
    end
    if direct > 0 then M.markDirty(container) end
    return nested + direct
end

function M.preload()
    if preloaded then return end
    preloaded = true
    for i = 1, #M.providers do
        local fn = M.providers[i].preloadFn
        if fn then pcall(fn) end
    end
end

-- Snapshot for debugging / tests.
function M.report()
    local out = { providers = {}, containers = M.stats.containers, items = M.stats.items,
                  renamed = M.stats.renamed, capped = M.stats.capped }
    for i = 1, #M.providers do
        local p = M.providers[i]
        out.providers[#out.providers + 1] = {
            id = p.id, source = p.source, entries = p.count,
            hit = p.stats.hit, miss = p.stats.miss,
            negative = p.stats.negative, renamed = p.stats.renamed,
        }
    end
    return out
end
