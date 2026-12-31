-- Decision 221 (0.7.0, reported on CurseForge: "guests don't see Need or Pass"): a Guest who has CrownFall and a guild of
-- their own is asked like everyone else in the raid. Gale, of another guild, is in Bram's raid. Mock results: CrownFall
-- against the mock client, not the real game.
local client = require("cf_client")
local M = require("cf_mock")
M.me, M.myClass, M.rank = { "Gale", "Marrow" }, "MAGE", 3
M.guild = "Some Friends"
M.SetRoster({ { "Gale", "Marrow", "MAGE", 3 }, { "Hale", "Marrow", "MAGE", 0 } })
M.SetGroup({ { "Gale", "Marrow", "MAGE" }, { "Bram", "Oakhart", "WARRIOR", guild = false }, { "Dain", "Holt", "ROGUE", guild = false } }, true)
M.instance = { name = "Barrow Deeps", type = "raid", id = 9010 }
local _, ns = client.Start()
local C, D, Main, Sync = ns.Codec, ns.Dialogs, ns.Main, ns.Sync
check(ns.Guild() ~= nil and ns.IsOfficer("Bram Oakhart") == false, "Gale's guild has CrownFall too, and Bram isn't an officer of it")
M.Item(5191, "Slender Wand", 4, 2, 19, "INVTYPE_RANGEDRIGHT")
M.Item(10399, "Heavy Mail", 4, 4, 3, "INVTYPE_CHEST")
local function up() return CrownFallNeedOrPass ~= nil and CrownFallNeedOrPass:IsShown() end
local function answers() local t = {}; for _, m in ipairs(M.sent) do if m.text:find("^A|") then t[#t + 1] = m.text end end; return table.concat(t, " ") end
local function from(who, t) Sync:OnComm("CrownFall", t, "RAID", who); M.Advance(1) end
M.sent = {}
from("Bram-Oakhart", C.Call("c1", "r1", 5191, "Weapon", 60) .. "|")
check(up(), "Bram calls an item, and Need or Pass opens for Gale")
M.Click(CrownFallNeedOrPass, "^Need$"); M.Advance(0.5)
check(answers():find("^A|c1|N") ~= nil, "Need goes back to the raid: " .. answers())
check(D.MyTag() == "need", "and Gale's own copy says so")
from("Bram-Oakhart", "X|c1|time")
check(not Sync.call.open and not up(), "the call closes for them too")
M.sent = {}
from("Bram-Oakhart", C.Call("c2", "r1", 10399, "Armor", 60) .. "|")
check(not up() and answers():find("^A|c2|P||cant") ~= nil, "something they can't use passes by itself, as for anyone: " .. answers())
SlashCmdList.CROWNFALL(""); Main.Render(); M.Advance(0.2)
check(#M.errors == 0, "no errors: " .. tostring(M.errors[1]))
