-- 0.4.2: tier tokens. A token's Classes line says who can use it, but a raider's game may not have the token loaded
-- when the call comes (a new token nobody has seen yet). Before 0.4.2 the raider's copy decided at once: no Classes line
-- yet, so everyone was asked, even classes that can't use it. Now it waits for the token, at most a couple of seconds,
-- and a token that loads after that still passes for someone who can't use it and hasn't answered.
-- The line under a token's name says which classes it's for (Shweep, 10 Dec: "what about the other tokens they would
-- be worded based on their difference?"). Cora Vell, a paladin, in a party of five. Mock results, not the real game.
local client = require("cf_client")
local M = require("cf_mock")
M.me, M.myClass, M.rank = { "Cora", "Vell" }, "PALADIN", 2
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "PALADIN" },
	{ "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Ada", "Brightwater", "PALADIN" }, { "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" } })
M.instance = { name = "The Deadmines", type = "party", id = 36 }
local _, ns = client.Start()
local E, C, Sync = ns.Engine, ns.Codec, ns.Sync
local G = ns.Guild()

-- Bram's copy: a List Set, a running Raid, everyone Present, sent to Cora's copy over the guild channel
local BG = E.NewGuild()
BG.anchor = G.anchor
E.Rebuild(BG, M.now)
local function bram() return { me = "Bram Oakhart", now = M.now, rank = 1, anchor = G.anchor } end
local names = {}
for _, n in ipairs({ { "Bram Oakhart", "WARRIOR" }, { "Ada Brightwater", "PALADIN" }, { "Cora Vell", "PALADIN" }, { "Dain Holt", "ROGUE" }, { "Esme Quill", "PRIEST" } }) do
	names[#names + 1] = { name = n[1], class = n[2] }
end
local set = E.CreateSet(BG, bram(), "Deadmines", { id = 36, name = "The Deadmines" }, nil, names, "paste")
local start = E.StartRaid(BG, bram(), set.set.id, { id = 36, name = "The Deadmines" })
local st = {}
for pid in pairs(BG.listSets[set.set.id].members) do st[pid] = "P" end
E.SetStatus(BG, bram(), start.raid, st)
-- three tokens, as the game has them: no equip slot, a Classes line
M.Item(99101, "Harbinger Helm", 4, 15, 0, "", "Warrior, Shaman, Warlock")
M.Item(99102, "Sentinel Helm", 4, 15, 0, "", "Paladin, Rogue, Priest")
M.Item(99103, "Warden Helm", 4, 15, 0, "", "Hunter, Mage, Druid")
M.Item(99104, "Harbinger Shoulders", 4, 15, 0, "", "Warrior, Shaman, Warlock")
local function harb() return { id = 99101, name = "Harbinger Helm", q = 4, class = 15, sub = 0, loc = "", classes = { WARRIOR = true, SHAMAN = true, WARLOCK = true } } end
E.AddLoot(BG, bram(), start.raid, { name = "Onyxia" }, { harb() })
M.sent = {}
ns.Sync:SendCommMessage("CrownFall", "E|-|" .. C.PackEntries(BG.log), "GUILD")
M.Advance(10)
local pieces = M.sent
for _, p in ipairs(pieces) do M.Fire("CHAT_MSG_ADDON", p.prefix, p.text, "GUILD", "Bram-Oakhart") end
M.Advance(1)
check(#G.log == #BG.log, "the Loot Master's entries arrived (" .. #G.log .. "/" .. #BG.log .. ")")
local me = E.Key(ns.Me())
local function answers(cid)
	local r = {}
	for _, s in ipairs(M.sent) do if s.text:find("^A|" .. cid .. "|") then r[#r + 1] = s.text end end
	return r
end
local function shown() return CrownFallNeedOrPass and CrownFallNeedOrPass:IsShown() or false end

-- 1. The Harbinger token isn't loaded yet: Cora's copy waits instead of asking her
M.Unloaded(99101)
M.sent = {}
ns.Sync:OnComm("CrownFall", C.Call("c1", start.raid, 99101, "Tier", 60) .. "|", "PARTY", "Bram-Oakhart")
M.Advance(0.3)
local call = Sync.call
check(call and call.open, "the call is open")
check(not shown(), "while the token loads, the window doesn't come up")
check(#answers("c1") == 0, "and nothing is answered for her yet")
local acked = false
for _, s in ipairs(M.sent) do if s.text == "K|c1" then acked = true end end
check(acked, "her copy still tells the Loot Master it's here")
M.Load(99101)
M.Advance(0.6)
local a = answers("c1")
check(#a == 1 and a[1]:find("^A|c1|P||cant"), "once it loads, a paladin passes by herself: " .. tostring(a[1]))
check(not shown(), "and no window comes up")
local tag, why = ns.Dialogs.MyTag()
check(tag == "auto" and why == "cant", "her tag says she can't use it: " .. tostring(tag) .. " " .. tostring(why))
ns.Sync:OnComm("CrownFall", "X|c1|time", "PARTY", "Bram-Oakhart")
M.Advance(0.3)

-- 2. The Sentinel token isn't loaded yet either: once it is, a paladin is asked, and the window says who it's for
M.Unloaded(99102)
M.sent = {}
ns.Sync:OnComm("CrownFall", C.Call("c2", start.raid, 99102, "Tier", 60) .. "|", "PARTY", "Bram-Oakhart")
M.Advance(0.3)
check(not shown(), "no window while the Sentinel token loads")
M.Load(99102)
M.Advance(0.6)
check(shown(), "once it loads, a paladin is asked")
check(#answers("c2") == 0, "nothing answered for her")
check(ns.Dialogs.MyTag() == "waiting", "waiting for her answer")
check(CrownFallNeedOrPass.kind.text == "Tier token: Paladin, Rogue, Priest",
	"the line under its name says who it's for: " .. tostring(CrownFallNeedOrPass.kind.text))
check(math.abs(Sync.Left() - 59) < 1.5, "the time counts from the call, not from the load: " .. Sync.Left())
M.Click(CrownFallNeedOrPass, "^Need$")
M.Advance(0.3)
ns.Sync:OnComm("CrownFall", "X|c2|time", "PARTY", "Bram-Oakhart")
M.Advance(0.3)

-- 3. The Warden token takes longer than the wait: she's asked, and once it loads she passes by herself
M.Unloaded(99103)
M.sent = {}
ns.Sync:OnComm("CrownFall", C.Call("c3", start.raid, 99103, "Tier", 60) .. "|", "PARTY", "Bram-Oakhart")
M.Advance(Sync.ITEM_WAIT - 0.5)
check(not shown(), "still waiting a little before the wait is over")
M.Advance(1)
check(shown(), "after the wait, she's asked anyway")
check(#answers("c3") == 0, "nothing answered for her")
M.Load(99103)
M.Advance(0.6)
a = answers("c3")
check(#a == 1 and a[1]:find("^A|c3|P||cant"), "once it loads, she passes by herself: " .. tostring(a[1]))
check(not shown(), "and the window goes")
ns.Sync:OnComm("CrownFall", "X|c3|time", "PARTY", "Bram-Oakhart")
M.Advance(0.3)

-- 4. One that loads late doesn't undo her own answer
M.Unloaded(99104)
M.sent = {}
ns.Sync:OnComm("CrownFall", C.Call("c4", start.raid, 99104, "Tier", 60) .. "|", "PARTY", "Bram-Oakhart")
M.Advance(Sync.ITEM_WAIT + 0.5)
check(shown(), "asked after the wait")
M.Click(CrownFallNeedOrPass, "^Need$")
M.Advance(0.3)
M.Load(99104)
M.Advance(0.6)
a = answers("c4")
check(#a == 1 and a[1]:find("^A|c4|N"), "her Need stands once the token loads: " .. table.concat(a, " ; "))
check(ns.Dialogs.MyTag() == "need", "she said Need")
ns.Sync:OnComm("CrownFall", "X|c4|time", "PARTY", "Bram-Oakhart")
M.Advance(0.3)

-- 5. A loaded item isn't held up at all
M.sent = {}
ns.Sync:OnComm("CrownFall", C.Call("c5", start.raid, 99102, "Tier", 60) .. "|", "PARTY", "Bram-Oakhart")
check(shown(), "a loaded token asks her at once")
ns.Sync:OnComm("CrownFall", "X|c5|time", "PARTY", "Bram-Oakhart")
M.Advance(0.3)

-- 6. The line under a token's name, for each group, in the tooltip's order
local Raid = ns.Raid
check(Raid.ItemKind(Raid.Item(99101)) == "Tier token: Warrior, Shaman, Warlock", "Harbinger: " .. tostring(Raid.ItemKind(Raid.Item(99101))))
check(Raid.ItemKind(Raid.Item(99102)) == "Tier token: Paladin, Rogue, Priest", "Sentinel: " .. tostring(Raid.ItemKind(Raid.Item(99102))))
check(Raid.ItemKind(Raid.Item(99103)) == "Tier token: Hunter, Mage, Druid", "Warden: " .. tostring(Raid.ItemKind(Raid.Item(99103))))
-- an item from the Log keeps only which classes: it names them, even before the game has the token
M.Unloaded(99101)
check(Raid.ItemKind(harb()) == "Tier token: Warrior, Shaman, Warlock", "from the Log: " .. tostring(Raid.ItemKind(harb())))
M.Load(99101)
M.Advance(0.6)
-- armor and weapons keep their usual line
M.Item(10399, "Blackened Defias Armor", 3, 4, 2, "INVTYPE_CHEST")
check(Raid.ItemKind(Raid.Item(10399)) ~= nil and not Raid.ItemKind(Raid.Item(10399)):find("Tier token", 1, true), "armor isn't a token")
-- the item card on the Lists page says it too: the last call was for the Sentinel token
ns.Main.Open("lists")
M.Advance(0.2)
local text = M.Texts(CrownFallMain)
check(text:find("Up for bids", 1, true) and text:find("Sentinel Helm\nTier token: Paladin, Rogue, Priest"),
	"the item card says who the token is for")
