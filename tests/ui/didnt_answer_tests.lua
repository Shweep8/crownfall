-- Decision 221 (0.7.0, asked for on CurseForge): someone with CrownFall who never answered says Need in raid chat, and
-- the Loot Master can press Need for them, as for someone without CrownFall. Their own answer, if one comes after, wins.
-- Ada is the Loot Master; Bram, Cora and Dain have CrownFall. Mock results: CrownFall against the mock client, not the
-- real game.
local client = require("cf_client")
local M = require("cf_mock")
M.rank = 0
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" }, { "Dain", "Holt", "ROGUE" } })
M.SetGroup({ { "Ada", "Brightwater", "PALADIN" }, { "Bram", "Oakhart", "WARRIOR" }, { "Cora", "Vell", "MAGE" }, { "Dain", "Holt", "ROGUE" } }, true)
M.instance = { name = "Onyxia's Lair", type = "raid", id = 249 }
local _, ns = client.Start()
local E, Main, Sync = ns.Engine, ns.Main, ns.Sync
local G = ns.Guild()
local function pid(n) return E.PlayerOfChar(G, n) end
local function has(s, word) return (s or ""):find(word, 1, true) ~= nil end
local function page() Main.Render(); M.Advance(0.2); return (M.Texts(CrownFallMain):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local names = {}
for _, m in ipairs(M.roster) do names[#names + 1] = { name = m.name, class = m.class } end
local sid = assert(ns.Record("CreateSet", "Onyxia's Lair", { id = 249, name = "Onyxia's Lair" }, nil, names, "paste")).set.id
SlashCmdList.CROWNFALL("")
Main.sid = sid
Main.StartRaid(sid)
M.Advance(0.5)
local r = ns.Raid.Mine()
ns.Raid.AddByHand(M.Item(17075, "Vis'kag the Bloodletter", 4, 2, 7, "INVTYPE_WEAPON"))
M.Advance(0.5)
Main.Open("lists"); M.Advance(0.2)
M.Click(CrownFallMain, "^Call for bids$"); M.Advance(0.3)
local call = Sync.call
local function say(who, what) Sync:OnComm("CrownFall", what, "RAID", (who:gsub(" ", "-"))) end
for _, who in ipairs({ "Bram Oakhart", "Cora Vell", "Dain Holt" }) do say(who, "K|" .. call.id) end
M.Advance(Sync.ACK_WAIT)
say("Bram Oakhart", "A|" .. call.id .. "|P||")
Sync.Answer("P")
local text = page()
check(has(text, "Waiting on") and not has(text, "Didn't answer") and #M.Find(CrownFallMain, "^Need$", "Button") == 0, "while the call is open they're Waiting on, with nothing to press")
Sync.Close("now"); M.Advance(0.3)
text = page()
check(has(text, "Didn't answer") and has(text, "If they say Need in raid chat, press Need."), "closed, Dain is under Didn't answer, with what to do")
-- a Mage can't use a sword, so Cora passed by themselves or didn't answer either: only the ones listed have the button
local needs = M.Find(CrownFallMain, "^Need$", "Button")
check(#needs >= 1, "with + Need")
check(has(text, "Nobody said Need. If someone says it in raid chat, press Need beside their name."), "and the bidders' line says so for anyone")
M.sent = {}
Sync.PressNeed(pid("Dain Holt")); M.Advance(0.2)
text = page()
check(E.TopBidder(G, call.e) == pid("Dain Holt") and has(text, "Award to Dain"), "pressed, Dain is a bidder and can win")
check(has(text, "Said Need in raid chat") and #M.Find(CrownFallMain, "^Take back$", "Button") == 1, "it says where the Need came from, and can be taken back")
local told
for _, m in ipairs(M.sent) do if m.text:find("^P|") then told = m.text end end
check(told and told:find("|1$"), "the raid's copies are told")

-- called again, and Dain passes: that's what counts
M.Click(CrownFallMain, "^Call again$"); M.Advance(0.3)
check(call.open or Sync.call.open, "called again")
call = Sync.call
check(call.e.pressed[pid("Dain Holt")], "until they answer, the pressed Need stands")
say("Dain Holt", "A|" .. call.id .. "|P||"); M.Advance(0.3)
check(not call.e.pressed[pid("Dain Holt")] and #E.Bidders(G, call.e) == 0, "Dain passes, and isn't a bidder anymore")
say("Dain Holt", "A|" .. call.id .. "|N||"); M.Advance(0.3)
check(E.TopBidder(G, call.e) == pid("Dain Holt"), "and a Need of their own counts as always")
if call.open then Sync.Close("now"); M.Advance(0.3) end
text = page()
check(not has(text, "Said Need in raid chat"), "as an answer, not as said in chat")
Main.DoAward(G, r, E.UpNow(G, r.id), call, pid("Dain Holt")); M.Advance(0.3)
local award
for _, e in ipairs(G.log) do if e.k == "award" then award = e end end
check(award and award.to == pid("Dain Holt"), "and wins")
check(#M.errors == 0, "no errors: " .. tostring(M.errors[1]))
