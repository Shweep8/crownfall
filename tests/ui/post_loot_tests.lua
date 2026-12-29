-- Decision 218 (a player on CurseForge: "Announce the boss's loot in raid chat"): Post loot on the bid panel posts what's
-- waiting, and Post boss loot in raid chat for me (Player, off unless picked) posts what a boss dropped when the Loot
-- Master opens it, each item once. Trash is only by the button. When the game holds chat back, there's a line to copy.
-- Ada, the guild master, runs the Raid. Mock results, not the game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" } })
M.instance = { name = "The Deadmines", type = "party", id = 36 }
local _, ns = client.Start()
local Main = ns.Main
local names = {}
for _, m in ipairs(M.roster) do names[#names + 1] = { name = m.name, class = m.class } end
local sid = ns.Record("CreateSet", "Deadmines", { id = 36, name = "The Deadmines" }, nil, names, "paste").set.id
Main.sid = sid
assert(ns.Record("StartRaid", sid, { id = 36, name = "The Deadmines" }))
M.Advance(1)
Main.Open("lists")
M.Advance(0.2)
local win = CrownFallMain
local function post() return M.Find(win, "^Post loot$", "Button")[1] end
local function has(s) return M.Texts(win):find(s, 1, true) ~= nil end
local barb = M.Item(5191, "Cruel Barb", 3, 2, 7, "INVTYPE_WEAPON")
local cape = M.Item(5193, "Cape of the Brotherhood", 3, 4, 1, "INVTYPE_CLOAK")
local ring = M.Item(1156, "Lavishly Jeweled Ring", 3, 4, 0, "INVTYPE_FINGER")
local function kill(id, name, npc, items, corpse)
	M.Fire("ENCOUNTER_END", id, name, 1, 5, 1, { { creatureID = npc } })
	M.loot = {}
	for i, link in ipairs(items) do M.loot[i] = { link = link, name = "x", q = 3, guid = "Creature-0-1-36-1-" .. npc .. "-" .. (corpse or "0001") } end
	M.Fire("LOOT_OPENED")
	M.Advance(3)
end
check(post() and not post():IsEnabled(), "Post loot is there, greyed with nothing waiting")

-- ---------------------------------------------------------------- off: only by the button
check(ns.you.postLoot == false, "posting by itself is off unless picked")
kill(1144, "Edwin VanCleef", 639, { barb, cape })
check(#M.chat == 0, "so a boss's loot isn't posted")
check(post():IsEnabled(), "and the button is ready")
post():Click()
M.Advance(0.2)
check(#M.chat == 1 and M.chat[1].channel == "PARTY" and M.chat[1].text == "CrownFall: Edwin VanCleef dropped " .. barb .. " " .. cape, "it posts them: " .. tostring(M.chat[1] and M.chat[1].text))
check(not has("Not posted"), "and nothing's left to copy")

-- ---------------------------------------------------------------- on: by itself, each item once
Main.Open("settings", "you")
M.Advance(0.2)
check(has("When you're the Loot Master, it posts what a boss dropped when you open it."), "the Player tab says what it does")
M.Click(win, "^Post boss loot in raid chat for me$")
check(ns.you.postLoot == true, "ticked")
Main.Open("lists")
M.Advance(0.2)
M.chat = {}
kill(1145, "Mr. Smite", 646, { ring, ring })
check(#M.chat == 1 and M.chat[1].text == "CrownFall: Mr. Smite dropped " .. ring .. " x2", "a boss's loot is posted, two of one as x2: " .. tostring(M.chat[1] and M.chat[1].text))
M.Fire("LOOT_OPENED")
M.Advance(3)
check(#M.chat == 1, "opening it again doesn't post it again")
-- trash isn't
M.loot = { { link = cape, name = "x", q = 3, guid = "Creature-0-1-36-1-598-0009" } }
M.Fire("LOOT_OPENED")
M.Advance(3)
check(#M.chat == 1, "trash isn't posted by itself")
-- the button posts everything waiting, by what dropped it
ns.Raid.AddByHand(barb)
M.Advance(0.3)
M.chat = {}
Main.Render()
post():Click()
local all = {}
for _, c in ipairs(M.chat) do all[#all + 1] = c.text end
all = table.concat(all, "\n")
check(#M.chat == 4 and all:find("CrownFall: Edwin VanCleef dropped", 1, true) and all:find("CrownFall: Mr. Smite dropped", 1, true)
	and all:find("CrownFall: trash dropped " .. cape, 1, true) and all:find("CrownFall: also up for bids " .. barb, 1, true), "the button posts all that's waiting, trash and an item added by hand too:\n" .. all)

-- ---------------------------------------------------------------- the game holds chat back
M.chat = {}
M.restricted.Chat = true
Main.Render()
post():Click()
M.Advance(0.2)
check(#M.chat == 0 and has("Not posted") and has("Copy the line into chat yourself."), "held back: it says so")
M.Click(win, "^Copy the loot line$")
check(CrownFallDialog:IsShown() and (CrownFallDialog.box.edit:GetText() or ""):find("CrownFall: Edwin VanCleef dropped", 1, true), "with the line to copy")
CrownFallDialog:Hide()
M.restricted.Chat = nil
post():Click()
M.Advance(0.2)
check(#M.chat == 4 and not has("Not posted"), "and once it's posted that goes")

-- ---------------------------------------------------------------- a lot of loot takes more than one line
local many = {}
for i = 1, 12 do many[i] = { link = M.Item(20000 + i, "A Rather Long Item Name " .. i, 4, 4, 1, "INVTYPE_CHEST") } end
local lines = Main.LootLines({ { boss = "Barrow Warden", items = many } })
local n, ok = 0, true
for _, l in ipairs(lines) do
	if #l > 255 then ok = false end
	for _ in l:gmatch("|Hitem:") do n = n + 1 end
end
check(#lines > 1 and ok and n == 12, #lines .. " lines, none too long for the game, with all 12 items")
check(lines[1]:find("^CrownFall: Barrow Warden dropped ") and lines[2]:find("^CrownFall: and "), "the second carries on from the first: " .. lines[2]:sub(1, 20))
check(#Main.LootLines({ { boss = "Barrow Warden", items = {} } }) == 0, "nothing dropped: no line")
