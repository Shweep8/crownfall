-- Decision 125 (Shweep: "a", to the Group Finder list): New List Set picks the raid or dungeon it's for from the game's
-- Group Finder, wherever you are; "Not listed" takes its first Raid's instance; a Raid started outside takes the one the
-- Loot Master's game enters; starting on a List Set for another instance asks first; /cf checks says whether where a Raid
-- starts is in the Group Finder. The mock's Group Finder holds what Forever listed on 8 Dec. Mock results, not the game.
-- Decision 126 (Shweep: "b"): dungeons are for testing, so they sit a step down, behind "Test in a dungeon...", and the
-- List Set is tied to the dungeon picked; long menus stop growing, scroll, and have a find box.
-- Decision 136 (Shweep, 8 Dec: "as for raids that terminology is not easy to understand, and why not allow to pre-add
-- raids we know are coming and link to them once we can see them in game after..", then "no need for Another Raid,
-- i'll be updating this"): "Raid" in place of "For"; one list of raids, Forever's known ones before the Group Finder
-- lists them; no "Not listed", so one has to be picked; a List Set for a raid known by name takes the game's number at
-- its first Raid there. Older List Sets with none still take their first Raid's (decision 125).
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" },
	{ "Dain", "Holt", "ROGUE" } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Cora", "Vell", "MAGE" }, { "Dain", "Holt", "ROGUE" } })
M.instance = nil
local _, ns = client.Start()
local E, C, Main, Raid = ns.Engine, ns.Codec, ns.Main, ns.Raid
local G = ns.Guild()
SlashCmdList.CROWNFALL("")

local function shown(text) return M.Texts(CrownFallMain):find(text, 1, true) ~= nil end
-- decision 155: what the raid pick does is the Raid button's tooltip, not a line under it
local function raidSays(label, text)
	local btn = M.Find(CrownFallMain, "^" .. label:gsub("%p", "%%%0") .. "$", "Button")[1]
	return btn ~= nil and btn.tipText == text and not shown(text)
end
local function menuText() return CrownFallMenu and CrownFallMenu:IsShown() and M.Texts(CrownFallMenu) or "" end
local function count(text, pattern)
	local n = 0
	for _ in text:gmatch(pattern) do n = n + 1 end
	return n
end
local NAMES = "Ada Brightwater\nBram Oakhart\nCora Vell\nDain Holt"
local function newSet(name)
	Main.Open("newset")
	Main.ns.name = name
	Main.ns.how = "paste"
	Main.ns.text = NAMES
	Main.Render()
end
local function create()
	M.Click(CrownFallMain, "^Create the List Set$")
	return Main.made and G.listSets[Main.made.sid]
end
local function lastLine() return C.Describe(G, G.log[#G.log]) end
local function stop()
	local r = Raid.Mine()
	if r then Raid.End(r.id) end
end

local menu = CrownFallMenu
local function findShown() return menuText() ~= "" and menu.find:IsShown() end
local function at(text, s) return menuText():find(s, 1, true) end

-- ---------------------------------------------------------------- made outside: raids first, dungeons a step down
newSet("Test group")
check(shown("Raid") and not shown("For") and raidSays("Pick a raid", "The raid it's for. Starting a Raid there picks this List Set."),
	"outside any instance, a new List Set asks for its raid, under Raid")
M.printed = {}
M.Click(CrownFallMain, "^Create the List Set$")
check(Main.made == nil and table.concat(M.printed, "\n"):find("Pick a raid first.", 1, true), "Create waits for a raid, and says so")
M.Click(CrownFallMain, "^Pick a raid$")
menu = CrownFallMenu
local text = menuText()
check(not text:find("Deadmines", 1, true) and not text:find("Hall of Thanes", 1, true) and not text:find("Dungeons", 1, true),
	"no dungeons in the first menu: testing is the exception, so they don't crowd out the raids")
check(text:find("All raids", 1, true) and text:find("Barrow Deeps", 1, true) and text:find("Hyjal Summit", 1, true)
	and text:find("Onyxia's Lair", 1, true), "Forever's three raids are there before the Group Finder lists any")
check(at(nil, "Onyxia's Lair") < at(nil, "Test in a dungeon..."), "then Test in a dungeon..., under a line")
check(not text:find("Not listed", 1, true) and not text:find("Something else", 1, true) and not text:find("Group Finder", 1, true),
	"no Not listed, no Something else, no Group Finder")
check(not findShown(), "a short menu has no find box")
M.Click(CrownFallMenu, "^Test in a dungeon%.%.%.$")
text = menuText()
check(text:find("Test in a dungeon", 1, true) and text:find("Deadmines", 1, true) and text:find("Hall of Thanes", 1, true),
	"the second step lists the Group Finder's dungeons, Forever's new ones too")
check(count(text, "Scarlet Monastery") == 1 and text:find("Blackrock Spire", 1, true) and not text:find("Upper Blackrock", 1, true),
	"an instance listed more than once shows once, under the name its entries share")
check(not text:find("Elwynn Forest", 1, true), "zones aren't offered")
check(not findShown(), "five dungeons: no find box")
M.Click(CrownFallMenu, "^Back$")
check(menuText():find("Test in a dungeon...", 1, true) and not menuText():find("Deadmines", 1, true), "Back: the first menu again")
M.Click(CrownFallMenu, "^Test in a dungeon%.%.%.$")
M.Click(CrownFallMenu, "^Deadmines$")
Main.Render()
check(M.Find(CrownFallMain, "^Deadmines %(test%)$", "Button")[1] ~= nil, "the For button says Deadmines (test)")
check(raidSays("Deadmines (test)", "This List Set is for testing. Starting a Raid in Deadmines picks it."), "and its tooltip says what it does")
M.Click(CrownFallMain, "^Deadmines %(test%)$")
local tick = M.Find(CrownFallMenu, "^Deadmines %(test%)$", "CheckButton")[1]
local raid1 = M.Find(CrownFallMenu, "^Barrow Deeps$", "CheckButton")[1]
check(tick and tick:GetChecked() and raid1 and not raid1:GetChecked(), "the first menu then shows the test pick, ticked, above Test in a dungeon...")
CrownFallMenu:Hide()
local test = create()
check(test and test.inst and test.inst.id == 36, "the List Set is tied to the Deadmines (36), made outside")

-- ---------------------------------------------------------------- standing in a dungeon: it's the test pick, and first
M.instance = { name = "Stormwind Stockade", type = "party", id = 34 }
newSet("Stockade test")
check(M.Find(CrownFallMain, "^Stormwind Stockades %(test%)$", "Button")[1] ~= nil,
	"standing in the Stockade, a new List Set is for it, named as the Group Finder names it, as a test")
M.Click(CrownFallMain, "^Stormwind Stockades %(test%)$")
M.Click(CrownFallMenu, "^Test in a dungeon%.%.%.$")
local here, dm = at(nil, "Stormwind Stockades"), at(nil, "Deadmines")
check(here and dm and here < dm, "the dungeon you're in comes first")
CrownFallMenu:Hide()
M.instance = { name = "Secret Cellar", type = "party", id = 9001 }
Main.ns = nil
newSet("Cellar test")
check(M.Find(CrownFallMain, "^Secret Cellar %(test%)$", "Button")[1] ~= nil, "a dungeon the Group Finder doesn't list is still a test pick")
M.Click(CrownFallMain, "^Secret Cellar %(test%)$")
M.Click(CrownFallMenu, "^Test in a dungeon%.%.%.$")
check(at(nil, "Secret Cellar") and at(nil, "Secret Cellar") < at(nil, "Deadmines"), "and it heads the second step")
CrownFallMenu:Hide()
Main.ns = nil
M.instance = nil

-- ---------------------------------------------------------------- long lists: capped, scrolling, a find box
M.lfg[2] = { { "Deadmines", 5, 36 }, { "Stormwind Stockades", 5, 34 }, { "Scarlet Monastery - Library", 5, 189 },
	{ "Scarlet Monastery - Cathedral", 5, 189 }, { "Upper Blackrock Spire", 10, 229 }, { "Lower Blackrock Spire", 5, 229 },
	{ "Hall of Thanes", 5, 3065 }, { "Ragefire Chasm", 5, 389 }, { "Wailing Caverns", 5, 43 }, { "Shadowfang Keep", 5, 33 },
	{ "Blackfathom Deeps", 5, 48 }, { "Gnomeregan", 5, 90 }, { "Razorfen Kraul", 5, 47 }, { "Razorfen Downs", 5, 129 },
	{ "Uldaman", 5, 70 }, { "Zul'Farrak", 5, 209 }, { "Maraudon", 5, 349 }, { "Sunken Temple", 5, 109 },
	{ "Blackrock Depths", 5, 230 }, { "Dire Maul", 5, 429 }, { "Stratholme", 5, 329 }, { "Scholomance", 5, 289 } }
Raid.ForgetChoices()
newSet("Long")
M.Click(CrownFallMain, "^Pick a raid$")
M.Click(CrownFallMenu, "^Test in a dungeon%.%.%.$")
check(findShown() and menuText():find("Find a dungeon", 1, true), "twenty dungeons: a find box, with a hint")
check(menu:GetHeight() <= 320 and menu.body.content:GetHeight() > menu:GetHeight(),
	"the menu stops at 320 tall and the list scrolls inside it (" .. tostring(menu:GetHeight()) .. ")")
check(menu.body.scroll:GetVerticalScroll() == 0, "it opens at the top")
menu.body.scroll:SetVerticalScroll(200)
menu.find:Type("scar")
text = menuText()
check(text:find("Scarlet Monastery", 1, true) and not text:find("Deadmines", 1, true) and text:find("Back", 1, true),
	"typing narrows the list; Back stays")
check(menu:IsShown() and menu.find:IsShown() and menu.find:GetText() == "scar", "the menu stays open and the box keeps what's typed")
check(menu.body.scroll:GetVerticalScroll() == 0 and menu:GetHeight() < 320, "a search starts at the top, and a short result is a short menu")
menu.find:Type("  SCHOLO ")
check(at(nil, "Scholomance") and not at(nil, "Scarlet"), "case and spaces don't matter")
menu.find:Type("zzz")
check(at(nil, "No dungeon matches.") and at(nil, "Back"), "nothing found: it says so, and Back is there")
menu.find:Type("")
check(at(nil, "Deadmines") and at(nil, "Stratholme"), "an empty box shows them all again")
menu.find:Type("gnome")
M.Click(CrownFallMenu, "^Gnomeregan$")
Main.Render()
check(M.Find(CrownFallMain, "^Gnomeregan %(test%)$", "Button")[1] ~= nil, "a found dungeon picks like any other")
M.Click(CrownFallMain, "^Gnomeregan %(test%)$")
M.Click(CrownFallMenu, "^Test in a dungeon%.%.%.$")
check(menu.find:GetText() == "" and at(nil, "Deadmines"), "the second step opens with an empty box and the whole list")
CrownFallMenu:Hide()
Main.ns = nil

-- ---------------------------------------------------------------- an older List Set with none: its first Raid gives it one
local PEOPLE = { { name = "Ada Brightwater", class = "PALADIN" }, { name = "Bram Oakhart", class = "WARRIOR" } }
local hyjal = G.listSets[ns.Record("CreateSet", "Hyjal Summit", nil, nil, PEOPLE, "paste").set.id]
check(hyjal and hyjal.inst == nil, "a List Set made Not listed before: no instance yet")
M.instance = { name = "Stormwind Stockade", type = "party", id = 34 }
local start = assert(Raid.Start(hyjal.id))
check(hyjal.inst and hyjal.inst.id == 34 and hyjal.learned == start.id, "its first Raid, started in the Stockade, gives it the Stockade")
check(lastLine():find("From now on, starting a Raid in Stormwind Stockade picks Hyjal Summit.", 1, true) or
	C.Describe(G, start):find("From now on, starting a Raid in Stormwind Stockade picks Hyjal Summit.", 1, true),
	"and the Log says so")
local chk = ns.db.checks["instance in the Group Finder"]
check(chk and chk.yes == 1 and chk.last == "Stormwind Stockade 34", "/cf checks: the Stockade is in the Group Finder, by its ID")
stop()
check(Raid.DefaultSet() == hyjal.id, "standing in the Stockade, the window shows that List Set")

-- ---------------------------------------------------------------- started outside: the instance the game enters
M.instance = nil
local later = G.listSets[ns.Record("CreateSet", "Later", nil, nil, PEOPLE, "paste").set.id]
local s2 = assert(Raid.Start(later.id))
check(C.Describe(G, s2):find("Raid started on Later, outside any instance.", 1, true), "a Raid started outside says so")
M.instance = { name = "Blackrock Spire", type = "party", id = 229 }
M.Fire("ZONE_CHANGED_NEW_AREA")
local r = Raid.Mine()
check(r and r.inst and r.inst.id == 229, "entering Blackrock Spire: the Raid is in it")
check(later.inst and later.inst.id == 229, "and so is its List Set, which had none")
check(lastLine():find("The Raid on Later is in Blackrock Spire. From now on, starting a Raid in Blackrock Spire picks Later.", 1, true),
	"the Log says both: " .. lastLine())
local n = #G.log
M.instance = { name = "Hall of Thanes", type = "party", id = 3065 }
M.Fire("ZONE_CHANGED_NEW_AREA")
check(#G.log == n and Raid.Mine().inst.id == 229, "a second instance changes nothing: the first one stays")
stop()

-- ---------------------------------------------------------------- a List Set for another instance asks first
M.instance = { name = "Hall of Thanes", type = "party", id = 3065 }
Main.StartRaid(test.id)
local dialog = CrownFallDialog and CrownFallDialog:IsShown() and M.Texts(CrownFallDialog) or ""
check(dialog:find("You're in Hall of Thanes, and Test group is for Deadmines. Start on Test group anyway?", 1, true),
	"starting the Deadmines List Set in the Hall of Thanes asks first")
M.Click(CrownFallDialog, "^Not now$")
check(Raid.Mine() == nil, "Not now: no Raid")
Main.StartRaid(test.id)
M.Click(CrownFallDialog, "^Start on Test group$")
check(Raid.Mine() and Raid.Mine().set == test.id and test.inst.id == 36, "Start on it: the Raid runs, and the List Set stays the Deadmines'")
stop()

-- ---------------------------------------------------------------- decision 136: a raid known by name, then the game's
-- picked by name outside; inside a raid of that name, it's picked and starts without asking, and takes the number
M.instance = nil
newSet("Ony group")
M.Click(CrownFallMain, "^Pick a raid$")
M.Click(CrownFallMenu, "^Onyxia's Lair$")
Main.Render()
check(raidSays("Onyxia's Lair", "Starting a Raid in Onyxia's Lair picks this List Set."),
	"Onyxia's Lair picked before the game lists it, and its tooltip says what it does")
local ony = create()
check(ony and ony.inst and ony.inst.name == "Onyxia's Lair" and ony.inst.id == nil, "made for Onyxia's Lair by name, no number yet")
M.instance = { name = "Onyxia's Lair", type = "raid", id = 249 }
check(Raid.DefaultSet() == ony.id, "standing in Onyxia's Lair, the window shows it")
Main.StartRaid(ony.id)
check(not (CrownFallDialog and CrownFallDialog:IsShown()) and Raid.Mine() and Raid.Mine().set == ony.id, "Start Raid there doesn't ask")
check(ony.inst.id == 249 and ony.inst.name == "Onyxia's Lair", "and the List Set takes the game's number")
local rs
for i = #G.log, 1, -1 do if G.log[i].k == "raid-start" then rs = G.log[i]; break end end
check(rs and C.Describe(G, rs):find("From now on, starting a Raid in Onyxia's Lair picks Ony group.", 1, true), "the Log says so")
local known = ns.db.checks["raid's name known to CrownFall"]
check(known and known.yes == 1 and known.last == "Onyxia's Lair 249", "/cf checks: the raid's name inside matches one CrownFall knows")
stop()
-- in a raid of another name, Start Raid asks, and yes makes the List Set that raid's
M.instance = nil
newSet("Hyjal later")
M.Click(CrownFallMain, "^Pick a raid$")
M.Click(CrownFallMenu, "^Hyjal Summit$")
local hyLater = create()
M.instance = { name = "Hall of Thanes", type = "party", id = 3065 }
Main.StartRaid(hyLater.id)
local d0 = CrownFallDialog and CrownFallDialog:IsShown() and M.Texts(CrownFallDialog) or ""
check(d0:find("You're in Hall of Thanes, and Hyjal later is for Hyjal Summit. Start on Hyjal later anyway?", 1, true)
	and not d0:find("It becomes", 1, true), "in a dungeon, it asks as for any other List Set, and nothing changes")
M.Click(CrownFallDialog, "^Not now$")
M.instance = { name = "Zul'Gurub", type = "raid", id = 309 }
Main.StartRaid(hyLater.id)
local d1 = CrownFallDialog and CrownFallDialog:IsShown() and M.Texts(CrownFallDialog) or ""
check(d1:find("You're in Zul'Gurub, and Hyjal later is for Hyjal Summit. Start on Hyjal later anyway? It becomes Zul'Gurub's List Set.", 1, true),
	"in a raid of another name, it asks, and says what yes does")
M.Click(CrownFallDialog, "^Not now$")
check(Raid.Mine() == nil and hyLater.inst.id == nil, "Not now: no Raid, and it stays Hyjal Summit's")
Main.StartRaid(hyLater.id)
M.Click(CrownFallDialog, "^Start on Hyjal later$")
check(Raid.Mine() and hyLater.inst.id == 309 and hyLater.inst.name == "Zul'Gurub", "yes: the Raid runs, and the List Set is Zul'Gurub's")
known = ns.db.checks["raid's name known to CrownFall"]
check(known and known.no == 1 and known.last == "Zul'Gurub 309", "/cf checks: a raid CrownFall doesn't know, by its name and number")
stop()
-- started outside, then into a raid of its name: linked when the game gets there
M.instance = nil
newSet("Barrow outside")
M.Click(CrownFallMain, "^Pick a raid$")
M.Click(CrownFallMenu, "^Barrow Deeps$")
local bOut = create()
assert(Raid.Start(bOut.id))
check(Raid.Mine().inst == nil and bOut.inst.id == nil, "started outside: neither has a number yet")
M.instance = { name = "Barrow Deeps", type = "raid", id = 2950 }
M.Fire("ZONE_CHANGED_NEW_AREA")
check(Raid.Mine().inst and Raid.Mine().inst.id == 2950 and bOut.inst.id == 2950, "entering Barrow Deeps: the Raid and its List Set are in it")
check(lastLine():find("The Raid on Barrow outside is in Barrow Deeps. From now on, starting a Raid in Barrow Deeps picks Barrow outside.", 1, true),
	"the Log says both: " .. lastLine())
stop()

-- ---------------------------------------------------------------- where you stand, and raids once the Group Finder has them
M.instance = { name = "Hyjal Summit", type = "raid", id = 2955 }
newSet("Hyjal")
check(raidSays("Hyjal Summit", "Starting a Raid in Hyjal Summit picks this List Set."), "standing in a raid, a new List Set is for it")
M.Click(CrownFallMain, "^Hyjal Summit$")
local hy1 = M.Find(CrownFallMenu, "^Hyjal Summit$", "CheckButton")
check(#hy1 == 1 and hy1[1]:GetChecked() and count(menuText(), "Hyjal Summit") == 1,
	"the raid you're in shows once among the others, ticked")
check(not menuText():find("(test)", 1, true), "a raid isn't a test")
CrownFallMenu:Hide()
local hyjalSet = create()
check(hyjalSet and hyjalSet.inst.id == 2955, "and it has the game's number")
M.lfg[114] = { { "Barrow Deeps", 10, 2950 } }
M.Advance(61)
M.instance = nil
newSet("Barrow")
M.Click(CrownFallMain, "^Pick a raid$")
check(at(nil, "All raids") < at(nil, "Barrow Deeps") and at(nil, "Barrow Deeps") < at(nil, "Test in a dungeon...") and not at(nil, "Deadmines"),
	"once the Group Finder lists raids, they're in the same list, and still no dungeons")
check(count(menuText(), "Barrow Deeps") == 1, "Barrow Deeps once, though CrownFall knows it too")
check(not findShown(), "three raids: no find box")
M.Click(CrownFallMenu, "^Barrow Deeps$")
local barrow = create()
check(barrow and barrow.inst and barrow.inst.id == 2950, "a List Set for Barrow Deeps, made in town")

-- ---------------------------------------------------------------- a long raid list gets the find box too
M.lfg[114] = { { "Barrow Deeps", 10, 2950 } }
for i = 1, 11 do M.lfg[114][#M.lfg[114] + 1] = { "Raid number " .. i, 25, 4000 + i } end
Raid.ForgetChoices()
newSet("Many raids")
M.Click(CrownFallMain, "^Pick a raid$")
check(findShown() and at(nil, "Find a raid"), "fourteen raids: a find box")
check(menu:GetHeight() <= 320, "and the menu stops at 320 tall")
menu.find:Type("barrow")
check(at(nil, "Barrow Deeps") and not at(nil, "Raid number") and at(nil, "Test in a dungeon..."),
	"finding narrows the raids; Test in a dungeon... stays")
menu.find:Type("zzz")
check(at(nil, "No raid matches.") and at(nil, "Test in a dungeon..."), "nothing found: it says so")
menu.find:Type("barrow")
M.Click(CrownFallMenu, "^Test in a dungeon%.%.%.$")
check(findShown() and menu.find:GetText() == "" and at(nil, "Find a dungeon") and at(nil, "Deadmines"),
	"the dungeon step has its own box: the raid search doesn't carry over")
CrownFallMenu:Hide()
Main.ns = nil
M.lfg[114] = { { "Barrow Deeps", 10, 2950 } }
Raid.ForgetChoices()

-- ---------------------------------------------------------------- Copy: the copied one's, unless you pick
Main.Open("newset")
Main.ns.name = "Barrow alts"
Main.ns.how = "copy"
Main.ns.from = barrow.id
Main.Render()
check(raidSays("Barrow Deeps", "Starting a Raid in Barrow Deeps picks this List Set."), "a copy is for the copied List Set's instance")
M.Click(CrownFallMain, "^Barrow Deeps$")
M.Click(CrownFallMenu, "^Onyxia's Lair$")
Main.Render()
local copy = create()
check(copy and copy.inst and copy.inst.id == 249 and copy.inst.name == "Onyxia's Lair",
	"picking another on a copy: Onyxia's Lair, with the number its first Raid gave it")
