--[[
TimeScaleNameFix - server/client display-name fixes for names that the game
creates at runtime instead of reading from Translate/CN.

Vanilla fishing (Fishing/Fish.lua) builds "Big Channel Catfish - 26cm" with
getText()/getDisplayName() in the server's language, then stores it as a custom
item name. Foraging does the same for "Acorn (Wild)". A client translation pack
cannot change a custom name that was already serialized on the server, so this
file wraps the two creation functions and writes the Chinese name at creation
time. It only changes item display names; no item data, recipes or networking.

Fish names are keyed by full item type, including the HydeCo Underground albino,
pink and golden fish variants. The fish-size words match IGUI_Fish_*.

Newspapers are the same pattern: ItemCodeOnCreate.onCreateOldNewspaper builds
"Old Newspaper: <title>" with the server's language and stores it as a custom
name. The file maps the baked English title back to the CN IGUI_NewspaperTitle_*
text, rewrites the name on creation, and refreshes inventory panes so existing
items show Chinese too.
]]--

local fishCN = {
    ["Base.AligatorGar"] = "\233\179\132\233\155\128\233\179\157",
    ["Base.BlackCrappie"] = "\233\187\145\232\142\147\233\178\136",
    ["Base.BlueCatfish"] = "\232\147\157\233\178\182",
    ["Base.Bluegill"] = "\232\147\157\233\179\131\229\164\170\233\152\179\233\177\188",
    ["Base.ChannelCatfish"] = "\230\178\159\230\184\160\233\178\182",
    ["Base.FlatheadCatfish"] = "\229\185\179\229\164\180\233\178\182",
    ["Base.FreshwaterDrum"] = "\230\183\161\230\176\180\231\159\179\233\166\150\233\177\188",
    ["Base.GreenSunfish"] = "\231\187\191\229\164\170\233\152\179\233\177\188",
    ["Base.LargemouthBass"] = "\229\164\167\229\143\163\233\187\145\233\178\136",
    ["Base.Muskellunge"] = "\229\140\151\231\190\142\231\139\151\233\177\188",
    ["Base.Paddlefish"] = "\229\140\153\229\144\187\233\178\159",
    ["Base.RedearSunfish"] = "\231\186\162\232\128\179\229\164\170\233\152\179\233\177\188",
    ["Base.Sauger"] = "\229\138\160\230\139\191\229\164\167\230\162\173\233\178\136",
    ["Base.SmallmouthBass"] = "\229\176\143\229\143\163\233\187\145\233\178\136",
    ["Base.SpottedBass"] = "\230\150\145\231\130\185\233\178\136",
    ["Base.StripedBass"] = "\230\157\161\231\186\185\233\178\136",
    ["Base.Walleye"] = "\231\162\167\229\143\164\233\177\188",
    ["Base.WhiteBass"] = "\231\153\189\233\178\136",
    ["Base.WhiteCrappie"] = "\231\153\189\232\142\147\233\178\136",
    ["Base.YellowPerch"] = "\233\187\132\233\178\136",
    ["HydeCoUnderGround.AlbinoAligatorGar"] = "\231\153\189\229\140\150\233\179\132\233\155\128\233\179\157",
    ["HydeCoUnderGround.AlbinoBlackCrappie"] = "\231\153\189\229\140\150\233\187\145\232\142\147\233\178\136",
    ["HydeCoUnderGround.AlbinoBlueCatfish"] = "\231\153\189\229\140\150\232\147\157\233\178\182",
    ["HydeCoUnderGround.AlbinoBluegill"] = "\231\153\189\229\140\150\232\147\157\233\179\131\229\164\170\233\152\179\233\177\188",
    ["HydeCoUnderGround.AlbinoChannelCatfish"] = "\231\153\189\229\140\150\230\178\159\230\184\160\233\178\182",
    ["HydeCoUnderGround.AlbinoFlatheadCatfish"] = "\231\153\189\229\140\150\229\185\179\229\164\180\233\178\182",
    ["HydeCoUnderGround.AlbinoFreshwaterDrum"] = "\231\153\189\229\140\150\230\183\161\230\176\180\231\159\179\233\166\150\233\177\188",
    ["HydeCoUnderGround.AlbinoGreenSunfish"] = "\231\153\189\229\140\150\231\187\191\229\164\170\233\152\179\233\177\188",
    ["HydeCoUnderGround.AlbinoLargemouthBass"] = "\231\153\189\229\140\150\229\164\167\229\143\163\233\187\145\233\178\136",
    ["HydeCoUnderGround.AlbinoMuskellunge"] = "\231\153\189\229\140\150\229\140\151\231\190\142\231\139\151\233\177\188",
    ["HydeCoUnderGround.AlbinoPaddlefish"] = "\231\153\189\229\140\150\229\140\153\229\144\187\233\178\159",
    ["HydeCoUnderGround.AlbinoRedearSunfish"] = "\231\153\189\229\140\150\231\186\162\232\128\179\229\164\170\233\152\179\233\177\188",
    ["HydeCoUnderGround.AlbinoSauger"] = "\231\153\189\229\140\150\229\138\160\230\139\191\229\164\167\230\162\173\233\178\136",
    ["HydeCoUnderGround.AlbinoSmallmouthBass"] = "\231\153\189\229\140\150\229\176\143\229\143\163\233\187\145\233\178\136",
    ["HydeCoUnderGround.AlbinoSpottedBass"] = "\231\153\189\229\140\150\230\150\145\231\130\185\233\178\136",
    ["HydeCoUnderGround.AlbinoStripedBass"] = "\231\153\189\229\140\150\230\157\161\231\186\185\233\178\136",
    ["HydeCoUnderGround.AlbinoWalleye"] = "\231\153\189\229\140\150\231\162\167\229\143\164\233\177\188",
    ["HydeCoUnderGround.AlbinoWhiteBass"] = "\231\153\189\229\140\150\231\153\189\233\178\136",
    ["HydeCoUnderGround.AlbinoWhiteCrappie"] = "\231\153\189\229\140\150\231\153\189\232\142\147\233\178\136",
    ["HydeCoUnderGround.AlbinoYellowPerch"] = "\231\153\189\229\140\150\233\187\132\233\178\136",
    ["HydeCoUnderGround.GoldenAligatorGar"] = "\233\135\145\232\137\178\233\179\132\233\155\128\233\179\157",
    ["HydeCoUnderGround.GoldenBlackCrappie"] = "\233\135\145\232\137\178\233\187\145\232\142\147\233\178\136",
    ["HydeCoUnderGround.GoldenBlueCatfish"] = "\233\135\145\232\137\178\232\147\157\233\178\182",
    ["HydeCoUnderGround.GoldenBluegill"] = "\233\135\145\232\137\178\232\147\157\233\179\131\229\164\170\233\152\179\233\177\188",
    ["HydeCoUnderGround.GoldenChannelCatfish"] = "\233\135\145\232\137\178\230\178\159\230\184\160\233\178\182",
    ["HydeCoUnderGround.GoldenFlatheadCatfish"] = "\233\135\145\232\137\178\229\185\179\229\164\180\233\178\182",
    ["HydeCoUnderGround.GoldenFreshwaterDrum"] = "\233\135\145\232\137\178\230\183\161\230\176\180\231\159\179\233\166\150\233\177\188",
    ["HydeCoUnderGround.GoldenGreenSunfish"] = "\233\135\145\232\137\178\231\187\191\229\164\170\233\152\179\233\177\188",
    ["HydeCoUnderGround.GoldenLargemouthBass"] = "\233\135\145\232\137\178\229\164\167\229\143\163\233\187\145\233\178\136",
    ["HydeCoUnderGround.GoldenMuskellunge"] = "\233\135\145\232\137\178\229\140\151\231\190\142\231\139\151\233\177\188",
    ["HydeCoUnderGround.GoldenPaddlefish"] = "\233\135\145\232\137\178\229\140\153\229\144\187\233\178\159",
    ["HydeCoUnderGround.GoldenRedearSunfish"] = "\233\135\145\232\137\178\231\186\162\232\128\179\229\164\170\233\152\179\233\177\188",
    ["HydeCoUnderGround.GoldenSauger"] = "\233\135\145\232\137\178\229\138\160\230\139\191\229\164\167\230\162\173\233\178\136",
    ["HydeCoUnderGround.GoldenSmallmouthBass"] = "\233\135\145\232\137\178\229\176\143\229\143\163\233\187\145\233\178\136",
    ["HydeCoUnderGround.GoldenSpottedBass"] = "\233\135\145\232\137\178\230\150\145\231\130\185\233\178\136",
    ["HydeCoUnderGround.GoldenStripedBass"] = "\233\135\145\232\137\178\230\157\161\231\186\185\233\178\136",
    ["HydeCoUnderGround.GoldenWalleye"] = "\233\135\145\232\137\178\231\162\167\229\143\164\233\177\188",
    ["HydeCoUnderGround.GoldenWhiteBass"] = "\233\135\145\232\137\178\231\153\189\233\178\136",
    ["HydeCoUnderGround.GoldenWhiteCrappie"] = "\233\135\145\232\137\178\231\153\189\232\142\147\233\178\136",
    ["HydeCoUnderGround.GoldenYellowPerch"] = "\233\135\145\232\137\178\233\187\132\233\178\136",
    ["HydeCoUnderGround.PinkAligatorGar"] = "\231\178\137\232\137\178\233\179\132\233\155\128\233\179\157",
    ["HydeCoUnderGround.PinkBlackCrappie"] = "\231\178\137\232\137\178\233\187\145\232\142\147\233\178\136",
    ["HydeCoUnderGround.PinkBlueCatfish"] = "\231\178\137\232\137\178\232\147\157\233\178\182",
    ["HydeCoUnderGround.PinkBluegill"] = "\231\178\137\232\137\178\232\147\157\233\179\131\229\164\170\233\152\179\233\177\188",
    ["HydeCoUnderGround.PinkChannelCatfish"] = "\231\178\137\232\137\178\230\178\159\230\184\160\233\178\182",
    ["HydeCoUnderGround.PinkFlatheadCatfish"] = "\231\178\137\232\137\178\229\185\179\229\164\180\233\178\182",
    ["HydeCoUnderGround.PinkFreshwaterDrum"] = "\231\178\137\232\137\178\230\183\161\230\176\180\231\159\179\233\166\150\233\177\188",
    ["HydeCoUnderGround.PinkGreenSunfish"] = "\231\178\137\232\137\178\231\187\191\229\164\170\233\152\179\233\177\188",
    ["HydeCoUnderGround.PinkLargemouthBass"] = "\231\178\137\232\137\178\229\164\167\229\143\163\233\187\145\233\178\136",
    ["HydeCoUnderGround.PinkMuskellunge"] = "\231\178\137\232\137\178\229\140\151\231\190\142\231\139\151\233\177\188",
    ["HydeCoUnderGround.PinkPaddlefish"] = "\231\178\137\232\137\178\229\140\153\229\144\187\233\178\159",
    ["HydeCoUnderGround.PinkRedearSunfish"] = "\231\178\137\232\137\178\231\186\162\232\128\179\229\164\170\233\152\179\233\177\188",
    ["HydeCoUnderGround.PinkSauger"] = "\231\178\137\232\137\178\229\138\160\230\139\191\229\164\167\230\162\173\233\178\136",
    ["HydeCoUnderGround.PinkSmallmouthBass"] = "\231\178\137\232\137\178\229\176\143\229\143\163\233\187\145\233\178\136",
    ["HydeCoUnderGround.PinkSpottedBass"] = "\231\178\137\232\137\178\230\150\145\231\130\185\233\178\136",
    ["HydeCoUnderGround.PinkStripedBass"] = "\231\178\137\232\137\178\230\157\161\231\186\185\233\178\136",
    ["HydeCoUnderGround.PinkWalleye"] = "\231\178\137\232\137\178\231\162\167\229\143\164\233\177\188",
    ["HydeCoUnderGround.PinkWhiteBass"] = "\231\178\137\232\137\178\231\153\189\233\178\136",
    ["HydeCoUnderGround.PinkWhiteCrappie"] = "\231\178\137\232\137\178\231\153\189\232\142\147\233\178\136",
    ["HydeCoUnderGround.PinkYellowPerch"] = "\231\178\137\232\137\178\233\187\132\233\178\136",
}

local wildCN = {
    ["Base.Acorn"] = "\230\169\161\229\174\158",
    ["Base.Apple"] = "\232\139\185\230\158\156",
    ["Base.Pear"] = "\230\162\168",
    ["Base.Peach"] = "\230\161\131\229\173\144",
    ["Base.Orange"] = "\230\169\153\229\173\144",
    ["Base.Banana"] = "\233\166\153\232\149\137",
    ["Base.Cherry"] = "\230\168\177\230\161\131",
    ["Base.Grapes"] = "\232\145\161\232\144\132",
    ["Base.Watermelon"] = "\232\165\191\231\147\156",
    ["Base.Strawberry"] = "\232\141\137\232\142\147",
    ["Base.Blueberry"] = "\232\147\157\232\142\147",
    ["Base.Blackberry"] = "\233\187\145\232\142\147",
    ["Base.Raspberry"] = "\232\166\134\231\155\134\229\173\144",
    ["Base.Lemon"] = "\230\159\160\230\170\172",
    ["Base.Lime"] = "\233\157\146\230\159\160",
    ["Base.Mushroom"] = "\232\152\145\232\143\135",
    ["Base.MushroomGeneric"] = "\232\152\145\232\143\135",
    ["Base.WildGarlic"] = "\233\135\142\232\146\156",
    ["Base.WildOnion"] = "\233\135\142\230\180\139\232\145\177",
    ["Base.Nettles"] = "\232\141\168\233\186\187",
    ["Base.Dandelion"] = "\232\146\178\229\133\172\232\139\177",
    ["Base.CommonMallow"] = "\233\148\166\232\145\181",
}

local sizeCN = { Small = "\229\176\143", Medium = "\228\184\173", Big = "\229\164\167" }

-- BrassNameplate is special: ItemCodeOnCreate.onCreateIDCard builds
-- "Brass Nameplate: <random survivor>" and stores it as a custom name. The
-- ordinary Base.BrassNameplate translation cannot replace that stored string.
-- Translate the prefix while keeping the generated person's name.
local function translateNameplate(item)
    if not item then return end

    local full
    local ok = pcall(function() full = item:getFullType() end)
    if not ok or full ~= "Base.BrassNameplate" then return end

    local name
    ok = pcall(function() name = item:getName() end)
    if not ok or type(name) ~= "string" then return end

    local suffix = name:match("^Brass Nameplate:%s*(.+)$")
    if not suffix then
        suffix = name:match("^Brass Nameplate%s*%((.+)%)$")
    end
    if not suffix then
        suffix = name:match("^\233\187\132\233\147\156\233\147\173\231\137\140[:\239\188\154]%s*(.+)$")
    end
    if suffix and suffix ~= "" then
        pcall(function() item:setName("\233\187\132\233\147\156\233\147\173\231\137\140\239\188\154" .. suffix) end)
    end
end

-- Old newspapers are special too: ItemCodeOnCreate.onCreateOldNewspaper picks a
-- random title, formats IGUI_Newspaper_Name with the server's language and
-- stores the result as a custom item name. The stored title is English, so map
-- the baked EN title back to the CN IGUI_NewspaperTitle_* text and keep the
-- item's own name Chinese. collectibleKey is left untouched so reading works.
local newspaperTitleCN = {
    ["Bowling Green Post"] = "\233\178\141\230\158\151\230\160\188\230\158\151\233\130\174\230\138\165",
    ["Brandenburg Bugle"] = "\229\139\131\229\133\176\231\153\187\229\160\161\229\143\183\232\167\146",
    ["Christian Bulletin"] = "\229\159\186\231\157\163\229\133\172\230\138\165",
    ["Evansville Post"] = "\229\159\131\230\150\135\230\150\175\231\187\180\229\176\148\233\130\174\230\138\165",
    ["The Kentucky Herald"] = "\232\130\175\229\161\148\229\159\186\229\133\136\233\169\177\230\138\165",
    ["Kentucky Observer"] = "\232\130\175\229\161\148\229\159\186\232\167\130\229\175\159\229\174\182",
    ["Knox Frontline"] = "\232\175\186\229\133\139\230\150\175\229\137\141\231\186\191",
    ["Knox Knews"] = "\232\175\186\229\133\139\230\150\175\230\150\176\233\151\187",
    ["Louisville Student"] = "\232\183\175\230\152\147\230\150\175\231\187\180\229\176\148\229\173\166\231\148\159\230\138\165",
    ["Louisville Sun"] = "\232\183\175\230\152\147\230\150\175\231\187\180\229\176\148\229\164\170\233\152\179\230\138\165",
    ["Louisville Sun Times"] = "\232\183\175\230\152\147\230\150\175\231\187\180\229\176\148\229\164\170\233\152\179\230\151\182\230\138\165",
    ["Muldraugh Messenger"] = "\233\169\172\229\176\148\229\190\183\229\138\179\230\182\136\230\129\175\230\138\165",
    ["The National Dispatch"] = "\229\155\189\229\174\182\229\191\171\230\138\165",
    ["National Finance"] = "\229\155\189\229\174\182\232\180\162\231\187\143",
    ["Owensboro Outsider"] = "\230\172\167\230\150\135\230\150\175\228\188\175\229\139\146\229\177\128\229\164\150\228\186\186\230\138\165",
    ["Paducah Post"] = "\229\184\149\232\191\170\229\176\164\229\141\161\233\130\174\230\138\165",
    ["The Cincinnati Times"] = "\232\190\155\232\190\155\233\130\163\230\143\144\230\151\182\230\138\165",
    ["The Kentucky Defender"] = "\232\130\175\229\161\148\229\159\186\229\141\171\229\163\171",
    ["The Knox Frontline"] = "\232\175\186\229\133\139\230\150\175\229\137\141\231\186\191",
    ["The Lexington Voice"] = "\229\136\151\229\133\139\230\152\159\230\149\166\228\185\139\229\163\176",
    ["The London Post"] = "\228\188\166\230\149\166\233\130\174\230\138\165",
    ["The Louisville Bear"] = "\232\183\175\230\152\147\230\150\175\231\187\180\229\176\148\231\134\138\230\138\165",
    ["The Louisville Student"] = "\232\183\175\230\152\147\230\150\175\231\187\180\229\176\148\229\173\166\231\148\159\230\138\165",
    ["Wall Street Insider"] = "\229\141\142\229\176\148\232\161\151\229\134\133\229\185\149",
    ["Washington Herald"] = "\229\141\142\231\155\155\233\161\191\229\133\136\233\169\177\230\138\165",
}


-- English vehicle name -> CN IGUI_VehicleName* text (generated from EN/CN IG_UI.json).
local vehicleNameCN = {
    ["Ambulance"] = "\230\149\145\230\138\164\232\189\166",
    ["Chevalier Nyala"] = "\233\170\145\229\163\171\194\183\230\158\151\231\190\154",
    ["Bulletin Sheriff Chevalier Nyala"] = "\233\170\145\229\163\171\194\183\230\158\151\231\190\154 (\232\173\166\233\149\191)",
    ["State Trooper Chevalier Nyala"] = "\233\170\145\229\163\171\194\183\230\158\151\231\190\154 (\229\183\158\232\173\166)",
    ["LCPD Chevalier Nyala"] = "\233\170\145\229\163\171\194\183\230\158\151\231\190\154 (LCPD)",
    ["Muldraugh Police Chevalier Nyala"] = "\233\170\145\229\163\171\194\183\230\158\151\231\190\154 (\233\169\172\229\176\148\229\190\183\229\138\179)",
    ["Police Chevalier Nyala"] = "\233\170\145\229\163\171\194\183\230\158\151\231\190\154 (\232\173\166\231\148\168\231\137\136)",
    ["Ranger Chevalier Nyala"] = "\233\170\145\229\163\171\194\183\230\158\151\231\190\154 (\230\138\164\230\158\151\229\145\152)",
    ["Wrecked Chevalier Nyala"] = "\230\141\159\230\175\129\231\154\132\233\170\145\229\163\171\194\183\230\158\151\231\190\154",
    ["Mercia Lang 4000"] = "\233\186\166\232\165\191\228\186\154\194\183\230\156\151 4000",
    ["Wrecked Mercia Lang 4000"] = "\230\141\159\230\175\129\231\154\132\233\186\166\232\165\191\228\186\154\194\183\230\156\151 4000",
    ["Wrecked Masterson Horizon"] = "\230\141\159\230\175\129\231\154\132\233\169\172\230\150\175\231\137\185\194\183\229\156\176\229\185\179\231\186\191",
    ["Wrecked Chevalier Dart"] = "\230\141\159\230\175\129\231\154\132\233\170\145\229\163\171\194\183\233\163\158\233\149\150",
    ["Chevalier Cerise Wagon"] = "\233\170\145\229\163\171\194\183\230\168\177\230\161\131\230\151\133\232\161\140\232\189\166",
    ["Wrecked Chevalier Cerise Wagon"] = "\230\141\159\230\175\129\231\154\132\233\170\145\229\163\171\194\183\230\168\177\230\161\131\230\151\133\232\161\140\232\189\166",
    ["Taxi"] = "\229\135\186\231\167\159\232\189\166",
    ["Knox Distillery"] = "\232\175\186\229\133\139\230\150\175\233\133\146\229\142\130",
    ["Lectromax"] = "\230\158\129\231\148\181\229\136\182\233\128\160",
    ["Mass-Genfac"] = "\228\184\135\230\176\145\229\136\182\233\128\160",
    ["McCoy Logging"] = "\233\186\166\232\128\131\228\188\138\228\188\144\230\156\168\229\133\172\229\143\184",
    ["Dash Elite"] = "\233\163\158\233\169\176\194\183\231\178\190\232\139\177",
    ["Chevalier Primani"] = "\233\170\145\229\163\171\194\183\230\153\174\233\135\140\233\169\172\229\176\188",
    ["Louisville Police Dash Elite"] = "\233\163\158\233\169\176\194\183\231\178\190\232\139\177 (\232\183\175\230\152\147\230\150\175\231\187\180\229\176\148)",
    ["Meade Sheriff Dash Elite"] = "\233\163\158\233\169\176\194\183\231\178\190\232\139\177 (\231\177\179\229\190\183\229\142\191\232\173\166)",
    ["West Point Police Dash Elite"] = "\233\163\158\233\169\176\194\183\231\178\190\232\139\177 (\232\165\191\231\130\185)",
    ["Dash Rancher"] = "\233\163\158\233\169\176\194\183\231\137\167\229\156\186\228\184\187",
    ["Wrecked Dash Rancher"] = "\230\141\159\230\175\129\231\154\132\233\163\158\233\169\176\194\183\231\137\167\229\156\186\228\184\187",
    ["Chevalier D6"] = "\233\170\145\229\163\171\194\183D6",
    ["JP Landscaping Chevalier D6"] = "\233\170\145\229\163\171\194\183D6 (\229\155\173\232\137\186)",
    ["Airport Chevalier D6"] = "\233\170\145\229\163\171\194\183D6 (\230\156\186\229\156\186)",
    ["Airport Security Chevalier D6"] = "\233\170\145\229\163\171\194\183D6 (\230\156\186\229\156\186\229\174\137\228\191\157)",
    ["Fire Department Chevalier D6"] = "\233\170\145\229\163\171\194\183D6 (\230\182\136\233\152\178\229\177\128)",
    ["Fossoil Chevalier D6"] = "\233\170\145\229\163\171\194\183D6 (\231\166\143\231\180\162\231\159\179\230\178\185)",
    ["Ranger Chevalier D6"] = "\233\170\145\229\163\171\194\183D6 (\230\138\164\230\158\151\229\145\152)",
    ["Wrecked Chevalier D6"] = "\230\141\159\230\175\129\231\154\132\233\170\145\229\163\171\194\183D6",
    ["McCoy Chevalier D6"] = "\233\170\145\229\163\171\194\183D6 (\233\186\166\232\128\131\228\188\138)",
    ["Dash Bulldriver"] = "\233\163\158\233\169\176\194\183\230\150\151\231\137\155\229\163\171",
    ["Bricking It Dash Bulldriver"] = "\233\163\158\233\169\176\194\183\230\150\151\231\137\155\229\163\171 (\229\183\165\231\168\139)",
    ["Builder's Dash Bulldriver"] = "\233\163\158\233\169\176\194\183\230\150\151\231\137\155\229\163\171 (\229\187\186\231\173\145)",
    ["Calloway Landscaping Dash Bulldriver"] = "\233\163\158\233\169\176\194\183\230\150\151\231\137\155\229\163\171 (\229\141\161\230\180\155\229\168\129\229\155\173\232\137\186)",
    ["Helton Metalworking Dash Bulldriver"] = "\233\163\158\233\169\176\194\183\230\150\151\231\137\155\229\163\171",
    ["Kimbler Konstruction Dash Bulldriver"] = "\233\163\158\233\169\176\194\183\230\150\151\231\137\155\229\163\171",
    ["Carpenter's Dash Bulldriver"] = "\233\163\158\233\169\176\194\183\230\150\151\231\137\155\229\163\171 (\230\156\168\229\183\165)",
    ["Fire Department Dash Bulldriver"] = "\233\163\158\233\169\176\194\183\230\150\151\231\137\155\229\163\171 (\230\182\136\233\152\178\229\177\128)",
    ["Fossoil Dash Bulldriver"] = "\233\163\158\233\169\176\194\183\230\150\151\231\137\155\229\163\171 (\231\166\143\231\180\162\231\159\179\230\178\185)",
    ["Kentucky Lumber Dash Bulldriver"] = "\233\163\158\233\169\176\194\183\230\150\151\231\137\155\229\163\171 (\230\156\168\230\157\144\232\191\144\232\190\147)",
    ["LCPD Dash Bulldriver"] = "\233\163\158\233\169\176\194\183\230\150\151\231\137\155\229\163\171 (LCPD)",
    ["Police Dash Bulldriver"] = "\233\163\158\233\169\176\194\183\230\150\151\231\137\155\229\163\171 (\232\173\166\231\148\168)",
    ["Ranger Dash Bulldriver"] = "\233\163\158\233\169\176\194\183\230\150\151\231\137\155\229\163\171 (\230\138\164\230\158\151\229\145\152)",
    ["Wrecked Dash Bulldriver"] = "\230\141\159\230\175\129\231\154\132\233\163\158\233\169\176\194\183\230\150\151\231\137\155\229\163\171",
    ["State Trooper Dash Bulldriver"] = "\233\163\158\233\169\176\194\183\230\150\151\231\137\155\229\163\171 (\229\183\158\232\173\166)",
    ["March Ridge Construction Dash Bulldriver"] = "\233\163\158\233\169\176\194\183\230\150\151\231\137\155\229\163\171 (\228\184\137\230\156\136\229\178\173\229\183\165\231\168\139\232\189\166)",
    ["McCoy Dash Bulldriver"] = "\233\163\158\233\169\176\194\183\230\150\151\231\137\155\229\163\171 (\233\186\166\232\128\131\228\188\138)",
    ["Metalworker's Dash Bulldriver"] = "\233\163\158\233\169\176\194\183\230\150\151\231\137\155\229\163\171 (\233\135\145\229\183\165)",
    ["Welding by Camille Dash Bulldriver"] = "\233\163\158\233\169\176\194\183\230\150\151\231\137\155\229\163\171",
    ["Van Yings Wood Dash Bulldriver"] = "\233\163\158\233\169\176\194\183\230\150\151\231\137\155\229\163\171",
    ["Police"] = "\232\173\166\231\148\168\232\189\166",
    ["Postal"] = "\233\130\174\230\148\191\232\191\144\232\190\147\232\189\166",
    ["Race Car"] = "\232\181\155\232\189\166",
    ["Franklin All-Terrain"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\229\133\168\229\156\176\229\189\162",
    ["Wrecked Franklin All-Terrain"] = "\230\141\159\230\175\129\231\154\132\229\175\140\229\133\176\229\133\139\230\158\151\194\183\229\133\168\229\156\176\229\189\162",
    ["Chevalier Dart"] = "\233\170\145\229\163\171\194\183\233\163\158\233\149\150",
    ["Masterson Horizon"] = "\233\169\172\230\150\175\231\137\185\194\183\229\156\176\229\185\179\231\186\191",
    ["Chevalier Cossette"] = "\233\170\145\229\163\171\194\183\231\143\130\232\181\155\231\137\185",
    ["Chevalier Step Van"] = "\233\170\145\229\163\171\194\183\232\191\144\232\190\147\232\128\133",
    ["Airport Catering Chevalier Step Van"] = "\233\170\145\229\163\171\194\183\232\191\144\232\190\147\232\128\133 (\230\156\186\229\156\186\229\139\164\229\138\161)",
    ["Mail Chevalier Step Van"] = "\233\170\145\229\163\171\194\183\232\191\144\232\190\147\232\128\133 (\233\130\174\230\148\191)",
    ["Wrecked Chevalier Step Van"] = "\230\141\159\230\175\129\231\154\132\233\170\145\229\163\171\194\183\232\191\144\232\190\147\232\128\133",
    ["Cereal Delivery Chevalier Step Van"] = "\233\170\145\229\163\171\194\183\232\191\144\232\190\147\232\128\133 (\232\176\183\231\137\169\233\133\141\233\128\129)",
    ["Citr8 Chevalier Step Van"] = "\233\170\145\229\163\171\194\183\232\191\144\232\190\147\232\128\133 (\229\149\134\231\148\168\231\137\136)",
    ["Complete Repair Shop Chevalier Step Van"] = "\233\170\145\229\163\171\194\183\232\191\144\232\190\147\232\128\133 (\230\177\189\228\191\174)",
    ["Genuine Beer Chevalier Step Van"] = "\233\170\145\229\163\171\194\183\232\191\144\232\190\147\232\128\133 (\229\149\164\233\133\146\232\191\144\232\190\147)",
    ["KY Herald Chevalier Step Van"] = "\233\170\145\229\163\171\194\183\232\191\144\232\190\147\232\128\133 (\230\150\176\233\151\187)",
    ["Huang's Laundry Chevalier Step Van"] = "\233\170\145\229\163\171\194\183\232\191\144\232\190\147\232\128\133 (\230\180\151\232\161\163\229\186\151)",
    ["Jorgensen Chevalier Step Van"] = "\233\170\145\229\163\171\194\183\232\191\144\232\190\147\232\128\133",
    ["Louisville Motorshop Chevalier Step Van"] = "\233\170\145\229\163\171\194\183\232\191\144\232\190\147\232\128\133",
    ["Louisville SWAT Chevalier Step Van"] = "\233\170\145\229\163\171\194\183\232\191\144\232\190\147\232\128\133 (SWAT)",
    ["Marine Bites Chevalier Step Van"] = "\233\170\145\229\163\171\194\183\232\191\144\232\190\147\232\128\133 (\230\181\183\229\134\155\233\153\134\230\136\152\233\152\159)",
    ["Mechanic's Chevalier Step Van"] = "\233\170\145\229\163\171\194\183\232\191\144\232\190\147\232\128\133",
    ["Plonkies Chevalier Step Van"] = "\233\170\145\229\163\171\194\183\232\191\144\232\190\147\232\128\133 (\232\155\139\233\187\132\229\164\185\229\191\131\229\141\183)",
    ["Randi's Plants Chevalier Step Van"] = "\233\170\145\229\163\171\194\183\232\191\144\232\190\147\232\128\133 (\229\155\173\232\137\186)",
    ["Scarlet Oak Chevalier Step Van"] = "\233\170\145\229\163\171\194\183\232\191\144\232\190\147\232\128\133 (\232\181\164\230\169\161\233\133\146\229\142\130)",
    ["South Eastern Hospitality Chevalier Step Van"] = "\233\170\145\229\163\171\194\183\232\191\144\232\190\147\232\128\133",
    ["South Eastern Paint Chevalier Step Van"] = "\233\170\145\229\163\171\194\183\232\191\144\232\190\147\232\128\133",
    ["USL Chevalier Step Van"] = "\233\170\145\229\163\171\194\183\232\191\144\232\190\147\232\128\133 (USL)",
    ["Zippee Chevalier Step Van"] = "\233\170\145\229\163\171\194\183\232\191\144\232\190\147\232\128\133 (\229\133\185\232\163\180\228\190\191\229\136\169\229\186\151)",
    ["Trailer"] = "\230\139\150\232\189\166",
    ["Horse trailer"] = "\233\169\172\230\139\150\232\189\166",
    ["Livestock Trailer"] = "\231\137\178\231\149\156\230\139\150\232\189\166",
    ["Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151",
    ["Beckman's Building Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151 (\229\187\186\231\173\145)",
    ["Brewster & Harbin Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151 (Brewster & Harbin)",
    ["Builder's Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151 (\229\187\186\231\173\145)",
    ["Carpenter's Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151 (\230\156\168\229\183\165)",
    ["Coast 2 Coast Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151 (\228\184\156\232\165\191\230\181\183\229\178\184\232\189\174\232\131\142)",
    ["Deer Valley Power Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151 (\233\185\191\232\176\183\231\148\181\229\138\155)",
    ["Fossoil Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151 (\231\166\143\231\180\162\231\159\179\230\178\185)",
    ["Garden Gods Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151 (\232\138\177\229\155\173\228\187\153\228\186\186)",
    ["Gardener's Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151 (\229\155\173\232\137\186)",
    ["John McCoy Woodworking Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151 (\233\186\166\232\128\131\228\188\138)",
    ["Jones Fabrication Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151 (\231\144\188\230\150\175\229\136\182\233\128\160)",
    ["Kerr Homes Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151 (\229\133\139\229\176\148\231\189\174\228\184\154)",
    ["Knob Creek Gas Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151 (\232\175\186\229\184\131\230\186\170\231\135\131\230\176\148)",
    ["Knox Telecommunications Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151 (\232\175\186\229\133\139\230\150\175\231\148\181\228\191\161)",
    ["Korshunov's Car Center Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151 (Korshunov \230\177\189\232\189\166\228\184\173\229\191\131)",
    ["Louisville Landscaping Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151 (\229\155\173\232\137\186)",
    ["Mail Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151 (\233\130\174\230\148\191)",
    ["McCoy Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151 (\233\186\166\232\128\131\228\188\138)",
    ["Mechanic's Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151 (\230\156\186\230\162\176)",
    ["Melting Point Metal Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151 (\231\132\138\230\142\165)",
    ["Metalheads Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151 (\233\135\145\229\177\158\231\139\130\228\186\186)",
    ["Metalworker's Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151 (\233\135\145\229\183\165)",
    ["Michele's Woodshop Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151 (Michele \230\156\168\229\183\165)",
    ["Mobile Mechanics Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151 (\231\167\187\229\138\168\230\156\186\230\162\176)",
    ["Moore Mechanics Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151 (Moore \230\156\186\230\162\176)",
    ["Old Mill Water Company Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151",
    ["Penn S. Ham Construction Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151",
    ["Platt Auto Repair Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151",
    ["Plugged In Electrics Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151",
    ["LBMW Radio Van"] = "LBMW \229\141\171\230\152\159\229\185\191\230\146\173\232\189\166",
    ["Triple-N Van"] = "3N \229\141\171\230\152\159\229\185\191\230\146\173\232\189\166",
    ["Riverside Fabrication Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151 (\230\178\179\231\149\148\229\136\182\233\128\160)",
    ["Rosewoodworking Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151 (\231\189\151\230\150\175\228\188\141\229\190\183\229\183\165\228\184\154)",
    ["Schwab Sheet Metal Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151",
    ["Airport Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151 (\230\156\186\229\156\186\229\139\164\229\138\161)",
    ["Creature Cruiser"] = "\233\128\160\231\137\169\229\183\161\230\180\139\232\136\176",
    ["The Lady Delighter"] = "\230\183\145\229\165\179\228\185\139\230\130\166",
    ["Prisoner Transport Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151 (\229\155\154\231\138\175\232\191\144\232\190\147\232\189\166)",
    ["Quantum Vessel"] = "\233\135\143\229\173\144\233\163\158\232\136\185",
    ["Mesmer Wagon"] = "\232\191\183\229\185\187\233\169\172\232\189\166",
    ["Valkyrie's Spear"] = "\229\165\179\230\173\166\231\165\158\228\185\139\230\158\170",
    ["Spiffo Van"] = "\230\150\175\231\154\174\231\166\143\232\180\167\232\189\166",
    ["Trey Baines Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151",
    ["Uncloggers Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151",
    ["Utility Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151",
    ["Greenes Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151",
    ["WP Carpentry Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151",
    ["Bug Wipers Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151 (\233\153\164\232\153\171)",
    ["Knox Distillery Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151 (\232\175\186\229\133\139\230\150\175\233\133\146\229\142\130)",
    ["Lectromax Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151 (\230\158\129\231\148\181\229\136\182\233\128\160)",
    ["Mass GenFac Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151 (\228\184\135\230\176\145\229\136\182\233\128\160)",
    ["Transit Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151 (\229\174\162\232\191\144)",
    ["Volt Mojo Franklin Valuline"] = "\229\175\140\229\133\176\229\133\139\230\158\151\194\183\231\147\166\229\141\162\230\158\151",
}
local function translateNewspaper(item)
    if not item then return end

    local full
    local ok = pcall(function() full = item:getFullType() end)
    if not ok or full ~= "Base.Newspaper" then return end

    local name
    ok = pcall(function() name = item:getName() end)
    if not ok or type(name) ~= "string" then return end

    local title = name:match("^Old Newspaper:%s*(.+)$")
    if not title then return end

    local cn = newspaperTitleCN[title] or title
    pcall(function() item:setName("\230\138\165\231\186\184\239\188\154" .. cn) end)
end

local function translateVehicleKey(item)
    if not item then return end

    local full
    local ok = pcall(function() full = item:getFullType() end)
    if not ok or full ~= "Base.CarKey" then return end

    local name
    ok = pcall(function() name = item:getName() end)
    if not ok or type(name) ~= "string" then return end

    local en = name:match("^Vehicle Key%s*%-%s*(.+)$")
    if not en then return end

    local cn = vehicleNameCN[en]
    if not cn then return end
    pcall(function() item:setName("\232\189\166\233\146\165\229\140\153 - " .. cn) end)
end

-- Vanilla EN names both licorice items "Licorice"; the item can arrive with that
-- plain name baked as a custom name (server-side creation or old save), so map
-- the full type back to the CN item name.
local licoriceCN = {
    ["Base.LicoriceBlack"] = "\233\187\145\231\148\152\232\141\137\231\179\150",
    ["Base.LicoriceRed"] = "\231\186\162\231\148\152\232\141\137\231\179\150",
    ["Base.Licorice"] = "\231\148\152\232\141\137\231\179\150",
}

local function translateLicorice(item)
    if not item then return end

    local full
    local ok = pcall(function() full = item:getFullType() end)
    if not ok then return end
    local cn = licoriceCN[full]
    if not cn then return end

    local name
    ok = pcall(function() name = item:getName() end)
    if not ok or name ~= "Licorice" then return end
    pcall(function() item:setName(cn) end)
end

local function scanInventoryForNameplates(inv, depth)
    if not inv or depth > 3 then return end

    local ok, items = pcall(function() return inv:getItems() end)
    if not ok or not items then return end

    for i = 0, items:size() - 1 do
        local item = items:get(i)
        pcall(translateNameplate, item)
        pcall(translateNewspaper, item)
        pcall(translateVehicleKey, item)
        pcall(translateLicorice, item)

        local child
        local childOK = pcall(function()
            if item and item.getInventory then
                child = item:getInventory()
            end
        end)
        if childOK and child then
            scanInventoryForNameplates(child, depth + 1)
        end
    end
end

local lastNameplateScan = -1
local function onPlayerUpdateNameplates(player)
    if not player then return end

    local now = os.time()
    if now - lastNameplateScan < 10 then return end
    lastNameplateScan = now

    local ok, inv = pcall(function() return player:getInventory() end)
    if ok and inv then
        scanInventoryForNameplates(inv, 0)
    end
end

-- Also fix items created after this file loads. This is server-authoritative in
-- MP, so future loot/nameplates get the Chinese prefix for every client.
local function installNameplateCreate()
    if not ItemCodeOnCreate or not ItemCodeOnCreate.onCreateIDCard then return end
    if ItemCodeOnCreate._tsNameplateCreate then return end

    local ok = pcall(function()
        ItemCodeOnCreate._tsNameplateCreate = true
        local original = ItemCodeOnCreate.onCreateIDCard
        ItemCodeOnCreate.onCreateIDCard = function(item)
            local result = original(item)
            pcall(translateNameplate, item)
            return result
        end
    end)
    if not ok then
        ItemCodeOnCreate._tsNameplateCreate = nil
    end
end

local function installNewspaperCreate()
    if not ItemCodeOnCreate or not ItemCodeOnCreate.onCreateOldNewspaper then return end
    if ItemCodeOnCreate._tsNewspaperCreate then return end

    local ok = pcall(function()
        ItemCodeOnCreate._tsNewspaperCreate = true
        local original = ItemCodeOnCreate.onCreateOldNewspaper
        ItemCodeOnCreate.onCreateOldNewspaper = function(item)
            local result = original(item)
            pcall(translateNewspaper, item)
            return result
        end
    end)
    if not ok then
        ItemCodeOnCreate._tsNewspaperCreate = nil
    end
end

-- Existing newspapers already carry the English custom name. Rewrite them when
-- an inventory pane refreshes, which covers loot containers as well as the
-- player's own inventory. Only the display name changes; collectibleKey (used
-- for the readable newspaper text) is untouched.
local function translateContainerNewspapers(container)
    if not container then return end

    local ok, items = pcall(function() return container:getItems() end)
    if not ok or not items then return end

    for i = 0, items:size() - 1 do
        local item = items:get(i)
        pcall(translateNewspaper, item)
        pcall(translateVehicleKey, item)
        pcall(translateLicorice, item)
    end
end

local function installNewspaperUI()
    if not isClient() then return end
    if not ISInventoryPane or not ISInventoryPane.refreshContainer then return end
    if ISInventoryPane._tsNewspaperRefresh then return end

    local ok = pcall(function()
        ISInventoryPane._tsNewspaperRefresh = true
        local original = ISInventoryPane.refreshContainer
        function ISInventoryPane:refreshContainer()
            pcall(translateContainerNewspapers, self.inventory)
            return original(self)
        end
    end)
    if not ok or not ISInventoryPane._tsNewspaperRefresh then
        ISInventoryPane._tsNewspaperRefresh = nil
    end
end

local function fishBase(item)
    local full = item:getFullType()
    if fishCN[full] then return fishCN[full] end
    return nil
end

local function fixFishName(item)
    if not item then return end
    local name = item:getName()
    if type(name) ~= "string" then return end
    local size, _, length = name:match("^(%a+) (.-) %- (%d+)cm$")
    if not size then return end
    local base = fishBase(item)
    if not base then return end
    local sz = sizeCN[size] or size
    item:setName(sz .. base .. " - " .. length .. "cm")
end

local function fixWildName(item)
    if not item then return end
    local full = item:getFullType()
    local base = wildCN[full]
    if not base then
        local name = item:getName()
        if type(name) ~= "string" then return end
        base = name:gsub("%s*%b()$", "")
    end
    item:setName(base .. "\239\188\136\233\135\142\231\148\159\239\188\137")
end

local function install()
    if Fish and Fish.createFish and not Fish._tsNameFix then
        Fish._tsNameFix = true
        local original = Fish.createFish
        function Fish:createFish(item)
            local result = original(self, item)
            local ok = pcall(fixFishName, result)
            return result
        end
    end

    if forageSystem and forageSystem.doWildFoodSpawn and not forageSystem._tsNameFix then
        forageSystem._tsNameFix = true
        local original = forageSystem.doWildFoodSpawn
        function forageSystem.doWildFoodSpawn(character, inventory, itemDef, items)
            local result = original(character, inventory, itemDef, items)
            if items then
                for i = 0, items:size() - 1 do
                    pcall(fixWildName, items:get(i))
                end
            end
            return result
        end
    end
end

install()
installNameplateCreate()
installNewspaperCreate()
installNewspaperUI()
if isClient() then
    Events.OnPlayerUpdate.Add(onPlayerUpdateNameplates)
end
if not Fish or not Fish._tsNameFix or not forageSystem or not forageSystem._tsNameFix
    or not ItemCodeOnCreate or not ItemCodeOnCreate._tsNameplateCreate
    or not ItemCodeOnCreate._tsNewspaperCreate then
    Events.OnGameStart.Add(install)
    Events.OnGameStart.Add(installNameplateCreate)
    Events.OnGameStart.Add(installNewspaperCreate)
end
if isClient() then
    Events.OnGameStart.Add(installNewspaperUI)
end
