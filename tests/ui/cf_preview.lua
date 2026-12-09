-- A picture of the mock client's frames: works out where each shown frame, texture and text sits from its anchors,
-- the way the game lays them out, and writes it as an HTML page (tools/preview.py screenshots it). For checking the
-- look against the window mockup before the game sees it. A sketch of the game's drawing, not the game: fonts, text
-- widths and pixel snapping differ a little.
local M = require("cf_mock")
local P = {}

local SW, SH = 1920, 1080
local FR = {
	TOPLEFT = { 0, 1 }, TOP = { 0.5, 1 }, TOPRIGHT = { 1, 1 }, LEFT = { 0, 0.5 }, CENTER = { 0.5, 0.5 },
	RIGHT = { 1, 0.5 }, BOTTOMLEFT = { 0, 0 }, BOTTOM = { 0.5, 0 }, BOTTOMRIGHT = { 1, 0 },
}
local LAYER = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4, HIGHLIGHT = 5 }
local STRATA = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }

local rects
local function parse(o, a)
	local point, rel, rp, x, y = a[1], nil, nil, 0, 0
	if type(a[2]) == "number" then rel, rp, x, y = o.parent, point, a[2], a[3]
	elseif a[2] == nil then
		if type(a[3]) == "string" then rel, rp, x, y = o.parent, a[3], a[4], a[5] else rel, rp, x, y = o.parent, point, a[3], a[4] end
	else
		rel = a[2]
		if type(rel) == "string" then rel = _G[rel] end
		if type(a[3]) == "string" then rp, x, y = a[3], a[4], a[5] else rp, x, y = point, a[3], a[4] end
	end
	return point, rel or o.parent, rp or point, x or 0, y or 0
end

local function isText(o) return o.kind == "FontString" end
local function size(o, wFixed)
	if isText(o) then
		local w = wFixed or ((o.w and o.w > 0) and o.w) or o:GetStringWidth()
		local saved = o.w
		o.w = w
		local h = (o.h and o.h > 0 and o.h) or o:GetStringHeight()
		o.w = saved
		return w, h
	end
	return o.w or 0, o.h or 0
end

local function rect(o)
	if rects[o] ~= nil then return rects[o] or nil end
	rects[o] = false
	local r
	if o == UIParent then
		r = { l = 0, b = 0, r = SW, t = SH }
	elseif #(o.points or {}) == 0 then
		local p = o.parent
		if p and p.child == o then
			local pr = rect(p)
			if pr then
				local w, h = size(o)
				local top = pr.t + (p.scroll or 0)
				r = { l = pr.l, t = top, r = pr.l + w, b = top - h }
			end
		end
	else
		local L, R, CX, T, B, CY
		for _, a in ipairs(o.points) do
			local point, rel, rp, x, y = parse(o, a)
			local rr = rel and rect(rel)
			if rr and FR[rp] and FR[point] then
				local f, g = FR[rp], FR[point]
				local px = rr.l + (rr.r - rr.l) * f[1] + x
				local py = rr.b + (rr.t - rr.b) * f[2] + y
				if g[1] == 0 then L = px elseif g[1] == 1 then R = px else CX = px end
				if g[2] == 1 then T = py elseif g[2] == 0 then B = py else CY = py end
			end
		end
		local w = (L and R) and (R - L) or nil
		local _, _ = 0, 0
		local ww, hh = size(o, w)
		w = w or ww
		if not L then L = R and (R - w) or (CX and (CX - w / 2)) end
		if L and not R then R = L + w end
		local h = (T and B) and (T - B) or hh
		if not T then T = B and (B + h) or (CY and (CY + h / 2)) end
		if T and not B then B = T - h end
		if L and T then r = { l = L, r = R, t = T, b = B } end
	end
	rects[o] = r or false
	return r
end

local function css(c, a)
	if not c then return "transparent" end
	return string.format("rgba(%d,%d,%d,%.3f)", (c[1] or 0) * 255, (c[2] or 0) * 255, (c[3] or 0) * 255, a or c[4] or 1)
end
local function esc(s) return (tostring(s):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")) end
-- |cffRRGGBB...|r to spans, |T...|t dropped
local function markup(s)
	s = esc(s):gsub("|T.-|t", ""):gsub("|n", "\n"):gsub("|H.-|h(.-)|h", "%1")
	local out, open = {}, 0
	local i = 1
	while i <= #s do
		local c = s:sub(i, i + 1)
		if c == "|c" then
			local hex = s:sub(i + 4, i + 9)
			out[#out + 1] = '<span style="color:#' .. hex .. '">'
			open = open + 1
			i = i + 10
		elseif c == "|r" then
			if open > 0 then out[#out + 1] = "</span>"; open = open - 1 end
			i = i + 2
		elseif c == "||" then out[#out + 1] = "|"; i = i + 2
		else out[#out + 1] = s:sub(i, i); i = i + 1 end
	end
	for _ = 1, open do out[#out + 1] = "</span>" end
	return (table.concat(out):gsub("\n", "<br>"))
end

local function fontCSS(o)
	local size, file = M.FontOf(o)
	file = file or ""
	local fam = "Georgia, serif"
	local weight = 400
	if file:find("Marcellus") then fam = "Marcellus, Georgia, serif"
	elseif file:find("RobotoCondensed%-Bold") then fam = "'Roboto Condensed', sans-serif"; weight = 700
	elseif file:find("RobotoCondensed") then fam = "'Roboto Condensed', sans-serif"
	elseif file:find("ARIALN") then fam = "'Arial Narrow', 'Roboto Condensed', sans-serif" end
	return string.format("font-family:%s;font-size:%.1fpx;font-weight:%d;line-height:%.2fpx", fam, size, weight, size * 1.25)
end
local function textColor(o)
	if o.textColor then return css(o.textColor) end
	local f = o.font
	if type(f) == "string" then f = _G[f] end
	if type(f) == "table" and f.color then return css(f.color) end
	return "rgb(240,240,243)"
end

local function media(path)
	if type(path) ~= "string" then return nil end
	local name = path:match("Interface\\AddOns\\CrownFall\\Media\\(.-)%.tga$")
	if name then return "media/" .. name:gsub("\\", "/") .. ".png" end
	return nil
end

local function visible(o) return o.shown ~= false end

local out
local function emit(s) out[#out + 1] = s end

local function box(r, pr)
	return string.format("left:%.1fpx;top:%.1fpx;width:%.1fpx;height:%.1fpx", r.l - pr.l, pr.t - r.t, math.max(0, r.r - r.l), math.max(0, r.t - r.b))
end

local function shapeCSS(s, r)
	local rad = s.r or 0
	local radius = s.top and string.format("%.1fpx %.1fpx 0 0", rad, rad) or string.format("%.1fpx", rad)
	local fill, edge = s.fill or { 0, 0, 0, 0 }, s.edge or s.fill or { 0, 0, 0, 0 }
	local _ = r
	return string.format("background:%s;border:1px solid %s;border-radius:%s;box-sizing:border-box", css(fill), css(edge), radius)
end

local function region(o, fr, owner)
	if not visible(o) or o.cfPiece then return end
	if o.layer == "HIGHLIGHT" then return end
	if owner.checkedTex == o and not owner.checked then return end
	local r = rect(o)
	if not r then return end
	local pos = box(r, fr)
	if o.cfShape and o.cfShape.shown ~= false then
		emit('<div style="position:absolute;' .. pos .. ';' .. shapeCSS(o.cfShape, r) .. '"></div>')
		return
	end
	if isText(o) then
		if not o.text or o.text == "" then return end
		local wrap = (o.w and o.w > 0 and o.wordWrap ~= false) and "normal" or "nowrap"
		local clip = (o.w and o.w > 0 and o.wordWrap == false) and ";overflow:hidden;text-overflow:ellipsis" or ""
		local j = (o.justify or "LEFT"):lower()
		local v = o.justifyV == "MIDDLE" and "center" or o.justifyV == "BOTTOM" and "flex-end" or nil
		local align = (j == "center" and "center" or j == "right" and "right" or "left")
		local inner = markup(o.text)
		if v then
			inner = '<div style="display:flex;height:100%;align-items:' .. v .. ';justify-content:'
				.. (align == "left" and "flex-start" or align == "right" and "flex-end" or "center") .. '"><span>' .. inner .. '</span></div>'
		end
		emit('<div style="position:absolute;' .. pos .. ';' .. fontCSS(o) .. ';color:' .. textColor(o)
			.. ';white-space:' .. wrap .. ';text-align:' .. align .. (clip ~= "" and clip or ';overflow:visible') .. '">' .. inner .. '</div>')
		return
	end
	local alpha = o.alpha and string.format(";opacity:%.2f", o.alpha) or ""
	local tex = o.texture
	local m = media(tex)
	local c = o.color
	if m then
		local white = not c or (c[1] >= 0.99 and c[2] >= 0.99 and c[3] >= 0.99)
		if white and not o.gradient and (not m:find("ui%-") or m:find("ui%-checked")) then
			emit('<img src="' .. m .. '" style="position:absolute;' .. pos .. alpha .. '">')
		else
			local bg = css(c or { 1, 1, 1 })
			-- the game's shading across a texture: VERTICAL runs from min at the bottom to max at the top
			local gr = o.gradient
			if gr and gr.orient == "VERTICAL" then bg = "linear-gradient(to top," .. css(gr.min) .. "," .. css(gr.max) .. ")" end
			emit('<div style="position:absolute;' .. pos .. ';background:' .. bg .. ';-webkit-mask:url(' .. m
				.. ') center/100% 100% no-repeat;mask:url(' .. m .. ') center/100% 100% no-repeat' .. alpha .. '"></div>')
		end
	elseif type(tex) == "number" or (type(tex) == "string" and tex:find("^Interface\\Icons")) then
		emit('<div style="position:absolute;' .. pos .. ';background:radial-gradient(circle at 35% 30%,#7a6a52,#2a2118 75%)' .. alpha .. '"></div>')
	elseif (tex == nil or tex == "Interface\\Buttons\\WHITE8X8") and c then
		emit('<div style="position:absolute;' .. pos .. ';background:' .. css(c) .. alpha .. '"></div>')
	end
end

local function frame(o, pr)
	if not visible(o) then return end
	local r = rect(o)
	if not r then return end
	local style = "position:absolute;" .. box(r, pr)
	if o.alpha and o.alpha < 1 then style = style .. string.format(";opacity:%.2f", o.alpha) end
	if o.kind == "ScrollFrame" then style = style .. ";overflow:hidden" end
	if o.backdrop and o.bg then
		local e = o.backdrop.edgeSize or 0
		style = style .. ";background:" .. css(o.bg) .. ";box-sizing:border-box"
		if e > 0 and o.edge then style = style .. string.format(";border:%dpx solid %s", e, css(o.edge)) end
	end
	if o.cfShape and o.cfShape.shown ~= false then style = style .. ";" .. shapeCSS(o.cfShape, r) end
	emit('<div style="' .. style .. '">')
	local inner = r
	if o.backdrop and o.bg and (o.backdrop.edgeSize or 0) > 0 then
		local e = o.backdrop.edgeSize
		inner = { l = r.l + e, t = r.t - e, r = r.r - e, b = r.b + e }
	elseif o.cfShape and o.cfShape.shown ~= false then
		inner = { l = r.l + 1, t = r.t - 1, r = r.r - 1, b = r.b + 1 }
	end
	-- an edit box's text
	if o.kind == "EditBox" and o.text and o.text ~= "" and not o.multi then
		emit('<div style="position:absolute;left:8px;top:0;bottom:0;right:8px;display:flex;align-items:center;white-space:nowrap;overflow:hidden;'
			.. fontCSS({ font = o.font }) .. ';color:rgb(240,240,243)">' .. markup(o.text) .. '</div>')
	end
	local regs = {}
	for i, g in ipairs(o.regions or {}) do regs[#regs + 1] = { g = g, i = i } end
	table.sort(regs, function(a, b)
		local la, lb = LAYER[a.g.layer or "ARTWORK"] or 3, LAYER[b.g.layer or "ARTWORK"] or 3
		if a.g.kind == "FontString" and not a.g.layer then la = 4 end
		if b.g.kind == "FontString" and not b.g.layer then lb = 4 end
		if la ~= lb then return la < lb end
		if (a.g.sub or 0) ~= (b.g.sub or 0) then return (a.g.sub or 0) < (b.g.sub or 0) end
		return a.i < b.i
	end)
	for _, x in ipairs(regs) do region(x.g, inner, o) end
	local kids = {}
	for i, c in ipairs(o.children or {}) do kids[#kids + 1] = { c = c, i = i } end
	if o.child then
		local dup = false
		for _, k in ipairs(kids) do if k.c == o.child then dup = true end end
		if not dup then kids[#kids + 1] = { c = o.child, i = 1e6 } end
	end
	table.sort(kids, function(a, b)
		local sa, sb = STRATA[a.c.strata or "MEDIUM"] or 3, STRATA[b.c.strata or "MEDIUM"] or 3
		if o ~= UIParent then sa, sb = 0, 0 end
		if sa ~= sb then return sa < sb end
		if (a.c.level or 0) ~= (b.c.level or 0) then return (a.c.level or 0) < (b.c.level or 0) end
		return a.i < b.i
	end)
	for _, k in ipairs(kids) do frame(k.c, inner) end
	emit("</div>")
end

-- Writes path: the frames under opts.root (default UIParent) on a dark game-like screen. opts.fonts is the folder
-- of the font files (a file:// URL or path). Returns the root's rect as left, top, width, height in page pixels.
function P.Shot(path, opts)
	opts = opts or {}
	rects, out = {}, {}
	SW, SH = UIParent.w or SW, UIParent.h or SH
	local fonts = opts.fonts or "../../CrownFall/Media/Fonts/"
	emit('<!doctype html><html><head><meta charset="utf-8"><style>')
	emit("@font-face{font-family:'Roboto Condensed';src:url(" .. fonts .. "RobotoCondensed-Regular.ttf);font-weight:400}")
	emit("@font-face{font-family:'Roboto Condensed';src:url(" .. fonts .. "RobotoCondensed-Bold.ttf);font-weight:700}")
	emit("@font-face{font-family:Marcellus;src:url(" .. fonts .. "Marcellus-Regular.ttf)}")
	emit("body{margin:0;background:#1c2230 linear-gradient(160deg,#3a3f2c,#1c2230 60%,#141820);width:" .. SW .. "px;height:"
		.. SH .. "px;overflow:hidden;position:relative}")
	emit("</style></head><body>")
	frame(UIParent, { l = 0, t = SH, r = SW, b = 0 })
	emit("</body></html>")
	local f = assert(io.open(path, "w"))
	f:write(table.concat(out, "\n"))
	f:close()
	local root = opts.root
	local r = root and rect(root)
	if r then
		local pad = opts.pad or 16
		return math.max(0, r.l - pad), math.max(0, SH - r.t - pad), r.r - r.l + 2 * pad, r.t - r.b + 2 * pad
	end
	return 0, 0, SW, SH
end

-- Live layout: from now on GetWidth, GetHeight, GetLeft and the rest answer from the anchors, as the game does, so
-- the windows lay out at their real size. Only for the preview: the test sets keep the mock's plain sizes.
function P.Live()
	local F, R = M.FRAME, M.REGION
	SW, SH = UIParent.w or SW, UIParent.h or SH
	local function live(o)
		rects = {}
		return rect(o)
	end
	local function wrap(T, isRegion)
		local w0, h0 = T.GetWidth, T.GetHeight
		T.GetWidth = function(self) local r = live(self); if r then return r.r - r.l end return w0(self) end
		T.GetHeight = function(self) local r = live(self); if r then return r.t - r.b end return h0(self) end
		if not isRegion then
			T.GetSize = function(self) return self:GetWidth(), self:GetHeight() end
			T.GetLeft = function(self) local r = live(self); return r and r.l or 300 end
			T.GetRight = function(self) local r = live(self); return r and r.r or 900 end
			T.GetTop = function(self) local r = live(self); return r and r.t or 800 end
			T.GetBottom = function(self) local r = live(self); return r and r.b or 400 end
			T.GetCenter = function(self) local r = live(self); if r then return (r.l + r.r) / 2, (r.t + r.b) / 2 end return 600, 600 end
		end
	end
	wrap(F)
	wrap(R, true)
end

-- Where a frame, texture or text sits on the screen, from its anchors: { l, r, t, b }, y going up; nil if it can't
-- tell. For test sets that check a layout.
function P.Rect(o)
	rects = {}
	return rect(o)
end

return P
