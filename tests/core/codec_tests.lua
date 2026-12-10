-- The Codec: SHA-256, JSON, CF1, Discord text, name lists, messages, readable rows (decision 92). Real files.
local core = require("cf_core")
local ns = core.load({ noBit = true })
local E, C = ns.Engine, ns.Codec

-- SHA-256 against known answers (plain Lua arithmetic here; the game uses its bit library)
check(C.SHA256("") == "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855", "SHA-256 of nothing")
check(C.SHA256("abc") == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad", "SHA-256 of abc")
check(C.SHA256("abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq") == "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1", "SHA-256 of the two-block vector")
check(C.SHA256(string.rep("a", 1000)):sub(1, 16) == "41edece42d63e8d9", "SHA-256 of 1000 a's")

-- The same with a bit library like the game's: band, bor, bxor, bnot, lshift, rshift, arshift and mod, no rotate (the
-- game has no bit.ror: 8 Dec, "Codec.lua:170: attempt to call a nil value" making a List Set). Emulated here with
-- arithmetic that returns signed numbers.
do
	local function signed(x) x = x % 4294967296; if x >= 2147483648 then x = x - 4294967296 end return x end
	local function bits(a, b, f)
		local r, p = 0, 1
		a, b = a % 4294967296, b % 4294967296
		for _ = 1, 32 do
			local x, y = a % 2, b % 2
			if f(x, y) then r = r + p end
			a, b, p = (a - x) / 2, (b - y) / 2, p * 2
		end
		return signed(r)
	end
	_G.bit = {
		band = function(a, b) return bits(a, b, function(x, y) return x == 1 and y == 1 end) end,
		bor = function(a, b) return bits(a, b, function(x, y) return x == 1 or y == 1 end) end,
		bxor = function(a, b) return bits(a, b, function(x, y) return x ~= y end) end,
		bnot = function(a) return signed(4294967295 - a % 4294967296) end,
		lshift = function(a, n) return signed(a * 2 ^ n) end,
		rshift = function(a, n) return signed(math.floor((a % 4294967296) / 2 ^ n)) end,
		arshift = function(a, n) return math.floor(signed(a) / 2 ^ n) end,
		mod = function(a, b) return math.fmod(a, b) end,
	}
	local ns2 = core.load()
	check(not ns2.Codec.bitLibRefused, "the game's bit library is used")
	check(ns2.Codec.SHA256("abc") == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad", "SHA-256 with the game's bit library")
	check(ns2.Codec.SHA256(string.rep("a", 1000)):sub(1, 16) == "41edece42d63e8d9", "and a longer one")
	local G2, ctx2 = core.guild(ns2, { "Thalos Brightward", "Kaelith Ashveil" })
	check(G2.log[1].h and #G2.log[1].h == 64, "a List Set made with it has its fingerprint")
	-- a bit library that answers wrongly is set aside, and SHA-256 stays right
	_G.bit = { band = function() return 0 end, bxor = function() return 0 end }
	local ns3 = core.load()
	check(ns3.Codec.bitLibRefused and ns3.Codec.SHA256("abc") == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad", "a wrong bit library is set aside")
	_G.bit = { band = function() error("no") end, bxor = function() error("no") end }
	check(core.load().Codec.SHA256("abc") == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad", "and one that errors")
	_G.bit = nil
end

-- JSON: sorted keys, round trip
do
	local t = { b = 1, a = { 1, 2, { x = "y\n\"z\"" } }, c = false, d = {}, e = "Ünïcode" }
	local s = C.ToJSON(t)
	check(s == '{"a":[1,2,{"x":"y\\n\\"z\\""}],"b":1,"c":false,"d":[],"e":"Ünïcode"}', "JSON with sorted keys: " .. s)
	local back = C.FromJSON(s)
	check(back.a[3].x == "y\n\"z\"" and back.c == false and back.e == "Ünïcode", "JSON round trip")
	check(C.ToJSON(back) == s, "the same text again")
	check(C.FromJSON("{bad") == nil, "bad JSON gives nothing")
end

-- CF1: the whole Log, round trip, versioned
do
	local G, ctx, sid = core.guild(ns, { "Kaelith Ashveil", "Mirelle Dawnmere", "Pell Harrow" })
	ctx.now = ctx.now + 10
	local rid = E.StartRaid(G, ctx, sid, { id = 1, name = "Barrow Deeps" }).raid
	E.SetStatus(G, ctx, rid, { [E.PlayerOfChar(G, "Kaelith Ashveil")] = "P", [E.PlayerOfChar(G, "Pell Harrow")] = "P" })
	E.AddLoot(G, ctx, rid, { name = "Wightlord Vexx" }, { { id = 5, name = "Fang of the Drowned King", q = 4, class = 2, sub = 7 } })
	local up = E.UpNow(G, rid)
	E.Award(G, ctx, rid, up.key, E.ListByName(G, sid, "Weapon"), E.PlayerOfChar(G, "Pell Harrow"), { E.PlayerOfChar(G, "Pell Harrow") }, { { p = E.PlayerOfChar(G, "Pell Harrow"), a = "N", r = 1234 } })
	local s = assert(C.Export(G, "Example Guild-Forever", "Thalos Brightward", ctx.now))
	check(s:sub(1, 4) == "CF1:", "the string starts CF1:")
	local data = assert(C.Import(s .. "\n"))
	check(#data.log == #G.log and data.guild == "Example Guild-Forever", "every entry comes back")
	local G2 = E.NewGuild(); G2.log = data.log; G2.anchor = 0
	E.Rebuild(G2, ctx.now)
	check(core.names(G2, E, E.ListByName(G2, sid, "Weapon")) == core.names(G, E, E.ListByName(G, sid, "Weapon")), "the same Lists from the imported Log")
	for i, e in ipairs(G2.log) do check(C.Fingerprint(e) == e.h, "fingerprint survives the round trip " .. i) end
	check(select(2, C.Import("CF2:abc")) == "newer", "a later format says so")
	check(select(2, C.Import("hello")) == "not-crownfall", "not a CrownFall string")
	check(select(2, C.Import("CF1:@@@@")) == "damaged", "a damaged string")
	-- sync packing
	local packed = C.PackEntries({ G.log[1], G.log[2] })
	local back = C.UnpackEntries(packed)
	check(back and #back == 2 and back[1].id == G.log[1].id, "entries packed for the addon channel")
	check(not packed:find("%z"), "no zero bytes in an addon message")
	-- small messages
	local k, p = C.Unpack(C.Call("c1", rid, 5, "Weapon", 60))
	local call = C.ParseCall(p)
	check(k == "C" and call.item == 5 and call.list == "Weapon" and call.secs == 60, "a call carries item, List, call and time only")
	local k2, p2 = C.Unpack(C.Answer("c1", "N", 1234))
	local a = C.ParseAnswer(p2)
	check(k2 == "A" and a.a == "N" and a.rep == "1234" and not a.auto, "an answer")
	-- decision 173: the item string rides last, after Call again, so a copy from before reads the first seven as ever
	local owl = "item:15210::::::-1083:1234567:60:::::"
	local link = "|cff1eff00|H" .. owl .. "|h[Ivycloth Cloak of the Owl]|h|r"
	check(C.ItemString(link) == owl, "the item string comes out of a link")
	check(C.ItemString(owl) == owl, "and stands on its own")
	check(C.ItemString("item:15210:abc") == nil and C.ItemString("item:x") == nil and C.ItemString("spell:133") == nil,
		"anything but digits, minus signs and colons is refused")
	check(C.ItemString("item:15210" .. string.rep(":1", 80)) == nil, "so is one too long")
	local k3, p3 = C.Unpack(C.Call("c2", rid, 15210, "Cloth", 45, false, link))
	local call3 = C.ParseCall(p3)
	check(k3 == "C" and p3[7] == "" and p3[8] == owl, "a call: Call again seventh, the item string eighth")
	check(call3.item == 15210 and call3.istr == owl and call3.secs == 45, "and it reads back")
	local _, p4 = C.Unpack(C.Call("c2", rid, 15210, "Cloth", 45, true, owl))
	check(p4[7] == "1", "Call again keeps its place")
	check(C.ParseCall(p).istr == nil, "a call without one goes by the ID")
	local _, p5 = C.Unpack(C.Call("c2", rid, 5191, "Cloth", 45, false, owl))
	check(C.ParseCall(p5).istr == nil, "an item string for another item than the call's is left out")
	local _, p6 = C.Unpack("C|c2|" .. rid .. "|15210|Cloth|45||item:15210:/x")
	check(C.ParseCall(p6).istr == nil and C.ParseCall(p6).item == 15210, "and a broken one too, the call going on by the ID")
	-- words
	-- decision 164: past, with where they stood before it
check(C.Describe(G, G.log[#G.log]):find("Pell Harrow won Fang of the Drowned King from ", 1, true) and C.Describe(G, G.log[#G.log]):find(" on the Weapon List.", 1, true), "the Award in words")
	check(C.ListText(G, E.ListByName(G, sid, "Weapon")):find("1%. Mirelle Dawnmere") or C.ListText(G, E.ListByName(G, sid, "Weapon")):find("1%. Kaelith"), "the text list for Discord")
	local summary = C.NightSummary(G, G.log, "Fri 4 Dec")
	check(summary:find("<t:%d+:t>"), "Discord time tags")
	-- readable rows (decision 92)
	local log = C.Readable(G, { what = "log", offset = 0 })
	local lines = {}
	for line in (log .. "\n"):gmatch("(.-)\n") do lines[#lines + 1] = line end
	check(#lines == #G.log + 1, "one row per entry plus the header")
	check(lines[1]:match("^Date\tRealm time\tNight"), "the header row")
	local cols = select(2, lines[1]:gsub("\t", "")) + 1
	for i = 2, #lines do check(select(2, lines[i]:gsub("\t", "")) + 1 == cols, "row " .. i .. " has every column") end
	check(lines[2]:match("^%d%d%d%d%-%d%d%-%d%d\t%d%d:%d%d\t"), "dates year-month-day and 24-hour times")
	ctx.now = ctx.now + 1
	local mv = E.Move(G, ctx, E.ListByName(G, sid, "Weapon"), E.PlayerOfChar(G, "Mirelle Dawnmere"), 1, "test")
	local moved = C.Readable(G, { what = "log", offset = 0 })
	check(mv and moved:find("Mirelle Dawnmere %d+%a%a to %d+%a%a"), "Moved says each Player's Positions before and after")
	ctx.now = ctx.now + 1
	E.SetNote(G, ctx, E.PlayerOfChar(G, "Pell Harrow"), "Tab\there\nand a new line")
	local again = C.Readable(G, { what = "log" })
	local n = 0
	for _ in (again .. "\n"):gmatch("(.-)\n") do n = n + 1 end
	check(n == #G.log + 1, "a tab or line break in a note stays in one row")
	local pos = C.Readable(G, { what = "positions", curWeek = 0 })
	check(pos:find("List Set\tPlayer\tClass\tAlts\tWeapon\tArmor\tTier"), "Positions: one column per List")
	check(pos:find("Pell Harrow"), "Positions name everyone")
	local att = C.Readable(G, { what = "attendance" })
	check(att:find("Present") and att:find("Kaelith Ashveil"), "Attendance rows")
	check(att:find("\tMissed weeks\t", 1, true), "with missed weeks")
	local night = C.NightKey(G.log[1].t, 0)
	local one = C.Readable(G, { what = "log", night = "1999-01-01" })
	check(not one:find("\n"), "one night with nothing in it: just the header")
	check(#C.Nights(G, 0) >= 1, "the nights in the Log")
end

-- Dates without the game's clock
do
	check(C.ISODate(0) == "1970-01-01" and C.Time24(3600 * 13 + 60 * 5) == "13:05", "the epoch")
	check(C.ISODate(1765000000) == "2025-12-06", "a date in 2025")
	check(C.NightName(1765000000) == "Sat 6 Dec '25", "the night's name, with the year short")
check(C.NightName(C.Epoch(2027, 1, 1, 20, 0, 0), 0) == "Fri 1 Jan '27", "a new year's night")
	check(C.ISODate(951782400) == "2000-02-29", "a leap day")
	check(C.Epoch(2000, 2, 29) == 951782400 and C.Epoch(2026, 12, 8, 20, 15) == 1796760900, "from a date back to seconds")
	local c = C.Civil(1796760900)
	check(C.Epoch(c.year, c.month, c.day, c.hour, c.min) == 1796760900, "both ways")
	check(C.NightKey(1765000000 + 3600 * 3 - (1765000000 % 86400)) == "2025-12-05", "the small hours count as the night before")
end

-- Name lists (one per line, top first)
do
	local names, bad = C.ParseNames("1. Kaelith Ashveil\n Mirelle-Dawnmere \n\n2) Pell Harrow\nbad|name\n")
	check(#names == 3 and names[2] == "Mirelle Dawnmere" and names[3] == "Pell Harrow", "pasted names, numbers and hyphens tidied")
	check(#bad == 1, "a line that isn't a name is set aside")
end

-- Guild notes naming a main (decision 95): the note says alt or main and names exactly one Player
do
	local people = { ["thalos brightward"] = 1, ["kaelith ashveil"] = 2, ["kaelith"] = 2, ["thalos"] = 1, ["mirelle dawnmere"] = 3,
		["mirelle"] = 3 }
	local function find(t) return people[t:lower()] end
	check(C.NoteMain("Alt of Thalos", find) == 1, "alt of a first name")
	check(C.NoteMain("Thalos's alt", find) == 1, "a possessive")
	check(C.NoteMain("ALT - Kaelith Ashveil", find) == 2, "a full name, any case")
	check(C.NoteMain("Main: Mirelle-Dawnmere", find) == 3, "main and a hyphenated name")
	check(C.NoteMain("Thalos alt (bank too)", find) == 1, "words around it")
	check(C.NoteMain("Thalos", find) == nil, "no alt or main: nothing")
	check(C.NoteMain("Main tank", find) == nil, "main without a name: nothing")
	check(C.NoteMain("alt of Thalos, friend of Kaelith", find) == nil, "two Players named: nothing")
	check(C.NoteMain("Main. Thalos Brightward", find, 1) == nil, "a main naming itself: nothing")
	check(C.NoteMain("alt of Thalos Brightward / Thalos", find) == 1, "one Player named twice")
	check(C.NoteMain("alt of Zed", find) == nil and C.NoteMain("", find) == nil and C.NoteMain(nil, find) == nil, "nobody known, or no note")
end

-- Engine and Codec use no WoW API
do
	local forbidden = { "CreateFrame", "C_%u%a+", "GetServerTime", "UnitName", "UnitClass", "GetTime%(", "InCombatLockdown",
		"SendAddonMessage", "GetItemInfo", "hooksecurefunc", "StaticPopup", "date%(", "time%(", "_G%.", "GetGuild" }
	for _, file in ipairs({ "CrownFall/Core/Engine.lua", "CrownFall/Core/Codec.lua" }) do
		local src = io.open(file):read("*a"):gsub("%-%-[^\n]*", "")
		for _, pat in ipairs(forbidden) do check(not src:find(pat), file .. " uses no WoW API (" .. pat .. ")") end
	end
end
