-- Decision 164 (Shweep, 9 Dec: "approve batch 5 with E9 A"): plain words batch 5, the Log and its reasons
-- (docs/plain-words/batch-5.md in the private repository, G1 to N4). Ada reads the Log tab's changed lines where they
-- show, and each changed Log line, sign-off line, import summary and Not applied reason as the Log words it. Mock
-- results: CrownFall against the mock client, not the real game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" },
	{ "Esme", "Quill", "PRIEST" } })
M.SetGroup({})
M.instance = nil
local _, ns = client.Start()
local E, C, Main, Sync = ns.Engine, ns.Codec, ns.Main, ns.Sync
local G = ns.Guild()
M.Advance(2)
local names = {}
for _, m in ipairs(M.roster) do names[#names + 1] = { name = m.name, class = m.class } end
local sid = ns.Record("CreateSet", "Onyxia Weekly", { id = 249, name = "Onyxia's Lair" }, nil, names, "paste").set.id
assert(ns.Record("CreateSet", "Solo Night", { id = 409, name = "Molten Core" }, nil, { names[1] }, "paste"))
Main.sid = sid
SlashCmdList.CROWNFALL("")
M.Advance(0.2)

local function plain(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function has(hay, words) return hay:find(words, 1, true) ~= nil end
local function texts() Main.Render(); return plain(M.Texts(CrownFallMain)) end
local function tips() Main.Render(); return plain(M.Tips(CrownFallMain)) end
local function pid(name) return E.PlayerOfChar(G, name) end
local function says(e) return plain(C.Describe(G, e)) end
local weapon = E.ListByName(G, sid, "Weapon")

-- ---------------------------------------------------------------- the Log tab
Main.Open("log")
M.Advance(0.2)
check(has(tips(), "Times follow your game clock, set to realm time and 24-hour. Hover one for its date and your local time."), "G2: the Log's (i)")
-- an entry waiting for an officer to confirm it
local unverified = Sync.Unverified
Sync.Unverified = function() return { { e = G.log[1] } } end
check(has(texts(), "They came from another copy. Each joins the Log once its own officer's game says it's theirs, or once as many officers' games as Sign-offs needed say they have it. That can take a while if the Loot Master's game crashed. Check who recorded what, then take them or leave them out."), "G1: entries waiting to be confirmed")
Sync.Unverified = unverified
Main.log.every, Main.log.find = true, "solo night"
local t = texts()
check(has(t, "1 entry matches, from every night.") and not has(t, "1 entries"), "G3: one match, from every night")
Main.log.every, Main.log.find = false, ""

-- ---------------------------------------------------------------- the Log's lines
check(says({ k = "award", to = pid("Ada Brightwater"), item = { name = "Cruel Barb" }, list = weapon, from = 3 })
	== "Ada Brightwater won Cruel Barb from 3rd on the Weapon List.", "E1: an Award")
check(says({ k = "award-no-suicide", item = { name = "Cruel Barb" }, note = "Sharded", to = pid("Esme Quill") })
	== "Cruel Barb: nobody moved. Given to Esme Quill. Note: Sharded", "E2: Award Without Suicide, the note last")
check(says({ k = "nothing-to-bid", boss = { name = "Edwin VanCleef" } }) == "Edwin VanCleef dropped nothing to bid on.", "E3: Nothing to bid")
check(says({ k = "note", pid = pid("Ada Brightwater"), note = "" }) == "Note for Ada Brightwater cleared.", "E4: a note cleared")
check(says({ k = "main-swap", main = "Adalyn Brightwater", was = "Ada Brightwater" })
	== "Adalyn Brightwater is the main now, in place of Ada Brightwater. They keep their Positions on every List.", "E5: New main")
check(says({ k = "guest-joined-guild", name = "Gale Wren" }) == "Gale Wren joined the guild and keeps their Positions.", "E6: Joined the guild")
check(says({ k = "create-set", set = { name = "Solo" }, lists = { { order = { "p1" } } } }) == "New List Set Solo, with 1 Player.", "E7: one Player")
check(says({ k = "import", n = 1, from = "Bram Oakhart" }) == "Imported 1 entry from Bram Oakhart.", "E8: one entry imported")
local function started(legendary)
	return says({ k = "raid-start", id = "x1", set = "none", fixed = { topN = 5, answerTime = 60, legendaryLC = legendary, askArmor = true } })
end
check(has(started(true), "Fixed for this Raid: new members and Guests start below the top 5, 60 seconds to answer, legendary items are LC and raiders can Need other armor types."), "E9 A: Raid started")
check(has(started(false), "60 seconds to answer, legendary items aren't LC and raiders"), "E9 A: and with legendary items not LC")
local reset = { k = "setting", reset = true, vals = { answerTime = 60, missedOn = true }, was = { answerTime = 30, missedOn = false } }
check(says(reset) == "The guild's settings reset to the defaults. Keep track of missed weeks: on, Time to answer Need or Pass (seconds): 60.", "E10: a reset, no semicolons: " .. says(reset))

-- ---------------------------------------------------------------- sign-off lines
check(has(says({ k = "ask", what = "fresh-start", rec = "Ada Brightwater", n = 1200, id = "z1" }), "The rest of the Log, 1200 entries, goes from every copy."), "S1: trim the Log")
check(has(says({ k = "ask", what = "import", rec = "Bram Oakhart", from = "Cora Vell", n = 1, id = "z2" }), "Bram Oakhart asked to import Cora Vell's string, with 1 entry new to their Log."), "S2: import, one entry")
local ask = says({ k = "ask", what = "reset-settings", rec = "Ada Brightwater", id = "z3", vals = reset.vals, was = reset.was })
check(has(ask, "Ada Brightwater asked to reset the guild's settings. Every setting but Who counts as an officer and Sign-offs needed goes back to how CrownFall starts."), "S3: reset, the settings named exactly")
check(has(ask, "What goes back: Keep track of missed weeks: on, Time to answer Need or Pass (seconds): 60."), "S4: and no semicolons")
G.asks = G.asks or {}
G.asks.fa = { what = "delete-set", name = "Old Raid", signs = { { id = "s0" }, { id = "s1" } }, need = 3 }
check(says({ k = "sign", ask = "fa", id = "s1", rec = "Bram Oakhart" }) == "Bram Oakhart signed off on deleting Old Raid for good (2 of 3).", "S5: a sign-off")
check(says({ k = "sign", ask = "fa", id = "s9", rec = "Bram Oakhart" }) == "Bram Oakhart signed off on deleting Old Raid for good.", "S5: and without its count")
G.asks.fa = nil

-- ---------------------------------------------------------------- what an import would add
local summary = C.ImportSummary(G, { { id = "new1", k = "note", rec = "Bram Oakhart", t = M.now } }, 0)
check(has(summary, "1 entry in it, and 1 new to your Log."), "I1: one entry, no semicolons")
local startOf, before = E.StartOf, E.Before
E.StartOf, E.Before = function() return {} end, function(e) return e.old end
summary = C.ImportSummary(G, { { id = "old1", k = "note", rec = "Bram Oakhart", t = M.now, old = true } }, 0)
check(has(summary, "1 is from before your guild erased all Lists and history, or trimmed the Log, and is left out."), "I2: one left out")
E.StartOf, E.Before = startOf, before

-- ---------------------------------------------------------------- Not applied
G.notApplied = G.notApplied or {}
local function notApplied(why, by)
	G.notApplied.na = { why = why, by = by }
	local s = says({ k = "move", id = "na", pid = pid("Cora Vell"), list = weapon, from = 2, to = 1, note = "x" })
	G.notApplied.na = nil
	return s
end
check(has(notApplied("gm-only"), "Not applied: once Who counts as an officer is set, only the guild master changes it."), "N1")
check(has(notApplied("gm-signoffs"), "Not applied: only the guild master changes Sign-offs needed."), "N2")
check(has(notApplied("not-guest"), "Not applied: they weren't a Guest by then, so they keep their Positions."), "N3")
check(has(notApplied("later", G.log[1].id), "Not applied: in between, " .. G.log[1].rec .. " changed the same Players or item. Undo their change first."), "N4")
