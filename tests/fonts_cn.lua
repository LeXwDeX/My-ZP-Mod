-- media/fonts/CN/fonts.txt: AnruisiTown (Workshop 3659676359, 2026-12-28) ships one that names the game's Chinese fonts,
-- which lack common simplified characters, and loads after B42Trans_CN. Ours loads last and names B42Trans_CN's fonts.
local f = assert(io.open("mods/MyZombieTweaks/common/media/fonts/CN/fonts.txt"))
local text = f:read("*a"); f:close()
assert(not text:find("Chinese.fnt", 1, true), "names a font of the game that lacks characters")
for _, name in ipairs({ "Small", "Medium", "Large", "NewSmall", "NewMedium", "NewLarge", "Title", "Dialogue", "Intro", "Handwritten", "Massive" }) do
    local file = text:match("font " .. name .. "%s*{%s*fnt = (%S+),")
    assert(file and file:find("^zomboid%a+CN%.fnt$"), name .. " -> " .. tostring(file))
end
print("fonts_cn ok")
