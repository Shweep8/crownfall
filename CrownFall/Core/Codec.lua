-- CrownFall Codec: the CF1 string, the text list for Discord, name-list import, sync and call messages, entry
-- fingerprints (SHA-256 in plain Lua), the night's summary for Discord, and the readable rows for a spreadsheet
-- (decision 92). No WoW API here: plain Lua 5.1, tested through lupa.
local ADDON, ns = ...
ns = ns or {}
local C = {}
ns.Codec = C
local E = ns.Engine
local L = ns.L or setmetatable({}, { __index = function(_, k) return k end })

local floor, concat, sort, format = math.floor, table.concat, table.sort, string.format

local function LD()
	if ns.LibDeflate then return ns.LibDeflate end
	local stub = rawget(_G, "LibStub")
	return stub and stub("LibDeflate", true) or nil
end

-- ---------------------------------------------------------------- JSON (keys sorted, so the same data gives the same text)

local function isArray(t)
	local n = 0
	for k in pairs(t) do
		if type(k) ~= "number" or k < 1 or k % 1 ~= 0 then return false end
		n = n + 1
	end
	for i = 1, n do if t[i] == nil then return false end end
	return true, n
end

local ESC = { ['"'] = '\\"', ['\\'] = '\\\\', ['\b'] = '\\b', ['\f'] = '\\f', ['\n'] = '\\n', ['\r'] = '\\r', ['\t'] = '\\t' }
local function encodeString(s)
	return '"' .. s:gsub('[%c"\\]', function(c) return ESC[c] or format("\\u%04x", c:byte()) end) .. '"'
end

local function encode(v, out)
	local t = type(v)
	if t == "nil" then out[#out + 1] = "null"
	elseif t == "boolean" then out[#out + 1] = v and "true" or "false"
	elseif t == "number" then
		if v ~= v or v == math.huge or v == -math.huge then out[#out + 1] = "null"
		elseif v % 1 == 0 and v > -1e15 and v < 1e15 then out[#out + 1] = format("%d", v)
		else out[#out + 1] = format("%.14g", v) end
	elseif t == "string" then out[#out + 1] = encodeString(v)
	elseif t == "table" then
		local arr, n = isArray(v)
		if arr then
			out[#out + 1] = "["
			for i = 1, n do
				if i > 1 then out[#out + 1] = "," end
				encode(v[i], out)
			end
			out[#out + 1] = "]"
		else
			local keys = {}
			for k in pairs(v) do keys[#keys + 1] = tostring(k) end
			sort(keys)
			local back = {}
			for k in pairs(v) do back[tostring(k)] = v[k] end
			out[#out + 1] = "{"
			for i, k in ipairs(keys) do
				if i > 1 then out[#out + 1] = "," end
				out[#out + 1] = encodeString(k)
				out[#out + 1] = ":"
				encode(back[k], out)
			end
			out[#out + 1] = "}"
		end
	else
		out[#out + 1] = "null"
	end
end

function C.ToJSON(v)
	local out = {}
	encode(v, out)
	return concat(out)
end

C.MAX_DEPTH = 40
function C.FromJSON(s)
	if type(s) ~= "string" then return nil, "not text" end
	local pos = 1
	local function ws() pos = s:find("[^ \t\r\n]", pos) or (#s + 1) end
	local value, nested, plain
	local function str()
		local out = {}
		pos = pos + 1
		while true do
			local c = s:sub(pos, pos)
			if c == "" then error("unfinished text") end
			if c == '"' then pos = pos + 1; break end
			if c == "\\" then
				local n = s:sub(pos + 1, pos + 1)
				local map = { b = "\b", f = "\f", n = "\n", r = "\r", t = "\t", ['"'] = '"', ["\\"] = "\\", ["/"] = "/" }
				if map[n] then out[#out + 1] = map[n]; pos = pos + 2
				elseif n == "u" then
					local code = tonumber(s:sub(pos + 2, pos + 5), 16) or 63
					if code < 128 then out[#out + 1] = string.char(code)
					elseif code < 2048 then out[#out + 1] = string.char(192 + floor(code / 64), 128 + code % 64)
					else out[#out + 1] = string.char(224 + floor(code / 4096), 128 + floor(code / 64) % 64, 128 + code % 64) end
					pos = pos + 6
				else error("bad escape") end
			else
				local j = s:find('[\\"]', pos) or (#s + 1)
				out[#out + 1] = s:sub(pos, j - 1)
				pos = j
			end
		end
		return concat(out)
	end
	-- nothing CrownFall makes is nested anywhere near this deep, so nothing that is gets read (decision 196)
	local depth = 0
	value = function()
		ws()
		local c = s:sub(pos, pos)
		if c ~= "{" and c ~= "[" then return plain(c) end
		depth = depth + 1
		if depth > C.MAX_DEPTH then error("nested too deep") end
		local t = nested(c)
		depth = depth - 1
		return t
	end
	nested = function(c)
		if c == "{" then
			local t = {}
			pos = pos + 1; ws()
			if s:sub(pos, pos) == "}" then pos = pos + 1; return t end
			while true do
				ws()
				if s:sub(pos, pos) ~= '"' then error("expected a name") end
				local k = str()
				ws()
				if s:sub(pos, pos) ~= ":" then error("expected :") end
				pos = pos + 1
				t[k] = value()
				ws()
				local d = s:sub(pos, pos)
				pos = pos + 1
				if d == "}" then return t end
				if d ~= "," then error("expected , or }") end
			end
		else
			local t = {}
			pos = pos + 1; ws()
			if s:sub(pos, pos) == "]" then pos = pos + 1; return t end
			while true do
				t[#t + 1] = value()
				ws()
				local d = s:sub(pos, pos)
				pos = pos + 1
				if d == "]" then return t end
				if d ~= "," then error("expected , or ]") end
			end
		end
	end
	plain = function(c)
		if c == '"' then return str()
		elseif s:sub(pos, pos + 3) == "true" then pos = pos + 4; return true
		elseif s:sub(pos, pos + 4) == "false" then pos = pos + 5; return false
		elseif s:sub(pos, pos + 3) == "null" then pos = pos + 4; return nil
		else
			local num = s:match("^-?%d+%.?%d*[eE]?[-+]?%d*", pos)
			if not num or num == "" then error("unexpected character") end
			pos = pos + #num
			-- a fraction as finely as CrownFall writes one, so what's worked out from it is what its fingerprint says
			local n = tonumber(num)
			return n and n % 1 ~= 0 and tonumber(format("%.14g", n)) or n
		end
	end
	local ok, v = pcall(value)
	if not ok then return nil, tostring(v) end
	return v
end

-- ---------------------------------------------------------------- SHA-256 (decision 48)

local M32 = 4294967296
local band, bxor
local bnot = function(a) return (M32 - 1) - a end
local rshift = function(a, n) return floor(a / 2 ^ n) end
-- rotate right in plain arithmetic: the game's bit library has no rotate (no bit.ror; found in the game, 8 Dec)
local rrot = function(a, n) local lo = a % 2 ^ n; return (a - lo) / 2 ^ n + lo * 2 ^ (32 - n) end
-- and and xor in plain Lua, four bits at a time
local X4, A4 = {}, {}
for a = 0, 15 do
	for b = 0, 15 do
		local x, y, r1, r2, p = a, b, 0, 0, 1
		for _ = 1, 4 do
			local ba, bb = x % 2, y % 2
			if ba ~= bb then r1 = r1 + p end
			if ba == 1 and bb == 1 then r2 = r2 + p end
			x, y, p = (x - ba) / 2, (y - bb) / 2, p * 2
		end
		X4[a * 16 + b], A4[a * 16 + b] = r1, r2
	end
end
local function op(T)
	return function(a, b)
		local r, p = 0, 1
		for _ = 1, 8 do
			local na, nb = a % 16, b % 16
			r = r + T[na * 16 + nb] * p
			a, b, p = (a - na) / 16, (b - nb) / 16, p * 16
		end
		return r
	end
end
local plainAnd, plainXor = op(A4), op(X4)
band, bxor = plainAnd, plainXor
-- the game's bit library, when it has band and bxor, is faster; it is checked against a known answer below
local bitlib = rawget(_G, "bit")
local useBitLib = type(bitlib) == "table" and type(bitlib.band) == "function" and type(bitlib.bxor) == "function" and not ns.noBitLib
if useBitLib then
	band = function(a, b) return bitlib.band(a, b) % M32 end
	bxor = function(a, b) return bitlib.bxor(a, b) % M32 end
end

local K256 = {
	0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
	0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
	0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
	0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
	0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
	0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
	0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
	0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
}

function C.SHA256(msg)
	local len = #msg
	local bits = len * 8
	msg = msg .. "\128" .. string.rep("\0", (55 - len) % 64)
	local lenBytes = {}
	local b = bits
	for i = 8, 1, -1 do lenBytes[i] = string.char(b % 256); b = floor(b / 256) end
	msg = msg .. concat(lenBytes)
	local h = { 0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19 }
	local w = {}
	for chunk = 1, #msg, 64 do
		for i = 0, 15 do
			local a, b2, c, d = msg:byte(chunk + i * 4, chunk + i * 4 + 3)
			w[i] = ((a * 256 + b2) * 256 + c) * 256 + d
		end
		for i = 16, 63 do
			local v15, v2 = w[i - 15], w[i - 2]
			local s0 = bxor(bxor(rrot(v15, 7), rrot(v15, 18)), rshift(v15, 3))
			local s1 = bxor(bxor(rrot(v2, 17), rrot(v2, 19)), rshift(v2, 10))
			w[i] = (w[i - 16] + s0 + w[i - 7] + s1) % M32
		end
		local a, b3, c, d, e, f, g, hh = h[1], h[2], h[3], h[4], h[5], h[6], h[7], h[8]
		for i = 0, 63 do
			local S1 = bxor(bxor(rrot(e, 6), rrot(e, 11)), rrot(e, 25))
			local ch = bxor(band(e, f), band(bnot(e), g))
			local t1 = (hh + S1 + ch + K256[i + 1] + w[i]) % M32
			local S0 = bxor(bxor(rrot(a, 2), rrot(a, 13)), rrot(a, 22))
			local maj = bxor(bxor(band(a, b3), band(a, c)), band(b3, c))
			local t2 = (S0 + maj) % M32
			hh, g, f, e, d, c, b3, a = g, f, e, (d + t1) % M32, c, b3, a, (t1 + t2) % M32
		end
		h[1], h[2], h[3], h[4] = (h[1] + a) % M32, (h[2] + b3) % M32, (h[3] + c) % M32, (h[4] + d) % M32
		h[5], h[6], h[7], h[8] = (h[5] + e) % M32, (h[6] + f) % M32, (h[7] + g) % M32, (h[8] + hh) % M32
	end
	local out = {}
	for i = 1, 8 do out[i] = format("%08x", h[i]) end
	return concat(out)
end

-- If the game's bit library gives a wrong answer or an error, SHA-256 uses plain Lua instead
if useBitLib then
	local ok, h = pcall(C.SHA256, "abc")
	if not (ok and h == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad") then
		band, bxor = plainAnd, plainXor
		C.bitLibRefused = true
	end
end

-- An entry's fingerprint: SHA-256 of its JSON without the fingerprint itself
function C.Fingerprint(e)
	local h = e.h
	e.h = nil
	local ok, text = pcall(C.ToJSON, e)
	e.h = h
	return ok and C.SHA256(text) or nil
end

-- ---------------------------------------------------------------- the CF1 string (decision 24)

C.PREFIX = "CF1:"

function C.Export(G, guildKey, by, now)
	local lib = LD()
	if not lib then return nil, "no-deflate" end
	local data = { v = 1, guild = guildKey, by = by, t = now, log = G.log }
	local json = C.ToJSON(data)
	return C.PREFIX .. lib:EncodeForPrint(lib:CompressDeflate(json, { level = 9 }))
end

-- Returns the data ({ guild, by, t, log }) or nil and a reason
function C.Import(text)
	if type(text) ~= "string" then return nil, "empty" end
	text = text:gsub("%s+", "")
	if text == "" then return nil, "empty" end
	local ver, body = text:match("^CF(%d+):(.+)$")
	if not ver then return nil, "not-crownfall" end
	if tonumber(ver) ~= 1 then return nil, "newer" end
	local lib = LD()
	if not lib then return nil, "no-deflate" end
	local raw = lib:DecodeForPrint(body)
	if not raw then return nil, "damaged" end
	local json = lib:DecompressDeflate(raw)
	if not json then return nil, "damaged" end
	local data, err = C.FromJSON(json)
	if type(data) ~= "table" or type(data.log) ~= "table" then return nil, "damaged", err end
	for _, e in ipairs(data.log) do
		if type(e) ~= "table" or not e.id or not e.k or not e.t then return nil, "damaged" end
	end
	return data
end

-- ---------------------------------------------------------------- sync messages (decision 48)

-- Entries for the guild channel: compressed, encoded for the addon channel
function C.PackEntries(entries)
	local lib = LD()
	local json = C.ToJSON(entries)
	if not lib then return "J" .. json end
	return "D" .. lib:EncodeForWoWAddonChannel(lib:CompressDeflate(json))
end

-- A catch-up's entries packed tighter (decision 203), for copies that say they read it (0.5.0 on). An Award names every
-- raider up to four times over: who answered, who said Need, the List before and the List after. So each name is written
-- once for the part and stands for one character where it's used; an answer beyond its name likewise. The List after is
-- left out when it's the winner gone to the bottom, the time and the number when they're the ones in the ID, and of the
-- fingerprint the first 12 characters go along: the copy that gets it works the rest out and checks them (E.Judge).
C.SHORT_PRINT = 12
local CHARS, CHAR_AT = {}, {} -- printable, without the two JSON writes in two characters and ~, which adds #CHARS
for b = 35, 125 do if b ~= 92 then CHARS[#CHARS + 1] = string.char(b); CHAR_AT[string.char(b)] = #CHARS end end
local function charFor(i)
	i = i - 1
	return string.rep("~", floor(i / #CHARS)) .. CHARS[i % #CHARS + 1]
end
-- The places a text of those characters stands for, each looked up in list
local function placesIn(text, list)
	local r, more = {}, 0
	for c in text:gmatch(".") do
		if c == "~" then more = more + #CHARS
		else
			local v = list[CHAR_AT[c] + more]
			if v == nil then error("not in the list") end
			r[#r + 1], more = v, 0
		end
	end
	return r
end
local function isRotated(b, a)
	if #a ~= #b or #b < 2 or a[#a] ~= b[1] then return false end
	for i = 2, #b do if a[i - 1] ~= b[i] then return false end end
	return true
end
local ANSWERS = { "answers", "cleared" }

local function tighten(entries)
	local names, nameAt, rests, restAt = {}, {}, {}, {}
	local function name(v)
		if not nameAt[v] then names[#names + 1] = v; nameAt[v] = 0 end
	end
	local function listOfText(t)
		if type(t) ~= "table" or #t == 0 then return false end
		local n = 0
		for _, v in pairs(t) do n = n + 1; if type(v) ~= "string" then return false end end
		return n == #t
	end
	local function answerList(t)
		if type(t) ~= "table" or #t == 0 then return false end
		local n = 0
		for _, v in pairs(t) do n = n + 1; if type(v) ~= "table" or type(v.p) ~= "string" then return false end end
		return n == #t
	end
	local function statusMap(t)
		if type(t) ~= "table" or next(t) == nil then return false end
		for k, v in pairs(t) do if type(k) ~= "string" or type(v) ~= "string" or #v ~= 1 then return false end end
		return true
	end
	-- the names first, in order, so the same people make the same text in every entry
	for _, e in ipairs(entries) do
		if listOfText(e.bidders) then for _, v in ipairs(e.bidders) do name(v) end end
		for _, f in ipairs(ANSWERS) do if answerList(e[f]) then for _, v in ipairs(e[f]) do name(v.p) end end end
		if statusMap(e.st) then for k in pairs(e.st) do name(k) end end
		for _, c in pairs(type(e.ch) == "table" and e.ch or {}) do
			for _, f in ipairs({ "b", "a" }) do if listOfText(c[f]) then for _, v in ipairs(c[f]) do name(v) end end end
		end
	end
	sort(names)
	for i, v in ipairs(names) do nameAt[v] = i end
	local function text(t)
		local r = {}
		for i, v in ipairs(t) do r[i] = charFor(nameAt[v]) end
		return concat(r)
	end
	local out = {}
	for i, e in ipairs(entries) do
		local x = {}
		for k, v in pairs(e) do x[k] = v end
		if type(x.h) == "string" then x.h = x.h:sub(1, C.SHORT_PRINT) end
		if type(e.t) == "number" and type(e.s) == "number" and e.t % 1 == 0 and e.id == format("%s@%d.%d", tostring(e.rec), e.t, e.s) then x.t, x.s = nil, nil end
		if listOfText(e.bidders) then x.bidders = text(e.bidders) end
		for _, f in ipairs(ANSWERS) do
			if answerList(e[f]) then
				local who, what = {}, {}
				for j, v in ipairs(e[f]) do
					local rest = {}
					for k, y in pairs(v) do if k ~= "p" then rest[k] = y end end
					local key = C.ToJSON(rest)
					if not restAt[key] then rests[#rests + 1] = rest; restAt[key] = #rests end
					who[j], what[j] = v.p, charFor(restAt[key])
				end
				x[f] = { text(who), concat(what) }
			end
		end
		if statusMap(e.st) then
			local who, what = {}, {}
			for k in pairs(e.st) do who[#who + 1] = k end
			sort(who)
			for j, k in ipairs(who) do what[j] = e.st[k] end
			x.st = { text(who), concat(what) }
		end
		if type(e.ch) == "table" then
			x.ch = {}
			for lid, c in pairs(e.ch) do
				local y = {}
				for k, v in pairs(c) do y[k] = v end
				if listOfText(c.b) and listOfText(c.a) then
					y.b, y.a = text(c.b), not isRotated(c.b, c.a) and text(c.a) or nil
				end
				x.ch[lid] = y
			end
		end
		out[i] = x
	end
	return { n = names, r = rests, e = out }
end

C.MAX_LOOSE = 200000 -- values in one part, once it's as it was: nothing CrownFall sends comes near
local function loosen(t)
	local names, rests, left = t.n, t.r, C.MAX_LOOSE
	for _, v in ipairs(names) do if type(v) ~= "string" then error("not a name") end end
	local function copyOf(v)
		left = left - 1
		if left < 0 then error("too much in it") end
		if type(v) ~= "table" then return v end
		local r = {}
		for k, x in pairs(v) do r[k] = copyOf(x) end
		return r
	end
	local function people(text)
		local r = placesIn(text, names)
		left = left - #r
		if left < 0 then error("too much in it") end
		return r
	end
	for _, e in ipairs(t.e) do
		if e.t == nil and e.s == nil and type(e.id) == "string" then
			local at, n = e.id:match("@(%-?%d+)%.(%-?%d+)$")
			e.t, e.s = tonumber(at), tonumber(n)
		end
		if type(e.bidders) == "string" then e.bidders = people(e.bidders) end
		for _, f in ipairs(ANSWERS) do
			local x = e[f]
			if type(x) == "table" and type(x[1]) == "string" then
				local who, what, r = people(x[1]), placesIn(x[2], rests), {}
				if #who ~= #what then error("answers don't match") end
				for i, p in ipairs(who) do r[i] = copyOf(what[i]); r[i].p = p end
				e[f] = r
			end
		end
		if type(e.st) == "table" and type(e.st[1]) == "string" then
			local who, r = people(e.st[1]), {}
			if #who ~= #e.st[2] then error("statuses don't match") end
			for i, p in ipairs(who) do r[p] = e.st[2]:sub(i, i) end
			e.st = r
		end
		for _, c in pairs(type(e.ch) == "table" and e.ch or {}) do
			if type(c.b) == "string" then
				c.b = people(c.b)
				if type(c.a) == "string" then c.a = people(c.a)
				else
					c.a = {}
					for i = 2, #c.b do c.a[i - 1] = c.b[i] end
					c.a[#c.b] = c.b[1]
				end
			end
		end
	end
	return t.e
end

-- The same entries, packed tight; nil when they wouldn't come out as they went in, so they go the usual way
function C.PackTight(entries)
	local lib = LD()
	if not lib then return nil end
	local ok, json = pcall(function()
		local text = C.ToJSON(tighten(entries))
		local back = loosen(C.FromJSON(text))
		for i, e in ipairs(entries) do
			local h, b = e.h, back[i]
			if type(h) ~= "string" or b.h ~= h:sub(1, C.SHORT_PRINT) then error("fingerprint") end
			b.h = h
			if C.ToJSON(b) ~= C.ToJSON(e) then error("changed") end
		end
		return text
	end)
	if not ok then return nil end
	return "T" .. lib:EncodeForWoWAddonChannel(lib:CompressDeflate(json, { level = 9 }))
end

C.MAX_JSON, C.MAX_RATIO = 65536, 25
function C.UnpackEntries(s)
	if type(s) ~= "string" then return nil end
	local kind, body = s:sub(1, 1), s:sub(2)
	local json
	if kind == "J" then json = body
	elseif kind == "D" or kind == "T" then
		local lib = LD()
		if not lib then return nil end
		local raw = lib:DecodeForWoWAddonChannel(body)
		json = raw and lib:DecompressDeflate(raw)
	end
	if not json then return nil end
	-- CrownFall never packs anything near this tightly: read no further (decision 196)
	if #json > C.MAX_JSON and #json > C.MAX_RATIO * #body then return nil end
	local t = C.FromJSON(json)
	if type(t) ~= "table" then return nil end
	if kind ~= "T" then return t end
	local ok, list = pcall(loosen, t)
	return ok and list or nil
end

-- Small messages: kind letter, then fields separated by "|" (a "|" in a field is never sent: names and ids have none)
function C.Pack(kind, ...)
	local parts = { kind }
	for i = 1, select("#", ...) do
		local v = select(i, ...)
		v = v == nil and "" or tostring(v)
		parts[#parts + 1] = v:gsub("|", "/")
	end
	return concat(parts, "|")
end

function C.Unpack(s)
	if type(s) ~= "string" then return nil end
	local parts = {}
	for p in (s .. "|"):gmatch("(.-)|") do parts[#parts + 1] = p end
	return parts[1], parts
end

-- The item as it dropped, in the game's own words: "item:15210::::::-1083:..." from a link or on its own. Its random
-- affix ("of the Owl") rides in the numbers after the ID, so a raider's window and tooltip show the same item the
-- Loot Master sees (decision 173). Only digits, minus signs and colons, and not too long; anything else is nil.
C.ITEM_STRING_MAX = 160
function C.ItemString(s)
	if type(s) ~= "string" then return nil end
	s = s:match("|H(item:[^|]+)|h") or s
	if #s > C.ITEM_STRING_MAX or not s:match("^item:%d+[:%-%d]*$") then return nil end
	return s
end

-- A call for bids: item ID, List, call ID and deadline (seconds left) (decision 52), then whether it's Call again and
-- the item string (decision 173). A copy from before 0.4.0 reads the first seven and leaves the item string alone.
function C.Call(cid, rid, itemID, listName, secs, again, istr)
	if again == nil and istr == nil then return C.Pack("C", cid, rid, itemID, listName, secs) end
	return C.Pack("C", cid, rid, itemID, listName, secs, again and "1" or "", C.ItemString(istr) or "")
end
function C.ParseCall(p)
	local item = tonumber(p[4])
	-- an item string for some other item than the call's is left out, and the call goes by the ID
	local istr = C.ItemString(p[8])
	if istr and tonumber(istr:match("^item:(%d+)")) ~= item then istr = nil end
	return { cid = p[2], raid = p[3], item = item, list = p[5], secs = tonumber(p[6]) or 60, istr = istr }
end
-- An answer: the call ID, Need or Pass, the item it would replace, and why it passed by itself
function C.Answer(cid, ans, rep, auto) return C.Pack("A", cid, ans, rep, auto) end
function C.ParseAnswer(p)
	return { cid = p[2], a = p[3], rep = p[4] ~= "" and p[4] or nil, auto = p[5] ~= "" and p[5] or nil }
end

-- ---------------------------------------------------------------- dates and times without the game's clock

-- Civil date from days since 1970-01-01 (Howard Hinnant's algorithm)
function C.Civil(t, offset)
	t = floor((t or 0) + (offset or 0))
	local days = floor(t / 86400)
	local secs = t - days * 86400
	local z = days + 719468
	local era = floor(z / 146097)
	local doe = z - era * 146097
	local yoe = floor((doe - floor(doe / 1460) + floor(doe / 36524) - floor(doe / 146096)) / 365)
	local y = yoe + era * 400
	local doy = doe - (365 * yoe + floor(yoe / 4) - floor(yoe / 100))
	local mp = floor((5 * doy + 2) / 153)
	local d = doy - floor((153 * mp + 2) / 5) + 1
	local m = mp < 10 and mp + 3 or mp - 9
	if m <= 2 then y = y + 1 end
	local wday = (days + 4) % 7 -- 0 = Sunday
	return { year = y, month = m, day = d, hour = floor(secs / 3600), min = floor(secs / 60) % 60, sec = secs % 60, wday = wday }
end

-- Seconds since 1970 for a civil date and time (the reverse of C.Civil)
function C.Epoch(y, m, d, hh, mm, ss)
	y = m <= 2 and y - 1 or y
	local era = floor(y / 400)
	local yoe = y - era * 400
	local mp = m > 2 and m - 3 or m + 9
	local doy = floor((153 * mp + 2) / 5) + d - 1
	local doe = yoe * 365 + floor(yoe / 4) - floor(yoe / 100) + doy
	local days = era * 146097 + doe - 719468
	return days * 86400 + (hh or 0) * 3600 + (mm or 0) * 60 + (ss or 0)
end

C.DAYS = { "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat" }
C.MONTHS = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }

function C.ISODate(t, offset)
	local c = C.Civil(t, offset)
	return format("%04d-%02d-%02d", c.year, c.month, c.day)
end
function C.Time24(t, offset)
	local c = C.Civil(t, offset)
	return format("%02d:%02d", c.hour, c.min)
end
-- "Fri 4 Dec"
-- "Fri 5 Dec '26": the Log's nights carry the year, short (Shweep, 8 Dec), as a Log runs for seasons
function C.NightName(t, offset)
	local c = C.Civil(t, offset)
	return format("%s %d %s '%02d", C.DAYS[c.wday + 1], c.day, C.MONTHS[c.month], c.year % 100)
end

-- A month, as the Export's month picker names it: "Dec 2026"
function C.MonthName(year, month)
	return format("%s %d", C.MONTHS[month] or "?", year or 0)
end

-- A Raid night: the realm date of the evening, counting the small hours as the night before (until 6 am)
function C.NightKey(t, offset)
	return C.ISODate((t or 0) - 21600, offset)
end

-- ---------------------------------------------------------------- words for an entry

local function itemName(it)
	if type(it) ~= "table" then return nil end
	if it.name and it.name ~= "" then return it.name end
	if type(it.link) == "string" then
		local n = it.link:match("%[(.-)%]")
		if n then return n end
	end
	return it.id and ("item " .. tostring(it.id)) or nil
end
C.ItemName = itemName

local function pname(G, p)
	if type(p) == "string" and G.players[p] then return E.PlayerName(G, p) end
	return tostring(p or "?")
end

local function listName(G, lid)
	local l = lid and G.lists[lid]
	return l and l.name or "?"
end

-- Was this List deleted when an entry was made (decision 217)? Its Positions carry on, but no line speaks of them
local function gone(G, lid, t)
	local l = G.lists[lid]
	return l ~= nil and l.deleted ~= nil and (tonumber(l.deleted.t) or 0) <= (t or 0)
end

-- An instance by name, as a line or a page shows it; a List Set for every raid says so (decision 213)
function C.InstName(inst)
	if E.IsAllRaids(inst) then return L["All raids"] end
	return type(inst) == "table" and inst.name or "?"
end

local function ordinal(n)
	if type(n) ~= "number" then return tostring(n) end
	local s = (n % 100 >= 11 and n % 100 <= 13) and "th" or ({ "st", "nd", "rd" })[n % 10] or "th"
	return n .. s
end
C.Ordinal = ordinal

local KIND = {
	award = L["Award"], ["award-no-suicide"] = L["Award Without Suicide"], loot = L["Loot"],
	["nothing-to-bid"] = L["Nothing to bid"], ["bids-reset"] = L["Bids reset"], undo = L["Undo"], move = L["Move"],
	["roll-in"] = L["Roll in"], remove = L["Removed"], link = L["Alt linked"], unlink = L["Alt unlinked"],
	["main-swap"] = L["New main"], rename = L["Renamed"], note = L["Note"], shuffle = L["Shuffle"],
	["create-list"] = L["New List"], ["create-set"] = L["New List Set"], ["copy-set"] = L["List Set copied"],
	["change-raid"] = L["Raid changed"], ["delete-list"] = L["List deleted"], ["restore-list"] = L["List restored"],
	["delete-set"] = L["List Set archived"], ["restore-set"] = L["List Set restored"], ["raid-start"] = L["Raid started"],
	["raid-inst"] = L["Raid's instance"],
	["raid-end"] = L["Raid ended"], ["raid-take-over"] = L["Take over"], attendance = L["Attendance"],
	["guest-joined-guild"] = L["Joined the guild"], ["guest-removed"] = L["Guest removed"], ["lc-mark"] = L["LC item"],
	setting = L["Setting changed"], import = L["Import"], ["take-copy"] = L["Took a copy"], ["loot-rule"] = L["Loot exception"],
	["raid-team"] = L["Raid team"], ["raid-team-deleted"] = L["Raid team deleted"], ["raid-team-assigned"] = L["Raid team"],
	ask = L["Sign-offs requested"], sign = L["Signed off"], ["ask-close"] = L["Request canceled"], ["start-over"] = L["Lists and history erased"],
}
C.KIND = KIND
-- An entry's kind in words: one kind of entry does both of decision 114's and 122's starts (decision 132)
function C.KindOf(e)
	if e.k == "start-over" and e.mode == "keep" then return L["Log trimmed"] end
	-- decision 219: this link did more than a link, so it says so
	local took, removed = E.TookSpots(e)
	if took then return removed and L["Alt linked, their own spots removed"] or L["Alt linked, their spots moved to the main"] end
	return KIND[e.k] or tostring(e.k)
end

local STATUS = { P = L["Present"], W = L["Waitlist"], A = L["Absent"] }
C.STATUS = STATUS

-- An item quality in words (decision 102)
local QUALITY = { [0] = L["Poor"], [1] = L["Common"], [2] = L["Uncommon"], [3] = L["Rare"], [4] = L["Epic"], [5] = L["Legendary"] }
function C.QualityName(q)
	return QUALITY[tonumber(q) or -1] or tostring(q)
end

local function settingWords(key, val)
	if key == "officerRanks" then
		local r = {}
		for _, n in ipairs(type(val) == "table" and val or {}) do r[#r + 1] = (C.RankName and C.RankName(n)) or (L["rank"] .. " " .. n) end
		return L["Who counts as an officer"], concat(r, ", ")
	end
	local names = {
		missedOn = L["Keep track of missed weeks"], flagAt = L["Flag someone after this many missed weeks in a row"],
		topN = L["New members and Guests start below the top"], guestWeeks = L["Keep an away Guest's spot for this many raid weeks"],
		legendaryLC = L["Make legendary items LC"], answerTime = L["Time to answer Need or Pass (seconds)"],
		askArmor = L["Let raiders Need armor that isn't their type"], minQuality = L["Lowest quality for the loot queue"],
		signoffs = L["Sign-offs needed"],
	}
	if key == "minQuality" then return names[key], C.QualityName(val) end
	local v = val
	if val == true then v = L["on"] elseif val == false then v = L["off"] end
	return names[key] or key, tostring(v)
end
C.SettingWords = settingWords

-- "Name: new (was old)", for the Reset confirm (decision 57)
function C.SettingLine(G, key, new, old)
	if key == "legendaryLC" and not new and old then return L["Legendary items are no longer LC automatically."] end
	local n, w = settingWords(key, new)
	local _, was = settingWords(key, old)
	return format(L["%s: %s (was %s)."], n, w, was)
end

-- A List Set's spots in words, in its Lists' order: "Weapon 12th, Armor 3rd, Tier 7th". spots: { { name = , at = } }
function C.SpotWords(spots)
	local t = {}
	for _, s in ipairs(spots) do t[#t + 1] = s.name .. " " .. ordinal(s.at) end
	return concat(t, ", ")
end

-- What a link did to an alt who was their own Player (decision 219): a sentence for each List Set they had spots on,
-- which the main took if they weren't on it
local function linkedSpots(G, e)
	local own, main = e.own.name or pname(G, e.own.id), e.main or pname(G, e.pid)
	local bySet, sets, other = {}, {}, {}
	for lid, c in pairs(e.ch) do
		local l = G.lists[lid]
		local set = l and G.listSets[l.set]
		if set and type(c) == "table" then
			local s = bySet[l.set]
			if not s then
				s = { name = set.name, takes = type(c.a) == "table" and #c.a > 0, spots = {} }
				bySet[l.set] = s
				sets[#sets + 1] = s
				for i, x in ipairs(set.lists) do other[x] = i end
			end
			local at = type(c.from) == "table" and tonumber(c.from[e.own.id])
			if at and not gone(G, lid, e.t) then s.spots[#s.spots + 1] = { name = l.name, at = at, i = other[lid] or 0 } end
		end
	end
	sort(sets, function(a, b) return a.name < b.name end)
	local out = {}
	for _, s in ipairs(sets) do
		sort(s.spots, function(a, b) return a.i < b.i end)
		if #s.spots > 0 then
			out[#out + 1] = s.takes and format(L["%s took %s's spots on %s: %s."], main, own, s.name, C.SpotWords(s.spots))
				or format(L["%s's own spots on %s were removed: %s."], own, s.name, C.SpotWords(s.spots))
		end
	end
	local alts = {}
	for _, c in ipairs(type(e.own.alts) == "table" and e.own.alts or {}) do if type(c) == "table" and c.name then alts[#alts + 1] = c.name end end
	if #alts > 0 then out[#out + 1] = format(L["%s's alts were linked too: %s."], own, C.AndList(alts)) end
	return #out > 0 and concat(out, " ") or nil
end

-- A link in two parts: the link, and what it did to the alt's own spots or nil. The Log shows the second in amber.
function C.LinkWords(G, e)
	return format(L["%s linked as an alt of %s."], e.char and e.char.name or "?", e.main or pname(G, e.pid)), E.TookSpots(e) and linkedSpots(G, e) or nil
end

-- What an entry did to a raid team (decision 220): made, renamed, who was added and who was taken off
local function teamWords(e)
	local function names(list)
		local r = {}
		for _, m in ipairs(type(list) == "table" and list or {}) do
			local n = type(m) == "table" and m.name or m
			if type(n) == "string" then r[#r + 1] = E.Display(n) or n end
		end
		sort(r)
		return r
	end
	local add, del, name = names(e.add), names(e.del), e.name or "?"
	if e.new then
		if #add == 0 then return format(L["New raid team: %s, with nobody on it yet."], name) end
		return format(L["New raid team: %s, with %s."], name, C.AndList(add))
	end
	local out = {}
	if e.was then out[1] = format(L["Raid team %s renamed to %s."], e.was, name) end
	if #add > 0 then out[#out + 1] = format(L["Added to %s: %s."], name, C.AndList(add)) end
	if #del > 0 then out[#out + 1] = format(L["Taken off %s: %s."], name, C.AndList(del)) end
	return concat(out, " ")
end

-- One line in plain words for a Log entry
local function describe(G, e)
	local k = e.k
	local it = itemName(e.item)
	if k == "award" then
		local c = e.ch and e.ch[e.list]
		local to = c and E.IndexOf(c.a or {}, e.to)
		-- decision 164: past, like every other line, and where they stood before it; then why it passed over the top
		-- bidder, when it did (decision 187)
		local s = format(L["%s won %s from %s on the %s List."], pname(G, e.to), it or "?", ordinal(e.from), listName(G, e.list))
		if type(e.note) == "string" and e.note ~= "" then s = s .. " " .. format(L["Reason: %s"], e.note) end
		return s
	elseif k == "award-no-suicide" then
		-- decision 164: the note last, so it doesn't run into the next sentence
		local s = format(L["%s: nobody moved."], it or "?")
		if e.to then s = s .. " " .. format(L["Given to %s."], pname(G, e.to)) end
		return s .. " " .. format(L["Note: %s"], e.note or "")
	elseif k == "loot" then
		local names = {}
		for _, i in ipairs(e.items or {}) do names[#names + 1] = itemName(i) or "?" end
		if type(e.boss) == "table" and e.boss.trash then return format(L["From trash: %s."], concat(names, ", ")) end
		local boss = type(e.boss) == "table" and e.boss.name
		return boss and format(L["%s dropped %s."], boss, concat(names, ", ")) or format(L["Added by hand: %s."], concat(names, ", "))
	elseif k == "nothing-to-bid" then
		return format(L["%s dropped nothing to bid on."], e.boss and e.boss.name or "?")
	elseif k == "bids-reset" and type(e.list) == "string" then
		return format(L["Nobody said Need for %s on the %s List, so it was called on the %s List."], it or "?", e.was or "?", listName(G, e.list))
	elseif k == "bids-reset" then
		return format(L["Bids on %s reset before the Award, so everyone could answer again. Nobody moved."], it or "?")
	elseif k == "undo" then
		local t = G.byId[e.undoes]
		return format(L["Undid: %s"], t and describe(G, t) or tostring(e.undoes))
	elseif k == "move" then
		local dir = (e.to or 0) < (e.from or 0) and L["up"] or L["down"]
		return format(L["%s moved %s on the %s List, %s to %s. Reason: %s"], pname(G, e.pid), dir, listName(G, e.list), ordinal(e.from), ordinal(e.to), e.note or "")
	elseif k == "roll-in" then
		local p = e.p and (e.p.name or pname(G, e.p.id)) or "?"
		local spots = {}
		for lid, c in pairs(e.ch or {}) do
			if not gone(G, lid, e.t) then spots[#spots + 1] = listName(G, lid) .. " " .. ordinal(c.at and c.at[e.p.id]) end
		end
		sort(spots)
		local who = e.p and e.p.guest and L["Guest"] or L["new member"]
		return format(L["%s rolled in as a %s: %s."], p, who, concat(spots, ", "))
	elseif k == "remove" then
		return format(L["%s removed from the Lists. Reason: %s"], e.name or pname(G, e.pid), e.note or "")
	elseif k == "guest-removed" then
		return format(L["%s removed after too many weeks away as a Guest."], e.name or pname(G, e.pid))
	elseif k == "link" then
		local s, spots = C.LinkWords(G, e)
		return spots and (s .. " " .. spots) or s
	elseif k == "unlink" then
		return format(L["%s unlinked from %s."], e.char and e.char.name or "?", e.main or pname(G, e.pid))
	elseif k == "main-swap" then
		return format(L["%s is the main now, in place of %s. They keep their Positions on every List."], e.main or "?", e.was or "?")
	elseif k == "note" then
		if e.note and e.note ~= "" then return format(L["Note for %s: %s"], pname(G, e.pid), e.note) end
		return format(L["Note for %s cleared."], pname(G, e.pid))
	elseif k == "rename" then
		if e.list then return format(L["The %s List is called %s now."], e.was or "?", e.name or "?") end
		return format(L["%s renamed to %s."], e.was or "?", e.name or "?")
	elseif k == "delete-list" or k == "restore-list" then
		-- the List Set too, since more than one can have a List by this name
		local l = type(e.list) == "string" and G.lists[e.list]
		local set = l and G.listSets[l.set]
		local sname = set and set.name or "?"
		if k == "delete-list" then return format(L["The %s List deleted from %s. Officers can restore it."], e.was or listName(G, e.list), sname) end
		if e.name then return format(L["The %s List restored in %s, as %s."], e.was or "?", sname, e.name) end
		return format(L["The %s List restored in %s."], e.was or listName(G, e.list), sname)
	elseif k == "change-raid" then
		local set = G.listSets[e.set]
		if E.IsAllRaids(e.inst) then return format(L["%s is for all raids now."], set and set.name or e.name or "?") end
		return format(L["%s is for %s now."], set and set.name or e.name or "?", C.InstName(e.inst))
	elseif k == "shuffle" then
		local s = e.pair and format(L["The %s List shuffled, and %s is its reverse."], listName(G, e.list), listName(G, e.pair))
			or format(L["The %s List shuffled."], listName(G, e.list))
		return e.note and (s .. " " .. format(L["Reason: %s"], e.note)) or s
	elseif k == "create-list" then
		return format(L["New List: %s."], e.list and e.list.name or "?")
	elseif k == "create-set" then
		local n = 0
		for _, l in ipairs(e.lists or {}) do n = math.max(n, #(l.order or {})) end
		if n == 1 then return format(L["New List Set %s, with 1 Player."], e.set and e.set.name or "?") end
		return format(L["New List Set %s, with %d Players."], e.set and e.set.name or "?", n)
	elseif k == "copy-set" then
		local src = G.listSets[e.from]
		return format(L["New List Set %s, copied from %s."], e.set and e.set.name or "?", src and src.name or "?")
	elseif k == "delete-set" then
		return format(L["List Set %s archived. Officers can restore it."], e.name or "?")
	elseif k == "restore-set" then
		return format(L["List Set %s restored."], e.name or "?")
	elseif k == "raid-start" then
		local s = G.listSets[e.set]
		local f = e.fixed or {}
		-- decision 164: each part the way Settings says it; decision 140: the armor setting in the same words as Settings
		local fixed = format(L["Fixed for this Raid: %s."], C.AndList({
			format(L["new members and Guests start below the top %s"], tostring(f.topN or "?")),
			format(L["%s seconds to answer"], tostring(f.answerTime or "?")),
			f.legendaryLC and L["legendary items are LC"] or L["legendary items aren't LC"],
			f.askArmor and L["raiders can Need other armor types"] or L["raiders can't Need other armor types"],
		}))
		local line = (type(e.inst) == "table" and e.inst.name)
			and format(L["Raid started on %s in %s."], s and s.name or "?", e.inst.name) .. " " .. fixed
			or format(L["Raid started on %s, outside any instance."], s and s.name or "?") .. " " .. fixed
		-- decision 125: a List Set with no instance takes this one
		if s and s.learned == e.id and s.inst then line = line .. " " .. format(L["From now on, starting a Raid in %s picks %s."], s.inst.name or "?", s.name) end
		-- a Raid started before decision 102 runs on the guild's setting as it is
		if f.minQuality then line = line .. " " .. format(L["Loot from %s up."], C.QualityName(f.minQuality)) end
		return line
	elseif k == "raid-inst" then
		local r = G.raids[e.raid]
		local s = r and G.listSets[r.set]
		local line = format(L["The Raid on %s is in %s."], s and s.name or "?", type(e.inst) == "table" and e.inst.name or "?")
		if s and s.learned == e.id and s.inst then line = line .. " " .. format(L["From now on, starting a Raid in %s picks %s."], s.inst.name or "?", s.name) end
		return line
	elseif k == "raid-end" then
		return e.how == "auto" and L["The Raid ended automatically, as of its last entry."] or L["Raid ended."]
	elseif k == "raid-take-over" then
		return format(L["%s took over the Raid from %s."], e.rec or "?", e.from or "?")
	elseif k == "attendance" then
		-- by status, each name once (decision 139): "Marked Present: Fenwick Hale, Varra Quillfeather."
		local by, order, parts = {}, {}, {}
		for pid, st in pairs(type(e.st) == "table" and e.st or {}) do
			if not by[st] then by[st] = {}; order[#order + 1] = st end
			by[st][#by[st] + 1] = pname(G, pid)
		end
		local rank = { P = 1, W = 2, A = 3 }
		sort(order, function(x, y)
			local rx, ry = rank[x] or 9, rank[y] or 9
			if rx ~= ry then return rx < ry end
			return tostring(x) < tostring(y)
		end)
		for _, st in ipairs(order) do
			sort(by[st])
			parts[#parts + 1] = format(L["Marked %s: %s"], STATUS[st] or tostring(st), concat(by[st], ", "))
		end
		return concat(parts, ". ") .. "."
	elseif k == "guest-joined-guild" then
		return format(L["%s joined the guild and keeps their Positions."], e.name or pname(G, e.pid))
	elseif k == "lc-mark" then
		return format(e.on and L["%s is LC now."] or L["%s is no longer LC."], itemName(e.item) or "?")
	elseif k == "loot-rule" then
		local name = itemName(e.item) or "?"
		if e.mode == "always" then return format(L["%s always joins the loot queue now."], name) end
		if e.mode == "never" then return format(L["%s never joins the loot queue now."], name) end
		return format(L["%s goes by the lowest quality for the loot queue again."], name)
	elseif k == "setting" then
		if e.reset then
			local parts = C.ResetParts(e)
			return L["The guild's settings reset to the defaults."] .. (parts ~= "" and (" " .. parts .. ".") or "")
		end
		if e.key == "usual" then
			-- entries from before 0.5.1 name the item by its ID alone
			local v = type(e.val) == "table" and e.val or {}
			local name = itemName({ id = v.item, name = type(v.name) == "string" and v.name or C.NameOfItem and C.NameOfItem(v.item) }) or "?"
			if type(v.list) ~= "string" or v.list == "" then return format(L["%s goes to its usual List again."], name) end
			return format(L["%s goes to the %s List from now on."], name, v.list)
		end
		if e.key == "kind" then return C.KindLine(e.val) end
		return C.SettingLine(G, e.key, e.val, e.was)
	elseif k == "import" then
		return format(L["Imported %s from %s."], C.Entries(e.n), e.from or "?")
	elseif k == "ask" or k == "sign" or k == "ask-close" or k == "start-over" then
		return C.SignOffLine(G, e)
	elseif k == "take-copy" then
		return format(L["Took %s's copy."], e.from or "?")
	elseif k == "raid-team" then
		return teamWords(e)
	elseif k == "raid-team-deleted" then
		return format(L["Raid team %s deleted. Everyone on it keeps their spots."], e.name or "?")
	elseif k == "raid-team-assigned" then
		local set = G.listSets[e.set]
		local sname = set and set.name or "?"
		if e.team then return format(L["%s shows only %s now."], sname, e.name or "?") end
		return format(L["%s shows everyone again."], sname)
	end
	return KIND[k] or k
end

-- Kinds of items (decision 108), as officers read them
C.ITEM_KIND_NAMES = {
	onehand = L["One-hand weapons"], twohand = L["Two-hand weapons"], ranged = L["Ranged weapons"],
	offhand = L["Shields and off-hands"], relic = L["Relics"], head = L["Head"], shoulder = L["Shoulders"],
	chest = L["Chest"], wrist = L["Wrists"], hands = L["Hands"], waist = L["Waist"], legs = L["Legs"], feet = L["Feet"],
	neck = L["Necks"], cloak = L["Cloaks"], ring = L["Rings"], trinket = L["Trinkets"], token = L["Tier tokens"],
}
function C.ItemKindName(kind) return C.ITEM_KIND_NAMES[kind] or tostring(kind) end

-- "Rings, Trinkets and Necks"
function C.AndList(t)
	if #t <= 1 then return t[1] or "" end
	return format(L["%s and %s"], concat(t, ", ", 1, #t - 1), t[#t])
end

-- The Log line when kinds of items go to another List (decision 108): where they go now, and where they went before
function C.KindLine(v)
	v = type(v) == "table" and v or {}
	local names, froms, before, one = {}, {}, {}, nil
	for _, kind in ipairs(type(v.kinds) == "table" and v.kinds or {}) do
		names[#names + 1] = C.ItemKindName(kind)
		local from = type(v.from) == "table" and v.from[kind] or nil
		if from then
			before[#before + 1] = format(L["%s on %s"], C.ItemKindName(kind), tostring(from))
			if one == nil then one = from elseif one ~= from then one = false end
			froms[#froms + 1] = from
		end
	end
	local list = type(v.list) == "string" and v.list ~= "" and v.list or nil
	local s = list and format(L["%s go to the %s List now."], C.AndList(names), list)
		or format(L["%s go back to their usual List."], C.AndList(names))
	if one then return s .. " " .. format(L["Before, they went to %s."], one) end
	if #before > 0 then return s .. " " .. format(L["Before: %s."], concat(before, ", ")) end
	return s
end

-- What a reset puts back: the settings that differed on its officer's copy (was), each with its default
function C.ResetParts(e)
	local vals = type(e.vals) == "table" and e.vals or {}
	local keys = type(e.was) == "table" and next(e.was) ~= nil and e.was or vals
	local parts = {}
	for key in pairs(keys) do
		if not E.NOT_RESET[key] and vals[key] ~= nil then
			local n, w = settingWords(key, vals[key]); parts[#parts + 1] = n .. ": " .. w
		end
	end
	sort(parts)
	-- decision 164: no semicolons
	return concat(parts, ", ")
end

-- How many entries, in words: "1 entry", "12 entries"
function C.Entries(n)
	n = tonumber(n) or 0
	return n == 1 and L["1 entry"] or format(L["%d entries"], n)
end

-- Sign-offs (decision 114), as the Log reads them
local function askWhat(G, a)
	if a.what == "delete-set" then return format(L["delete %s for good"], tostring(a.name or "?"))
	elseif a.what == "import" then return format(L["import %s's string"], tostring(a.from or "?"))
	elseif a.what == "start-over" then return L["erase all Lists and history"]
	elseif a.what == "fresh-start" then return L["trim the Log"]
	elseif a.what == "reset-settings" then return L["reset the guild's settings"]
	elseif a.what == "remove-player" then return format(L["remove %s from %s"], tostring(a.name or "?"), tostring(a.sname or "?")) end
	return tostring(a.what)
end
C.AskWhat = askWhat
-- The same, as what's going on (decision 132): "deleting Old Raid for good", for the tasks list
function C.AskDoing(G, a)
	if a.what == "delete-set" then return format(L["deleting %s for good"], tostring(a.name or "?"))
	elseif a.what == "import" then return format(L["importing %s's string"], tostring(a.from or "?"))
	elseif a.what == "start-over" then return L["erasing all Lists and history"]
	elseif a.what == "fresh-start" then return L["trimming the Log"]
	elseif a.what == "reset-settings" then return L["resetting the guild's settings"]
	elseif a.what == "remove-player" then return format(L["removing %s from %s"], tostring(a.name or "?"), tostring(a.sname or "?")) end
	return tostring(a.what)
end
-- words with a capital first letter, for the start of a line
function C.Cap(s)
	s = tostring(s or "")
	return s:sub(1, 1):upper() .. s:sub(2)
end
local function offSpots(G, a)
	local spots = {}
	for lid, c in pairs(type(a.off) == "table" and a.off or {}) do
		if not gone(G, lid, a.t) then spots[#spots + 1] = listName(G, lid) .. " " .. ordinal(c.from and c.from[a.pid]) end
	end
	sort(spots)
	return #spots > 0 and (" " .. format(L["They were %s."], concat(spots, ", "))) or ""
end
function C.SignOffLine(G, e)
	if e.k == "ask" then
		-- how many it takes is the ask's own, as it was when asked (decision 119)
		local a = G.asks and G.asks[e.id]
		local N = a and E.AskNeed(a) or E.AskNeed(E.STARTS[e.what] and e or { need = E.Need(G) })
		local takes
		if N <= 1 then takes = L["The guild needs one sign-off, so that's done."]
		elseif e.what == "import" then takes = format(L["%d officers need to sign off, and each one pastes the same string."], N)
		else takes = format(L["%d officers need to sign off, including the one who asked."], N) end
		local s
		if e.what == "delete-set" and a and a.test then
			-- a List Set for testing goes on one officer's word (decision 127)
			s = format(L["%s deleted %s for good. It was a List Set for testing, so one officer is enough."], e.rec, tostring(e.name or "?"))
		elseif e.what == "delete-set" then
			s = format(L["%s asked to delete the archived List Set %s for good."], e.rec, tostring(e.name or "?")) .. " " .. takes
		elseif e.what == "start-over" then
			s = format(L["%s asked to erase all Lists and history. This deletes everything in CrownFall for everyone, except the guild's settings and Loot lists."], e.rec) .. " " .. takes
		elseif e.what == "fresh-start" then
			s = format(L["%s asked to trim the Log. Every List Set, List, Position and Player stays, along with the guild's settings, Loot lists and the last year of attendance. The rest of the Log, %s, is deleted for everyone."], e.rec, C.Entries(e.n)) .. " " .. takes
		elseif e.what == "import" then
			s = format(L["%s asked to import %s's string, with %s they didn't have."], e.rec, tostring(e.from or "?"), C.Entries(e.n)) .. " " .. takes
		elseif e.what == "reset-settings" then
			s = format(L["%s asked to reset the guild's settings. Every setting goes back to default, except Who counts as an officer and Sign-offs needed."], e.rec) .. " " .. takes
			local parts = C.ResetParts(e)
			if parts ~= "" then s = s .. " " .. format(L["Back to default: %s."], parts) end
		elseif e.what == "remove-player" then
			s = format(L["%s asked to remove %s from every List in %s."], e.rec, tostring(e.name or "?"), tostring(e.sname or "?")) .. " " .. takes
			if a and a.done == e.id then s = s .. offSpots(G, a) end
			if type(e.note) == "string" and e.note ~= "" then s = s .. " " .. format(L["Reason: %s"], e.note) end
		else
			s = format(L["%s asked for sign-offs."], e.rec)
		end
		return s
	elseif e.k == "sign" then
		local a = G.asks and G.asks[e.ask]
		if not a then return format(L["%s signed off."], e.rec) end
		local N = E.AskNeed(a)
		local i = 0
		for n, s in ipairs(a.signs) do if s.id == e.id then i = n end end
		if a.done == e.id and a.what == "delete-set" then
			return format(L["%s signed off, so %s is deleted for good (%d of %d)."], e.rec, tostring(a.name or "?"), i, N)
		elseif a.done == e.id and a.what == "import" then
			return format(L["%s signed off, so %s's string joins the Log (%d of %d)."], e.rec, tostring(a.from or "?"), i, N)
		elseif a.done == e.id and a.what == "reset-settings" then
			return format(L["%s signed off, so the guild's settings are back to default (%d of %d)."], e.rec, i, N)
		elseif a.done == e.id and a.what == "remove-player" then
			return format(L["%s signed off, so %s is removed from every List in %s (%d of %d)."], e.rec, tostring(a.name or "?"), tostring(a.sname or "?"), i, N) .. offSpots(G, a)
		end
		-- decision 164: in the tasks list's words
		if i == 0 then return format(L["%s signed off on %s."], e.rec, C.AskDoing(G, a)) end
		return format(L["%s signed off on %s (%d of %d)."], e.rec, C.AskDoing(G, a), i, N)
	elseif e.k == "ask-close" then
		local a = G.asks and G.asks[e.ask] or { what = e.what, name = e.name }
		return format(L["%s canceled the request to %s."], e.rec, askWhat(G, a))
	end
	local names = {}
	for _, s in ipairs(E.StartSigners(e)) do names[#names + 1] = s.rec end
	if e.mode == "keep" then
		return format(L["CrownFall trimmed the Log, signed off by %s. Every List Set, List, Position and Player stays, along with the guild's settings, Loot lists and the last year of attendance. The Log before this was deleted for everyone. Only a backup string still has it."], C.AndList(names))
	end
	return format(L["CrownFall erased all Lists and history, signed off by %s. The guild's settings and Loot lists stay. Everything before this was deleted for everyone."], C.AndList(names))
end

-- What a pasted string would add, for the officer about to ask or sign off (decision 114: "paste + summary and confirm")
function C.ImportSummary(G, log, offset)
	local new, by, kinds, sets, lo, hi, old = 0, {}, {}, {}, nil, nil, 0
	local start, over = E.StartOf(G), nil
	for _, e in ipairs(type(log) == "table" and log or {}) do
		if type(e) == "table" and not (G.byId and G.byId[e.id]) then
			if start and E.Before(e, start) then old = old + 1
			else
				new = new + 1
				by[tostring(e.rec)] = (by[tostring(e.rec)] or 0) + 1
				local k = KIND[e.k] or tostring(e.k)
				kinds[k] = (kinds[k] or 0) + 1
				if e.k == "start-over" and type(e.t) == "number" and (not over or e.t > over.t) then over = e end
				if e.k == "create-set" and type(e.set) == "table" then sets[#sets + 1] = tostring(e.set.name) end
				if type(e.t) == "number" then lo = math.min(lo or e.t, e.t); hi = math.max(hi or e.t, e.t) end
			end
		end
	end
	local lines = { format(L["It has %s, with %d new to you."], C.Entries(#(log or {})), new) }
	-- decision 197: an erase or a trim in it takes everything of this guild's from before it, so that's said first, on
	-- its own, and never folded into "2 more"
	local careful = false
	for _, e in ipairs(over and G.log or {}) do if e.t < over.t then careful = true; break end end
	if careful then
		local names = {}
		for _, x in ipairs(E.StartSigners(over)) do names[#names + 1] = tostring(x.rec) end
		table.insert(lines, 1, format(over.mode == "keep" and L["Careful: this string includes a trim of the Log from %s, signed off by %s. Importing it replaces your Lists with the ones in the string, and deletes everything in the Log from before then for everyone."]
			or L["Careful: this string includes an erase of all Lists and history from %s, signed off by %s. Importing it replaces your Lists with the ones in the string, and deletes everything in the Log from before then for everyone."],
			C.NightName(over.t, offset), C.AndList(names)) .. "\n")
	end
	if lo then lines[#lines + 1] = format(L["From %s to %s."], C.NightName(lo, offset), C.NightName(hi, offset)) end
	local function top(t, max)
		local list = {}
		for k, n in pairs(t) do list[#list + 1] = { k = k, n = n } end
		sort(list, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.k < b.k end)
		local out = {}
		for i = 1, math.min(#list, max) do out[i] = format("%s (%d)", list[i].k, list[i].n) end
		if #list > max then out[#out + 1] = format(L["%d more"], #list - max) end
		return concat(out, ", ")
	end
	if new > 0 then
		lines[#lines + 1] = format(L["Recorded by: %s."], top(by, 5))
		lines[#lines + 1] = format(L["What: %s."], top(kinds, 6))
	end
	if #sets > 0 then sort(sets); lines[#lines + 1] = format(L["New List Sets: %s."], concat(sets, ", ")) end
	if old == 1 then lines[#lines + 1] = L["1 is from before your guild erased all Lists and history, or trimmed the Log, and is left out."]
	elseif old > 1 then lines[#lines + 1] = format(L["%d are from before your guild erased all Lists and history, or trimmed the Log, and are left out."], old) end
	return concat(lines, "\n"), new, careful
end

-- Why an entry in the Log was set aside, as every copy works it out from the Log (self-audit A3, A7, A8)
local function notAppliedWords(G, a, e)
	local by = a.by and G.byId[a.by]
	local why = a.why
	if why == "gm-only" then
		return L["Not applied: once Who counts as an officer is set, only the guild master changes it."]
	elseif why == "gm-signoffs" then
		return L["Not applied: only the guild master changes Sign-offs needed."]
	elseif why == "needs-signoffs" then
		return L["Not applied: it was made on an older CrownFall without sign-offs. Ask again from CrownFall 0.1.0-beta8 or later."]
	elseif why == "not-guest" then
		return L["Not applied: they weren't a Guest by then, so they keep their Positions."]
	elseif why == "later" and by then
		return format(L["Not applied: in between, %s changed the same Players or item. Undo their change first."], by.rec or "?")
	elseif why == "undone" and by then
		return format(L["Not applied: %s had already undone it."], by.rec or "?")
	elseif why == "copied" and by then
		return format(L["Not applied: List Set %s was copied from these Lists after it, and undoing it would change the copy too."], type(by.set) == "table" and by.set.name or "?")
	elseif why == "used-later" and by then
		local set = by.k == "create-set" and type(by.set) == "table" and by.set.name or (G.listSets[by.set] and G.listSets[by.set].name) or "?"
		return format(L["Not applied: the Player it rolled in was added to %s after it, and undoing it would remove them there too."], set)
	elseif why == "kind" then
		return L["Not applied: that kind of entry can't be undone."]
	elseif why == "no-ask" or why == "closed" or why == "done" or why == "expired" then
		return L["Not applied: the request was already closed, finished or more than a week old."]
	elseif why == "signed" then
		return L["Not applied: that officer had signed off already. Each sign-off is a different officer."]
	elseif why == "moot" then
		return L["Not applied: there was nothing left to sign off on."]
	elseif why == "asked" then
		return L["Not applied: another officer had already asked for the same thing."]
	elseif why == "not-asker" then
		return L["Not applied: only the officer who asked can cancel it."]
	elseif why == "different" then
		return L["Not applied: that officer pasted a different string."]
	elseif why == "gm-ask" then
		return e and e.what == "fresh-start" and L["Not applied: only the guild master can ask to trim the Log."]
			or L["Not applied: only the guild master can ask to erase all Lists and history."]
	elseif why == "start-over-bad" then
		return L["Not applied: it needs a request from the guild master and enough sign-offs."]
	elseif why == "after-raid" then
		return L["Not applied: a Raid on this List Set had already started. You can only shuffle Lists before the first Raid."]
	elseif why == "set-in-use" then
		return L["Not applied: a Raid was running on this List Set."]
	elseif why == "last-list" then
		return L["Not applied: it was the List Set's last List by then."]
	elseif why == "team-deleted" then
		return L["Not applied: that raid team had been deleted by then."]
	elseif why == "name-taken" then
		return L["Not applied: another List had that name by then."]
	end
	return L["Not applied: the entry it undoes isn't in your Log."]
end

function C.Describe(G, e)
	-- an entry with a field it can't read: the page it's on still opens (decision 197)
	local ok, s = pcall(describe, G, e)
	if not ok or type(s) ~= "string" then s = format(L["%s. The rest of it can't be read."], KIND[e.k] or tostring(e.k)) end
	local a = G.notApplied and e.id and G.notApplied[e.id]
	if a then s = s .. " " .. notAppliedWords(G, a, e) end
	return s
end

-- The call's answers in one line, as the Log keeps it (decision 73). needs: from E.Needs, so each Need says where they
-- stood on the List just before the Award (decision 182)
function C.AnswersLine(G, answers, needs)
	if type(answers) ~= "table" or #answers == 0 then return nil end
	local need, passed, auto, none, nocf = {}, {}, {}, {}, {}
	local pos = {}
	for _, row in ipairs(type(needs) == "table" and needs.rows or {}) do if row.pid and row.pos then pos[row.pid] = row.pos end end
	for _, a in ipairs(answers) do
		local n = pname(G, a.p)
		if a.a == "N" then
			local extra = {}
			if pos[a.p] then extra[#extra + 1] = ordinal(pos[a.p]) end
			if a.r then extra[#extra + 1] = format(L["would replace %s"], tostring(a.rname or a.r)) end
			if a.chat then extra[#extra + 1] = L["in raid chat"] end
			need[#need + 1] = #extra > 0 and (n .. " (" .. concat(extra, ", ") .. ")") or n
		elseif a.a == "P" then passed[#passed + 1] = a.changed and (n .. " " .. L["(changed from Need)"]) or n
		elseif a.a == "auto" then auto[#auto + 1] = n
		elseif a.a == "nocf" then nocf[#nocf + 1] = n
		else none[#none + 1] = n end
	end
	local parts = {}
	local function add(label, t) if #t > 0 then sort(t); parts[#parts + 1] = label .. ": " .. concat(t, ", ") end end
	add(L["Need"], need)
	add(L["Passed"], passed)
	add(L["Passed automatically"], auto)
	add(L["No CrownFall"], nocf)
	add(L["Didn't answer"], none)
	return concat(parts, ". ") .. "."
end

-- The Worth a look reasons in words, one line each (decision 168). marks: from E.Marks. Up to 3 names, then "and N more".
local function markNames(G, who)
	local t = {}
	for _, n in ipairs(who or {}) do
		t[#t + 1] = n.pid and G.players[n.pid] and E.PlayerName(G, n.pid) or E.Display(n.name) or tostring(n.name or n.pid or "?")
	end
	if #t > 3 then return format(L["%s and %d more"], concat(t, ", ", 1, 3), #t - 3) end
	return C.AndList(t)
end

function C.MarkWords(G, marks)
	local out = {}
	for _, m in ipairs(marks or {}) do
		local s
		if m.k == "higher" then
			s = format(L["Higher on the %s List, %s said Need."], listName(G, m.list), markNames(G, m.who))
			if type(m.note) == "string" and m.note ~= "" then s = s .. " " .. format(L["Reason: %s"], m.note) end
		elseif m.k == "not-bidder" then s = format(L["%s didn't say Need for this item."], markNames(G, m.who))
		elseif m.k == "no-list" then s = format(L["%s said Need, but this went out without the List."], markNames(G, m.who))
		elseif m.k == "own-up" then s = format(L["%s moved their own place up."], tostring(m.rec or "?"))
		elseif m.k == "own-took-back" then s = format(L["%s took back an Award they won."], tostring(m.rec or "?"))
		elseif m.k == "up" then s = format(L["Moved up by hand, with the reason \"%s\"."], tostring(m.note or ""))
		elseif m.k == "late-ended" then s = L["Taken back after the Raid ended."]
		elseif m.k == "late-award" then s = format(L["Taken back after a later Award on the %s List."], listName(G, m.list))
		elseif m.k == "spots" then
			s = format(m.moved and L["%s had their own spots on the Lists. One officer's link moved them to the main."]
				or L["%s had their own spots on the Lists. One officer's link removed them."], markNames(G, m.who))
		elseif m.k == "reset" then s = format(L["Reset after %s said Need."], markNames(G, m.who)) end
		if s then out[#out + 1] = s end
	end
	return out
end

-- ---------------------------------------------------------------- text for Discord (decisions 43 and 44)

-- hidden: who the window hides, so the text has the same people with the same numbers (decision 220). nameOf(pid): the
-- name it shows them by, an alt's when that's who is on the team or here.
function C.ListText(G, lid, hidden, nameOf)
	local l = G.lists[lid]
	if not l then return "" end
	local set = G.listSets[l.set]
	local out = { format(L["%s List (%s)"], l.name, set and set.name or "?") }
	for i, pid in ipairs(l.order) do
		if not (hidden and hidden[pid]) then
			out[#out + 1] = format("%d. %s", i, nameOf and nameOf(pid) or E.PlayerName(G, pid))
		end
	end
	return concat(out, "\n")
end

-- A night's summary: each Award with Discord's time tags, so each reader sees their own time
function C.NightSummary(G, entries, title)
	local out = { "**" .. title .. "**" }
	for _, e in ipairs(entries) do
		if (e.k == "award" or e.k == "award-no-suicide") and not G.undone[e.id] then
			out[#out + 1] = format("<t:%d:t> %s", e.t, C.Describe(G, e))
		elseif e.k == "raid-start" or e.k == "raid-end" or e.k == "raid-take-over" then
			out[#out + 1] = format("<t:%d:t> %s", e.t, (e.rec or "") .. ": " .. C.Describe(G, e))
		end
	end
	return concat(out, "\n")
end

-- ---------------------------------------------------------------- name lists (one per line, top first)

function C.ParseNames(text)
	local names, bad = {}, {}
	for line in (tostring(text or "") .. "\n"):gmatch("(.-)\r?\n") do
		local s = line:gsub("^%s*%d+[%.%)]%s*", ""):match("^%s*(.-)%s*$")
		if s ~= "" then
			if s:find("[%d%p]") and not s:find("^[%a%s%-']+$") then bad[#bad + 1] = s
			else names[#names + 1] = E.Display(s) end
		end
	end
	return names, bad
end

-- ---------------------------------------------------------------- guild notes (decision 95)

-- Words in a guild note that aren't names
local NOTE_SKIP = {}
for w in ("a an and the of is my to for on or with s alt alts main mains char chars toon toons character characters bank "
	.. "tank heals healer dps raider raids raiding officer member guest new old spec offspec"):gmatch("%S+") do NOTE_SKIP[w] = true end

-- Whose alt a guild note says this character is. The note must say "alt" or "main" and name exactly one id other than
-- self; find(text) gives the id for a full name, or for a first name only one has. A suggestion only: an officer confirms.
function C.NoteMain(note, find, self)
	if type(note) ~= "string" or note == "" or type(find) ~= "function" then return nil end
	local words, said = {}, false
	for w in note:gmatch("[^%s%p%d]+") do
		local lw = w:lower()
		if lw == "alt" or lw == "alts" or lw == "main" then said = true end
		words[#words + 1] = { w = w, skip = NOTE_SKIP[lw] }
	end
	if not said then return nil end
	local ids, n = {}, 0
	local function try(text)
		local id = find(text)
		if id ~= nil and id ~= self and not ids[id] then ids[id] = true; n = n + 1 end
		return id ~= nil
	end
	local i = 1
	while i <= #words do
		local a, b = words[i], words[i + 1]
		if a.skip then i = i + 1
		elseif b and not b.skip and try(a.w .. " " .. b.w) then i = i + 2
		else try(a.w); i = i + 1 end
	end
	if n ~= 1 then return nil end
	return (next(ids))
end

-- ---------------------------------------------------------------- readable rows for a spreadsheet (decision 92)

local function cell(v)
	if v == nil then return "" end
	return (tostring(v):gsub("[\t\r\n]+", " "))
end
local function row(t)
	local r = {}
	for i = 1, #t do r[i] = cell(t[i]) end
	return concat(r, "\t")
end
C.Row = row

local function entryList(G, e)
	if e.list then return listName(G, e.list) end
	if e.ch then
		local n = {}
		for lid in pairs(e.ch) do n[#n + 1] = listName(G, lid) end
		sort(n)
		return concat(n, ", ")
	end
	return ""
end

local function movedWords(G, e, spots)
	if not e.ch then return "" end
	local parts = {}
	for lid, c in pairs(e.ch) do
		local before, after = {}, {}
		for i, pid in ipairs(c.b or {}) do before[pid] = i end
		for i, pid in ipairs(c.a or {}) do after[pid] = i end
		local names = {}
		local at = spots and spots[lid] or {}
		for _, pid in ipairs(c.a or {}) do
			if before[pid] ~= after[pid] or not before[pid] then
				local p = at[pid]
				if p and p[1] and p[2] then names[#names + 1] = format(L["%s %s to %s"], pname(G, pid), ordinal(p[1]), ordinal(p[2]))
				elseif p and p[2] then names[#names + 1] = format(L["%s in at %s"], pname(G, pid), ordinal(p[2]))
				else names[#names + 1] = pname(G, pid) end
			end
		end
		for _, pid in ipairs(c.b or {}) do if not after[pid] then names[#names + 1] = pname(G, pid) .. " (" .. L["off"] .. ")" end end
		if #names > 0 then parts[#parts + 1] = listName(G, lid) .. ": " .. concat(names, ", ") end
	end
	sort(parts)
	return concat(parts, "; ")
end

-- opts = { what = "log" | "positions" | "attendance", night = "YYYY-MM-DD" or nil, month = "YYYY-MM" or nil,
-- offset = realm offset }
function C.Readable(G, opts)
	opts = opts or {}
	local off = opts.offset or 0
	local out = {}
	local what = opts.what or "log"
	if what == "log" then
		out[1] = row({ L["Date"], L["Realm time"], L["Night"], L["Loot Master"], L["Kind"], L["What happened"], L["Item"], L["List"],
			L["Moved"], L["Bidders"], L["Given to"], L["Note"], L["Answers"], L["Recorded by"], L["Undone"] })
		-- replay the Log once, to say each moved Player's Positions before and after each entry. One pass, as the Log
		-- reads now: an undone entry moved nobody, so it names the Players without Positions (an Undo used to replay
		-- the whole Log again here, minutes at a few years' data: the scale profiling)
		local replay = E.NewGuild()
		replay.anchor = G.anchor
		for i, e in ipairs(G.log) do replay.log[i] = E.Copy(e) end
		local spotsOf = {}
		E.Rebuild(replay, nil, function(R, e, applied)
			if not e.ch or R.undone[e.id] then return end
			if not applied then
				local spots = {}
				for lid, c in pairs(e.ch) do
					spots[lid] = {}
					local l = R.lists[lid]
					for _, pid in ipairs(c.a or {}) do spots[lid][pid] = { l and E.IndexOf(l.order, pid) or nil } end
					for _, pid in ipairs(c.b or {}) do spots[lid][pid] = spots[lid][pid] or { l and E.IndexOf(l.order, pid) or nil } end
				end
				spotsOf[e.id] = spots
			else
				for lid, t in pairs(spotsOf[e.id] or {}) do
					local l = R.lists[lid]
					for pid, p in pairs(t) do p[2] = l and E.IndexOf(l.order, pid) or nil end
				end
			end
		end)
		for _, e in ipairs(G.log) do
			local spots = spotsOf[e.id]
			local night = C.NightKey(e.t, off)
			if (not opts.night or opts.night == night) and (not opts.month or night:sub(1, 7) == opts.month) then
				local r = e.raid and G.raids[e.raid]
				local bidders = {}
				for _, pid in ipairs(e.bidders or {}) do bidders[#bidders + 1] = pname(G, pid) end
				out[#out + 1] = row({ C.ISODate(e.t, off), C.Time24(e.t, off), night, r and r.lm or "", C.KindOf(e),
					C.Describe(G, e), itemName(e.item) or "", entryList(G, e), movedWords(G, e, spots), concat(bidders, ", "),
					e.to and pname(G, e.to) or "", e.note or "", C.AnswersLine(G, e.answers or e.cleared, G.needs and G.needs[e.id]) or "", e.rec or "",
					G.undone[e.id] and L["yes"] or "" })
			end
		end
	elseif what == "positions" then
		local sets = E.SetsInOrder(G, false)
		for _, set in ipairs(sets) do
			local lists = E.SetLists(G, set.id)
			local head = { L["List Set"], L["Player"], L["Class"], L["Alts"] }
			for _, l in ipairs(lists) do head[#head + 1] = l.name end
			head[#head + 1] = L["Guest"]
			head[#head + 1] = L["Missed weeks"]
			head[#head + 1] = L["Note"]
			if #out > 0 then out[#out + 1] = "" end
			out[#out + 1] = row(head)
			local first = lists[1]
			local order = first and first.order or {}
			for _, pid in ipairs(order) do
				local alts = {}
				for _, c in ipairs(E.Alts(G, pid)) do alts[#alts + 1] = c.name end
				local r = { set.name, E.PlayerName(G, pid), E.PlayerClass(G, pid) or "", concat(alts, ", ") }
				for _, l in ipairs(lists) do r[#r + 1] = E.IndexOf(l.order, pid) or "" end
				local pl = G.players[pid]
				r[#r + 1] = pl and pl.guest and L["yes"] or ""
				r[#r + 1] = opts.curWeek and E.Missed(G, set.id, pid, opts.curWeek) or ""
				r[#r + 1] = pl and pl.note or ""
				out[#out + 1] = row(r)
			end
		end
	elseif what == "attendance" then
		out[1] = row({ L["Date"], L["Realm time"], L["Night"], L["List Set"], L["Raid instance"], L["Loot Master"], L["Player"], L["Status"], L["Guest"], L["Missed weeks"], L["Ended"] })
		local raids = {}
		for _, r in pairs(G.raids) do raids[#raids + 1] = r end
		sort(raids, function(a, b) return a.start < b.start end)
		for _, r in ipairs(raids) do
			local night = C.NightKey(r.start, off)
			if not opts.night or opts.night == night then
				local set = G.listSets[r.set]
				local pids = {}
				for pid in pairs(r.status) do pids[#pids + 1] = pid end
				sort(pids, function(a, b) return E.PlayerName(G, a) < E.PlayerName(G, b) end)
				for _, pid in ipairs(pids) do
					local st = r.status[pid]
					local ever = r.ever[pid]
					local word = STATUS[st] or st
					if st == "A" and ever then word = word .. " (" .. format(L["was %s"], STATUS[ever] or ever) .. ")" end
					out[#out + 1] = row({ C.ISODate(r.start, off), C.Time24(r.start, off), night, set and set.name or "",
						r.inst and r.inst.name or "", r.lm or "", E.PlayerName(G, pid), word,
						G.players[pid] and G.players[pid].guest and L["yes"] or "",
						G.anchor and E.Missed(G, r.set, pid, E.Week(r.start, G.anchor)) or "",
						r.ended and (C.ISODate(r.ended, off) .. " " .. C.Time24(r.ended, off) .. (r.how == "auto" and (" " .. L["(automatically)"]) or "")) or "" })
				end
			end
		end
	end
	return concat(out, "\n")
end

-- The nights in the Log, newest first: { key = "YYYY-MM-DD", t = first entry's time }
function C.Nights(G, offset)
	local seen, r = {}, {}
	for _, e in ipairs(G.log) do
		local k = C.NightKey(e.t, offset)
		if not seen[k] then seen[k] = { key = k, t = e.t, n = 0 }; r[#r + 1] = seen[k] end
		seen[k].n = seen[k].n + 1
	end
	sort(r, function(a, b) return a.key > b.key end)
	return r
end

ns.loaded = ns.loaded or {}
ns.loaded.Codec = true
return C
