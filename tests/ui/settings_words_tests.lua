-- Decision 161 (Shweep, 9 Dec: "approve batch 2 with E5 A"): plain words batch 2, the Settings help lines
-- (docs/plain-words/batch-2.md in the private repository, G1 to E5). Ada, the guild master, reads each of Settings'
-- four tabs: every changed line shows in its new words, the hover on a Log time names the other clock, and no line
-- on Settings has a semicolon. Mock results.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 } })
local _, ns = client.Start()
local Main, E, Sync = ns.Main, ns.Engine, ns.Sync
local G = ns.Guild()
SlashCmdList.CROWNFALL("")
M.Advance(0.2)

local function open(sub) Main.Open("settings", sub); M.Advance(0.2); Main.Render() end
local function texts() return M.Texts(CrownFallMain) end
local function tips() return M.Tips(CrownFallMain) end
local function says(words) return texts():find(words, 1, true) ~= nil end
local function tipSays(words) return tips():find(words, 1, true) ~= nil end
local semis = {}
local function noSemicolons(where)
	for _, s in ipairs({ texts(), tips() }) do
		for line in s:gmatch("[^\n]+") do if line:find(";", 1, true) then semis[#semis + 1] = where .. ": " .. line end end
	end
end

-- ---------------------------------------------------------------- Guild
open("guild")
check(tipSays("Every change goes in the Log, and every officer gets it. Officers and Lists, and Loot and bids, lock while a Raid is running, so each Raid keeps the same rules start to finish."), "G1: the (i) at the top")
check(says("Shows whether each officer's CrownFall matches yours. It goes by the last time CrownFall heard from them since you logged in."), "G2: Officer sync")
check(says("The checked ranks run Raids, award loot and change these settings. The guild master always counts, and once this is set, only the guild master can change it."), "G5: Who counts as an officer")
check(says("Each new member or Guest gets a random spot below this many Players on each List."), "G6: New members and Guests start below the top")
check(says("Loot at this quality or better joins the loot queue, from bosses and trash. Loot exceptions on the Loot tab override this."), "G7: Lowest quality for the loot queue")
check(says("Legendary items go to loot council: officers decide who gets them. You can make other items LC on the Loot tab."), "G8: Make legendary items LC")
check(says("Everyone with CrownFall gets this long to answer. The call closes early once everyone answers. From 15 to 180 seconds, in steps of 15."), "G9: Time to answer Need or Pass")
check(texts():find("Change these any time. They take effect at the weekly reset on [^(]+, so nothing changes tonight.") ~= nil, "G10: the weekly reset, no parentheses")
check(says("Anyone who misses every Raid in a week, in either group, gets a missed week. Guests never do."), "G11: Keep track of missed weeks")
check(says("CrownFall only marks them Flagged. Any move is up to an officer."), "G12: Flag someone after this many missed weeks")
check(says("CrownFall ends it 6 hours after the Raid's last Log entry, or at the weekly reset, and says so in the Log. An officer who leaves the raid group while it's running gets a reminder."), "G13: Forgot to end a Raid?")
noSemicolons("Guild")

-- G3 and G4: the officers' copies that have more than yours, or a different newest change
local copies, state = Sync.copies, Sync.CopyState
Sync.copies = { a = { name = "Bram Oakhart", at = M.now }, b = { name = "Cora Vell", at = M.now } }
Sync.CopyState = function(c) return c.name == "Bram Oakhart" and "ahead" or "differs" end
Main.Render()
check(says("They have changes you don't. You'll get them automatically, or press the round arrow at the bottom to sync now."), "G3: Has more than yours")
check(says("You each have a change the other is missing. CrownFall swaps them automatically. If two changes conflict, the Log says so."), "G4: Different newest change")
noSemicolons("Guild, copies")
Sync.copies, Sync.CopyState = copies, state

-- G14 and G15: a clash, and a change waiting for the Raid to end
G.settingClash = { topN = { a = "Ada Brightwater", b = "Bram Oakhart" } }
G.pending = { { k = "setting", key = "answerTime", val = 90, rec = "Bram Oakhart", t = M.now } }
Main.Render()
check(says("Ada Brightwater and Bram Oakhart changed this at about the same time. Bram Oakhart's change came later, so that's the one in use. Both are in the Log."), "G14: the clash")
check(texts():find("Bram Oakhart changed this to [^.]+%. It takes effect once no Raid is running%.") ~= nil and not says("Waiting for the Raid to end"), "G15: the waiting change, said once")
noSemicolons("Guild, clash")
G.settingClash, G.pending = {}, {}

-- G16: two Raids running
local running = E.Running
E.Running = function() return { { lm = ns.Me(), set = "s1" }, { lm = "Bram Oakhart", set = "s1" } } end
Main.Render()
check(says("Locked while 2 Raids are running: yours, Bram Oakhart's. These unlock once they've all ended."), "G16: the lock for two Raids")
E.Running = running
Main.Render()

-- ---------------------------------------------------------------- Loot
open("lc")
check(tipSays("LC means loot council: officers decide who gets these items. The winner still drops to the bottom, like any Award. Change the list any time, except for an item that's up for bids. Legendary items are LC too while Make legendary items LC is checked on the Guild tab."), "L1: LC items' (i)")
check(tipSays("If a List Set doesn't have the List picked here, the item goes to its usual List: weapons to Weapon, armor to Armor, tokens to Tier. An item an officer moved by hand stays where they put it."), "L2: Kinds of items' (i)")
check(tipSays("Loot at Rare or better joins the loot queue, as set on the Guild tab. Always include: the item joins whatever its quality, like a sought-after blue. Always skip: it never joins, like a crafting material nobody bids on. Change these any time. They count for loot from then on."), "L3: Loot exceptions' (i)")
noSemicolons("Loot")

-- ---------------------------------------------------------------- Player
open("you")
check(says("These only change CrownFall for you. You can change them any time you're not in combat."), "P1: the top line")
check(says("Click the crown to open or close the mini panel. Right-click it to open the window, lock it in place or hide it. Drag it to move it."), "P2: the crown")
check(says("Never hides the crown, the same as Hide the crown on its right-click menu. The minimap button and /cf still open the window."), "P3: Never")
check(says("The main window's size also sets its pop-ups and the Need or Pass window. Each window stays where you put it."), "P4: Size")
check(says("The Log, Attendance and the loot list follow your game clock. To change it, use the game's clock settings. Hover a time in the Log for its date and your local time."), "P5: on realm time, the hover shows your local time")
local sound = M.Find(CrownFallMain, "^Play a sound when Need or Pass comes up$", "CheckButton")[1]
check(sound and sound.tipText == "Plays the ready check sound when a call for bids asks you. If the game isn't in front, its taskbar icon flashes too.", "P6: the sound's tooltip")
noSemicolons("Player")
-- the game's clock on local time: the hover shows realm time (Init's ns.ClockOther gives the other clock)
local cvar = C_CVar.GetCVarBool
C_CVar.GetCVarBool = function(n) return n == "timeMgrUseLocalTime" or n == "timeMgrUseMilitaryTime" end
Main.Render()
check(says("Local time, 24-hour") and says("Hover a time in the Log for its date and realm time."), "P5: on local time, the hover shows realm time")
C_CVar.GetCVarBool = cvar
Main.Render()

-- ---------------------------------------------------------------- Export
open("export")
check(says("Rows to paste into a spreadsheet, for looking things over if something goes wrong."), "E1: For a spreadsheet")
check(says("A CrownFall string has everything in it, including the Log. Keep one as a backup, or give one to a new officer."), "E3: For CrownFall")
check(says("CrownFall also writes these rows to its saved file each time you log out or /reload. They're under readable in WTF > Account > your account > SavedVariables > CrownFall.lua. CrownFall never reads them back, and a game crash skips the write."), "E4: In the saved file")
-- decision 165 (X1): "so far", since the checks never reset
check(says("What the game has allowed or blocked so far. If something didn't work, add these to your bug report.") and not says("Shweep"), "E5 A: Game checks, with no one's name")
noSemicolons("Export")
M.Click(CrownFallMain, "^Make the export$")
M.Advance(0.2)
-- decision 165 (D1, then "yes add Cmd+C to all three")
check(CrownFallDialog:IsShown() and M.Texts(CrownFallDialog):find("Press Ctrl+C, or Cmd+C on a Mac, then paste into a spreadsheet. Each line is a row, with tabs between columns. Times are realm time.", 1, true) ~= nil, "E2: the export's box")
CrownFallDialog:Hide()

check(#semis == 0, "no line on Settings has a semicolon (" .. table.concat(semis, " | ") .. ")")
