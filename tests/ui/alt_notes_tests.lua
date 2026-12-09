-- Alts from guild notes (decision 95): a note that says alt or main and names exactly one Player suggests a link, the
-- officer note first when the game lets you see it. Suggestions only: an officer confirms, and nobody moves.
-- Mock results, not the real game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" },
	{ "Dain", "Holt", "ROGUE" }, { "Zed", "Morrow", "WARRIOR", 2, "Main tank" },
	{ "Kael", "Vell", "PRIEST", 2, "Bram's alt", "alt of Cora" }, { "Pell", "Harrow", "HUNTER", 2, "Dain alt" } })
M.SetGroup({ { "Cora", "Vell", "MAGE" }, { "Dain", "Holt", "ROGUE" }, { "Kael", "Vell", "PRIEST" }, { "Pell", "Harrow", "HUNTER" } })
M.instance = { name = "The Deadmines", type = "party", id = 36 }
local _, ns = client.Start()
local E, Main, Raid = ns.Engine, ns.Main, ns.Raid
local G = ns.Guild()

-- reading the notes
check(ns.roster["kael vell"].noteMain == "cora vell", "the officer note comes first: " .. tostring(ns.roster["kael vell"].noteMain))
check(ns.roster["pell harrow"].noteMain == "dain holt", "a public note")
check(ns.roster["zed morrow"].noteMain == nil, "Main tank names nobody")
M.seeOfficer = false
ns.ReadRoster()
check(ns.roster["kael vell"].onote == nil and ns.roster["kael vell"].noteMain == "bram oakhart", "without officer notes, the public note")
M.seeOfficer = nil
ns.ReadRoster()

-- New List Set from the guild's ranks: an alt whose note names a ticked member starts unticked, with the reason
Main.Open("newset")
Main.ns.name = "Deadmines"
Main.ns.how = "guild"
Main.ns.ranks[2] = true
Main.Render()
local texts = M.Texts(CrownFallMain)
check(texts:find("Their guild note says they're an alt of Cora Vell.", 1, true), "the reason under Kael")
check(texts:find("Their guild note says they're an alt of Dain Holt.", 1, true), "and under Pell")
check(texts:find("3 Players.", 1, true), "Cora, Dain and Zed are ticked; the alts aren't")
local function tick(name) return M.Find(CrownFallMain, name, "CheckButton")[1] end
local function count() return M.Texts(CrownFallMain):match("(%d+) Players%.") end
check(not tick("Kael Vell"):GetChecked() and not tick("Pell Harrow"):GetChecked() and tick("Cora Vell"):GetChecked(), "the alts start unticked")
-- untick Dain: Pell, whose main isn't going on, is ticked again
tick("Dain Holt"):Click()
M.Advance(0.1)
check(tick("Pell Harrow"):GetChecked() and not tick("Dain Holt"):GetChecked(), "Dain off, Pell on")
tick("Dain Holt"):Click()
M.Advance(0.1)
check(not tick("Pell Harrow"):GetChecked() and count() == "3", "Dain back on, Pell off")
-- the officer can still tick an alt by hand
tick("Kael Vell"):Click()
M.Advance(0.1)
check(tick("Kael Vell"):GetChecked() and count() == "4", "Kael ticked by hand: " .. tostring(count()))
tick("Kael Vell"):Click()
M.Advance(0.1)
check(count() == "3", "and unticked again")
M.Click(CrownFallMain, "^Create the List Set$")
M.Advance(0.2)
local sid = E.SetByName(G, "Deadmines")
check(sid ~= nil, "the List Set was made")
local n = 0
for _ in pairs(G.listSets[sid].members) do n = n + 1 end
check(n == 3, "with three Players: " .. n)
check(G.charIndex["kael vell"] == nil, "nobody is linked by a note on its own")

-- Attendance: the note's main is offered first; nothing happens until the officer clicks
Main.Open("lists")
M.Advance(0.2)
M.Click(CrownFallMain, "^Start Raid on Deadmines$")
M.Advance(0.5)
local r = Raid.Mine()
Main.Open("attendance")
M.Advance(0.2)
texts = M.Texts(CrownFallMain)
check(texts:find("Their guild note says they're an alt of", 1, true), "Attendance says what the note says")
check(#M.Find(CrownFallMain, "^Link to Cora Vell$", "Button") == 1, "Link to Cora Vell is offered")
check(#M.Find(CrownFallMain, "^Link to Dain Holt$", "Button") == 1, "and Link to Dain Holt")
check(G.charIndex["kael vell"] == nil, "still nobody linked")
local cora = G.charIndex["cora vell"]
local before = r.status[cora]
M.Click(CrownFallMain, "^Link to Cora Vell$")
M.Advance(0.2)
check(G.charIndex["kael vell"] == cora, "Kael is Cora's alt once the officer clicks")
check(r.status[cora] == before, "and nobody's status moved")
check(#M.Find(CrownFallMain, "^Link to Cora Vell$", "Button") == 0, "the callout for Kael is gone")
-- Someone else... opens Link as an alt with the note's main filled in, to check
M.Click(CrownFallMain, "^Someone else")
check(CrownFallDialog:IsShown(), "Link as an alt opens")
check(CrownFallDialog.fields[1].text == "Dain Holt", "with the note's main filled in: " .. tostring(CrownFallDialog.fields[1].text))
check(CrownFallDialog.text.text:find("Their guild note says Dain Holt. Check it before you link.", 1, true), "and says where it came from")
M.Click(CrownFallDialog, "^Cancel$")
check(G.charIndex["pell harrow"] == nil, "Cancel links nobody")
for _, e in ipairs(M.errors) do print("error: " .. e) end
check(#M.errors == 0, "no errors caught")
