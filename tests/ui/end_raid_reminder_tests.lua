-- The End Raid reminder when the Loot Master leaves the Raid's instance (decisions 46, 174). Until 0.4.0 it came only
-- if CrownFall had seen you arrive inside after the Raid started, so a Raid started inside (the usual way) never asked
-- (Shweep, 9 Dec: "there was not make sure to end raid when we left the instance"). A ghost's run back isn't leaving,
-- and a fight holds the reminder until it's over.
-- Mock results: CrownFall against the mock client, not the real game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" },
	{ "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Cora", "Vell", "MAGE" }, { "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" } })
local DM = { name = "The Deadmines", type = "party", id = 36 }
M.instance = DM
local _, ns = client.Start()
local E, Main = ns.Engine, ns.Main
local G = ns.Guild()
local names = {}
for _, m in ipairs(M.roster) do names[#names + 1] = { name = m.name, class = m.class } end
local set = ns.Record("CreateSet", "Deadmines", { id = 36, name = "The Deadmines" }, nil, names, "paste")
local sid = set.set.id

local function shown() return CrownFallNotice ~= nil and CrownFallNotice:IsShown() end
local function go(where)
	M.instance = where
	M.Fire("PLAYER_ENTERING_WORLD", false, false)
	M.Advance(0.5)
end

-- a Raid started inside: leaving asks, with no zoning in between
Main.StartRaid(sid)
M.Advance(0.5)
local r = ns.Raid.Mine()
check(r ~= nil and r.inst and r.inst.id == 36, "the Raid started inside The Deadmines")
check(not shown(), "no reminder while inside")
go(nil)
check(shown(), "leaving the instance after starting the Raid inside asks whether the night is over")
check(shown() and M.Texts(CrownFallNotice):find("You left The Deadmines while your Raid is still running.", 1, true),
	"it names the instance")
M.Click(CrownFallNotice, "^Still raiding$")
check(not shown(), "Still raiding puts it away")
check(ns.Raid.Mine() ~= nil, "and the Raid keeps running")
go(nil)
check(not shown(), "zoning again outside doesn't ask twice")

-- back inside and out again: it asks again
go(DM)
check(not shown(), "back inside, nothing")
go(nil)
check(shown(), "leaving again asks again")
M.Click(CrownFallNotice, "^Still raiding$")

-- into another instance counts as leaving
go(DM)
go({ name = "Shadowfang Keep", type = "party", id = 33 })
check(shown(), "going into another instance asks too")
M.Click(CrownFallNotice, "^Still raiding$")

-- a wipe: the ghost runs back from outside, and that isn't leaving
go(DM)
M.dead = true
go(nil)
check(not shown(), "a ghost outside after a wipe isn't asked")
go(DM)
M.dead = false
M.Fire("PLAYER_UNGHOST")
M.Advance(3)
check(not shown(), "alive again inside, nothing")
-- released and revived at the graveyard outside: asked once alive
M.dead = true
go(nil)
check(not shown(), "a ghost outside again: not yet")
M.dead = false
M.Fire("PLAYER_UNGHOST")
M.Advance(3)
check(shown(), "revived outside the instance: now it asks")
M.Click(CrownFallNotice, "^Still raiding$")

-- leaving during a fight: asked once it's over
go(DM)
M.combat = true
go(nil)
check(not shown(), "not during a fight")
M.combat = false
M.Fire("PLAYER_REGEN_ENABLED")
M.Advance(2)
check(shown(), "the fight over, it asks")

-- End Raid ends it
M.Click(CrownFallNotice, "^End Raid$")
M.Advance(0.5)
check(not shown(), "End Raid puts it away")
check(ns.Raid.Mine() == nil, "and ends the Raid")
check(G.log[#G.log].k == "raid-end", "a Raid end entry in the Log")

-- a reload or login inside a running Raid counts as inside
go(DM)
Main.StartRaid(sid)
M.Advance(0.5)
ns.Raid.wasIn = nil
ns.Signal("Login")
M.Advance(6)
go(nil)
check(shown(), "after a reload inside, leaving still asks")
M.Click(CrownFallNotice, "^Still raiding$")

-- a raider (not the Loot Master) is never asked to end it
go(DM)
local rid = ns.Raid.Mine().id
ns.Record("EndRaid", rid, "end")
M.Advance(0.5)
go(nil)
check(not shown(), "with no Raid of mine, leaving asks nothing")
