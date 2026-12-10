-- Decision 172 (Shweep, 9 Dec: "need a way for loot master to pop-out the bid panel as it's own window for them to
-- use", "LM icon in mini panel to open and close it + the option from main window"; then "bid panel would just be
-- rezsizing it's height I think"): the Loot Master pops the bid panel out from the Raid bar or the mini panel, into a
-- window of its own that moves, and grows or shrinks in height only. Its X, the Raid bar or the mini panel puts it
-- back. The Lists take the whole main window while it's out. It's remembered for the next Start Raid, and goes away
-- at End Raid and in a fight when the window fades. Ada, the guild master, runs the Raid. Mock results, not the game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Cora", "Vell", "MAGE" } })
M.instance = { name = "Onyxia's Lair", type = "raid", id = 249 }
local _, ns = client.Start()
local Main = ns.Main
local names = {}
for _, m in ipairs(M.roster) do names[#names + 1] = { name = m.name, class = m.class } end
local set = ns.Record("CreateSet", "Onyxia's Lair", { id = 249, name = "Onyxia's Lair" }, nil, names, "paste")
SlashCmdList.CROWNFALL("")
Main.sid = set.set.id
Main.StartRaid(set.set.id)
M.Advance(0.5)
ns.Raid.AddByHand(M.Item(17075, "Vis'kag the Bloodletter", 4, 2, 7, "INVTYPE_WEAPON"))
M.Advance(0.5)
Main.Open("lists")
M.Advance(0.2)
local win = CrownFallMain
local function shows(f, word) return (M.Texts(f) or ""):find(word, 1, true) ~= nil end
local function raidButton(word)
	for _, b in ipairs(win.raidButtons) do if b:IsShown() and b:GetText() == word then return b end end
end
check(Main.HasPanel() and not Main.PopShown(), "the bid panel starts in the main window")
check(raidButton("Pop out bids") ~= nil, "the Raid bar offers Pop out bids")

-- out
raidButton("Pop out bids"):Click()
M.Advance(0.2)
local pop = CrownFallBids
check(pop and pop:IsShown(), "Pop out bids opens it in a window of its own")
check(ns.you.popOut == true, "and it's remembered")
check(not Main.HasPanel() and not win.right.scroll:IsShown(), "the main window no longer has it")
local function bottomRight(f) for _, p in ipairs(f.points) do if p[1] == "BOTTOMRIGHT" then return p[4] end end end
check(bottomRight(win.left.scroll) == -9, "and the Lists take the whole width")
check(shows(pop, "Vis'kag the Bloodletter") and #M.Find(pop, "^Call for bids$", "Button") == 1, "the window has the loot and Call for bids")
check(raidButton("Put bids back") ~= nil, "the Raid bar now offers Put bids back")
M.Click(pop, "^Call for bids$")
M.Advance(0.3)
check(ns.Sync.call and ns.Sync.call.open, "Call for bids works from it")
check(shows(pop, "seconds left"), "and the call shows there with its time")

-- its height, from the grip: the width stays
local w0, h0 = pop:GetWidth(), pop:GetHeight()
local cy = 400
_G.GetCursorPosition = function() return 600, cy end
pop.grip.scripts.OnMouseDown(pop.grip)
cy = 300
pop.grip.scripts.OnUpdate(pop.grip, 0.1)
check(pop:GetHeight() > h0 and pop:GetWidth() == w0, "dragging the grip down makes it taller, not wider (" .. pop:GetHeight() .. ")")
cy = 2000
pop.grip.scripts.OnUpdate(pop.grip, 0.1)
check(pop:GetHeight() == Main.POP_MIN_H, "and not shorter than its least height")
cy = 250
pop.grip.scripts.OnUpdate(pop.grip, 0.1)
pop.grip.scripts.OnMouseUp(pop.grip)
local tall = pop:GetHeight()
check(ns.you.pop and ns.you.pop.h == tall, "its height is kept (" .. tostring(ns.you.pop and ns.you.pop.h) .. ")")

-- the mini panel: the Loot Master's icon puts it back, and pops it out again
Main.Minimize()
M.Advance(0.2)
local mini = CrownFallMiniPanel
check(mini.pop:IsShown(), "the mini panel has the Loot Master's icon")
mini.pop:Click()
M.Advance(0.2)
check(not pop:IsShown() and not ns.you.popOut, "it puts the bid panel back")
mini.pop:Click()
M.Advance(0.2)
check(pop:IsShown() and pop:GetHeight() == tall, "and pops it out again, as tall as it was")
Main.Open("lists")
M.Advance(0.2)

-- a fight: it fades with the window, or stays locked
ns.you.combat = "fade"
M.combat = true
M.Fire("PLAYER_REGEN_DISABLED")
M.Advance(0.2)
check(not pop:IsShown(), "In combat set to fade: it goes in a fight")
M.combat = false
M.Fire("PLAYER_REGEN_ENABLED")
M.Advance(1.5)
check(pop:IsShown(), "and comes back after")
ns.you.combat = "lock"
M.combat = true
M.Fire("PLAYER_REGEN_DISABLED")
M.Advance(0.2)
local close = M.Find(pop, "^Close now$", "Button")[1]
check(pop:IsShown() and close and not close:IsEnabled(), "In combat set to lock: it stays, its buttons locked")
M.combat = false
M.Fire("PLAYER_REGEN_ENABLED")
M.Advance(1.5)

-- its X puts it back
pop.close:Click()
M.Advance(0.2)
check(not pop:IsShown() and Main.HasPanel(), "its X puts it back in the main window")
raidButton("Pop out bids"):Click()
M.Advance(0.2)

-- End Raid: it goes; the next Start Raid brings it back out
ns.Record("EndRaid", ns.Raid.Mine().id, "end")
M.Advance(0.5)
check(not pop:IsShown(), "End Raid puts it away")
check(ns.you.popOut == true, "and it's still remembered")
Main.StartRaid(set.set.id)
M.Advance(0.5)
check(pop:IsShown(), "the next Start Raid brings it out again")

-- a raider has no such button
check(not ns.Main.PoppedOut() or ns.Raid.Mine() ~= nil, "it's only ever the Loot Master's")
