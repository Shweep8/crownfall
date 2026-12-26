-- Decision 165 (Shweep, 9 Dec: "approve batch 6 with C4 A and C5 A"): plain words batch 6, chat lines, tooltips and
-- the mini panel (docs/plain-words/batch-6.md in the private repository, C1 to X1). Ada, the guild master, reads each
-- changed line where it shows: in chat, in the footer's and the title bar's tooltips, in Officer Tasks and the boxes
-- they open, in the copy box, on the raid bar and in the saved file. Mock results: CrownFall against the mock client,
-- not the real game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" },
	{ "Esme", "Quill", "PRIEST" } })
M.SetGroup({ { "Cora", "Vell", "MAGE" }, { "Esme", "Quill", "PRIEST" } })
M.instance = { name = "Onyxia's Lair", type = "raid", id = 249 }
local _, ns = client.Start()
local E, C, Main, Sync, D = ns.Engine, ns.Codec, ns.Main, ns.Sync, ns.Dialogs
local G = ns.Guild()
M.Advance(2)
local names = {}
for _, m in ipairs(M.roster) do names[#names + 1] = { name = m.name, class = m.class } end
local sid = ns.Record("CreateSet", "Onyxia Weekly", { id = 249, name = "Onyxia's Lair" }, nil, names, "paste").set.id
local solo = ns.Record("CreateSet", "Solo Night", { id = 409, name = "Molten Core" }, nil, { names[1] }, "paste").set.id
Main.sid = sid
SlashCmdList.CROWNFALL("")
M.Advance(0.2)
local win = CrownFallMain

local function plain(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function has(hay, words) return plain(hay):find(words, 1, true) ~= nil end
local function said(words)
	for _, p in ipairs(M.printed) do if has(p, words) then return true end end
	return false
end
local function tap(root, pat) if root and #M.Find(root, pat, "Button") > 0 then M.Click(root, pat); return true end end
local function dialog() return CrownFallDialog and CrownFallDialog:IsShown() and plain(M.Texts(CrownFallDialog)) or "" end
local function taskTexts()
	ns.UI.HideMenu()
	Main.TasksMenu(win.tasks)
	local t = CrownFallMenu and plain(M.Texts(CrownFallMenu)) or ""
	return t
end
local function task(pat)
	taskTexts()
	local ok = tap(CrownFallMenu, pat)
	M.Advance(0.2)
	return ok and dialog() or ""
end

-- Bram's copy, kept in step with Ada's by hand
local BG = E.NewGuild()
BG.anchor = G.anchor
E.Rebuild(BG, M.now)
local function bram() return { me = "Bram Oakhart", now = M.now, rank = 1, anchor = G.anchor } end
local function toBram() for _, e in ipairs(G.log) do if not BG.byId[e.id] then E.Add(BG, E.Copy(e), M.now) end end end
local function fromBram(list)
	Sync:OnComm("CrownFall", "E|-|" .. C.PackEntries(list), "GUILD", "Bram-Oakhart")
	M.Advance(0.5)
end

-- ---------------------------------------------------------------- chat: /cf help, /cf list, /cf sync (C1 to C4)
M.printed = {}
SlashCmdList.CROWNFALL("help")
check(said("/cf: open or close the window") and said("/cf list [List]: print a List in chat")
	and said("/cf export: open Settings' Export tab") and said("/cf sync: ask the other copies for anything you're missing")
	and said("/cf checks: what the game let CrownFall do so far") and said("/cf version: your CrownFall version"), "C4 A: the help, with a colon for the dash")
check(not said(" - "), "C4 A: no dashes")
local guild = ns.Guild
ns.Guild = function() return nil end
M.printed = {}
SlashCmdList.CROWNFALL("list")
ns.Guild = guild
check(said("Join a guild to use CrownFall. Its Lists and Log are kept for each guild."), "C1: /cf list outside a guild, the window's words")
M.combat = true
M.printed = {}
SlashCmdList.CROWNFALL("sync")
M.combat = false
check(said("Not while in combat. Try again once combat ends."), "C2: /cf sync in combat says it does nothing")
Sync.requested, Sync.checked = nil, GetTime() - 29.5
M.printed = {}
SlashCmdList.CROWNFALL("sync")
check(said("You can ask again in 1 second."), "C3: one second, not \"1 seconds\"")
Sync.checked = GetTime() - 20
M.printed = {}
SlashCmdList.CROWNFALL("sync")
check(said("You can ask again in 10 seconds."), "C3: ten seconds")

-- ---------------------------------------------------------------- the window's tooltips (C3, W1 to W5)
Sync.checked = GetTime() - 29.5
Main.SyncFoot()
check(has(win.syncBtn.tipText, "You can ask again in 1 second."), "C3: the round arrow's tooltip")
Sync.checked = GetTime() - 60
Main.SyncFoot()
check(has(win.syncBtn.tipText, "Ask the other copies for anything yours is missing. You can ask once every 30 seconds."), "W5: Ask now")
check(has(win.mini.tipText, "Closes the window and opens the mini panel by the crown."), "W1: Minimize")
local standing = Sync.Standing
local function foot(kind, a, b)
	Sync.Standing = function() return kind, a, b end
	Main.SyncFoot()
	return plain(win.syncHit.tipText)
end
check(has(foot("inStep", ns.Now()), "That's when an officer's copy last had nothing yours was missing. CrownFall keeps your copy in step by itself."), "W2: Up to date")
check(has(foot("behind"), "An officer's copy has changes yours doesn't have yet. Yours asks for them by itself, or press the round arrow to ask now."), "W3: Behind")
check(has(foot("unheard"), "No officer's CrownFall has said hello since you logged in. That's expected if you're the only officer online."), "W4: No officer's copy heard from yet")
Sync.Standing = standing
Main.SyncFoot()

-- ---------------------------------------------------------------- a newer CrownFall (C5 A, K2)
M.printed = {}
Sync:OnComm("CrownFall", C.Pack("H", "9.9.9", 1, 0, "", ""), "GUILD", "Bram-Oakhart") -- an officer (decision 201)
M.Advance(0.2)
check(said("CrownFall 9.9.9 is out. You have " .. ns.VERSION .. "."), "C5 A: at once")
check(has(taskTexts(), "Update to CrownFall 9.9.9"), "K2: Officer Tasks")
M.printed = {}
tap(CrownFallMenu, "^Update to CrownFall")
check(said("CrownFall 9.9.9 is out. You have " .. ns.VERSION .. "."), "C5 A: and from the task")
Sync.newer = nil

-- ---------------------------------------------------------------- the crown (M2)
M.printed = {}
ns.Minimap.HideCrown()
check(said("The crown is hidden. To bring it back, pick Always or Only in raids under Show the crown button on Settings' Player tab. The minimap button and /cf still open the window."), "M2: Hide the crown")

-- ---------------------------------------------------------------- Settings (X1, C11) and the copy box (D1)
Main.Open("settings", "export")
M.Advance(0.2)
check(has(M.Texts(win), "What the game let CrownFall do so far. If something didn't work, copy these into your bug report."), "X1: Game checks, so far")
Main.Open("settings", "you")
M.Advance(0.2)
M.printed = {}
tap(win, "^Reset my settings$")
tap(CrownFallDialog, "^Reset$")
check(said("Your settings are back to how CrownFall starts. The window is back to its standard size and place, and the crown is back where it started."), "C11: Reset my settings")
Main.Open("lists")
M.Advance(0.2)
tap(win, "^Copy for Discord$")
check(has(dialog(), "Press Ctrl+C to copy, or Cmd+C on a Mac."), "D1: the copy box")
D.Hide()
-- the three boxes with words of their own (Shweep, 9 Dec: "yes add Cmd+C to all three")
Main.Open("settings", "export")
M.Advance(0.2)
tap(win, "^Make the export$")
check(has(dialog(), "Press Ctrl+C, or Cmd+C on a Mac, then paste into a spreadsheet."), "D1: Make the export")
D.Hide()
tap(win, "^Make the CrownFall string$")
check(has(dialog(), "Press Ctrl+C to copy, or Cmd+C on a Mac. Keep it somewhere safe, or send it to the officer who needs it."), "D1: CrownFall string")
D.Hide()
Main.CopyBackup()
check(has(dialog(), "Press Ctrl+C to copy, or Cmd+C on a Mac. Then keep it somewhere safe outside the game"), "D1: A backup string")
D.Hide()

-- ---------------------------------------------------------------- a big Log (K1) and the saved file (F1)
local big = E.BIG_LOG
E.BIG_LOG = #G.log
check(has(taskTexts(), ("The Log has %d entries. Trim it?"):format(#G.log)), "K1: the Log is big")
E.BIG_LOG = big
ns.UI.HideMenu()
ns.WriteReadable()
check(ns.db.readable and ns.db.readable.howTo == "Each line is one row, with tabs between the columns. Paste the lines into a spreadsheet.", "F1: the saved file's note")

-- ---------------------------------------------------------------- two officers change one setting (C6)
toBram()
M.Advance(60)
M.printed = {}
assert(ns.Record("ChangeSetting", "topN", 6))
M.Advance(30)
fromBram({ assert(E.ChangeSetting(BG, bram(), "topN", 4)) })
check(said("Bram Oakhart's change came later, so it's in force. Both are in the Log."), "C6: the clash, without a semicolon")
check(said("Ada Brightwater and Bram Oakhart both changed"), "C6: names both")

-- ---------------------------------------------------------------- an import at 2 sign-offs (D2, C9, C8)
assert(ns.Record("ChangeSetting", "signoffs", 2))
M.Advance(5)
toBram()
M.Advance(5)
assert(E.ChangeSetting(BG, bram(), "answerTime", 90))
local str = C.Export(BG, ns.GuildKey(), "Bram Oakhart", M.now)
D.Hide()
Main.Import()
CrownFallDialog.box.edit:Type(str)
M.Click(CrownFallDialog, "^Next$")
M.Advance(0.3)
check(has(dialog(), "If it looks right, ask to import it. Then 1 more officer pastes this same string and signs off. Nothing changes until then. The ask stays open for 7 days."), "D2: 1 more officer, no semicolon")
M.printed = {}
tap(CrownFallDialog, "^Ask to import$")
M.Advance(0.3)
check(said("Asked to import Bram Oakhart's string. 1 more officer needs to paste it and sign off."), "C9: 1 more officer needs")
local ask
for id, a in pairs(G.asks) do if a.what == "import" then ask = a end end
toBram()
M.printed = {}
fromBram({ assert(E.SignAsk(BG, bram(), ask.id, ask.hash)) })
M.Advance(0.5)
check(said("Every sign-off is in, so Bram Oakhart's string joined the Log, with 1 entry new to your copy."), "C8: 1 entry, no colon or parentheses")

-- ---------------------------------------------------------------- Award Without Suicide with no note picked (C10)
Main.NoSuicide(G, { id = "r-none" }, { key = "k-none", item = { id = 19019, name = "Thunderfury" } })
-- decision 186: the button waits for a pick and the words, its tooltip saying which (it used to print the first)
local nosBtn = M.Find(CrownFallDialog, "^Award Without Suicide$", "Button")[1]
check(nosBtn and nosBtn.enabled == false and nosBtn.tipText == "Pick Passed, Sharded or Other first.", "C10: Pick a note first, on the greyed button")
D.Hide()

-- ---------------------------------------------------------------- raid night: looted out of order (C7), two groups (W6)
assert(ns.Raid.Start(sid))
M.Advance(1)
local r = ns.Raid.Mine()
local link = M.Item(17076, "Bonereaver's Edge", 4, 2, 7, "INVTYPE_2HWEAPON")
M.Fire("ENCOUNTER_END", 1084, "Onyxia", 9, 40, 1, { { creatureID = 10184 } })
M.Advance(1)
M.Fire("ENCOUNTER_END", 1085, "Second Boss", 9, 40, 1, { { creatureID = 10185 } })
M.Advance(1)
M.printed = {}
M.loot = { { link = link, name = "Bonereaver's Edge", q = 4, guid = "Creature-0-1-249-1-10185-0001" } }
M.Fire("LOOT_OPENED")
M.Advance(3)
check(said("Second Boss was looted before Onyxia, which died first. If Onyxia can't be looted anymore, press Nothing to bid beside it in the loot queue."), "C7: says where Nothing to bid is")
toBram()
local start = assert(E.StartRaid(BG, bram(), sid, nil))
local cora = E.PlayerOfChar(G, "Cora Vell")
fromBram({ start, assert(E.SetStatus(BG, bram(), start.raid, { [cora] = "P" })) })
Main.Open("lists")
M.Advance(0.2)
check(has(M.Texts(win), "Bram Oakhart's group, 1 Player") and not has(M.Texts(win), "1 Players"), "W6: 1 Player, not \"1 Players\"")

-- ---------------------------------------------------------------- after the Raids: a backup (K3), then delete for good (K4)
fromBram({ assert(E.EndRaid(BG, bram(), start.raid, "end")) })
assert(ns.Record("EndRaid", r.id, "end"))
M.Advance(1)
check(has(task("^Save a backup string$"), "A Raid ended, so it's a good time to save a backup string. It holds everything, the Log included, so officers can bring it all back if something goes wrong. Keep it somewhere safe outside the game, like a pinned message in your officers' Discord."), "K3: Save a backup string")
D.Hide()
assert(ns.Record("DeleteSet", solo))
M.Advance(1)
Main.CopyBackup()
M.Advance(0.2)
D.Hide()
check(has(task("^Delete Solo Night for good%?$"), "Solo Night was archived on "), "K4: archived on a day")
D.Hide()

-- ---------------------------------------------------------------- a file that didn't load (C12)
ns.loaded.Slash = nil
M.printed = {}
M.Fire("PLAYER_LOGIN")
ns.loaded.Slash = true
check(said("Some of CrownFall's files didn't load: Slash. Please restart the game fully, not just /reload."), "C12: the files, without parentheses")
