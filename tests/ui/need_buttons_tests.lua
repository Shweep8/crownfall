-- Decision 166 (Shweep, 9 Dec: "the needs here in side panel look same as the buttons below it", then "keep pressable
-- needs looking like a button?", "I like the green pills and maybe just say need" and "go with 2"): in the Loot
-- Master's call box, a raider without CrownFall (or one CrownFall couldn't reach) has a "+ Need" button; once pressed
-- it's a green Need pill with Take back beside it, and a line sets the call's own buttons apart. Ada, the guild master,
-- runs the call; Bram answers with CrownFall; Cora and Dain have none. Mock results: CrownFall against the mock client,
-- not the real game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" },
	{ "Dain", "Holt", "ROGUE" } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Cora", "Vell", "MAGE" }, { "Dain", "Holt", "ROGUE" } })
M.instance = { name = "Onyxia's Lair", type = "raid", id = 249 }
local _, ns = client.Start()
local E, Main, UI = ns.Engine, ns.Main, ns.UI
local G = ns.Guild()
local names = {}
for _, m in ipairs(M.roster) do names[#names + 1] = { name = m.name, class = m.class } end
local set = ns.Record("CreateSet", "Onyxia's Lair", { id = 249, name = "Onyxia's Lair" }, nil, names, "paste")
local sid = set.set.id
SlashCmdList.CROWNFALL("")
Main.sid = sid
Main.StartRaid(sid)
M.Advance(0.5)
local r = ns.Raid.Mine()
check(r ~= nil, "the Raid runs")
local link = M.Item(17075, "Vis'kag the Bloodletter", 4, 2, 7, "INVTYPE_WEAPON")
ns.Raid.AddByHand(link)
M.Advance(0.5)
Main.Open("lists")
M.Advance(0.2)
M.Click(CrownFallMain, "^Call for bids$")
M.Advance(0.3)
local call = ns.Sync.call
ns.Sync:OnComm("CrownFall", "K|" .. call.id, "RAID", "Bram-Oakhart")
ns.Sync:OnComm("CrownFall", "A|" .. call.id .. "|P||", "RAID", "Bram-Oakhart")
Main.Render()
M.Advance(0.1)
-- decision 189: for the first few seconds, copies not heard from yet are Waiting on; then No CrownFall
check(not (M.Texts(CrownFallMain)):find("No CrownFall", 1, true) and #M.Find(CrownFallMain, "^Need$", "Button") == 0,
	"while the call waits for copies, nobody shows as without CrownFall yet")
M.Advance(ns.Sync.ACK_WAIT)
Main.Render()
M.Advance(0.1)

local function has(s, word) return (s or ""):find(word, 1, true) ~= nil end
-- green Need pills: tags (frames with a word on them) reading Need
local function needPills()
	local n = 0
	local function walk(f)
		if not f.shown then return end
		if f.kind == "Frame" and type(f.text) == "table" and f.text.text == "Need" and f.shape then n = n + 1 end
		for _, c in ipairs(f.children) do walk(c) end
	end
	walk(CrownFallMain)
	return n
end
local function y(w) local p = w.points and w.points[1]; return p and p[5] end

check(has(M.Texts(CrownFallMain), "No CrownFall"), "Cora and Dain are under No CrownFall")
local needs = M.Find(CrownFallMain, "^Need$", "Button")
check(#needs == 2, "each has a Need button")
local plus = 0
for _, btn in ipairs(needs) do if btn.icon and btn.icon:IsShown() and btn.icon.texture == UI.ICON.plus then plus = plus + 1 end end
check(plus == 2, "each Need button has a plus before its word, as + New List does")
check(has(M.Tips(CrownFallMain), "Counts as their Need for this item, so they join the bidders."), "+ Need says what pressing it does")
check(needPills() == 0, "no green Need pill before anything is pressed")

-- the line between the raiders and the call's own buttons
local close = M.Find(CrownFallMain, "^Close now$", "Button")[1]
local lowestNeed = math.huge
for _, btn in ipairs(needs) do
	local by = y(btn) or math.huge
	-- decision 167: the raiders scroll in a part of their own, so they end on the page where that part ends
	for _, h in ipairs(CrownFallMain.right.pools.nested or {}) do
		if btn.parent == h.body.content then by = y(h) - h.h end
	end
	lowestNeed = math.min(lowestNeed, by)
end
local line = false
for _, t in ipairs(CrownFallMain.right.pools.rule or {}) do
	local ty = y(t)
	if t.shown and ty and close and ty < lowestNeed and ty > y(close) then line = true end
end
check(close and line, "a line sits between the raiders' Need buttons and Close now")

-- Ada presses Need for Cora
needs[1]:Click()
M.Advance(0.2)
check(#E.Bidders(G, call.e) == 1, "the pressed Need is a bidder")
check(#M.Find(CrownFallMain, "^Need$", "Button") == 1, "the other raider keeps a + Need button")
check(needPills() == 1, "the pressed one is a green Need pill")
check(not has(M.Texts(CrownFallMain), "Need (pressed)"), "not a button reading Need (pressed)")
check(#M.Find(CrownFallMain, "^Take back$", "Button") == 1, "with Take back beside it")
check(has(M.Tips(CrownFallMain), "Takes back the Need pressed for them, so they're not a bidder anymore."), "Take back says what it does")
check(has(M.Texts(CrownFallMain), "Said Need in raid chat"), "the bidders say the Need was said in raid chat")
local pressedMsg
for _, s in ipairs(M.sent) do if s.text:find("^P|") then pressedMsg = s.text end end
check(pressedMsg and pressedMsg:find("|1$"), "the group is told, so a Take over keeps it")

-- Ada takes it back
M.Click(CrownFallMain, "^Take back$")
M.Advance(0.2)
check(#E.Bidders(G, call.e) == 0, "taken back, Cora isn't a bidder anymore")
check(needPills() == 0 and #M.Find(CrownFallMain, "^Take back$", "Button") == 0, "the pill and Take back are gone")
check(#M.Find(CrownFallMain, "^Need$", "Button") == 2, "and Cora has + Need again")
for _, s in ipairs(M.sent) do if s.text:find("^P|") then pressedMsg = s.text end end
check(pressedMsg and pressedMsg:find("|$"), "the group is told it was taken back")
check(not has(M.Texts(CrownFallMain), "Said Need in raid chat"), "and the bidders don't list her")
