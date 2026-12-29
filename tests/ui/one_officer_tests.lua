-- Decision 195 (Shweep, 25 Dec: "Yes please", to one officer's word being enough for ordinary changes and sign-offs too):
-- what someone missed comes in from any officer's copy that holds it, though the officer who recorded it is away, isn't
-- an officer any more or has left the guild, and though it's this copy's own officer's, made on another computer. Sign-offs
-- needed is 3 throughout. Ada is an officer; Bram is the guild master, away; Cora is an officer; Eve is a raider; Kael was
-- an officer and is a raider now; Nora was guild master once and has left. Other copies' messages are handed to Ada's
-- CrownFall as the game would. Mock results, not the game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 1 }, { "Bram", "Oakhart", "WARRIOR", 0 }, { "Cora", "Vell", "MAGE", 1 },
	{ "Eve", "Stone", "DRUID", 2 }, { "Kael", "Dusk", "PRIEST", 2 } })
M.rank = 1
local _, ns = client.Start()
local E, C, Sync = ns.Engine, ns.Codec, ns.Sync
local G = ns.Guild()
local function from(sender, text) Sync:OnComm("CrownFall", text, "GUILD", sender) end
local function copyOf(e) return C.UnpackEntries(C.PackEntries({ e }))[1] end
local function pass(sender, ...) local r = {}; for i, e in ipairs({ ... }) do r[i] = copyOf(e) end; from(sender, C.Pack("E", "x") .. "|" .. C.PackEntries(r)) end
local function ctx(who, rank) return { me = who, now = ns.Now(), rank = rank, anchor = G.anchor } end
local function names(...)
	local r = {}
	for _, n in ipairs({ ... }) do r[#r + 1] = { name = n, class = "MAGE" } end
	return r
end
check(E.Need(G) == 3 and ns.AmOfficer() and ns.IsOfficer("Kael Dusk") == false and ns.RankOf("Nora Quill") == nil, "the guild is as above")

from("Cora Vell", C.Pack("H", ns.VERSION, 0, 0, "", "", "", "", "")) -- Cora's copy is on

local B = E.NewGuild() -- what the officers' copies hold
B.anchor = G.anchor
E.Rebuild(B, M.now)
local cs = assert(E.CreateSet(B, ctx("Bram Oakhart", 0), "Onyxia", nil, nil, names("Ada Brightwater", "Bram Oakhart", "Cora Vell", "Eve Stone"), "paste"))
local sid, lid = cs.set.id, B.listSets[cs.set.id].lists[1]
pass("Bram Oakhart", cs)
local function move(who, rank) M.Advance(30); return assert(E.Move(B, ctx(who, rank), lid, B.lists[lid].order[2], -1, "a raid night")) end
local function same() return table.concat(G.lists[lid].order, ",") == table.concat(B.lists[lid].order, ",") end

-- ---------------------------------------------------------------- a missed raid night
local a, b = move("Bram Oakhart", 0), move("Bram Oakhart", 0)
pass("Eve Stone", a, b)
check(not G.byId[a.id] and #Sync.Unverified() == 2, "Bram's changes, from a raider's copy, wait for an officer's word")
pass("Cora Vell", a, b)
check(G.byId[a.id] and G.byId[b.id] and same() and #Sync.Unverified() == 0, "from Cora's they count, though Bram is away")

-- ---------------------------------------------------------------- by someone who isn't an officer any more
local k = move("Kael Dusk", 1)
pass("Eve Stone", k)
check(G.waiting[k.id] ~= nil, "Kael's old change waits: Kael isn't an officer now")
E.VouchFor(G, k.h, E.Key("Kael Dusk")) -- Kael's word for it, as a later entry of theirs gives
M.sent = {}
Sync.askedAt = nil
Sync.AskOfficers()
M.Advance(40)
local asked = false
for _, m in ipairs(M.Messages("GUILD")) do if m:find("^Y|") and m:find(k.h:sub(1, 12), 1, true) then asked = true end end
check(asked, "the officers' copies are asked about it, though Kael's own word is here")
from("Cora Vell", C.Pack("O", k.h:sub(1, 12)))
check(G.byId[k.id] ~= nil and same(), "Cora's copy says it holds it: it counts")

-- ---------------------------------------------------------------- a guild master who has left
M.Advance(30)
local old = assert(E.ChangeSetting(B, ctx("Nora Quill", 0), "signoffs", 2))
pass("Eve Stone", old)
check(not G.byId[old.id] and E.Need(G) == 3, "a past guild master's Sign-offs needed, from a raider's copy, waits")
pass("Cora Vell", old)
check(G.byId[old.id] ~= nil and E.Need(G) == 2, "from an officer's it counts")
M.Advance(30)
local back = assert(E.ChangeSetting(B, ctx("Bram Oakhart", 0), "signoffs", 3))
pass("Cora Vell", back)
check(E.Need(G) == 3, "and so does today's guild master's after it")

-- ---------------------------------------------------------------- asks and sign-offs
-- Ada asked on another computer; Kael, an officer then, signed
M.Advance(30)
local eve = E.PlayerOfChar(B, "Eve Stone")
local ask = assert(E.AskRemove(B, ctx("Ada Brightwater", 1), sid, eve, "left"))
M.Advance(5)
local sk = assert(E.SignAsk(B, ctx("Kael Dusk", 1), ask.id))
pass("Eve Stone", ask, sk)
check(not G.byId[ask.id] and not G.byId[sk.id], "Ada's own ask and Kael's sign-off, from a raider's copy, wait")
pass("Cora Vell", ask, sk)
check(G.asks[ask.id] and #G.asks[ask.id].signs == 2, "from Cora's they count: 2 of 3")
check(G.listSets[sid].members[eve] ~= nil, "and it still takes the third to take Eve off")
M.Advance(5)
local sc = assert(E.SignAsk(B, ctx("Cora Vell", 1), ask.id))
pass("Cora Vell", sc)
check(G.listSets[sid].members[eve] == nil and same(), "Cora's own makes three: Eve is off, as on the officers' copies")

-- asked about too, when only a raider's copy brought them
M.Advance(30)
local ask2 = assert(E.AskRemove(B, ctx("Bram Oakhart", 0), sid, E.PlayerOfChar(B, "Cora Vell"), "left"))
M.sent = {}
Sync.askedAt = nil
pass("Eve Stone", ask2)
M.Advance(40)
asked = false
for _, m in ipairs(M.Messages("GUILD")) do if m:find("^Y|") and m:find(ask2.h:sub(1, 12), 1, true) then asked = true end end
check(asked, "an ask a raider's copy passed on: the officers' copies are asked about it")
from("Cora Vell", C.Pack("O", ask2.h:sub(1, 12)))
check(G.asks[ask2.id] ~= nil, "and one's word is enough")

for _, e in ipairs(M.errors) do print("error: " .. e) end
-- ---------------------------------------------------------------- with no officer's copy on
-- the ask waits until one is there to answer: three asks into an empty guild were three for nothing (decision 198)
M.Advance(120)
Sync.peers, Sync.heard, Sync.copies = {}, {}, {}
Sync.askedAt = nil
local late = move("Bram Oakhart", 0)
M.sent = {}
pass("Eve Stone", late)
for _ = 1, 60 do M.Advance(10) end
local n = 0
for _, m in ipairs(M.Messages("GUILD")) do if m:find("^Y|") then n = n + 1 end end
check(G.unverified[late.id] ~= nil and n == 0, "only raiders on: it waits, and nobody is asked for ten minutes (" .. n .. ")")
M.sent = {}
from("Cora Vell", C.Pack("H", ns.VERSION, 0, 0, "", "", "", "", ""))
for _ = 1, 40 do M.Advance(0.5) end
asked = false
for _, m in ipairs(M.Messages("GUILD")) do if m:find("^Y|") and m:find(late.h:sub(1, 12), 1, true) then asked = true end end
check(asked, "Cora comes on: her copy is asked within seconds")

check(#M.errors == 0, "no errors caught at the end")
