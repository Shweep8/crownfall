-- Decision 210 (a player on GitHub, issue 8: Head of Onyxia, a quest item, went to the Weapon List): an officer picks
-- another List on the bid panel and CrownFall remembers it, and says so; and on Settings' Loot tab an item goes to a
-- List by its ID or link, with a list of them to change or remove. Ada is the guild master. Mock results, not the game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" },
	{ "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Cora", "Vell", "MAGE" }, { "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" } })
M.instance = { name = "The Deadmines", type = "party", id = 36 }
local _, ns = client.Start()
local E, C, Main, Raid = ns.Engine, ns.Codec, ns.Main, ns.Raid
local G = ns.Guild()
local names = {}
for _, m in ipairs(M.roster) do names[#names + 1] = { name = m.name, class = m.class } end
local sid = ns.Record("CreateSet", "Deadmines", { id = 36, name = "The Deadmines" }, nil, names, "paste").set.id
Main.sid = sid
local weapon, armor = E.ListByName(G, sid, "Weapon"), E.ListByName(G, sid, "Armor")
local function said() return M.printed[#M.printed] or "" end
local function texts() return M.Texts(CrownFallMain) end
local function click(p, root) M.Click(root or CrownFallMain, p); M.Advance(0.2) end
local head = M.Item(18422, "Head of Onyxia", 4, 12, 0, "")
local sword = M.Item(5191, "Cruel Barb", 3, 2, 7, "INVTYPE_WEAPON")
M.Item(6202, "Silky Cloak", 2, 4, 1, "INVTYPE_CLOAK")

-- ---------------------------------------------------------------- on the bid panel
assert(ns.Record("StartRaid", sid, { id = 36, name = "The Deadmines" }))
ns.Raid.AddByHand(head)
Main.Open("lists")
M.Advance(0.3)
local r = Raid.Mine()
local up = E.UpNow(G, r.id)
check(up and up.item.id == 18422 and Main.ListFor(up) == weapon, "Head of Onyxia starts on the set's first List, Weapon")
local pill
for _, b in ipairs(M.Find(CrownFallMain, "^Armor$", "Button")) do if b.tipText then pill = b end end
check(pill and pill.tipText:find("remembers the List you pick for this item, for the whole guild", 1, true), "its List buttons say it's remembered")
pill:GetScript("OnClick")(pill)
M.Advance(0.2)
check(G.settings.usual["18422"] == "Armor" and Main.ListFor(up) == armor, "a click on Armor sends it there, and is remembered")
check(said():find("Head of Onyxia goes to the Armor List from now on.", 1, true), "and chat says so: " .. said())
Main.pick = {}
check(Main.ListFor(up) == armor, "the next one goes to Armor by itself")
local n = #G.log
pill:GetScript("OnClick")(pill)
check(#G.log == n, "another click on the same List records nothing")

-- ---------------------------------------------------------------- on the Loot tab
Main.Open("settings", "lc")
M.Advance(0.2)
check(texts():find("Items with their own List", 1, true) and texts():find("Head of Onyxia", 1, true), "the Loot tab lists it")
check(not texts():find("No items here yet.", 1, true), "so it isn't empty")
-- by its ID
Main.itemText = "99999999"
click("^Send to a List$")
check(said():find("There's no item with that ID or link", 1, true) and not (CrownFallMenu and CrownFallMenu:IsShown()), "an ID that's no item is refused: " .. said())
Main.itemText = "6202"
click("^Send to a List$")
local menu = M.Texts(CrownFallMenu)
check(menu:find("Silky Cloak", 1, true) and menu:find("Armor", 1, true) and menu:find("Tier", 1, true) and menu:find("Weapon", 1, true), "the menu names the item and the guild's Lists")
click("^Tier$", CrownFallMenu)
check(G.settings.usual["6202"] == "Tier" and Main.itemText == "", "a pick sends it there, and the box empties")
check(said():find("Silky Cloak goes to the Tier List from now on.", 1, true), "chat says so: " .. said())
check(texts():find("Silky Cloak", 1, true), "and it's on the page")
-- by its link; sent where its kind goes anyway, it isn't listed
Main.itemText = sword
click("^Send to a List$")
click("^Weapon$", CrownFallMenu)
check(G.settings.usual["5191"] == "Weapon" and not texts():find("Cruel Barb", 1, true), "a sword sent to Weapon is no news, so it isn't listed")
-- changed and removed: rows by name, Head of Onyxia first
local dd = M.Find(CrownFallMain, "^Tier$", "Button")
dd = dd[1]
check(dd ~= nil, "the cloak's List is a button")
dd:GetScript("OnClick")(dd)
M.Advance(0.2)
click("^Armor$", CrownFallMenu)
check(G.settings.usual["6202"] == "Armor" and not texts():find("Silky Cloak", 1, true), "changed to Armor, where cloaks go anyway, it leaves the page")
click("^Remove$")
check(G.settings.usual["18422"] == nil and said():find("Head of Onyxia goes to its usual List again.", 1, true), "Remove takes the head's away: " .. said())
check(texts():find("No items here yet.", 1, true), "and the list is empty again")
check(C.Describe(G, { k = "setting", key = "usual", val = { item = 18422, list = "Armor" } }) == "Head of Onyxia goes to the Armor List from now on.",
	"an entry from before 0.5.1, with only the ID, shows the item's name in the Log")

-- back on the bid panel, a pick of the List its kind goes to anyway clears it instead of remembering it
ns.Record("SetItemList", { id = 5191, name = "Cruel Barb" }, "Armor")
Raid.AddByHand(sword)
assert(ns.Record("AwardNoSuicide", r.id, up.key, "nobody wanted it tonight"))
M.Advance(0.2)
local up2 = E.UpNow(G, r.id)
if up2 and up2.item.id == 5191 then
	Main.Open("lists")
	M.Advance(0.3)
	for _, b in ipairs(M.Find(CrownFallMain, "^Weapon$", "Button")) do if b.tipText and b.tipText:find("remembers", 1, true) then pill = b end end
	pill:GetScript("OnClick")(pill)
	M.Advance(0.2)
	check(G.settings.usual["5191"] == nil and Main.ListFor(up2) == weapon, "a sword put back on Weapon goes by its kind again")
	check(said():find("Cruel Barb goes to its usual List again.", 1, true), "and chat says so: " .. said())
else
	check(false, "the sword is up next")
end
check(#M.errors == 0, "no errors caught at the end")
for _, e in ipairs(M.errors) do print("error: " .. tostring(e)) end
