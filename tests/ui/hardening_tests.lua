-- Decisions 123 and 195 (Shweep, 25 Dec: "Any officer with a copy confirming what happened is enough"): an entry another
-- copy passes on counts once its own officer's game has said it's theirs, or once one other officer's says it holds it.
-- A raider's word alone isn't enough. Ada is the guild master; Bram, Mira, Nox and Pell are officers; Cora is a Raider;
-- Kael was an officer and is a Raider now. Sign-offs needed is 3 until Ada changes it. Other copies are built in the same
-- mock and their messages handed to Ada's CrownFall as the game would. Mock results, not the real game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Mira", "Fen", "MAGE", 1 },
	{ "Nox", "Shade", "ROGUE", 1 }, { "Pell", "Hart", "PRIEST", 1 }, { "Cora", "Vell", "MAGE" }, { "Kael", "Dusk", "PRIEST" } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Cora", "Vell", "MAGE" } })
M.instance = { name = "The Deadmines", type = "party", id = 36 }
local _, ns = client.Start()
local E, C, Sync = ns.Engine, ns.Codec, ns.Sync
local G = ns.Guild()
check(ns.IsOfficer("Nox Shade") == true and ns.IsOfficer("Cora Vell") == false and ns.IsOfficer("Kael Dusk") == false,
	"Nox is an officer; Cora and Kael aren't")
check(E.Need(G) == 3, "Sign-offs needed starts at 3")

local function from(sender, text) Sync:OnComm("CrownFall", text, "GUILD", sender) end
local function entries(sender, list) from(sender, "E|-|" .. C.PackEntries(list)) end
local function f12(e) return e.h:sub(1, 12) end
-- a hello naming only these as the officer's newest (heads), and mine as the newest they made themselves
local function hello(sender, X, heads, mine)
	from(sender, C.Pack("H", ns.VERSION, #X.log, X.log[#X.log].t, heads or "", "", "", mine or ""))
end
local function sentNow(letter)
	local out = {}
	for _, m in ipairs(M.Messages()) do if m:sub(1, 2) == letter .. "|" then out[#out + 1] = m end end
	return out
end
-- another copy of the guild's data, with everything Ada's has
local function copyOf()
	local X = E.NewGuild()
	X.anchor = G.anchor
	E.Rebuild(X, M.now)
	for _, e in ipairs(G.log) do E.Add(X, E.Copy(e), M.now) end
	return X
end

local sid = assert(ns.Record("CreateSet", "Deadmines", { id = 36, name = "The Deadmines" }, nil,
	{ { name = "Bram Oakhart", class = "WARRIOR" }, { name = "Cora Vell", class = "MAGE" }, { name = "Kael Dusk", class = "PRIEST" },
	  { name = "Ada Brightwater", class = "PALADIN" } }, "paste")).set.id
local weapon, armor = E.ListByName(G, sid, "Weapon"), E.ListByName(G, sid, "Armor")
check(weapon and armor and weapon ~= armor, "a List Set with a Weapon List and an Armor List")
-- a change that always moves someone: the second on the List goes up one
local function nudge(X, who, lid, note)
	return assert(E.Move(X, { me = who, now = M.now, anchor = G.anchor }, lid, X.lists[lid].order[2], -1, note))
end
M.Advance(60)

-- ---------------------------------------------------------------- a raider's word isn't enough
-- Cora's copy makes up a change in Bram's name and sends it itself, then says it's among its newest and answers for it
local NX = copyOf()
local fake = nudge(NX, "Bram Oakhart", weapon, "made up in Bram's name")
entries("Cora-Vell", { E.Copy(fake) })
check(not G.byId[fake.id] and G.unverified[fake.id] ~= nil, "a raider's copy sending an officer's entry: to check, not in the Log")
hello("Cora-Vell", NX, f12(fake), f12(fake))
from("Cora-Vell", C.Pack("O", f12(fake)))
check(not G.byId[fake.id], "the same raider's hello and answer add nothing")
local listed = false
for _, x in ipairs(Sync.Unverified()) do if x.e.id == fake.id then listed = true end end
check(listed, "it's in Entries to check, for Ada to take or leave out")
Sync.Confirm(false)
check(not G.unverified[fake.id] and not G.byId[fake.id], "Ada leaves it out")

-- ---------------------------------------------------------------- its own officer's word is enough
-- Bram's copy says, in its hello, which entry it made last: that's his word for it
M.Advance(60)
local BG = copyOf()
local b1 = nudge(BG, "Bram Oakhart", weapon, "Bram's change")
entries("Cora-Vell", { E.Copy(b1) })
check(G.unverified[b1.id] ~= nil, "Bram's entry passed on by Cora: to check")
hello("Bram-Oakhart", BG, "", f12(b1))
check(G.byId[b1.id] ~= nil and not G.unverified[b1.id], "Bram's hello names it as the newest he made: in the Log")

-- the one before it, on another List, follows from the newest: each of his entries names his one before it
M.Advance(60)
BG = copyOf()
local c1 = nudge(BG, "Bram Oakhart", weapon, "first")
M.Advance(5)
local c2 = nudge(BG, "Bram Oakhart", armor, "second, on another List")
check(c2.mp == f12(c1) and c1.mp == f12(b1), "each of Bram's entries names his one before it")
entries("Cora-Vell", { E.Copy(c2), E.Copy(c1) })
check(G.unverified[c1.id] and G.unverified[c2.id], "both passed on by Cora: to check")
hello("Bram-Oakhart", BG, "", f12(c2))
check(G.byId[c2.id] and G.byId[c1.id], "his hello names the newest; the one before it follows: both in the Log")

-- Ada's own hello says which entry she made last
M.sent = {}
Sync.Hello()
local said = sentNow("H")[1] or ""
local _, hp = C.Unpack(said)
check(G.mine["Ada Brightwater"] ~= nil and hp[8] == G.mine["Ada Brightwater"], "Ada's hello names the newest entry she made: " .. tostring(hp[8]))
check(hp[9] == "", "and no Start over: her Log never had one")

-- ---------------------------------------------------------------- one other officer's word is enough
M.Advance(60)
BG = copyOf()
local d1 = nudge(BG, "Bram Oakhart", weapon, "while Bram is away")
entries("Mira-Fen", { E.Copy(d1) })
check(G.byId[d1.id] ~= nil, "Bram's entry passed on by Mira's copy: in the Log, though Sign-offs needed is 3")
M.Advance(60)
BG = copyOf()
local d2 = nudge(BG, "Bram Oakhart", weapon, "Bram is still away")
entries("Cora-Vell", { E.Copy(d2) })
check(G.unverified[d2.id] ~= nil, "another, passed on by Cora: to check")
from("Nox-Shade", C.Pack("O", f12(d2)))
check(G.byId[d2.id] ~= nil and not G.unverified[d2.id], "Nox's copy says it has it: in the Log")

-- Kael's old change from when he was an officer: his own word can't count now, another officer's can
M.Advance(60)
local KG = copyOf()
local k1 = nudge(KG, "Kael Dusk", weapon, "his last change")
entries("Cora-Vell", { E.Copy(k1) })
check(G.waiting[k1.id] ~= nil, "an old entry by someone who's no longer an officer waits")
entries("Kael-Dusk", { E.Copy(k1) })
check(G.waiting[k1.id] ~= nil and not G.byId[k1.id], "from his own copy too")
from("Bram-Oakhart", C.Pack("O", f12(k1)))
check(G.byId[k1.id] ~= nil and not G.waiting[k1.id], "one officer's copy says it has it: in the Log")

-- ---------------------------------------------------------------- answering: stands down only once it's covered
M.Advance(60)
local a1 = assert(ns.Record("Move", weapon, G.lists[weapon].order[2], -1, "Ada's change"))
M.sent = {}
from("Cora-Vell", C.Pack("Y", f12(a1)))
from("Mira-Fen", C.Pack("O", f12(a1)))
M.Advance(2.5)
check(#sentNow("O") == 1, "Mira answered first: copies before 0.4.3 want three officers' word, so Ada's answers too")
M.sent = {}
from("Cora-Vell", C.Pack("Y", f12(b1)))
from("Bram-Oakhart", C.Pack("O", f12(b1)))
M.Advance(2.5)
check(#sentNow("O") == 0, "Bram answered for his own: Ada's copy stays quiet")

-- an older copy's entry has no "one before it", and the mark's off: older entries are left as they are
local old = E.Record(copyOf(), { me = "Bram Oakhart", now = M.now, v = 1 }, "setting", { key = "flagAt", from = 3, to = 4 })
check(old and old.mp == nil, "an entry made as an older CrownFall would has no one-before-it")

-- ---------------------------------------------------------------- a guild with fewer officers sets it lower
assert(ns.Record("ChangeSetting", "signoffs", 1))
check(E.Need(G) == 1, "Ada sets Sign-offs needed to 1")
M.Advance(60)
BG = copyOf()
local g1 = nudge(BG, "Bram Oakhart", weapon, "at one")
entries("Mira-Fen", { E.Copy(g1) })
check(G.byId[g1.id] ~= nil, "at 1, one officer's copy passing it on is enough")
M.Advance(60)
KG = copyOf()
local k2 = nudge(KG, "Kael Dusk", weapon, "another old change")
entries("Cora-Vell", { E.Copy(k2) })
from("Bram-Oakhart", C.Pack("O", f12(k2)))
check(G.byId[k2.id] ~= nil, "and one officer's answer for Kael's old entry")
