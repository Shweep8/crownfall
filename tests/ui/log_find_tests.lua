-- The Log's Find and "Just me" with a roll-in made during a Raid, whose status is written as text, "P" (the scale
-- profiling found every Find failed on it). Mock results: CrownFall against the mock client, not the real game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Cora", "Vell", "MAGE" } })
M.instance = { name = "The Deadmines", type = "party", id = 36 }
local _, ns = client.Start()
local E, Main, D = ns.Engine, ns.Main, ns.Dialogs
local G = ns.Guild()
local names = {}
for _, m in ipairs(M.roster) do names[#names + 1] = { name = m.name, class = m.class } end
local sid = ns.Record("CreateSet", "Deadmines", { id = 36, name = "The Deadmines" }, nil, names, "paste").set.id
M.Advance(1)
ns.Raid.Start(sid)
M.Advance(1)
local r = ns.Raid.Mine()
local ri = ns.Record("RollIn", sid, { name = "Zed Quark", guest = true }, "night1", r.id, "P")
check(ri and type(ri.st) == "string", "a roll-in during the Raid writes its status as text")
SlashCmdList.CROWNFALL("")
Main.Open("log")
M.Advance(0.2)
M.errors = {}
Main.log.find = "zed"
Main.Render()
check(#M.errors == 0 and M.Texts(CrownFallMain):find("Zed Quark", 1, true), "Find finds the roll-in")
-- a word the roll-in doesn't say: Find looks at the Players each entry involves, the roll-in's too
Main.log.find = "bram"
Main.Render()
for _, x in ipairs(M.errors) do print("error: " .. x) end
check(#M.errors == 0, "Find for anyone else draws without an error")
check(M.Texts(CrownFallMain):find("Bram Oakhart", 1, true), "and finds them")
Main.log.find = ""
Main.log.just = true
Main.Render()
check(#M.errors == 0, "Just me draws without an error")
Main.log.just = false

-- Every night (decision 115): one kind of entry across every night, a page at a time
ns.Record("EndRaid", r.id, "end")
M.Advance(1)
local DAY = 86400
-- Bram's copy recorded these on earlier nights; they reach Ada's copy now
local BG = E.NewGuild()
BG.anchor = G.anchor
E.Rebuild(BG, M.now - 40 * DAY)
local function bram(t) return { me = "Bram Oakhart", now = t, rank = 1, anchor = G.anchor } end
for i = 1, 130 do assert(E.ChangeSetting(BG, bram(M.now - 30 * DAY + i * 60), "guestWeeks", 2 + (i % 2))) end
for i, d in ipairs({ 17, 10, 3 }) do
	local e = E.ChangeSetting(BG, bram(M.now - d * DAY), "flagAt", 3 + i)
	check(e ~= nil, "a setting change " .. d .. " days ago")
end
E.Batch(G, M.now, function() for _, e in ipairs(BG.log) do E.Add(G, E.Copy(e), M.now) end end)
E.Rebuild(G, M.now)
Main.log.find, Main.log.just = "", false
Main.log.kind = "settings"
Main.log.every = false
Main.Open("log")
Main.Render()
local words = M.Texts(CrownFallMain)
local function count(text, pat) return select(2, text:gsub(pat, "")) end
check(count(words, "Flag someone after") <= 1, "one night at a time: at most tonight's setting changes")
Main.log.every = true
Main.Render()
words = M.Texts(CrownFallMain)
check(words:find("Every night", 1, true), "Every night spans the Log")
check(count(words, "Flag someone after") == 3, "every setting change shows, whatever night it was (" .. count(words, "Flag someone after") .. ")")
check(words:find("entries match, from every night", 1, true), "it says how many match")
check(#M.Find(CrownFallMain, "^Every night  ", "Button") == 1, "a chip says Every night is on")
-- a page at a time
Main.log.kind = "settings"
Main.Render()
local more = M.Find(CrownFallMain, "^Show %d+ more$", "Button")[1]
check(more ~= nil and M.Texts(CrownFallMain):find("100 of 13%d shown"), "past 100 entries, a page at a time")
local rows = count(M.Texts(CrownFallMain), "\nby ")
check(rows == 100, "100 on the first page (" .. rows .. ")")
more:Click()
M.Advance(0.2)
check(#M.Find(CrownFallMain, "^Show %d+ more$", "Button") == 0, "Show more brings the rest")
check(count(M.Texts(CrownFallMain), "\nby ") > 130, "all of them")
Main.log.find = "x"
Main.Render()
Main.log.find = ""
Main.Render()
check(count(M.Texts(CrownFallMain), "\nby ") == 100, "a new Find or Filter starts at the first page again")
Main.log.every = false
Main.Render()

-- Export (decision 116): a month, then a night; a warning before a large one
local C = ns.Codec
Main.Open("settings", "export")
M.Advance(0.2)
check(#M.Find(CrownFallMain, "^Every month$", "Button") == 1, "the export picks a month first")
check(#M.Find(CrownFallMain, "^Every night that month$", "Button") == 0, "and a night only once a month is picked")
local older = C.NightKey(M.now - 30 * DAY + 600, ns.RealmOffset()):sub(1, 7)
local newer = C.NightKey(M.now, ns.RealmOffset()):sub(1, 7)
check(older ~= newer, "the Log spans two months")
Main.exp.month = older
Main.Render()
check(#M.Find(CrownFallMain, "^Every night that month$", "Button") == 1, "with a month, the nights in it")
M.Click(CrownFallMain, "^Make the export$")
local text = CrownFallDialog.box.edit.text
local monthsIn = {}
for line in text:gmatch("[^\n]+") do
	local night = line:match("^[^\t]*\t[^\t]*\t([^\t]*)")
	if night and night ~= "Night" then monthsIn[night:sub(1, 7)] = true end
end
check(monthsIn[older] and not monthsIn[newer], "only that month's rows")
D.Hide()
Main.exp.month = nil
Main.EXPORT_WARN = 50
Main.Render()
M.Click(CrownFallMain, "^Make the export$")
check(M.Texts(CrownFallDialog):find("This export has", 1, true) and #M.Find(CrownFallDialog, "^Make it$", "Button") == 1, "a large export asks first")
M.Click(CrownFallDialog, "^Make it$")
M.Advance(0.2)
check(CrownFallDialog.box.edit.text:find("^Date"), "then makes it")
D.Hide()
Main.EXPORT_WARN = 3000
check(#M.errors == 0, "no errors caught")
