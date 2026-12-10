-- Decision 180 (Shweep, 9 Dec: "need this to handle scaling better as more officers check in"): Officers' copies on
-- Settings, Guild comes in groups by how each copy compares, the ones to keep an eye on first. Each of those has a row
-- with when it was heard, and the group's note once. Same as yours is one line of names, which shows 10 and "+N more"
-- past 12, as decision 167's lists do. Decision 181 (Shweep, 9 Dec: "what if some of them are alts, can we stack those
-- into their own expandables?"): an officer is one line by their main's name, their newest hello says how their copy
-- compares, and the alts that said hello stack in an expandable under them. Ada, the guild master, with 24 officers'
-- copies, three of whom also said hello from an alt. Mock results.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 } })
local _, ns = client.Start()
local Main, E, Sync = ns.Main, ns.Engine, ns.Sync
local G = ns.Guild()
SlashCmdList.CROWNFALL("")
M.Advance(0.2)
local first = { "Abel", "Bree", "Cael", "Dova", "Fynn", "Gale", "Hale", "Ines", "Joss", "Kade", "Lark", "Mira", "Nell",
	"Odo", "Pell", "Quin", "Rhea", "Sage", "Tarn", "Uma", "Veda", "Wren", "Xan", "Yara" }
local names = {}
for _, f in ipairs(first) do names[#names + 1] = { name = f .. " Testa", class = "MAGE" } end
assert(ns.Record("CreateSet", "Officers", nil, nil, names, "paste"))
local function pid(name) return E.PlayerOfChar(G, name) end
-- Abel's alt said hello before Abel did; Fynn's alt too, from an older copy; only Gale's alt said hello
assert(ns.Record("Link", pid("Abel Testa"), "Abelard Testa", "MAGE"))
assert(ns.Record("Link", pid("Fynn Testa"), "Fynnick Testa", "MAGE"))
assert(ns.Record("Link", pid("Gale Testa"), "Galen Testa", "MAGE"))
for i = 1, 3 do ns.Record("ChangeSetting", "topN", 5 + i); M.Advance(5) end
local last = G.log[#G.log]
local top = E.Heads(G, 1)[1]

for k in pairs(Sync.copies) do Sync.copies[k] = nil end
local function hello(name, ago, how)
	local c = { name = name, n = #G.log, lastT = last.t, top = top, at = M.now - ago }
	if how == "behind" then c.lastT, c.n = last.t - 30, #G.log - 1
	elseif how == "differs" then c.top = "elsewhere"
	elseif how == "ahead" then c.lastT, c.n = last.t + 30, #G.log + 1 end
	Sync.copies[E.Key(name)] = c
end
for i, f in ipairs(first) do
	local how = i <= 2 and "behind" or i == 3 and "differs" or i == 4 and "ahead" or nil
	if f ~= "Gale" then hello(f .. " Testa", i * 60, how) end
end
hello("Abelard Testa", 3600, "behind")
hello("Fynnick Testa", 3600, "behind")
hello("Galen Testa", 60)
Main.Open("settings", "guild")
M.Advance(0.2)
Main.Render()
local function texts() return M.Texts(CrownFallMain) end
local function count(words) local n = 0; for _ in texts():gmatch(words:gsub("%p", "%%%0")) do n = n + 1 end return n end
local t = texts()

-- the states, each once, the ones to keep an eye on first
local at = {}
for _, w in ipairs({ "Behind yours", "Different newest change", "Has more than yours", "Same as yours" }) do
	check(count(w) == 1, w .. " shows once, as a group (" .. count(w) .. ")")
	at[w] = t:find(w, 1, true) or 0
end
check(at["Behind yours"] < at["Different newest change"] and at["Different newest change"] < at["Has more than yours"]
	and at["Has more than yours"] < at["Same as yours"], "Behind first, then Different, then Has more, Same as yours last")
check(count("2 officers") == 1 and count("1 officer\n") + (t:match("1 officer$") and 1 or 0) == 2 and count("20 officers") == 1,
	"each group says how many officers")

-- a row each, with when it was heard, only for the four to keep an eye on
check(count("heard at ") == 4, "four rows say when they were heard, not 24 (" .. count("heard at ") .. ")")
check(t:find("Abel Testa\n", 1, true) and t:find("Bree Testa\n", 1, true), "the two behind have rows of their own")
-- the note once per group, in the plural for two
check(count("They catch up by themselves once those officers are online and out of combat.") == 1, "Behind's note once, for both")
check(count("It catches up by itself once that officer is online and out of combat.") == 0, "not once per officer")

-- Same as yours: one line of names, 10 of 20, then +10 more
local line = t:match("(Fynn Testa[^\n]*)")
check(line ~= nil and select(2, line:gsub(" Testa", "")) == 10, "Same as yours is one line of 10 names (" .. tostring(line) .. ")")
check(#M.Find(CrownFallMain, "^%+10 more$", "Button") == 1, "and +10 more")
M.Click(CrownFallMain, "^%+10 more$")
M.Advance(0.2)
t = texts()
line = t:match("(Fynn Testa[^\n]*)")
check(line ~= nil and select(2, line:gsub(" Testa", "")) == 20, "+10 more shows all 20 on the line")
check(#M.Find(CrownFallMain, "^Show fewer$", "Button") == 1, "and Show fewer")
M.Click(CrownFallMain, "^Show fewer$")
M.Advance(0.2)
line = texts():match("(Fynn Testa[^\n]*)")
check(line ~= nil and select(2, line:gsub(" Testa", "")) == 10, "Show fewer goes back to 10")

-- a few officers: no +N more, and one officer behind reads in the singular
for k, c in pairs(Sync.copies) do if not (c.name == "Abel Testa" or c.name:find("^[F-K]")) then Sync.copies[k] = nil end end
Main.Render()
t = texts()
check(#M.Find(CrownFallMain, "more$", "Button") == 0, "seven officers: no +N more")
check(count("It catches up by itself once that officer is online and out of combat.") == 1, "one behind: the note in the singular")
check(count("heard at ") == 1, "only the one behind has a row with a time")

-- ---------------------------------------------------------------- alts (decision 181)
for k in pairs(Sync.copies) do Sync.copies[k] = nil end
for i, f in ipairs(first) do
	local how = i <= 2 and "behind" or i == 3 and "differs" or i == 4 and "ahead" or nil
	if f ~= "Gale" then hello(f .. " Testa", i * 60, how) end
end
hello("Abelard Testa", 3600, "behind")
hello("Fynnick Testa", 3600, "behind")
hello("Galen Testa", 60)
Main.Render()
t = texts()
check(count("20 officers") == 1 and count("2 officers") == 1, "alts don't count as more officers")
check(not t:find("Abelard Testa", 1, true) and not t:find("Fynnick Testa", 1, true) and not t:find("Galen Testa", 1, true),
	"no alt shows until its expandable is opened")
check(count("2 officers") == 1 and (t:match("(Fynn Testa[^\n]*)") or ""):find("^Fynn Testa, Gale Testa, ") ~= nil,
	"Fynn's alt's older hello doesn't make Fynn behind: Fynn's newest hello counts")
check(t:find("Gale Testa", 1, true) ~= nil, "Gale shows by the main's name, though only the alt said hello")
check(#M.Find(CrownFallMain, "^1 alt$", "Button") == 1, "Abel's row has 1 alt")
check(#M.Find(CrownFallMain, "^2 alts$", "Button") == 1, "Same as yours has 2 alts, Fynn's and Gale's")
check(count("heard at ") == 4, "still four rows with a time while the alts are closed")

M.Click(CrownFallMain, "^1 alt$")
M.Advance(0.2)
t = texts()
check(t:find("Abelard Testa", 1, true) ~= nil and count("heard at ") == 5, "1 alt opens Abelard's row with when it was heard")
check(#M.Find(CrownFallMain, "^Hide alts$", "Button") == 1, "and Hide alts")
M.Click(CrownFallMain, "^2 alts$")
M.Advance(0.2)
t = texts()
check(t:find("Fynn Testa: Fynnick Testa", 1, true) ~= nil and t:find("Gale Testa: Galen Testa", 1, true) ~= nil,
	"2 alts opens each officer's alts after their name")
check(#M.Find(CrownFallMain, "^Hide alts$", "Button") == 2, "both say Hide alts")
for _, b in ipairs(M.Find(CrownFallMain, "^Hide alts$", "Button")) do b:Click() end
M.Advance(0.2)
t = texts()
check(not t:find("Abelard Testa", 1, true) and not t:find("Fynnick Testa", 1, true), "Hide alts closes them again")
local noSemis = true
for line in t:gmatch("[^\n]+") do if line:find(";", 1, true) then noSemis = false end end
check(noSemis, "no semicolons")
