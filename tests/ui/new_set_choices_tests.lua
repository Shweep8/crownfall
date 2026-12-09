-- Decision 147 (Shweep, 9 Dec, on "Take "An import" out of New List Set and keep Import only under Settings, Export?":
-- "remove import for list sets, agreed"): New List Set starts from a copy, pasted names or the guild's ranks. A
-- CrownFall string brings back the whole Log, so its Import stays under Settings, Export. Mock results, not the game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 } })
M.SetGroup({})
M.instance = nil
local _, ns = client.Start()
local Main = ns.Main
M.Advance(2)

local function plain(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

-- no List Sets yet: the line says how officers make one, without an import
Main.Open("lists")
M.Advance(0.2)
local t = plain(M.Texts(CrownFallMain))
-- decision 163: with no List Set yet there's nothing to copy, so the line names the other two ways
check(t:find("An officer makes one from pasted names or the guild's ranks.", 1, true), "the empty page names the ways to make one")
check(not t:find("or an import", 1, true), "and no import")

-- New List Set: three choices, none of them an import
Main.Open("newset")
M.Advance(0.2)
t = plain(M.Texts(CrownFallMain))
check(t:find("A copy of a List Set", 1, true) and t:find("Pasted names", 1, true) and t:find("The guild's ranks", 1, true), "copy, pasted names and ranks are there")
check(not t:find("An import", 1, true), "An import is gone")
check(not t:find("Import a CrownFall string...", 1, true), "and so is its button")

-- a choice left over as import from before falls back to pasted names
Main.ns = { how = "import", name = "", text = "", ranks = {}, skip = {} }
Main.Render()
M.Advance(0.2)
t = plain(M.Texts(CrownFallMain))
check(Main.ns.how == "paste" and t:find("Paste names...", 1, true), "a leftover import choice shows Pasted names")
check(not t:find("Import a CrownFall string...", 1, true), "with no import button")

-- Settings, Export keeps Import for officers
Main.ns = nil
Main.Open("settings", "export")
M.Advance(0.2)
check(M.Find(CrownFallMain, "^Import a CrownFall string%.%.%.$") ~= nil, "Settings, Export still has Import a CrownFall string...")

for _, e in ipairs(M.errors) do print("error: " .. e) end
check(#M.errors == 0, "no errors caught")
