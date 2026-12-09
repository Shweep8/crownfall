-- The loot rules in the window and at the corpse (decisions 102 to 104): the lowest quality in For the guild, Always
-- and Never under Items, item IDs that aren't items, loot below the lowest quality, trash loot in its turn, and the
-- group's threshold warning. Mock results: CrownFall against the mock client, not the real game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" },
	{ "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Cora", "Vell", "MAGE" }, { "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" } })
M.instance = { name = "The Deadmines", type = "party", id = 36 }
local _, ns = client.Start()
local E, Main, Raid = ns.Engine, ns.Main, ns.Raid
local G = ns.Guild()
local names = {}
for _, m in ipairs(M.roster) do names[#names + 1] = { name = m.name, class = m.class } end
local sid = ns.Record("CreateSet", "Deadmines", { id = 36, name = "The Deadmines" }, nil, names, "paste").set.id
Main.sid = sid
local function lastPrinted() return M.printed[#M.printed] or "" end
local function texts() return M.Texts(CrownFallMain) end
local function enabled(pattern)
	local b = M.Find(CrownFallMain, pattern, "Button")[1]
	return b and b:IsEnabled() or false
end

-- For the guild: the lowest quality, Rare to start (decision 102)
Main.Open("settings", "guild")
M.Advance(0.2)
check(texts():find("Lowest quality for the loot queue", 1, true), "For the guild has the lowest quality")
check(M.Find(CrownFallMain, "^Uncommon$", "Button")[1] and M.Find(CrownFallMain, "^Epic$", "Button")[1], "Uncommon, Rare and Epic side by side")
M.Click(CrownFallMain, "^Epic$")
M.Advance(0.2)
check(G.settings.minQuality == 3, "a click on Epic is a draft (decision 134)")
M.Click(CrownFallMain, "^Save changes$")
M.Advance(0.2)
check(G.settings.minQuality == 4, "Save changes records it")
check(texts():find("Last changed by Ada Brightwater", 1, true), "with who changed it")
M.Click(CrownFallMain, "^Rare$")
M.Advance(0.2)
M.Click(CrownFallMain, "^Save changes$")
M.Advance(0.2)
check(G.settings.minQuality == 3, "and back to Rare")

-- Items: the sub tab's new name, LC items and the exceptions on one page (decision 103)
Main.Open("settings", "lc")
M.Advance(0.2)
check(M.Find(CrownFallMain, "^Loot$", "Button")[1] ~= nil, "the sub tab is called Loot (decision 110)")
check(texts():find("LC items", 1, true) and texts():find("Loot exceptions", 1, true), "both lists on the page")
check(texts():find("No loot exceptions yet.", 1, true), "none yet")
-- an ID that isn't an item is refused, here and for LC
Main.itemText = "99999999"
M.Click(CrownFallMain, "^Always include$")
M.Advance(0.2)
check(next(G.lootRules) == nil, "a mistyped ID sets nothing")
check(lastPrinted():find("There's no item with that ID or link", 1, true), "and says so: " .. lastPrinted())
Main.itemText = "99999999"
M.Click(CrownFallMain, "^Make it LC$")
M.Advance(0.2)
check(next(G.lcItems) == nil and lastPrinted():find("There's no item with that ID or link", 1, true), "LC refuses it too, in the same words")
-- a real ID, never seen in game yet
local cloak = M.Item(6202, "Silky Cloak", 2, 4, 1, "INVTYPE_CLOAK")
local mat = M.Item(7080, "Essence of Water", 4, 7, 0, "")
local barb = M.Item(5191, "Cruel Barb", 3, 2, 7, "INVTYPE_WEAPON")
local ring = M.Item(5200, "Plain Ring", 2, 4, 0, "INVTYPE_FINGER")
Main.itemText = "6202"
M.Click(CrownFallMain, "^Always include$")
M.Advance(0.2)
check(G.lootRules["6202"] and G.lootRules["6202"].mode == "always", "Always, by item ID")
check(Main.itemText == "", "the box empties")
Main.itemText = mat
M.Click(CrownFallMain, "^Always skip$")
M.Advance(0.2)
check(G.lootRules["7080"] and G.lootRules["7080"].mode == "never", "Never, by item link")
check(texts():find("Silky Cloak", 1, true) and texts():find("Essence of Water", 1, true), "both listed by name")
check(texts():find("set by Ada Brightwater", 1, true), "with who set them")
local logged = false
for _, x in ipairs(G.log) do if x.k == "loot-rule" then logged = true end end
check(logged, "each is a Log entry, so every officer gets it")

-- Start the Raid; the lowest quality locks, Always and Never don't
Main.Open("lists")
M.Advance(0.2)
M.Click(CrownFallMain, "^Start Raid on Deadmines$")
M.Advance(0.5)
local r = Raid.Mine()
check(r ~= nil, "my Raid is running")
Main.Open("settings", "guild")
M.Advance(0.2)
check(not enabled("^Epic$"), "the lowest quality is locked while the Raid runs")
Main.Open("settings", "lc")
M.Advance(0.2)
check(enabled("^Always include$") and enabled("^Always skip$"), "Always include and Always skip stay open")

-- Loot at the corpse: an Uncommon stays out, unless it's set to Always; an Epic set to Never stays out
local function queued(id)
	local n = 0
	for _, q in ipairs(E.Queue(G, r.id)) do if q.item.id == id then n = n + 1 end end
	return n
end
M.Fire("ENCOUNTER_END", 1144, "Edwin VanCleef", 1, 5, 1, { { creatureID = 639 } })
local boss = "Creature-0-1-36-1-639-0001"
M.loot = { { link = barb, q = 3, guid = boss }, { link = ring, q = 2, guid = boss }, { link = cloak, q = 2, guid = boss },
	{ link = mat, q = 4, guid = boss } }
M.Fire("LOOT_OPENED")
M.Advance(3)
check(queued(5191) == 1, "a Rare from the boss joins")
check(queued(5200) == 0, "an Uncommon stays out")
check(queued(6202) == 1, "an Uncommon set to Always joins")
check(queued(7080) == 0, "an Epic set to Never stays out")

-- Trash in the dungeon joins in its turn, under Trash (decision 104)
M.Advance(120)
local trashBarb = M.Item(5192, "Thief's Blade", 3, 2, 7, "INVTYPE_WEAPON")
M.loot = { { link = trashBarb, q = 3, guid = "Creature-0-1-36-1-100-0009" }, { link = ring, q = 2, guid = "Creature-0-1-36-1-100-0009" } }
M.Fire("LOOT_OPENED")
M.Advance(3)
check(queued(5192) == 1, "a Rare from trash joins")
check(queued(5200) == 0, "trash goes by the same rule: the Uncommon stays out")
local last = E.Queue(G, r.id)[#E.Queue(G, r.id)]
check(last.item.id == 5192 and last.boss and last.boss.trash, "it's last in the queue, marked trash")
Main.Open("lists")
M.Advance(0.2)
check(texts():find("Trash", 1, true), "the Loot panel heads it Trash")
local said = false
for _, x in ipairs(G.log) do if x.k == "loot" and ns.Codec.Describe(G, x) == "From trash: Thief's Blade." then said = true end end
check(said, "the Log says it came from trash")
-- the same trash corpse looked at again adds nothing
M.Fire("LOOT_OPENED")
M.Advance(3)
check(queued(5192) == 1, "a second look at the same corpse adds nothing")
-- a chest: with the last boss's own corpse already looked at, it's trash
local chestRing = M.Item(5194, "Smuggler's Band", 3, 4, 0, "INVTYPE_FINGER")
M.loot = { { link = chestRing, q = 3, guid = "GameObject-0-1-36-1-4096-0001" } }
M.Fire("LOOT_OPENED")
M.Advance(3)
last = E.Queue(G, r.id)[#E.Queue(G, r.id)]
check(queued(5194) == 1 and last.item.id == 5194 and last.boss and last.boss.trash, "a chest after the boss's corpse is trash")
-- a boss whose loot is in a chest: the chest opened after the kill is the boss's, and a second look adds nothing
M.Advance(60)
M.Fire("ENCOUNTER_END", 1146, "Mr. Smite", 1, 5, 1, { { creatureID = 646 } })
M.Advance(20)
local hammer = M.Item(7230, "Smite's Mighty Hammer", 3, 2, 5, "INVTYPE_2HWEAPON")
M.loot = { { link = hammer, q = 3, guid = "GameObject-0-1-36-1-4097-0002" } }
M.Fire("LOOT_OPENED")
M.Advance(3)
last = E.Queue(G, r.id)[#E.Queue(G, r.id)]
check(queued(7230) == 1 and last.item.id == 7230 and last.boss and not last.boss.trash and last.boss.name == "Mr. Smite",
	"a chest right after a kill whose corpse nobody opened is the boss's")
M.Fire("LOOT_OPENED")
M.Advance(3)
check(queued(7230) == 1, "a second look at the boss's chest adds nothing")
-- ten minutes on, another chest is trash again
M.Advance(660)
local chestCloak = M.Item(5195, "Smuggler's Cape", 3, 4, 1, "INVTYPE_CLOAK")
M.loot = { { link = chestCloak, q = 3, guid = "GameObject-0-1-36-1-4096-0003" } }
M.Fire("LOOT_OPENED")
M.Advance(3)
last = E.Queue(G, r.id)[#E.Queue(G, r.id)]
check(queued(5195) == 1 and last.boss and last.boss.trash, "a chest long after any kill is trash")
-- outside the dungeon, my own loot isn't the Raid's
M.instance = nil
local farm = M.Item(5193, "Farmed Sword", 3, 2, 7, "INVTYPE_WEAPON")
M.loot = { { link = farm, q = 3, guid = "Creature-0-1-0-1-200-0010" } }
M.Fire("LOOT_OPENED")
M.Advance(3)
check(queued(5193) == 0, "loot outside a dungeon or raid stays out")
M.instance = { name = "The Deadmines", type = "party", id = 36 }

-- An item added by hand with an ID that isn't an item
Main.Open("lists")
M.Advance(0.2)
local was = #G.log
local e, why = Raid.AddByHand("99999999")
check(e == nil and why == "unknown-item" and #G.log == was, "adding an unknown ID by hand records nothing, with the reason")
check(Main.Why("unknown-item"):find("There's no item with that ID or link", 1, true), "in plain words")

-- The group's loot threshold above the guild's lowest quality: the Loot Master is told (decision 102)
check(not texts():find("The group's loot threshold is", 1, true), "no warning while the threshold is Uncommon")
M.threshold = 4
M.Fire("PARTY_LOOT_METHOD_CHANGED")
M.Advance(0.2)
check(texts():find("The group's loot threshold is Epic, but the guild wants Rare and up.", 1, true), "the warning shows at Epic")
M.threshold = 3
M.Fire("PARTY_LOOT_METHOD_CHANGED")
M.Advance(0.2)
check(not texts():find("The group's loot threshold is", 1, true), "and goes once the threshold is Rare")
M.threshold = nil

-- Another officer's exception: Settings shows a count, and the list says it changed
local bc = { me = "Bram Oakhart", now = M.now, anchor = G.anchor, counter = 1 }
local be = E.Record(G, bc, "loot-rule", { item = { id = 5200, name = "Plain Ring" }, mode = "always" })
ns.Signal("Entry", be, false)
M.Advance(0.2)
check(Main.settingsKeys.lootRules == true, "another officer's exception counts on the Settings tab")
Main.Open("settings", "lc")
M.Advance(0.2)
check(texts():find("Another officer changed this list since you last looked.", 1, true), "and the list says so")
