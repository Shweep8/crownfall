-- CrownFall Dialogs: a small kit of widgets the window shares, CrownFall's own dialog frames (confirm, note, text boxes
-- for export and import, conflicts; never StaticPopup), the raid reminder notice (decision 46) and the raider's Need or
-- Pass window (decisions 52, 81 to 86). Frames are made once and reused.
local ADDON, ns = ...
local L, E, C = ns.L, ns.Engine, ns.Codec
ns.loaded.Dialogs = true
local D = {}
ns.Dialogs = D
local UI = {}
ns.UI = UI

local WHITE = "Interface\\Buttons\\WHITE8X8"
UI.WHITE = WHITE
local MEDIA = "Interface\\AddOns\\CrownFall\\Media\\"
UI.MEDIA = MEDIA
UI.ICON = {
	close = MEDIA .. "ui-close-window.tga", minus = MEDIA .. "ui-minus.tga", down = MEDIA .. "ui-chev-down.tga",
	right = MEDIA .. "ui-chev-right.tga", disc = MEDIA .. "ui-disc.tga", info = MEDIA .. "ui-info.tga",
	lock = MEDIA .. "ui-lock.tga", undo = MEDIA .. "ui-undo.tga", filter = MEDIA .. "ui-filter.tga",
	search = MEDIA .. "ui-search.tga", copy = MEDIA .. "ui-copy.tga", plus = MEDIA .. "ui-plus.tga",
	refresh = MEDIA .. "ui-refresh.tga", corner = MEDIA .. "ui-corner.tga", checked = MEDIA .. "ui-checked.tga",
	bell = MEDIA .. "ui-bell.tga", tasks = MEDIA .. "ui-tasks.tga",
	crown = MEDIA .. "icon.tga",
}

-- ---------------------------------------------------------------- the look (the window mockup's, decision 40)

local function hex(h) return { tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255 } end
local T = {
	ink = hex("f0f0f3"), dim = hex("b8b8c2"), gold = hex("f2c94c"), gem = hex("5b4dff"), gemEdge = hex("857bff"),
	gemHover = hex("6c60ff"), gem2 = hex("a49cff"), red = hex("ff8a8a"), amber = hex("ffb454"), green = hex("46e08a"),
	win = hex("1f1f23"), row = hex("17171a"), head = hex("29292f"), line = hex("3c3c44"), sep = hex("2b2b31"), sepSoft = hex("222227"),
	edge = hex("5e5e68"), btn = hex("2e2e35"), btnHover = hex("3b3b44"), btnEdge = hex("50505b"), title = hex("2f2f35"),
	bar = hex("26262c"), tabOn = hex("2d2d34"), input = hex("111114"), night = hex("25252b"), bid = hex("262545"),
	winRow = hex("37317a"), moved = hex("3d3416"), cardOn = hex("2a2850"), white = { 1, 1, 1 },
	P = hex("86e8ad"), W = hex("ffd47f"), A = hex("c4c4ce"), O = hex("9cc2ff"), guest = hex("7fd6c2"),
	no = hex("d4d4dc"), noEdge = hex("9a9aa6"), segP = hex("1f5a3a"), segPText = hex("dcffe9"), segW = hex("5c4512"),
	segWText = hex("ffeabb"), segA = hex("4b4b56"), dark = hex("1b1305"),
	-- the guild's name in the title bar (decision 146): Shweep's #3CE13F, a touch softer and nearer the mint green
	guild = hex("4fd962"),
}
UI.T = T
-- Sizes (decision 153; Shweep, 9 Dec: "did you note a new setting to scale the main window? also scale the
-- mini-panel/crown independently." and "don't let anyone scale anything too small or too big"): the main window's, which
-- its pop-ups and the Need or Pass window share, and the crown's, which its mini panel shares. Only these steps: a
-- saved value anywhere else takes the nearest one
UI.SIZES = { 0.8, 0.9, 1, 1.1, 1.25 }
function UI.Size(key)
	local v = ns.you and tonumber(ns.you[key]) or 1
	local best = 1
	for _, s in ipairs(UI.SIZES) do if math.abs(s - v) < math.abs(best - v) then best = s end end
	return best
end
local function winSized(f) f:HookScript("OnShow", function(self) self:SetScale(UI.Size("winScale")) end) end
-- tinted backgrounds for the callouts: the colour at a low strength over the window's grey
local function over(c, a, base)
	base = base or T.win
	return { base[1] + (c[1] - base[1]) * a, base[2] + (c[2] - base[2]) * a, base[3] + (c[3] - base[3]) * a }
end
UI.Over = over

UI.COLORS = {
	gold = T.gold, dim = T.dim, red = T.red, green = T.P, grey = T.A, blue = T.O, amber = T.amber, lavender = T.gem2,
	teal = T.guest, white = T.ink, lilac = T.gem2, ink = T.ink,
}

function UI.Hex(c) return string.format("ff%02x%02x%02x", c[1] * 255, c[2] * 255, c[3] * 255) end
function UI.Color(text, c) return "|c" .. UI.Hex(c) .. tostring(text) .. "|r" end

-- A name in its class colour (decision 87: alts bold in their class colour)
function UI.ClassName(name, class, bold)
	local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
	local s = c and ("|c" .. (c.colorStr or UI.Hex({ c.r, c.g, c.b })) .. name .. "|r") or name
	return s
end

-- A long list of names (decision 167, Shweep, 9 Dec: "can we have something like a +10 more and allow optional
-- expanding?"): more than UI.MORE_AT names show the first UI.MORE_SHOW, and how many more there are, unless it's open.
-- Returns the names to show, joined, and how many are left out.
UI.MORE_SHOW, UI.MORE_AT = 10, 12
function UI.Shorten(names, open)
	if open or #names <= UI.MORE_AT then return table.concat(names, ", "), 0 end
	return table.concat(names, ", ", 1, UI.MORE_SHOW), #names - UI.MORE_SHOW
end

-- ---------------------------------------------------------------- fonts: Marcellus for titles, Roboto Condensed for the rest

-- A font file the game hasn't loaded yet (one added since the game started) isn't drawn: the client is asked whether it
-- knows the file, as BagSmith does on Forever (C_UIFileAsset.IsKnownFile), and the game's own fonts stand in if not.
local function known(path)
	local A = _G.C_UIFileAsset
	if type(A) == "table" and type(A.IsKnownFile) == "function" then
		local ok, yes = pcall(A.IsKnownFile, path)
		if ok then return yes and true or false end
	end
	return true
end
local FACE = {
	body = MEDIA .. "Fonts\\RobotoCondensed-Regular.ttf", bold = MEDIA .. "Fonts\\RobotoCondensed-Bold.ttf",
	title = MEDIA .. "Fonts\\Marcellus-Regular.ttf",
}
local GAME = { body = "Fonts\\ARIALN.TTF", bold = "Fonts\\ARIALN.TTF", title = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF" }
local function makeFont(name, kind, size, color)
	local f = CreateFont(name)
	local face = known(FACE[kind]) and FACE[kind] or (known(GAME[kind]) and GAME[kind]) or STANDARD_TEXT_FONT
	f:SetFont(face, size, "")
	if not f:GetFont() then f:SetFont(STANDARD_TEXT_FONT, size, "") end
	local c = color or T.ink
	f:SetTextColor(c[1], c[2], c[3])
	f:SetShadowOffset(1, -1)
	f:SetShadowColor(0, 0, 0, 0.35)
	return f
end
UI.F = {
	body = makeFont("CrownFallFontBody", "body", 14),
	bold = makeFont("CrownFallFontBold", "bold", 14),
	small = makeFont("CrownFallFontSmall", "body", 13, T.dim),
	smallBold = makeFont("CrownFallFontSmallBold", "bold", 13),
	tiny = makeFont("CrownFallFontTiny", "body", 12, T.dim),
	tinyBold = makeFont("CrownFallFontTinyBold", "bold", 12),
	section = makeFont("CrownFallFontSection", "bold", 15),
	heading = makeFont("CrownFallFontHeading", "title", 19, T.gold),
	-- the mini panel's name: smaller than a window's, so it doesn't crowd the panel (Shweep, 8 Dec)
	panelTitle = makeFont("CrownFallFontPanelTitle", "title", 15, T.gold),
	title = makeFont("CrownFallFontTitle", "title", 21, T.gold),
	big = makeFont("CrownFallFontBig", "bold", 26),
}
-- the game's font names the code used before, read as ours
local FONTMAP = {
	GameFontHighlight = "body", GameFontHighlightSmall = "small", GameFontNormal = "bold", GameFontNormalSmall = "smallBold",
	GameFontNormalLarge = "heading", GameFontHighlightLarge = "section", GameFontDisableSmall = "tiny",
	GameFontNormalHuge = "big",
}
function UI.Font(f)
	if type(f) == "table" then return f end
	return UI.F[f] or UI.F[FONTMAP[f] or ""] or UI.F.body
end

function UI.Tip(frame, title, text)
	frame.tipTitle, frame.tipText = title, text
	if frame.tipHooked then return end
	frame.tipHooked = true
	frame:HookScript("OnEnter", function(self)
		if not (self.tipTitle or self.tipText) then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(self.tipTitle or "", 1, 0.82, 0.25, 1, true)
		if self.tipText then GameTooltip:AddLine(self.tipText, 1, 1, 1, true) end
		GameTooltip:Show()
	end)
	frame:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

function UI.Text(parent, font, layer)
	local fs = parent:CreateFontString(nil, layer or "OVERLAY")
	fs:SetFontObject(UI.Font(font))
	fs:SetJustifyH("LEFT")
	fs:SetJustifyV("TOP")
	if fs.SetWordWrap then fs:SetWordWrap(true) end
	return fs
end

-- ---------------------------------------------------------------- rounded shapes

-- A small round image drawn where it falls, not pulled to the nearest whole pixel, so it stays round (decision 135)
function UI.NoSnap(t)
	pcall(function() t:SetSnapToPixelGrid(false); t:SetTexelSnappingBias(0) end)
end

-- A rounded rectangle from textures: the edge colour drawn full size, the fill 1 inside it. Each is four corners (one
-- small quarter-circle texture, mirrored) and three bands. Anchored to ref, so it follows ref's size. A fill is always
-- painted (an outline sits on a fill of the colour beneath it).
local Shape = {}
Shape.__index = Shape
local function piece(owner, layer, sub, tex)
	local t = owner:CreateTexture(nil, layer)
	t:SetDrawLayer(layer, sub)
	t:SetTexture(tex or WHITE)
	t.cfPiece = true
	return t
end
local function shapeLayer(owner, layer, sub, inset)
	local L = { inset = inset, c = {}, b = {} }
	for i = 1, 4 do L.c[i] = piece(owner, layer, sub, UI.ICON.corner) end
	L.c[1]:SetTexCoord(0, 1, 0, 1)
	L.c[2]:SetTexCoord(1, 0, 0, 1)
	L.c[3]:SetTexCoord(0, 1, 1, 0)
	L.c[4]:SetTexCoord(1, 0, 1, 0)
	for i = 1, 3 do L.b[i] = piece(owner, layer, sub) end
	return L
end
local function placeLayer(L, ref, r, topOnly, shown)
	local i = L.inset
	local rr = math.max(0, r - i)
	local c, b = L.c, L.b
	for k = 1, 4 do c[k]:ClearAllPoints(); c[k]:SetSize(math.max(rr, 0.01), math.max(rr, 0.01)) end
	c[1]:SetPoint("TOPLEFT", ref, "TOPLEFT", i, -i)
	c[2]:SetPoint("TOPRIGHT", ref, "TOPRIGHT", -i, -i)
	c[3]:SetPoint("BOTTOMLEFT", ref, "BOTTOMLEFT", i, i)
	c[4]:SetPoint("BOTTOMRIGHT", ref, "BOTTOMRIGHT", -i, i)
	local low = topOnly and i or (i + rr)
	for k = 1, 3 do b[k]:ClearAllPoints() end
	b[1]:SetPoint("TOPLEFT", ref, "TOPLEFT", i + rr, -i)
	b[1]:SetPoint("BOTTOMRIGHT", ref, "BOTTOMRIGHT", -i - rr, i)
	b[2]:SetPoint("TOPLEFT", ref, "TOPLEFT", i, -i - rr)
	b[2]:SetPoint("BOTTOMRIGHT", ref, "BOTTOMLEFT", i + rr, low)
	b[3]:SetPoint("TOPLEFT", ref, "TOPRIGHT", -i - rr, -i - rr)
	b[3]:SetPoint("BOTTOMRIGHT", ref, "BOTTOMRIGHT", -i, low)
	c[1]:SetShown(shown and rr > 0); c[2]:SetShown(shown and rr > 0)
	c[3]:SetShown(shown and rr > 0 and not topOnly); c[4]:SetShown(shown and rr > 0 and not topOnly)
	b[1]:SetShown(shown); b[2]:SetShown(shown and rr > 0); b[3]:SetShown(shown and rr > 0)
end
local function paint(L, c)
	local a = c[4] or 1
	for _, t in ipairs(L.c) do t:SetVertexColor(c[1], c[2], c[3], a) end
	for _, t in ipairs(L.b) do t:SetVertexColor(c[1], c[2], c[3], a) end
end
-- opts: r (radius), fill, edge, layer, sub, top (round the top corners only)
function UI.Shape(owner, ref, opts)
	opts = opts or {}
	local layer, sub = opts.layer or "BACKGROUND", opts.sub or -6
	local s = setmetatable({ ref = ref or owner, r = opts.r or 4, top = opts.top, shown = true }, Shape)
	s.edgeL = shapeLayer(owner, layer, sub, 0)
	s.fillL = shapeLayer(owner, layer, sub + 1, 1)
	s:SetRadius(s.r)
	s:SetColors(opts.fill or T.btn, opts.edge or T.btnEdge)
	s.ref.cfShape = s
	return s
end
function Shape:SetRadius(r, top)
	self.r = r
	if top ~= nil then self.top = top end
	placeLayer(self.edgeL, self.ref, r, self.top, self.shown)
	placeLayer(self.fillL, self.ref, r, self.top, self.shown)
end
function Shape:SetColors(fill, edge)
	self.fill, self.edge = fill, edge or fill
	paint(self.edgeL, self.edge)
	paint(self.fillL, self.fill)
end
function Shape:SetShown(on)
	self.shown = on and true or false
	self:SetRadius(self.r)
end

function UI.Backdrop(f, bg, edge)
	if not f.SetBackdrop then return end
	f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 } })
	local b = bg or T.win
	f:SetBackdropColor(b[1], b[2], b[3], b[4] or 0.98)
	local e = edge or T.edge
	f:SetBackdropBorderColor(e[1], e[2], e[3], e[4] or 1)
end

-- A window's frame: the grey of the mockup, a thin edge and a dark outline
function UI.Panel(f, bg)
	UI.Backdrop(f, bg or T.win, T.edge)
	if not f.outer then
		f.outer = f:CreateTexture(nil, "BACKGROUND")
		f.outer:SetDrawLayer("BACKGROUND", -8)
		f.outer:SetColorTexture(0, 0, 0, 0.8)
		f.outer:SetPoint("TOPLEFT", -1, 1)
		f.outer:SetPoint("BOTTOMRIGHT", 1, -1)
	end
end

-- ---------------------------------------------------------------- buttons

UI.STYLES = {
	default = { fill = T.btn, edge = T.btnEdge, text = T.ink, hover = T.btnHover },
	primary = { fill = T.gem, edge = T.gemEdge, text = T.white, hover = T.gemHover },
	ghost = { fill = T.win, edge = T.btnEdge, text = T.ink, hover = T.btnHover },
	pill = { fill = T.btn, edge = T.btnEdge, text = T.dim, hover = T.btnHover, round = true,
		on = { fill = T.gem, edge = T.gemEdge, text = T.white } },
	chip = { fill = T.btn, edge = T.btnEdge, text = T.ink, hover = T.btnHover, round = true, font = "small" },
	tab = { fill = T.win, edge = T.win, text = T.dim, hoverText = T.ink, top = true, r = 5,
		on = { fill = T.tabOn, edge = T.btnEdge, text = T.gold } },
	seg = { fill = T.row, edge = T.btnEdge, text = T.dim, hover = T.btnHover, r = 0, font = "smallBold",
		on = { fill = T.gem, edge = T.gemEdge, text = T.white } },
	link = { fill = { 0, 0, 0, 0 }, edge = { 0, 0, 0, 0 }, text = T.gem2, hoverText = T.gold, font = "body" },
	name = { fill = { 0, 0, 0, 0 }, edge = { 0, 0, 0, 0 }, text = T.ink, hoverText = T.gold, font = "bold" },
	icon = { fill = T.btn, edge = T.btnEdge, text = T.ink, hover = T.btnHover },
	bare = { fill = { 0, 0, 0, 0 }, edge = { 0, 0, 0, 0 }, text = T.dim, hoverText = T.gold },
}

function UI.Paint(b)
	local st = UI.STYLES[b.style] or UI.STYLES.default
	local on = b.selected and st.on
	local fill = (on and on.fill) or st.fill
	if b.hover and not on and st.hover and b:IsEnabled() then fill = st.hover end
	if b.colors then fill = b.colors.fill or fill end
	local edge = (on and on.edge) or (b.colors and b.colors.edge) or st.edge
	b.shape:SetColors(fill, edge)
	local tc = (on and on.text) or (b.colors and b.colors.text) or st.text
	if b.hover and st.hoverText and not on and b:IsEnabled() then tc = st.hoverText end
	local fs = b:GetFontString()
	if fs then fs:SetTextColor(tc[1], tc[2], tc[3]) end
	if b.icon then b.icon:SetVertexColor(tc[1], tc[2], tc[3]) end
	b:SetAlpha(b:IsEnabled() and 1 or 0.45)
end

function UI.SetStyle(b, style, colors)
	b.style, b.colors = style or "default", colors
	local st = UI.STYLES[b.style] or UI.STYLES.default
	local fs = b:GetFontString()
	if fs then fs:SetFontObject(UI.Font(st.font or "bold")) end
	b.shape:SetRadius(st.round and math.floor((b:GetHeight() or 24) / 2) or st.r or 4, st.top or false)
	UI.Paint(b)
end
function UI.Select(b, on) b.selected = on and true or false; UI.Paint(b) end

-- A flat button. style: default, primary, ghost, pill, chip, tab, seg, link, icon, bare
function UI.Button(parent, text, w, h, onClick, style)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(w or 100, h or 24)
	b.shape = UI.Shape(b, b, { r = 4, sub = -4 })
	local fs = b:CreateFontString(nil, "OVERLAY")
	fs:SetFontObject(UI.F.bold)
	fs:SetPoint("CENTER", 0, 0)
	fs:SetWordWrap(false)
	b:SetFontString(fs)
	-- flat buttons don't nudge their text when pressed: the game takes the nudge back off at release wherever the
	-- text is anchored then, and a page redrawn by the click had re-centred it, leaving it off by a pixel (Shweep, 8 Dec)
	b:SetPushedTextOffset(0, 0)
	b:SetText(text or "")
	b:SetMotionScriptsWhileDisabled(true)
	b:SetScript("OnEnter", function(self) self.hover = true; UI.Paint(self) end)
	b:SetScript("OnLeave", function(self) self.hover = false; UI.Paint(self) end)
	b:SetScript("OnEnable", UI.Paint)
	b:SetScript("OnDisable", UI.Paint)
	if onClick then b:SetScript("OnClick", onClick) end
	UI.SetStyle(b, style or "default")
	return b
end

-- An icon on a button (the close cross, the Filter funnel, Reset bids' round arrow)
function UI.SetIcon(b, path, size, textAfter)
	if not path then if b.icon then b.icon:Hide() end; b.iconW = nil; return end
	b.icon = b.icon or b:CreateTexture(nil, "ARTWORK")
	b.icon:SetTexture(path)
	b.icon:SetSize(size or 14, size or 14)
	b.icon:ClearAllPoints()
	local fs = b:GetFontString()
	if textAfter and fs then
		b.icon:SetPoint("LEFT", 10, 0)
		fs:ClearAllPoints(); fs:SetPoint("LEFT", b.icon, "RIGHT", 6, 0)
	else
		b.icon:SetPoint("CENTER")
	end
	b.icon:Show()
	b.iconW = (size or 14) + (textAfter and 6 or 0)
	UI.Paint(b)
end

function UI.CenterLabel(b)
	local fs = b:GetFontString()
	if fs then fs:ClearAllPoints(); fs:SetPoint("CENTER", 0, 0) end
end

function UI.FitButton(b, minW)
	local fs = b:GetFontString()
	local w = (fs and (b:GetText() or "") ~= "" and fs:GetStringWidth() or 0) + (b.iconW or 0)
	local st = UI.STYLES[b.style] or UI.STYLES.default
	local bare = b.style == "link" or b.style == "bare" or b.style == "name"
	local pad = bare and (2 + (b.iconW and 10 or 0)) or (st.round and 28 or 26)
	b:SetWidth(math.max(minW or 40, w + pad))
end

-- A checkbox: a small dark box, gem purple with a tick when checked
function UI.Check(parent)
	local c = CreateFrame("CheckButton", nil, parent)
	c:SetSize(16, 16)
	c.shape = UI.Shape(c, c, { r = 3, fill = T.input, edge = T.btnEdge, sub = -4 })
	local tick = c:CreateTexture(nil, "ARTWORK")
	tick:SetTexture(UI.ICON.checked)
	tick:SetAllPoints()
	c:SetCheckedTexture(tick)
	c.tick = tick
	-- a round choice of one from a group (decision 131): a round box with a dot in place of the tick
	-- one round image, so it stays round at any UI scale; the same colour as before (decision 135)
	c.dot = CreateFrame("Frame", nil, c)
	c.dot:SetSize(8, 8)
	if PixelUtil and PixelUtil.SetSize then pcall(PixelUtil.SetSize, c.dot, 8, 8) end
	c.dot:SetPoint("CENTER", 0, 0)
	c.dot.tex = c.dot:CreateTexture(nil, "OVERLAY")
	c.dot.tex:SetTexture(UI.ICON.disc)
	UI.NoSnap(c.dot.tex)
	c.dot.tex:SetVertexColor(T.gem2[1], T.gem2[2], T.gem2[3], 1)
	c.dot.tex:SetAllPoints(c.dot)
	c.dot:EnableMouse(false)
	c.dot:Hide()
	c.label = UI.Text(c, "body")
	c.label:SetPoint("LEFT", c, "RIGHT", 8, 0)
	c.label:SetJustifyV("MIDDLE")
	c:SetMotionScriptsWhileDisabled(true)
	c:SetScript("OnEnter", function(self) if self:IsEnabled() then self.shape:SetColors(T.input, T.gem2) end end)
	c:SetScript("OnLeave", function(self) self.shape:SetColors(T.input, T.btnEdge) end)
	return c
end

-- A text box: dark, with a placeholder when empty (opts.hint)
function UI.Edit(parent, w, h)
	local e = CreateFrame("EditBox", nil, parent)
	e:SetSize(w or 160, h or 26)
	e:SetAutoFocus(false)
	e:SetFontObject(UI.F.body)
	e:SetTextInsets(8, 8, 0, 0)
	e.shape = UI.Shape(e, e, { r = 4, fill = T.input, edge = T.btnEdge, sub = -4 })
	e.hint = e:CreateFontString(nil, "OVERLAY")
	e.hint:SetFontObject(UI.F.body)
	e.hint:SetTextColor(0.5, 0.5, 0.55)
	e.hint:SetPoint("LEFT", 9, 0)
	e.hint:Hide()
	e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	e:SetScript("OnEditFocusGained", function(self)
		if self.noTyping then self:ClearFocus(); return end
		self.shape:SetColors(T.input, T.gem2); UI.EditHint(self)
	end)
	e:SetScript("OnEditFocusLost", function(self) self.shape:SetColors(T.input, T.btnEdge); UI.EditHint(self) end)
	return e
end
function UI.EditHint(e, text)
	if text ~= nil then e.hintText = text end
	e.hint:SetText(e.hintText or "")
	e.hint:SetShown((e.hintText or "") ~= "" and (e:GetText() or "") == "" and not e:HasFocus())
end

-- ---------------------------------------------------------------- scrolling: a thin bar of our own

-- Decision 183 (Shweep, 9 Dec: "scroll of bids window doesn't let you scroll fully unless you make the bids popout
-- taller"): the game keeps a scroll limit of its own and stops the scroll there. It worked it out from the page as it
-- was until it's told the page changed (UpdateScrollChildRect, as Blizzard's own lists do after SetHeight), so a page
-- that grew stopped at its old length until the window's size changed. And the limit here is kept every time, 0
-- when the page fits: an old one let a list that no longer scrolls keep the wheel.
local function barUpdate(s)
	local c = s:GetScrollChild()
	if c and s.UpdateScrollChildRect then s:UpdateScrollChildRect() end
	local h, ch = s:GetHeight() or 0, c and c:GetHeight() or 0
	local range = math.max(0, ch - h)
	local cur = math.min(s:GetVerticalScroll() or 0, range)
	if cur ~= (s:GetVerticalScroll() or 0) then s:SetVerticalScroll(cur) end
	s.range = (range > 1 and h > 0) and range or 0
	local bar = s.bar
	if not bar then return end
	if range <= 1 or h <= 0 then bar:Hide(); return end
	bar:Show()
	local th = math.max(24, h * h / ch)
	bar.thumb:SetHeight(th)
	bar.thumb:ClearAllPoints()
	bar.thumb:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, -(h - th) * cur / range)
	bar.thumb:SetPoint("TOPRIGHT", bar, "TOPRIGHT", 0, -(h - th) * cur / range)
end
-- the bar, then whoever watches this scroll (onScroll: the shadow under Settings' sub tabs)
function UI.ScrollUpdate(s)
	barUpdate(s)
	if s.onScroll then s.onScroll(s, s:GetVerticalScroll() or 0) end
end
function UI.ScrollBy(s, d)
	local range = s.range or 0
	s:SetVerticalScroll(math.max(0, math.min(range, (s:GetVerticalScroll() or 0) + d)))
	UI.ScrollUpdate(s)
end
function UI.Scroll(parent)
	local s = CreateFrame("ScrollFrame", nil, parent)
	s:EnableMouseWheel(true)
	-- a scroll inside another (decision 167) hands the wheel to the outer one (passTo) once it can't go further that way
	s:SetScript("OnMouseWheel", function(self, d)
		local cur, range = self:GetVerticalScroll() or 0, self.range or 0
		if self.passTo and ((d > 0 and cur <= 0) or (d < 0 and cur >= range)) then return UI.ScrollBy(self.passTo, -d * 48) end
		UI.ScrollBy(self, -d * 48)
	end)
	local bar = CreateFrame("Frame", nil, parent)
	bar:SetWidth(5)
	bar:SetPoint("TOPLEFT", s, "TOPRIGHT", 3, 0)
	bar:SetPoint("BOTTOMLEFT", s, "BOTTOMRIGHT", 3, 0)
	bar.track = bar:CreateTexture(nil, "BACKGROUND")
	bar.track:SetAllPoints()
	bar.track:SetColorTexture(T.sep[1], T.sep[2], T.sep[3], 1)
	bar.thumb = CreateFrame("Button", nil, bar)
	bar.thumb:SetHeight(30)
	bar.thumb.tex = bar.thumb:CreateTexture(nil, "ARTWORK")
	bar.thumb.tex:SetAllPoints()
	bar.thumb.tex:SetColorTexture(T.edge[1], T.edge[2], T.edge[3], 1)
	bar.thumb:SetScript("OnMouseDown", function()
		local _, y = GetCursorPosition()
		local scale = bar:GetEffectiveScale()
		local from, at = y / scale, s:GetVerticalScroll() or 0
		bar.thumb:SetScript("OnUpdate", function()
			local _, y2 = GetCursorPosition()
			local h = s:GetHeight() or 1
			local th = bar.thumb:GetHeight() or 24
			local per = (s.range or 0) / math.max(1, h - th)
			s:SetVerticalScroll(math.max(0, math.min(s.range or 0, at + (from - y2 / scale) * per)))
			UI.ScrollUpdate(s)
		end)
	end)
	bar.thumb:SetScript("OnMouseUp", function() bar.thumb:SetScript("OnUpdate", nil) end)
	bar:Hide()
	s.bar = bar
	-- the bar belongs to the frame around the scroll, so it goes and comes with the scroll itself, and follows its size:
	-- a reused dialog's hidden text box left its bar floating where the box last was (Shweep, 8 Dec)
	s:HookScript("OnHide", function() bar:Hide() end)
	s:HookScript("OnShow", function() UI.ScrollUpdate(s) end)
	s:HookScript("OnSizeChanged", function() UI.ScrollUpdate(s) end)
	return s
end

-- A multi-line text box inside a scroll frame (for exports and imports)
function UI.TextBox(parent, w, h)
	local s = UI.Scroll(parent)
	s:SetSize(w, h)
	local bg = CreateFrame("Frame", nil, parent)
	bg:SetPoint("TOPLEFT", s, -6, 6)
	bg:SetPoint("BOTTOMRIGHT", s, 14, -6)
	bg.shape = UI.Shape(bg, bg, { r = 4, fill = T.input, edge = T.btnEdge })
	bg:SetFrameLevel(math.max(0, (s:GetFrameLevel() or 1) - 1))
	local e = CreateFrame("EditBox", nil, s)
	e:SetMultiLine(true)
	e:SetAutoFocus(false)
	e:SetFontObject(UI.F.small)
	e:SetTextColor(T.ink[1], T.ink[2], T.ink[3])
	e:SetWidth(w - 6)
	e:SetMaxLetters(0)
	e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	e:SetScript("OnSizeChanged", function() UI.ScrollUpdate(s) end)
	s:SetScrollChild(e)
	s.edit, s.bg = e, bg
	return s
end

-- An item icon in a frame of its quality's colour (decision 40); hover shows the item
function UI.ItemIcon(parent, size)
	local f = CreateFrame("Button", nil, parent)
	f:SetSize(size or 22, size or 22)
	f.shape = UI.Shape(f, f, { r = 3, fill = hex("141417"), edge = T.edge, sub = -4 })
	f.icon = f:CreateTexture(nil, "ARTWORK")
	f.icon:SetPoint("TOPLEFT", 2, -2)
	f.icon:SetPoint("BOTTOMRIGHT", -2, 2)
	f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	f:SetScript("OnEnter", function(self)
		if not self.item then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		if self.item.link then GameTooltip:SetHyperlink(self.item.link)
		elseif self.item.id then GameTooltip:SetItemByID(self.item.id) end
		GameTooltip:Show()
	end)
	f:SetScript("OnLeave", function() GameTooltip:Hide() end)
	function f:SetItem(item)
		self.item = item
		local icon = item and (item.icon or (C_Item and C_Item.GetItemIconByID and item.id and C_Item.GetItemIconByID(item.id)))
		self.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
		local r, g, b = ns.Raid.QualityColor(item and item.q)
		self.shape:SetColors(hex("141417"), { r, g, b, 1 })
	end
	return f
end

-- The small "i" with a tooltip, for what's good to know but not needed every time (decision 71)
function UI.Info(parent, title, text)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(16, 16)
	b.tex = b:CreateTexture(nil, "ARTWORK")
	b.tex:SetAllPoints()
	b.tex:SetTexture(UI.ICON.info)
	b.tex:SetVertexColor(T.dim[1], T.dim[2], T.dim[3])
	b:SetScript("OnEnter", function(self) self.tex:SetVertexColor(T.gold[1], T.gold[2], T.gold[3]) end)
	b:SetScript("OnLeave", function(self) self.tex:SetVertexColor(T.dim[1], T.dim[2], T.dim[3]) end)
	UI.Tip(b, title, text)
	return b
end

-- A tag beside a name or an item: Can't use, Guest, LC, Up now; and the round status pills (Present, Waitlist,
-- Absent, Other group). kind picks the colours.
UI.TAGKIND = {
	tag = { edge = T.gem2, text = T.gem2 }, lc = { edge = T.amber, text = T.amber }, no = { edge = T.noEdge, text = T.no },
	you = { edge = T.gold, text = T.gold }, guest = { edge = T.guest, text = T.guest }, up = { edge = T.P, text = T.P },
	P = { edge = { T.P[1], T.P[2], T.P[3], 0.5 }, text = T.P, round = true },
	W = { edge = { T.W[1], T.W[2], T.W[3], 0.5 }, text = T.W, round = true },
	A = { edge = { T.A[1], T.A[2], T.A[3], 0.4 }, text = T.A, round = true },
	O = { edge = { T.O[1], T.O[2], T.O[3], 0.5 }, text = T.O, round = true },
	badge = { fill = T.amber, edge = T.amber, text = T.dark, round = true },
	wins = { fill = T.gem2, edge = T.gem2, text = hex("16142e") },
	gold = { edge = { T.gold[1], T.gold[2], T.gold[3], 0.6 }, text = T.gold, round = true },
	green = { edge = { T.P[1], T.P[2], T.P[3], 0.5 }, text = T.P, round = true },
	grey = { edge = { T.A[1], T.A[2], T.A[3], 0.4 }, text = T.A, round = true },
	blue = { edge = { T.O[1], T.O[2], T.O[3], 0.5 }, text = T.O, round = true },
	amber = { edge = { T.amber[1], T.amber[2], T.amber[3], 0.55 }, text = T.amber, round = true },
	teal = { edge = { T.guest[1], T.guest[2], T.guest[3], 0.55 }, text = T.guest, round = true },
	lavender = { edge = { T.gem2[1], T.gem2[2], T.gem2[3], 0.55 }, text = T.gem2, round = true },
}
function UI.Tag(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(40, 18)
	f.shape = UI.Shape(f, f, { r = 3, sub = -2 })
	f.text = f:CreateFontString(nil, "OVERLAY")
	f.text:SetFontObject(UI.F.tinyBold)
	f.text:SetPoint("CENTER", 0, 0)
	f.text:SetWordWrap(false)
	f:EnableMouse(true)
	function f:Set(text, kind, under)
		local k = UI.TAGKIND[kind or "tag"] or UI.TAGKIND.tag
		self.text:SetText(text)
		local h = k.round and 18 or 17
		self:SetSize(math.floor((self.text:GetStringWidth() or 20) + (k.round and 18 or 12) + 0.5), h)
		self.shape:SetRadius(k.round and h / 2 or 3)
		self.shape:SetColors(k.fill or under or T.row, k.edge)
		self.text:SetTextColor(k.text[1], k.text[2], k.text[3])
		return self
	end
	return f
end

-- A dot from one round image (Shweep, 8 Dec: "the dot is more of an oval and feel a tad flat"): built from pieces,
-- each snapped to whole screen pixels on its own, it came out a pixel wider than tall. One image scales evenly, and a
-- size in whole screen pixels keeps it as wide as it's tall.
local function snapSize(f, w, h)
	if PixelUtil and PixelUtil.SetSize then
		if pcall(PixelUtil.SetSize, f, w, h) then return end
	end
	f:SetSize(w, h)
end
local function disc(f, layer, sub, color)
	local t = f:CreateTexture(nil, layer)
	t:SetDrawLayer(layer, sub)
	t:SetTexture(UI.ICON.disc)
	UI.NoSnap(t)
	if color then t:SetVertexColor(color[1], color[2], color[3], color[4] or 1) end
	return t
end
local function mix(c, to, k) return { c[1] + (to[1] - c[1]) * k, c[2] + (to[2] - c[2]) * k, c[3] + (to[3] - c[3]) * k, 1 } end
-- lit from above: lighter at the top, deeper at the bottom, the same amber in between. Flat if the game can't shade it
local function shade(t, c)
	local top, bottom = mix(c, { 1, 1, 1 }, 0.3), mix(c, { 0, 0, 0 }, 0.12)
	if CreateColor and t.SetGradient then
		local ok = pcall(t.SetGradient, t, "VERTICAL", CreateColor(bottom[1], bottom[2], bottom[3], 1), CreateColor(top[1], top[2], top[3], 1))
		if ok then return end
	end
	t:SetVertexColor(c[1], c[2], c[3], 1)
end

-- A small amber dot on an icon's corner (decision 130): something is waiting. How much is in the icon's tooltip.
-- Round, lit from above, with a dark ring so it stands off the icon's edge (decision 135)
function UI.Dot(parent)
	local f = CreateFrame("Frame", nil, parent)
	snapSize(f, 10, 10)
	f.ring = disc(f, "OVERLAY", 1, T.win)
	f.ring:SetAllPoints(f)
	f.fill = disc(f, "OVERLAY", 2)
	f.fill:SetPoint("TOPLEFT", f, "TOPLEFT", 1.5, -1.5)
	f.fill:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1.5, 1.5)
	shade(f.fill, T.amber)
	f:EnableMouse(false)
	f:Hide()
	return f
end

-- ---------------------------------------------------------------- a body laid out top to bottom, redrawn as needed

local Body = {}
Body.__index = Body
UI.BodyClass = Body
local PAD = 12

function UI.Body(parent)
	local s = UI.Scroll(parent)
	local c = CreateFrame("Frame", nil, s)
	c:SetSize(10, 10)
	s:SetScrollChild(c)
	local b = setmetatable({ scroll = s, content = c, pools = {}, n = {}, pad = PAD }, Body)
	return b
end

-- widthFrom: a body drawn before it's placed works its width out from what it will be placed in
function Body:Width()
	local w = self.widthFrom and self.widthFrom() or self.scroll:GetWidth() or 300
	return math.max(120, w)
end

function Body:acquire(kind, make)
	local pool = self.pools[kind]
	if not pool then pool = {}; self.pools[kind] = pool end
	local i = (self.n[kind] or 0) + 1
	self.n[kind] = i
	local w = pool[i]
	if not w then w = make(self.content); pool[i] = w end
	w:Show()
	if w.ClearAllPoints then w:ClearAllPoints() end
	return w
end

-- Widgets are reused in order; the ones not used this time are hidden at End (so a box being typed in keeps focus)
function Body:Begin()
	for kind in pairs(self.pools) do self.n[kind] = 0 end
	self.indent, self.extra, self.rpad, self.boxes = 0, 0, 0, {}
	self.y, self.inRow = -(self.top or self.pad), false
	self.W = self:Width()
	self.content:SetWidth(self.W)
end
function Body:Left() return self.pad + (self.indent or 0) + (self.extra or 0) end
function Body:Avail() return self.W - 2 * self.pad - (self.indent or 0) - (self.extra or 0) - (self.rpad or 0) end

-- In a row, widgets go left to right (opts.right: from the right edge in) and are centred on the row's height at EndRow
function Body:place(w, width, height, opts)
	if self.inRow then
		local it = { w = w, width = width, height = height, right = opts and opts.right, dy = opts and opts.dy or 0 }
		if it.right then
			self.rx = self.rx - width
			it.x = self.rx
			self.rx = self.rx - 8
		else
			it.x = self.x
			self.x = self.x + width + (opts and opts.gap or 8)
		end
		self.items[#self.items + 1] = it
		self.rowH = math.max(self.rowH, height)
	else
		w:SetPoint("TOPLEFT", self.content, "TOPLEFT", self:Left() + (opts and opts.x or 0), self.y)
		self.y = self.y - height - (opts and opts.after or 6)
	end
end

function Body:Row(minH)
	self:EndRow()
	self.inRow, self.rowH, self.rowMin, self.items = true, minH or 0, minH or 0, {}
	self.x = self:Left()
	self.rx = self:Left() + self:Avail()
end
function Body:EndRow()
	if not self.inRow then return end
	self.inRow = false
	for _, it in ipairs(self.items) do
		it.w:ClearAllPoints()
		it.w:SetPoint("TOPLEFT", self.content, "TOPLEFT", it.x, self.y - math.floor((self.rowH - it.height) / 2 + 0.5) + it.dy)
	end
	self.y = self.y - self.rowH - 6
end
function Body:Gap(px) self:EndRow(); self.y = self.y - (px or 6) end
-- an indent of px from the left of the page or the box it's in (not added up: Indent(0) ends it)
function Body:Indent(px) self.extra = px or 0 end
-- the room left in the current row
function Body:RowRoom() return (self.rx or 0) - (self.x or 0) end

-- opts: font, color, width, tip, right
function Body:Text(str, opts)
	opts = opts or {}
	local fs = self:acquire("text", function(p) return UI.Text(p) end)
	fs:SetFontObject(UI.Font(opts.font or "body"))
	local c = opts.color
	if c then fs:SetTextColor(c[1], c[2], c[3]) else fs:SetTextColor(T.ink[1], T.ink[2], T.ink[3]) end
	fs:SetJustifyH(opts.justify or "LEFT")
	fs:SetText(str or "")
	local width
	if self.inRow then
		width = opts.width or math.min(fs:GetStringWidth() + 2, math.max(20, self:RowRoom()))
	else
		width = opts.width or self:Avail()
	end
	fs:SetWidth(math.max(10, width))
	local h = math.max(12, fs:GetStringHeight() or 12)
	self:place(fs, width, h, opts)
	return fs
end

-- A heading's words, then (opts.glyph) a small icon, such as the lock on a locked group, and (opts.tip) an (i) whose
-- tooltip holds the help that used to sit under it (decision 139)
local function headed(self, str, opts, rowH)
	if not (opts.tip or opts.glyph or opts.button) then return self:Text(str, opts) end
	self:Row(rowH)
	local fs = self:Text(str, { font = opts.font, color = opts.color })
	if opts.glyph then self:Glyph(opts.glyph, 12, opts.glyphColor or T.amber, { gap = 6 }) end
	if opts.tip then self:InfoTip(opts.tipTitle or str, opts.tip) end
	-- { label, fn, opts }: a button at the right end of the heading's row (Post loot, decision 218)
	if opts.button then
		opts.button[3].right = true
		self:Button(opts.button[1], opts.button[2], opts.button[3])
	end
	self:EndRow()
	return fs
end
function Body:Heading(str, opts)
	self:EndRow()
	if self.y < -(self.top or self.pad) - 2 then self.y = self.y - 6 end
	opts = opts or {}
	opts.font, opts.color = "heading", opts.color or T.gold
	return headed(self, str, opts, 26)
end
-- a bold heading inside a page (Settings' groups, the call box)
function Body:Section(str, opts)
	self:EndRow()
	if self.y < -(self.top or self.pad) - 2 then self.y = self.y - 4 end
	opts = opts or {}
	opts.font, opts.color = opts.font or "section", opts.color or T.ink
	return headed(self, str, opts, 20)
end
-- a small coloured label over a group of names (Waiting on, Passed automatically)
function Body:Label(str, color, opts)
	opts = opts or {}
	opts.font, opts.color = "tinyBold", color or T.dim
	return self:Text(str, opts)
end
function Body:Dim(str, opts) opts = opts or {}; opts.color = opts.color or T.dim; opts.font = opts.font or "small"; return self:Text(str, opts) end

-- a reused button that held a menu's left-hand words goes back to one centred line
local function unleft(b)
	local fs = b:GetFontString()
	b.leftWords = nil
	if not fs then return end
	fs:SetWordWrap(false)
	fs:SetWidth(0)
	fs:SetJustifyH("CENTER")
	UI.CenterLabel(b)
end

-- opts: w, h, tip, disabled, why (the tooltip when disabled), style, icon, selected, right, colors, left (a menu's
-- choice: words from the left, wrapping)
function Body:Button(label, onClick, opts)
	opts = opts or {}
	local b = self:acquire("button", function(p) return UI.Button(p, "", 80, 24) end)
	b:SetText(label or "")
	b:SetHeight(opts.h or 24)
	UI.SetStyle(b, opts.style or "default", opts.colors)
	if opts.icon then UI.SetIcon(b, opts.icon, opts.iconSize or 14, (label or "") ~= "") else
		UI.SetIcon(b, nil)
		UI.CenterLabel(b)
	end
	if opts.w then b:SetWidth(opts.w) else UI.FitButton(b, opts.minW or ((label or "") == "" and (opts.h or 24) or 40)) end
	-- a menu's choice (decision 129): its words read from the left, and words too long for it wrap onto more lines, the
	-- button growing to hold them
	local fs = b:GetFontString()
	if opts.left and fs then
		fs:ClearAllPoints()
		fs:SetPoint("LEFT", 10, 0)
		fs:SetJustifyH("LEFT")
		fs:SetWordWrap(true)
		fs:SetWidth(b:GetWidth() - 20)
		local h = math.max(opts.h or 24, math.ceil(fs:GetStringHeight() or 0) + 10)
		if h ~= b:GetHeight() then b:SetHeight(h); UI.SetStyle(b, opts.style or "default", opts.colors) end
		opts.h = h
		b.leftWords = true
	elseif b.leftWords and fs then
		unleft(b)
	end
	b.selected = opts.selected and true or false
	b:SetScript("OnClick", function(...) if not b.disabledWhy then onClick(...) end end)
	if opts.disabled then b:Disable() else b:Enable() end
	UI.Paint(b)
	UI.Tip(b, opts.tipTitle or (opts.tip and label ~= "" and label) or (opts.tip and opts.tipTitle) or nil, opts.disabled and opts.why or opts.tip)
	-- opts.wrap (decision 188): a button the row has no room left for starts the next row, so it never runs past the
	-- page's edge (Award Without Suicide did in the pop-out bid panel)
	if opts.wrap and self.inRow and not opts.right and #self.items > 0 and b:GetWidth() > self:RowRoom() + 0.5 then
		local minH = self.rowMin
		self:EndRow()
		self:Row(minH)
	end
	self:place(b, b:GetWidth(), opts.h or 24, opts)
	return b
end

function Body:Check(label, checked, onClick, opts)
	opts = opts or {}
	local c = self:acquire("check", function(p) return UI.Check(p) end)
	c.label:SetText(label)
	c.label:SetFontObject(UI.Font(opts.font or "body"))
	c:SetChecked(checked and true or false)
	-- opts.radio: one choice of a group, round with a dot (decision 131)
	local radio = opts.radio and true or false
	c.shape:SetRadius(radio and 8 or 3)
	c.tick:SetAlpha(radio and 0 or 1)
	c.dot:SetShown(radio and checked and true or false)
	c:SetScript("OnClick", function(selfBtn)
		local on = selfBtn:GetChecked() and true or false
		if radio then selfBtn.dot:SetShown(on) end
		onClick(on)
	end)
	if opts.disabled then c:Disable(); c:SetAlpha(0.55) else c:Enable(); c:SetAlpha(1) end
	c.label:SetTextColor(T.ink[1], T.ink[2], T.ink[3])
	UI.Tip(c, opts.tip and label or nil, opts.tip)
	-- opts.w: the room it takes in a row, so choices line up in columns
	local w = opts.w or (24 + (c.label:GetStringWidth() or 60))
	self:place(c, w, 18, opts)
	return c
end

-- opts: w, onEnter, keep (don't overwrite what's being typed), hint (a placeholder), onDrag, id (what the box is for),
-- disabled (shown, but it can't be typed in)
function Body:Edit(text, onChange, opts)
	opts = opts or {}
	local e = self:acquire("edit", function(p) return UI.Edit(p, 160, 26) end)
	e:SetWidth(opts.w or 160)
	-- a box reused for something else (another page's box) lets go of the focus and the text it had (self-audit C7)
	local id = opts.id or opts.hint or ""
	local same = e.purpose == id
	e.purpose = id
	e.noTyping = opts.disabled and true or nil
	if (not same or e.noTyping) and e:HasFocus() then e:ClearFocus() end
	if e:GetText() ~= (text or "") and not (same and opts.keep and e:HasFocus()) then e:SetText(text or "") end
	-- disabled: no typing, no drop, and it looks it (self-audit C16)
	if e.SetEnabled then e:SetEnabled(not e.noTyping) end
	e:SetAlpha(e.noTyping and 0.55 or 1)
	e:SetScript("OnTextChanged", function(selfBox, user) UI.EditHint(selfBox); if user and onChange and not selfBox.noTyping then onChange(selfBox:GetText()) end end)
	e:SetScript("OnEnterPressed", function(selfBox) if opts.onEnter and not selfBox.noTyping then opts.onEnter(selfBox:GetText()) end selfBox:ClearFocus() end)
	local drag = not e.noTyping and opts.onDrag or nil
	e:SetScript("OnReceiveDrag", drag)
	e:SetScript("OnMouseDown", drag and function() if GetCursorInfo() then drag() end end or nil)
	UI.EditHint(e, opts.hint or "")
	self:place(e, opts.w or 160, 26, opts)
	return e
end

function Body:Icon(item, size, onClick, opts)
	local f = self:acquire("icon", function(p) return UI.ItemIcon(p, 22) end)
	f:SetSize(size or 22, size or 22)
	f:SetItem(item)
	f:SetScript("OnClick", onClick)
	self:place(f, size or 22, size or 22, opts)
	return f
end

-- Text that shows a tooltip when hovered (a FontString can't, so it sits on a small frame)
function Body:HoverText(str, title, tip, opts)
	opts = opts or {}
	local f = self:acquire("hover", function(p)
		local h = CreateFrame("Frame", nil, p)
		h.text = h:CreateFontString(nil, "OVERLAY")
		h.text:SetPoint("TOPLEFT")
		h.text:SetJustifyH("LEFT")
		h.line = h:CreateTexture(nil, "ARTWORK")
		h.line:SetHeight(1)
		h.line:SetPoint("BOTTOMLEFT", 0, -1)
		h:EnableMouse(true)
		return h
	end)
	f.text:SetFontObject(UI.Font(opts.font or "small"))
	f.text:SetText(str)
	local c = opts.color or T.ink
	f.text:SetTextColor(c[1], c[2], c[3])
	local w = opts.width or (f.text:GetStringWidth() + 2)
	f.text:SetWidth(w)
	local h = math.max(13, f.text:GetStringHeight() or 13)
	f:SetSize(w, h)
	f.line:SetWidth(math.min(w, (f.text:GetStringWidth() or w)))
	-- a faint underline says there's more on hover
	f.line:SetColorTexture(0.42, 0.42, 0.46, opts.noLine and 0 or 0.8)
	UI.Tip(f, title, tip)
	self:place(f, w, h, opts)
	return f
end

function Body:InfoTip(title, text, opts)
	local b = self:acquire("info", function(p) return UI.Info(p) end)
	UI.Tip(b, title, text)
	self:place(b, 16, 16, opts or { gap = 6 })
	return b
end

-- A small tinted icon in a row (the lock on a locked line)
function Body:Glyph(path, size, color, opts)
	local t = self:acquire("glyph", function(p) return p:CreateTexture(nil, "ARTWORK") end)
	t:SetTexture(path)
	t:SetSize(size or 12, size or 12)
	local c = color or T.dim
	t:SetVertexColor(c[1], c[2], c[3], 1)
	self:place(t, size or 12, size or 12, opts or { gap = 6 })
	return t
end

function Body:Rule(opts)
	self:EndRow()
	local t = self:acquire("rule", function(p) local x = p:CreateTexture(nil, "BORDER"); x:SetTexture(WHITE); return x end)
	local c = (opts and opts.color) or T.line
	t:SetVertexColor(c[1], c[2], c[3], 1)
	t:SetSize(self:Avail() + ((opts and opts.full) and 2 * self.pad or 0), 1)
	t:SetPoint("TOPLEFT", self.content, "TOPLEFT", (opts and opts.full) and (self.indent or 0) or self:Left(), self.y - 4)
	self.y = self.y - 10
end

-- A thin upright line on the page at x, from y top down to y bottom (decision 144: between columns)
function Body:VRule(x, top, bottom, color)
	local t = self:acquire("vrule", function(p) local v = p:CreateTexture(nil, "BORDER"); v:SetTexture(WHITE); return v end)
	local c = color or T.sep
	t:SetVertexColor(c[1], c[2], c[3], 1)
	t:SetSize(1, math.max(1, top - bottom))
	t:SetPoint("TOPLEFT", self.content, "TOPLEFT", math.floor(x + 0.5), top)
	return t
end

-- A custom widget from its own pool: make(parent) builds it once; it's placed at full width, height h
function Body:Custom(kind, make, h, opts)
	local w = self:acquire(kind, make)
	local width = (opts and opts.w) or self:Avail()
	w:SetSize(width, h)
	self:place(w, width, h, opts or { after = 0 })
	return w
end

-- A tag or a status pill, in a row or on its own line
function Body:Tag(text, kind, opts)
	local f = self:acquire("tag", function(p) return UI.Tag(p) end)
	f:Set(text, kind, opts and opts.under)
	UI.Tip(f, opts and opts.tipTitle or nil, opts and opts.tip or nil)
	self:place(f, f:GetWidth(), f:GetHeight(), opts)
	return f
end

-- ---------------------------------------------------------------- boxes: cards, groups and callouts

-- style: card (a row's grey, a thin edge), group (the same, for a group of lines), panel (darker), win (the purple
-- winner box), up (the item up now), and callouts with a coloured bar on the left: warn, notice, join, you
local BOX = {
	card = { fill = T.row, edge = T.line, r = 5, padX = 10, padY = 8 },
	group = { fill = T.row, edge = T.line, r = 5, padX = 10, padY = 8 },
	panel = { fill = hex("1a1a1f"), edge = T.line, r = 6, padX = 12, padY = 10 },
	take = { fill = hex("1c1b2c"), edge = hex("4a4d86"), r = 6, padX = 12, padY = 10 },
	win = { fill = over(T.gem, 0.14), edge = T.gem2, r = 6, padX = 10, padY = 9 },
	up = { fill = T.cardOn, edge = T.gem2, r = 5, padX = 10, padY = 8 },
	head = { fill = T.head, edge = T.line, r = 4, padX = 8, padY = 5 },
	warn = { fill = over(T.amber, 0.09), bar = T.amber, r = 0, padX = 12, padY = 8 },
	notice = { fill = over(T.gem2, 0.11), bar = T.gem2, r = 0, padX = 12, padY = 8 },
	join = { fill = over(T.green, 0.08), bar = T.green, r = 0, padX = 12, padY = 8 },
	you = { fill = over(T.gold, 0.08), bar = T.gold, r = 0, padX = 12, padY = 8 },
	plain = { fill = { 0, 0, 0, 0 }, r = 0, padX = 0, padY = 0 },
	row = { fill = T.row, edge = T.row, r = 4, padX = 8, padY = 5 },
	winRow = { fill = T.winRow, edge = T.winRow, bar = T.gem2, r = 4, padX = 5, padY = 5 },
}
UI.BOX = BOX
local function makeBox(p)
	local ref = p:CreateTexture(nil, "BACKGROUND")
	ref:SetColorTexture(0, 0, 0, 0)
	local w = { ref = ref, shapes = {} }
	w.bar = p:CreateTexture(nil, "BORDER")
	w.bar:SetTexture(WHITE)
	w.bar:SetWidth(3)
	w.bar:SetPoint("TOPLEFT", ref, "TOPLEFT", 0, 0)
	w.bar:SetPoint("BOTTOMLEFT", ref, "BOTTOMLEFT", 0, 0)
	function w:Show() self.ref:Show(); if self.cur then self.cur:SetShown(true) end end
	function w:Hide()
		self.ref:Hide()
		for _, s in pairs(self.shapes) do s:SetShown(false) end
		self.bar:Hide()
	end
	function w:ClearAllPoints() self.ref:ClearAllPoints() end
	return w
end
function Body:BoxStart(style, opts)
	self:EndRow()
	opts = opts or {}
	local st = BOX[style] or BOX.card
	local depth = #self.boxes
	local w = self:acquire("box", makeBox)
	local sub = -8 + depth * 2
	if not w.shapes[sub] then w.shapes[sub] = UI.Shape(self.content, w.ref, { layer = "BACKGROUND", sub = sub, r = st.r }) end
	for k, s in pairs(w.shapes) do if k ~= sub then s:SetShown(false) end end
	w.cur = w.shapes[sub]
	w.cur:SetShown(true)
	w.cur:SetRadius(st.r or 0)
	w.cur:SetColors(opts.fill or st.fill, opts.edge or st.edge or opts.fill or st.fill)
	w.ref.cfShape = w.cur
	if st.bar then w.bar:SetVertexColor(st.bar[1], st.bar[2], st.bar[3], 1); w.bar:Show() else w.bar:Hide() end
	local x, avail = self:Left(), self:Avail()
	w.ref:SetPoint("TOPLEFT", self.content, "TOPLEFT", x, self.y)
	w.ref:SetWidth(opts.w or avail)
	local padX, padY = opts.padX or st.padX, opts.padY or st.padY
	self.boxes[#self.boxes + 1] = { w = w, y0 = self.y, indent = self.indent, extra = self.extra, rpad = self.rpad,
		padY = padY, gap = opts.gap }
	self.indent = (self.indent or 0) + (self.extra or 0) + padX + (st.bar and 3 or 0)
	self.extra = 0
	self.rpad = (self.rpad or 0) + padX + (opts.w and (avail - opts.w) or 0)
	self.y = self.y - padY
	return w
end
function Body:BoxEnd()
	self:EndRow()
	local b = table.remove(self.boxes)
	if not b then return end
	self.y = self.y + 6 - b.padY
	b.w.ref:SetHeight(math.max(4, b.y0 - self.y))
	self.indent, self.extra, self.rpad = b.indent, b.extra, b.rpad
	self.y = self.y - (b.gap or 8)
	return b.w
end

-- A table's header band: cols = { { text, x, width, justify } }, x from the left of the band
function Body:Header(cols, opts)
	self:EndRow()
	local h = (opts and opts.h) or 26
	local f = self:acquire("header", function(p)
		local x = CreateFrame("Frame", nil, p)
		x.bg = x:CreateTexture(nil, "BACKGROUND")
		x.bg:SetAllPoints()
		x.bg:SetColorTexture(T.head[1], T.head[2], T.head[3], 1)
		x.cols = {}
		return x
	end)
	local width = self:Avail()
	f:SetSize(width, h)
	f:SetPoint("TOPLEFT", self.content, "TOPLEFT", self:Left(), self.y)
	for i, c in ipairs(cols) do
		local fs = f.cols[i] or UI.Text(f, "tinyBold")
		f.cols[i] = fs
		fs:SetFontObject(UI.F.tinyBold)
		fs:SetTextColor(T.dim[1], T.dim[2], T.dim[3])
		fs:SetText(c[1])
		fs:SetJustifyH(c[4] or "LEFT")
		fs:SetJustifyV("MIDDLE")
		fs:ClearAllPoints()
		local x = c[2] < 0 and (width + c[2]) or c[2]
		fs:SetPoint("TOPLEFT", f, "TOPLEFT", x, 0)
		fs:SetSize(c[3] or 100, h)
		fs:Show()
	end
	for i = #cols + 1, #f.cols do f.cols[i]:Hide() end
	self.y = self.y - h
	return f
end

-- Segmented buttons side by side (Present, Waitlist, Absent; Settings' sub tabs). items: { { key, label, on = colours } }
function Body:Seg(items, cur, onPick, opts)
	opts = opts or {}
	local h = opts.h or 26
	local x0 = self.inRow and nil
	local made = {}
	local total = 0
	for i, it in ipairs(items) do
		local b = self:acquire("button", function(p) return UI.Button(p, "", 80, 24) end)
		b:SetText(it[2])
		b:SetHeight(h)
		local on = it[1] == cur
		local col = on and it.on or nil
		UI.SetStyle(b, "seg", col and { fill = col.fill, edge = col.edge or T.btnEdge, text = col.text } or nil)
		UI.SetIcon(b, nil)
		if b.leftWords then unleft(b) end
		UI.CenterLabel(b)
		b.selected = on and not it.on
		if opts.w then b:SetWidth(opts.w) else UI.FitButton(b, 56) end
		b:SetScript("OnClick", function() if not opts.disabled and it[1] ~= cur then onPick(it[1]) end end)
		if opts.disabled or it.disabled then b:Disable() else b:Enable() end
		UI.Paint(b)
		UI.Tip(b, it.tip and it[2] or nil, (opts.disabled and opts.why) or it.tip)
		made[i] = b
		total = total + b:GetWidth() - (i > 1 and 1 or 0)
	end
	-- one control: placed as a single item, the buttons overlapping by their 1-wide edges
	local holder = self:acquire("seghold", function(p) local f = CreateFrame("Frame", nil, p); return f end)
	holder:SetSize(total, h)
	self:place(holder, total, h, opts)
	local x = 0
	for i, b in ipairs(made) do
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", holder, "TOPLEFT", x, 0)
		x = x + b:GetWidth() - 1
		local _ = i
	end
	local _ = x0
	return holder, made
end

function Body:End()
	self:EndRow()
	while #self.boxes > 0 do self:BoxEnd() end
	for kind, pool in pairs(self.pools) do
		for i = (self.n[kind] or 0) + 1, #pool do pool[i]:Hide() end
	end
	self.content:SetHeight(math.max(10, -self.y + 8))
	UI.ScrollUpdate(self.scroll)
end

-- A part of the page that scrolls by itself, maxH tall at most (decision 167: the call box's raiders scroll between its
-- status line and its own buttons, which stay put). draw(sub) lays the part out in a body of its own; the bar's room
-- is kept only when it scrolls. The wheel goes on to the page once the part has scrolled as far as it goes.
function Body:Nested(maxH, draw)
	self:EndRow()
	local holder = self:acquire("nested", function(p)
		local f = CreateFrame("Frame", nil, p)
		f:SetSize(10, 10)
		f.body = UI.Body(f)
		f.body.pad, f.body.top = 0, 0
		return f
	end)
	local sub, avail = holder.body, self:Avail()
	sub.scroll.passTo = self.scroll
	local function run(w)
		sub.widthFrom = function() return w end
		sub:Begin()
		draw(sub)
		sub:End()
		return sub.content:GetHeight() or 0
	end
	local h = run(avail)
	local scrolls = h > maxH
	if scrolls then h = run(avail - 10) end
	local shown = math.floor(math.min(h, maxH) + 0.5)
	holder:SetSize(avail, shown)
	sub.scroll:ClearAllPoints()
	sub.scroll:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
	sub.scroll:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", scrolls and -10 or 0, 0)
	sub.scroll:SetSize(scrolls and avail - 10 or avail, shown)
	self:place(holder, avail, shown, { after = 0 })
	UI.ScrollUpdate(sub.scroll)
	return sub, holder
end

-- ---------------------------------------------------------------- the dialog frame (one, reused)

local dlg
local function makeDialog()
	local f = CreateFrame("Frame", "CrownFallDialog", UIParent, "BackdropTemplate")
	f:SetFrameStrata("DIALOG")
	winSized(f)
	f:SetToplevel(true)
	f:SetSize(420, 160)
	f:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f:SetMovable(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	UI.Panel(f)
	f.title = UI.Text(f, "heading")
	f.title:SetPoint("TOPLEFT", 16, -14)
	f.title:SetWidth(390)
	f.text = UI.Text(f, "body")
	f.text:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -10)
	f.text:SetWidth(390)
	f.text:SetSpacing(2)
	f.x = UI.Button(f, "", 26, 26, function() f:Hide(); if f.onCancel then f.onCancel() end end, "bare")
	UI.SetIcon(f.x, UI.ICON.close, 12)
	f.x:SetPoint("TOPRIGHT", -8, -8)
	f.edit = UI.Edit(f, 380, 28)
	f.box = UI.TextBox(f, 380, 150)
	f.buttons = {}
	for i = 1, 3 do f.buttons[i] = UI.Button(f, "", 110, 28) end
	f.choices = {}
	-- which keys go on to the game can't be set in combat, and a frame keeps them to itself unless told otherwise: a
	-- dialog doesn't take the keyboard there (D.Show)
	f:SetScript("OnKeyDown", function(self, key)
		if key == "ESCAPE" then self:Hide(); if self.onCancel then self.onCancel() end
		elseif key == "ENTER" and not (self.edit:HasFocus() or self.box.edit:HasFocus()) then
			local b = self.focusButton
			if b and b:IsShown() and b:IsEnabled() then b:Click() end
		end
	end)
	f:Hide()
	return f
end

-- Show the dialog. o = { title, text, edit = default text or nil, box = text or nil, readOnly, selectAll, choices =
-- { { label, value, on = picked at the start } } (round, with a dot, side by side while they fit), checks = { { label,
-- value, on, note, onNote } } with checkCols (2 unless set) and checksSummary(picked) (a line under them), buttons = { { label, fn(text, choice), focus = true } }, buttonsRight, onCancel, width }
-- In a fight only a box to copy from opens (o.fight, decision 212), and it leaves the keys to the game, apart from its
-- own text's, which Escape gives back.
function D.Show(o)
	if ns.InFight() and not o.fight then ns.Print(L["Not while in combat. Try again once combat ends."]); return nil end
	dlg = dlg or makeDialog()
	local f = dlg
	local lockdown = InCombatLockdown and InCombatLockdown()
	f:EnableKeyboard(not lockdown)
	if not lockdown then f:SetPropagateKeyboardInput(false) end
	f.isConfirm = false   -- D.Confirm sets it again; a form opened after a confirm isn't one (self-audit)
	local w = o.width or 420
	f:SetWidth(w)
	f.title:SetWidth(w - 30); f.text:SetWidth(w - 30)
	f.title:SetText(o.title or L["CrownFall"])
	f.text:SetText(o.text or "")
	local y = -14 - f.title:GetStringHeight() - 10 - f.text:GetStringHeight() - 12
	f.edit:Hide(); f.box:Hide(); f.box.bg:Hide()
	-- the box that gets the keyboard once the dialog shows, and whether its text starts selected
	local focus, pick
	local function placeChoices()
		for _, c in ipairs(f.choices) do c:Hide() end
		f.choice = nil
		f.choicesLabel = f.choicesLabel or UI.Text(f, "small")
		f.choicesLabel:Hide()
		if o.choices and o.choicesLabel then
			f.choicesLabel:ClearAllPoints()
			f.choicesLabel:SetPoint("TOPLEFT", 16, y)
			f.choicesLabel:SetWidth(w - 32)
			f.choicesLabel:SetText(o.choicesLabel)
			f.choicesLabel:Show()
			y = y - f.choicesLabel:GetStringHeight() - 8
		end
		if o.choices then
			-- one of a group, so round with a dot like every other such choice (decisions 131 and 139), and side by side
			-- while they fit the box's width
			local x = 18
			for i, ch in ipairs(o.choices) do
				local c = f.choices[i] or UI.Check(f)
				f.choices[i] = c
				c.label:SetText(ch[1])
				local cw = 16 + 8 + (c.label:GetStringWidth() or 60) + 22
				if x > 18 and x + cw > w - 16 then x = 18; y = y - 24 end
				c:ClearAllPoints()
				c:SetPoint("TOPLEFT", x, y)
				x = x + cw
				c.shape:SetRadius(8)
				c.tick:SetAlpha(0)
				c:SetChecked(ch.on and true or false)
				c.dot:SetShown(ch.on and true or false)
				if ch.on then f.choice = ch[2] end
				c:SetScript("OnClick", function(selfBtn)
					for _, other in ipairs(f.choices) do
						other:SetChecked(other == selfBtn)
						other.dot:SetShown(other == selfBtn)
					end
					f.choice = ch[2]
					if ch.onPick then ch.onPick(f) end
					if f.refreshNeeds then f.refreshNeeds() end
				end)
				UI.Tip(c, ch.tip and ch[1] or nil, ch.tip)
				c:Show()
			end
			y = y - 28
		end
	end
	local function placeChecks()
		-- boxes in columns (decisions 108 and 139), down each column first; a line under them can say what changes
		f.checks = f.checks or {}
		for _, c in ipairs(f.checks) do c:Hide() end
		f.checksLabel = f.checksLabel or UI.Text(f, "small")
		f.checksLabel:Hide()
		f.picked = {}
		if o.checks and #o.checks > 0 then
			if o.checksLabel then
				f.checksLabel:ClearAllPoints()
				f.checksLabel:SetPoint("TOPLEFT", 16, y)
				f.checksLabel:SetWidth(w - 32)
				f.checksLabel:SetText(o.checksLabel)
				f.checksLabel:Show()
				y = y - f.checksLabel:GetStringHeight() - 8
			end
			local cols = o.checkCols or 2
			local colW = math.floor((w - 32) / cols)
			local rows = math.ceil(#o.checks / cols)
			f.checksNote = f.checksNote or UI.Text(f, "small")
			f.checksNote:Hide()
			local function summary()
				if o.checksSummary then f.checksNote:SetText(o.checksSummary(f.picked) or "") end
			end
			for i, ch in ipairs(o.checks) do
				local c = f.checks[i] or UI.Check(f)
				f.checks[i] = c
				local col, row = math.floor((i - 1) / rows), (i - 1) % rows
				c:ClearAllPoints()
				c:SetPoint("TOPLEFT", 18 + col * colW, y - row * 22)
				c.label:SetWidth(colW - 30)
				local function paint()
					local on = c:GetChecked()
					local note = on and ch.onNote or ch.note
					c.label:SetText(note and (ch[1] .. "  " .. UI.Color(note, on and T.amber or T.dim)) or ch[1])
					summary()
				end
				c:SetChecked(ch.on and true or false)
				f.picked[ch[2]] = ch.on and true or nil
				paint()
				c:SetScript("OnClick", function(self)
					f.picked[ch[2]] = self:GetChecked() and true or nil
					paint()
				end)
				UI.Tip(c, nil, nil)
				c:Show()
			end
			y = y - rows * 22 - 4
			if o.checksSummary then
				f.checksNote:ClearAllPoints()
				f.checksNote:SetPoint("TOPLEFT", 16, y)
				f.checksNote:SetWidth(w - 32)
				f.checksNote:SetTextColor(T.amber[1], T.amber[2], T.amber[3])
				summary()
				f.checksNote:Show()
				y = y - math.max(14, f.checksNote:GetStringHeight()) - 4
			end
			y = y - 4
		end
	end
	local function placeEdit()
		if o.edit then
			f.edit:ClearAllPoints()
			f.edit:SetPoint("TOPLEFT", 16, y)
			f.edit:SetWidth(w - 32)
			f.edit:SetText(o.edit)
			f.edit:Show()
			focus, pick = f.edit, false
			f.edit:SetScript("OnEnterPressed", function()
				local b = f.buttons[1]
				if b:IsShown() then b:Click() end
			end)
			y = y - 36
		end
	end
	local function placeFields()
		f.fields = f.fields or {}
		for _, fl in ipairs(f.fields) do fl:Hide(); fl.label:Hide() end
		for i, spec in ipairs(o.fields or {}) do
			local fl = f.fields[i]
			if not fl then
				fl = UI.Edit(f, 200, 28)
				fl.label = UI.Text(f, "small")
				f.fields[i] = fl
				-- spec.complete (decision 190; Shweep, 9 Dec: "this 'given to' should auto-fill from those present in the
				-- raid as you type"): the rest of the first name that starts with what's typed is filled in, selected,
				-- so typing on replaces it and Backspace takes it away. Then whoever waits on the box hears of it.
				fl:HookScript("OnTextChanged", function(self, user)
					if user and self.complete then
						local t = self:GetText() or ""
						if t ~= "" and #t > (self.typed or 0) then
							local full = self.complete(t)
							if type(full) == "string" and #full > #t and full:sub(1, #t):lower() == t:lower() then
								self:SetText(full)
								self:HighlightText(#t, #full)
							end
						end
						self.typed = #t
					end
					UI.EditHint(self)
					if self.onChange then self.onChange() end
				end)
			end
			fl.complete, fl.typed, fl.onChange = spec.complete, #(spec[2] or ""), nil
			fl.label:ClearAllPoints()
			fl.label:SetPoint("TOPLEFT", 16, y)
			fl.label:SetWidth(w - 32)
			fl.label:SetText(spec[1])
			fl.label:Show()
			y = y - fl.label:GetStringHeight() - 4
			fl:ClearAllPoints()
			fl:SetPoint("TOPLEFT", 16, y)
			fl:SetWidth(w - 32)
			fl:SetText(spec[2] or "")
			UI.EditHint(fl, spec.hint or "")
			fl:Show()
			if i == 1 then focus, pick = fl, false end
			y = y - 36
		end
	end
	-- a name to type first reads better above the choices (opts.fieldsFirst)
	if o.fieldsFirst then placeFields(); placeChoices() else placeChoices(); placeFields() end
	placeChecks()
	placeEdit()
	if o.box then
		local bh = o.boxHeight or 170
		f.box:ClearAllPoints()
		f.box:SetPoint("TOPLEFT", 16, y)
		f.box:SetSize(w - 42, bh)
		f.box.edit:SetWidth(w - 62)
		f.box.edit:SetText(o.box)
		f.box:Show(); f.box.bg:Show()
		f.box.edit:SetScript("OnTextChanged", function(self, user)
			if o.readOnly and user then self:SetText(o.box); self:HighlightText() end
		end)
		-- text to copy: a click inside selects all of it again, so Ctrl+C still takes the whole text
		f.box.edit:SetScript("OnMouseUp", o.readOnly and function(self) self:SetFocus(); self:HighlightText() end or nil)
		if o.selectAll then focus, pick = f.box.edit, true end
		y = y - bh - 14
	end
	f.focusButton = nil
	local row = {}
	for i = 1, 3 do
		local spec, b = o.buttons and o.buttons[i], f.buttons[i]
		if spec then
			b:SetText(spec[1])
			-- the first button does the thing; the one the focus starts on (the safe choice) has a lilac edge
			UI.SetStyle(b, spec.style or (i == 1 and #o.buttons > 1 and "primary") or "default", spec.focus and { edge = T.gem2 } or nil)
			UI.FitButton(b, 90)
			row[#row + 1] = b
			b:SetScript("OnClick", function()
				local values = {}
				for i in ipairs(o.fields or {}) do values[i] = f.fields[i]:GetText() end
				if spec.needs and not spec.needs(values, f.choice) then return end
				local text = (o.edit and f.edit:GetText()) or (o.box and f.box.edit:GetText()) or values[1]
				local keep = spec[2] and spec[2](text, f.choice, values, f.picked)
				if not keep then f:Hide() end
			end)
			if spec.disabled then b:Disable() else b:Enable() end
			UI.Tip(b, nil, nil)
			if spec.focus then f.focusButton = b end
			b:Show()
		else
			b:Hide()
		end
	end
	-- a copy box's Done sits on the right, under the box (decision 177; Shweep, 9 Dec: "and done button on right")
	local bx = 16
	if o.buttonsRight then
		bx = w - 16 + 8
		for _, b in ipairs(row) do bx = bx - b:GetWidth() - 8 end
	end
	for _, b in ipairs(row) do
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", bx, y)
		bx = bx + b:GetWidth() + 8
	end
	-- spec.needs(values, choice) (decisions 186 and 187): the button stays greyed, its tooltip saying why, until what
	-- it needs is there; each pick and each letter typed looks again
	f.refreshNeeds = nil
	local waits = false
	for _, spec in ipairs(o.buttons or {}) do if spec.needs then waits = true end end
	if waits then
		f.refreshNeeds = function()
			local values = {}
			for i in ipairs(o.fields or {}) do values[i] = f.fields[i]:GetText() end
			for i, spec in ipairs(o.buttons) do
				local b = f.buttons[i]
				if spec.needs and b then
					local ok, why = spec.needs(values, f.choice)
					if ok then b:Enable(); UI.Tip(b, nil, nil) else b:Disable(); UI.Tip(b, nil, why) end
				end
			end
		end
		for i in ipairs(o.fields or {}) do f.fields[i].onChange = f.refreshNeeds end
		f.refreshNeeds()
	end
	f.onCancel = o.onCancel
	f:SetHeight(-y + 44)
	f:Show()
	f:Raise()
	-- the keyboard goes to the box only now: the game gives none to a box out of sight, which left a backup string
	-- unselected (decision 177; Shweep, 9 Dec: "copy a backup doesn't seem to place ur curser inside for the copy to be
	-- doable"). Once more a moment later, after a long text is laid out, unless another dialog has come since
	local mine = {}
	f.shownFor = mine
	local function take()
		if f.shownFor ~= mine or not focus or not focus:IsVisible() then return end
		focus:SetFocus()
		if pick then focus:HighlightText()
		elseif focus == f.edit and focus.SetCursorPosition then focus:SetCursorPosition(#(o.edit or "")) end
	end
	take()
	if focus then ns.After(0, take) end
	return f
end

function D.Hide() if dlg then dlg:Hide() end end
function D.IsShown() return dlg and dlg:IsShown() end
-- Any new Log entry closes a confirm still showing, since what it describes may have changed (decision 78)
ns.Listen("Entry", function(_, mine) if dlg and dlg:IsShown() and dlg.isConfirm and not mine then dlg:Hide() end end)
-- A fight: the dialog steps aside, as Cancel, so it never holds the keyboard in combat (self-audit)
ns.On("PLAYER_REGEN_DISABLED", function()
	if dlg and dlg:IsShown() then
		dlg:Hide()
		if dlg.onCancel then dlg.onCancel() end
		ns.Print(L["You entered combat, so CrownFall closed its box. Nothing was changed."])
	end
end)

-- and a copy box still open after it takes them again
ns.On("PLAYER_REGEN_ENABLED", function() if dlg and dlg:IsShown() then dlg:EnableKeyboard(true) end end)

-- A confirm: the safe button is focused (Keep it, Not now, Keep them)
function D.Confirm(title, text, yesLabel, onYes, noLabel, onNo)
	local f = D.Show({ title = title, text = text, buttons = {
		{ yesLabel, function() onYes() end },
		{ noLabel or L["Keep it"], function() if onNo then onNo() end end, focus = true },
	} })
	if f then f.isConfirm = true end
	return f
end

-- A short note (a reason for a move, a Player's note)
function D.Ask(title, text, default, okLabel, onOK)
	local f = D.Show({ title = title, text = text, edit = default or "", buttons = {
		{ okLabel or L["Save"], function(t) return onOK(t) end },
		{ L["Cancel"], nil, focus = true },
	} })
	if f then f.isConfirm = false end
	return f
end

-- Text to copy: all of it selected (decision 92: "Press Ctrl+C, then paste...")
function D.ShowText(title, text, hint)
	local f = D.Show({ title = title, text = hint or L["Press Ctrl+C to copy, or Cmd+C on a Mac."], box = text, readOnly = true, selectAll = true, fight = true, width = 560, boxHeight = 240,
		buttonsRight = true, buttons = { { L["Done"], nil, focus = true } } })
	f.isConfirm = false
	return f
end

-- A box to paste into
function D.Paste(title, hint, okLabel, onOK)
	local f = D.Show({ title = title, text = hint, box = "", width = 560, boxHeight = 200, buttons = {
		{ okLabel, function(t) return onOK(t) end },
		{ L["Cancel"], nil, focus = true },
	} })
	if not f then return nil end
	f.box.edit:SetFocus()
	f.isConfirm = false
	return f
end

-- ---------------------------------------------------------------- the raid reminder (decision 46): its own small notice

local notice
function D.RaidReminder(r, mine)
	if ns.InFight() then return end
	local G = ns.Guild()
	if not G then return end
	if not notice then
		notice = CreateFrame("Frame", "CrownFallNotice", UIParent, "BackdropTemplate")
		notice:SetFrameStrata("DIALOG")
		winSized(notice)
		notice:SetSize(380, 96)
		notice:SetPoint("TOP", UIParent, "TOP", 0, -140)
		notice:SetClampedToScreen(true)
		UI.Panel(notice)
		notice.bar = notice:CreateTexture(nil, "ARTWORK")
		notice.bar:SetColorTexture(T.amber[1], T.amber[2], T.amber[3], 1)
		notice.bar:SetWidth(3)
		notice.bar:SetPoint("TOPLEFT", 1, -1)
		notice.bar:SetPoint("BOTTOMLEFT", 1, 1)
		notice.text = UI.Text(notice, "body")
		notice.text:SetPoint("TOPLEFT", 16, -14)
		notice.text:SetWidth(348)
		notice.a = UI.Button(notice, "", 120, 28, nil, "primary")
		notice.b = UI.Button(notice, "", 120, 28)
		notice.a:SetPoint("BOTTOMLEFT", 16, 12)
		notice.b:SetPoint("LEFT", notice.a, "RIGHT", 8, 0)
	end
	local inst = r.inst and r.inst.name or L["the raid"]
	if mine then
		notice.text:SetText(string.format(L["Is tonight's raid over? You left %s while your Raid is still running."], inst))
		notice.a:SetText(L["End Raid"])
		notice.b:SetText(L["Still raiding"])
	else
		notice.text:SetText(string.format(L["%s's Raid in %s is still running, and %s has left the raid group."], r.lm, inst, E.First(r.lm) or r.lm))
		notice.a:SetText(L["End their Raid"])
		notice.b:SetText(L["Leave it running"])
	end
	UI.FitButton(notice.a, 110); UI.FitButton(notice.b, 110)
	notice.a:SetScript("OnClick", function()
		notice:Hide()
		local e, why = ns.Record("EndRaid", r.id, "end")
		if not e and why then ns.Print(ns.Main and ns.Main.Why(why) or why) end
	end)
	notice.b:SetScript("OnClick", function() notice:Hide() end)
	notice:SetHeight(notice.text:GetStringHeight() + 68)
	notice:Show()
end

-- ---------------------------------------------------------------- the raider's Need or Pass window (decisions 52, 81 to 86)

local np
local TAGS = {
	waiting = { L["Waiting for your answer"], "gold" }, need = { L["You said Need"], "green" },
	pass = { L["You passed"], "grey" }, auto = { L["Passed automatically"], "blue" },
	late = { L["You didn't answer in time"], "amber" }, counted = { L["Counted as Need"], "green" }, waitlist = { L["On the Waitlist"], "lavender" },
	reset = { L["Bids reset"], "teal" }, notasked = { L["Not asked"], "dim" },
}
UI.TAGS = TAGS

-- A reset as this copy saw it: the item key it was on (a raider's copy hears only the item) and when, so its tag goes
-- once that item is settled, by an Award or an Award Without Suicide with no new call (self-audit C8)
local resetSeen = {}
local function noteReset()
	local reset = ns.Sync.lastReset
	if not reset or resetSeen.ref == reset then return end
	resetSeen = { ref = reset, key = reset.key, at = ns.Now() }
	local G, r = ns.Guild(), ns.Raid.Current()
	resetSeen.raid = r and r.id
	if not resetSeen.key and G and r then
		local up = E.UpNow(G, r.id)
		if up and up.item and tostring(up.item.id) == tostring(reset.item) then resetSeen.key = up.key end
	end
end
ns.Listen("Call", noteReset)

-- Is the item the bids were reset on settled since?
function D.ResetSettled()
	if not ns.Sync.lastReset then return false end
	noteReset()
	if resetSeen.done then return true end
	local G = ns.Guild()
	if not G then return false end
	if resetSeen.key then
		resetSeen.done = G.settled[resetSeen.key] ~= nil
		return resetSeen.done
	end
	-- the item key isn't known here (its loot hadn't reached this copy): an Award of that item in the Raid since then
	local item = tostring(ns.Sync.lastReset.item)
	for i = #G.log, math.max(1, #G.log - 50), -1 do
		local e = G.log[i]
		if (e.k == "award" or e.k == "award-no-suicide") and not G.undone[e.id] and (not resetSeen.raid or e.raid == resetSeen.raid)
			and e.item and tostring(e.item.id) == item and (e.t or 0) >= resetSeen.at - 5 then
			resetSeen.done = true
			return true
		end
	end
	return false
end

-- My answer's tag for the mini panel and Up for bids (decision 84)
function D.MyTag()
	local call = ns.Sync.call
	local reset = ns.Sync.lastReset
	if not call and reset then
		if D.ResetSettled() then return nil end
		return "reset"
	end
	if not call then return nil end
	if call.myStatus == "W" then return "waitlist" end
	local mine = call.raw[E.Key(ns.Me())]
	if mine then
		if mine.auto then return "auto", mine.auto end
		return mine.a == "N" and "need" or "pass"
	end
	if call.myStatus and call.myStatus ~= "P" then return "notasked" end
	-- they said Need in raid chat instead, and the Loot Master pressed it for them (decision 221)
	local me = ns.Guild() and E.PlayerOfChar(ns.Guild(), ns.Me())
	if me and call.pressed and call.pressed[me] then return "counted" end
	if not call.open or call.timeUp then return "late" end
	return "waiting"
end

local NEED_ON = { fill = T.segP, edge = hex("2f8a57"), text = T.segPText }
local PASS_ON = { fill = T.segA, edge = T.edge, text = T.white }
-- the window's width, its inside, its title bar, and where Need sits under a short item name (decision 179)
local NP_W, NP_BAR_H = 360, 30
local NP_IN = NP_W - 28
local NP_NEED_TOP = NP_BAR_H + 12 + 64 + 14
D.NP_NEED_TOP = NP_NEED_TOP
local function makeNP()
	local f = CreateFrame("Frame", "CrownFallNeedOrPass", UIParent, "BackdropTemplate")
	f:SetFrameStrata("DIALOG")
	winSized(f)
	f:SetSize(NP_W, 210)
	f:SetPoint("CENTER", UIParent, "CENTER", 0, 180)
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f:SetMovable(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	-- a cleaner look (decision 179; Shweep, 9 Dec: "do you think we can make the popup look a littel nicer?"): rounded,
	-- with a title bar like the mini panel's, still edged in gold so it reads as the call; the item with its kind, Need and
	-- Pass side by side across the window, and the time as a bar with the seconds under it
	f.shape = UI.Shape(f, f, { r = 6, fill = T.win, edge = T.gold, sub = -8 })
	f.top = CreateFrame("Frame", nil, f)
	f.top:SetPoint("TOPLEFT", 1, -1)
	f.top:SetPoint("TOPRIGHT", -1, -1)
	f.top:SetHeight(NP_BAR_H)
	f.top.shape = UI.Shape(f.top, f.top, { r = 5, top = true, fill = T.title, edge = T.title })
	local topLine = f.top:CreateTexture(nil, "BORDER")
	topLine:SetColorTexture(T.line[1], T.line[2], T.line[3], 1)
	topLine:SetHeight(1)
	topLine:SetPoint("BOTTOMLEFT")
	topLine:SetPoint("BOTTOMRIGHT")
	f.crown = f.top:CreateTexture(nil, "ARTWORK")
	f.crown:SetSize(16, 16)
	f.crown:SetPoint("LEFT", 10, 0)
	f.crown:SetTexture(UI.ICON.crown)
	f.title = UI.Text(f.top, "panelTitle")
	f.title:SetPoint("LEFT", f.crown, "RIGHT", 7, 0)
	f.title:SetText(L["Call for bids"])
	f.close = UI.Button(f.top, "", 24, 24, nil, "bare")
	UI.SetIcon(f.close, UI.ICON.close, 11)
	f.close:SetPoint("RIGHT", -5, 0)
	UI.Tip(f.close, L["Close"])
	f.close:SetScript("OnClick", function() f:Hide(); f.closedByMe = ns.Sync.call and ns.Sync.call.id; ns.Signal("Call") end)
	f.icon = UI.ItemIcon(f, 40)
	f.icon:SetPoint("TOPLEFT", 14, -(NP_BAR_H + 12))
	f.item = UI.Text(f, "heading")
	f.item:SetPoint("TOPLEFT", f.icon, "TOPRIGHT", 11, 1)
	f.item:SetWidth(NP_W - 14 - 40 - 11 - 14)
	f.kind = UI.Text(f, "tiny")
	f.kind:SetPoint("TOPLEFT", f.item, "BOTTOMLEFT", 0, -3)
	f.kind:SetWidth(NP_W - 14 - 40 - 11 - 14)
	f.where = UI.Text(f, "small")
	f.where:SetPoint("TOPLEFT", f.kind, "BOTTOMLEFT", 0, -3)
	f.where:SetWidth(NP_W - 14 - 40 - 11 - 14)
	f.where:SetTextColor(T.ink[1], T.ink[2], T.ink[3])
	f.armor = UI.Text(f, "smallBold")
	f.armor:SetPoint("TOPLEFT", f.icon, "BOTTOMLEFT", 0, -8)
	-- a fight paused the call near its end (decision 157): a callout with a lavender bar, as in the main window
	f.fight = CreateFrame("Frame", nil, f)
	f.fight:SetWidth(NP_IN)
	local fbg = f.fight:CreateTexture(nil, "BACKGROUND")
	fbg:SetAllPoints(f.fight)
	fbg:SetColorTexture(BOX.notice.fill[1], BOX.notice.fill[2], BOX.notice.fill[3], 1)
	local fbar = f.fight:CreateTexture(nil, "BORDER")
	fbar:SetColorTexture(T.gem2[1], T.gem2[2], T.gem2[3], 1)
	fbar:SetWidth(3)
	fbar:SetPoint("TOPLEFT", f.fight, "TOPLEFT", 0, 0)
	fbar:SetPoint("BOTTOMLEFT", f.fight, "BOTTOMLEFT", 0, 0)
	f.fight.text = UI.Text(f.fight, "small")
	f.fight.text:SetPoint("TOPLEFT", f.fight, "TOPLEFT", 13, -7)
	f.fight.text:SetWidth(NP_IN - 13 - 10)
	f.fight.text:SetTextColor(T.ink[1], T.ink[2], T.ink[3])
	f.fight:Hide()
	-- Need and Pass, the same size, across the window
	local half = math.floor((NP_IN - 8) / 2)
	f.need = UI.Button(f, L["Need"], half, 42)
	f.pass = UI.Button(f, L["Pass"], half, 42)
	f.need:GetFontString():SetFontObject(UI.F.section)
	f.pass:GetFontString():SetFontObject(UI.F.section)
	f.need:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -NP_NEED_TOP)
	f.pass:SetPoint("LEFT", f.need, "RIGHT", 8, 0)
	-- the time: a bar across, and the seconds under it at the right, in gold, then red for the last ten
	f.track = f:CreateTexture(nil, "BORDER")
	f.track:SetColorTexture(T.sep[1], T.sep[2], T.sep[3], 1)
	f.track:SetHeight(5)
	f.track:SetPoint("TOPLEFT", f.need, "BOTTOMLEFT", 0, -10)
	f.track:SetWidth(NP_IN)
	-- in place of Need and Pass, for someone watching a call that doesn't ask them (decision 214)
	f.watch = UI.Text(f, "smallBold")
	f.watch:SetWidth(NP_IN)
	f.watch:SetTextColor(T.dim[1], T.dim[2], T.dim[3])
	f.watch:Hide()
	f.bar = f:CreateTexture(nil, "ARTWORK")
	f.bar:SetTexture(WHITE)
	f.bar:SetVertexColor(T.gold[1], T.gold[2], T.gold[3], 1)
	f.bar:SetHeight(5)
	f.bar:SetPoint("TOPLEFT", f.track, "TOPLEFT", 0, 0)
	f.secs = UI.Text(f, "smallBold")
	f.secs:SetPoint("TOPRIGHT", f.track, "BOTTOMRIGHT", 0, -6)
	f.secs:SetJustifyH("RIGHT")
	f.answers = UI.Text(f, "small")
	f.answers:SetPoint("TOPLEFT", f.track, "BOTTOMLEFT", 0, -26)
	f.answers:SetWidth(NP_IN)
	f.answers:SetSpacing(3)
	-- decision 167: "+N more" under a long list of answers opens it, and Show fewer closes it
	f.more = UI.Button(f, "", 80, 18, function()
		local call = ns.Sync.call
		f.moreOpen = (f.moreOpen ~= (call and call.id)) and (call and call.id) or nil
		D.NeedOrPassRefresh()
	end, "link")
	f.more:SetPoint("TOPLEFT", f.answers, "BOTTOMLEFT", 0, -4)
	f.more:Hide()
	-- an answer puts the window away at once (decision 171; Shweep, 9 Dec: "when you pass or need the pop up should go
	-- away", "close at once"); Show Need or Pass brings it back to switch while the call is open
	local function answer(a)
		if ns.Sync.Answer(a) then
			-- (it stays, with the answer lit up, for someone who picked to see who's bidding: decision 214)
			if ns.you and ns.you.watch then D.NeedOrPassRefresh() else f:Hide() end
			ns.Signal("Call")
		else
			D.NeedOrPassRefresh()
		end
	end
	f.need:SetScript("OnClick", function() answer("N") end)
	f.pass:SetScript("OnClick", function() answer("P") end)
	f:Hide()
	return f
end

-- the answers so far; open: every name (decision 167). Also returns how many names are left out, and whether a list
-- is long enough to be cut at all
local function answersText(open)
	local call = ns.Sync.call
	if not call then return "", 0, false end
	local need, passed = {}, {}
	for _, a in pairs(call.raw) do
		if a.a == "N" then need[#need + 1] = a.name else passed[#passed + 1] = a.name end
	end
	table.sort(need); table.sort(passed)
	local parts, hidden = {}, 0
	local function add(label, color, names)
		if #names == 0 then return end
		local text, more = UI.Shorten(names, open)
		hidden = hidden + more
		parts[#parts + 1] = UI.Color(label, color) .. "\n" .. UI.Color(text, T.no)
	end
	add(L["Need"], T.P, need)
	add(L["Passed"], T.dim, passed)
	return #parts > 0 and table.concat(parts, "\n") or L["No answers yet."], hidden, #need > UI.MORE_AT or #passed > UI.MORE_AT
end

-- My place on the call's List among the classes that can use its item (decision 211; asked for on GitHub, issue 9), when
-- that says something my Position doesn't: some above me can't use it, and I can
function D.AmongClasses(G, call)
	if not (G and call and call.lid) or call.myUse == "cant" then return nil end
	local item, me = ns.Sync.CallItem(call), E.PlayerOfChar(G, ns.Me())
	if not me or ns.Raid.MyUse(item) == "cant" then return nil end
	local l = G.lists[call.lid]
	local alts = l and ns.Raid.Alts(G, l.set) or {}
	local n = E.PlaceAmongClasses(G, call.lid, me, item, function(pid) return alts[pid] and alts[pid].class end)
	return n and n ~= E.IndexOf(l.order, me) and n or nil
end

-- Why there's no Need or Pass for me in a call I'm watching (decision 214), nil when I'm asked
local function watchLine(call)
	local mine = call.raw[E.Key(ns.Me())]
	if mine and mine.auto then
		return mine.auto == "armor" and L["It's not your armor type, so CrownFall passed for you."] or L["You can't use this item, so CrownFall passed for you."]
	end
	if not call.notAsked then return nil end
	if call.myStatus == "W" then return L["The Waitlist isn't asked."] end
	return L["You're not asked this time."]
end

function D.NeedOrPassRefresh()
	if not np or not np:IsShown() then return end
	local call = ns.Sync.call
	if not call then np:Hide(); return end
	local G = ns.Guild()
	local item = ns.Sync.CallItem(call)
	np.icon:SetItem(item)
	local r, g, b = ns.Raid.QualityColor(item and item.q)
	np.item:SetText(item and (item.name or ("item " .. item.id)) or "?")
	np.item:SetTextColor(r, g, b)
	local pos
	if G and call.lid then
		local me = E.PlayerOfChar(G, ns.Me())
		local l = G.lists[call.lid]
		pos = me and l and E.IndexOf(l.order, me)
	end
	local among = pos and D.AmongClasses(G, call)
	np.where:SetText(among and string.format(L["%s List. You're %s, %s among this item's classes."], call.list or "?", C.Ordinal(pos), C.Ordinal(among))
		or pos and string.format(L["%s List. You're %s."], call.list or "?", C.Ordinal(pos)) or string.format(L["%s List."], call.list or "?"))
	-- what kind of item it is, in the game's words (decision 179)
	np.kind:SetText(item and ns.Raid.ItemKind(item) or "")
	-- a long item name or List line wraps: the armor line and the buttons go below it, not under it (self-audit C12)
	local textH = (np.item:GetStringHeight() or 16) + 3 + (np.kind:GetStringHeight() or 12) + 3 + (np.where:GetStringHeight() or 14)
	local y = NP_BAR_H + 12 + math.max(40, textH) + 8
	if call.myUse == "armor" then
		np.armor:SetText(UI.Color(L["Not your armor type."], UI.COLORS.red))
		np.armor:ClearAllPoints()
		np.armor:SetPoint("TOPLEFT", np, "TOPLEFT", 14, -y)
		np.armor:Show()
		y = y + (np.armor:GetStringHeight() or 14) + 14
	else
		np.armor:Hide()
		y = y + 6
	end
	-- held for raiders still in a fight (decision 158), or given at least 10 seconds after one (decision 157)
	local afterFight = ns.Sync.HoldLine() or ns.Sync.AfterFightLine()
	if afterFight then
		np.fight.text:SetText(afterFight)
		local h = math.floor((np.fight.text:GetStringHeight() or 14) + 14 + 0.5)
		np.fight:SetHeight(h)
		np.fight:ClearAllPoints()
		np.fight:SetPoint("TOPLEFT", np, "TOPLEFT", 14, -math.floor(y + 0.5))
		np.fight:Show()
		y = y + h + 10
	else
		np.fight:Hide()
	end
	local needTop = math.max(NP_NEED_TOP, math.floor(y + 0.5))
	np.need:ClearAllPoints()
	np.need:SetPoint("TOPLEFT", np, "TOPLEFT", 14, -needTop)
	local mine = call.raw[E.Key(ns.Me())]
	UI.SetStyle(np.need, mine and mine.a == "N" and "default" or "primary", mine and mine.a == "N" and NEED_ON or nil)
	UI.SetStyle(np.pass, "default", mine and mine.a == "P" and PASS_ON or nil)
	np.need:GetFontString():SetFontObject(UI.F.section)
	np.pass:GetFontString():SetFontObject(UI.F.section)
	-- bidding ended, and it stays a moment longer (decision 214)
	local ended = not call.open or call.timeUp
	np.need:SetEnabled(not ended)
	np.pass:SetEnabled(not ended)
	-- Need and Pass, or why there are none
	local note = watchLine(call)
	np.need:SetShown(not note)
	np.pass:SetShown(not note)
	np.watch:SetShown(note ~= nil)
	local barTop = needTop + 42 + 10
	if note then
		np.watch:SetText(note)
		np.watch:ClearAllPoints()
		np.watch:SetPoint("TOPLEFT", np, "TOPLEFT", 14, -(needTop + 1))
		barTop = needTop + math.floor((np.watch:GetStringHeight() or 12) + 0.5) + 12
	end
	np.track:ClearAllPoints()
	np.track:SetPoint("TOPLEFT", np, "TOPLEFT", 14, -barTop)
	local left = ended and 0 or ns.Sync.Left()
	local n = math.ceil(left)
	np.secs:SetText(ended and L["Bidding ended"] or n == 1 and L["1 second left"] or string.format(L["%d seconds left"], n))
	local c = ended and T.dim or n <= 10 and UI.COLORS.red or T.gold
	np.secs:SetTextColor(c[1], c[2], c[3])
	np.bar:SetVertexColor(c[1], c[2], c[3], 1)
	local full = math.max(1, call.secs or 60)
	np.bar:SetWidth(math.max(1, NP_IN * left / full))
	local text, hidden, long = answersText(np.moreOpen ~= nil and np.moreOpen == call.id)
	np.answers:SetText(text)
	local h = barTop + 5 + 26 + np.answers:GetStringHeight() + 16
	if long then
		np.more:SetText(hidden > 0 and string.format(L["+%d more"], hidden) or L["Show fewer"])
		UI.FitButton(np.more)
		np.more:Show()
		h = h + 22
	else
		np.more:Hide()
	end
	np:SetHeight(h)
end

-- open: true to show (a new call, or Show Need or Pass), false to put it away; paused: a fight started
function D.NeedOrPass(open, paused)
	np = np or makeNP()
	if open then
		if ns.InFight() then return end
		local call = ns.Sync.call
		if not call or not call.open then np:Hide(); return end
		np.ending = nil
		np:Show()
		np:Raise()
		D.NeedOrPassRefresh()
	else
		np:Hide()
	end
	ns.Signal("Call")
end

-- The call ended: the window goes away, or a few seconds later for someone who picked to see who's bidding, so they see
-- how it came out (decision 214)
D.WATCH_END = 5
function D.CallEnded()
	local call = ns.Sync.call
	if not (np and np:IsShown() and call and ns.you and ns.you.watch) then D.NeedOrPass(false); return end
	if np.ending then return end
	local mine = {}
	np.ending = mine
	D.NeedOrPassRefresh()
	ns.After(D.WATCH_END, function()
		if np.ending ~= mine then return end
		np.ending = nil
		np:Hide()
		ns.Signal("Call")
	end)
end

function D.NeedOrPassShown() return np and np:IsShown() end

ns.Listen("CallTick", D.NeedOrPassRefresh)
ns.Listen("Call", D.NeedOrPassRefresh)
ns.On("PLAYER_REGEN_DISABLED", function() if np and np:IsShown() then np:Hide() end end)

-- ---------------------------------------------------------------- a small menu (one frame, reused; decision 58)
-- items: { { text, fn, checked = true/false/nil, radio (one of a group: round, with a dot), disabled, why, tip, keep (stay
-- open), title, note (dim words) } }
-- opts (decision 126): find = { text, hint, fn(text) }: a box above the list, which stays put while the list scrolls,
-- and redraws the list (from refresh) as you type; maxH: how tall the menu gets before it scrolls

local menu
local function makeMenu()
	local f = CreateFrame("Frame", "CrownFallMenu", UIParent, "BackdropTemplate")
	f:SetFrameStrata("FULLSCREEN_DIALOG")
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	UI.Panel(f, hex("1a1a1f"))
	f.body = UI.Body(f)
	f.body.scroll:SetPoint("TOPLEFT", 4, -4)
	f.body.scroll:SetPoint("BOTTOMRIGHT", -4, 4)
	if f.body.scroll.ScrollBar then f.body.scroll.ScrollBar:Hide() end
	-- the find box (decision 126): typing narrows the list and brings it back to its top
	f.find = UI.Edit(f, 200, 26)
	f.find:SetPoint("TOPLEFT", 8, -6)
	f.find:Hide()
	f.find:SetScript("OnTextChanged", function(box, user)
		UI.EditHint(box)
		if not user or not f.opts or not f.opts.find then return end
		if ns.InFight() then f:Hide(); return end
		f.opts.find.fn(box:GetText() or "")
		f.redraw = true
		f.toTop = true
		UI.Menu(f.anchor, f.refresh and f.refresh() or f.items, f.width, f.refresh, f.opts)
	end)
	f.find:SetScript("OnEnterPressed", function(box) box:ClearFocus() end)
	f:SetScript("OnHide", function() if f.find:HasFocus() then f.find:ClearFocus() end end)
	-- measures a choice's words, never shown (decision 129)
	f.measure = f:CreateFontString(nil, "OVERLAY")
	f.measure:SetWordWrap(false)
	f.measure:Hide()
	-- Escape closes it, other keys go on to the game; the game won't let the keys be steered in combat, so then it
	-- leaves them be (self-audit C19)
	f:SetScript("OnKeyDown", function(self, key)
		if InCombatLockdown and InCombatLockdown() then
			if key == "ESCAPE" then self:Hide() end
			return
		end
		self.passes = key ~= "ESCAPE"
		self:SetPropagateKeyboardInput(self.passes)
		if key == "ESCAPE" then self:Hide() end
	end)
	f:SetScript("OnUpdate", function(self)
		if IsMouseButtonDown and (IsMouseButtonDown("LeftButton") or IsMouseButtonDown("RightButton")) then
			if not self:IsMouseOver() and not (self.anchor and self.anchor:IsMouseOver()) then self:Hide() end
		end
	end)
	f:Hide()
	return f
end

-- Decision 129: a menu is as wide as its longest choice needs, from the width asked for up to MENU_WIDE; a choice
-- longer than that wraps onto more lines. The inside of a menu is 32 narrower than the menu (its edge and padding).
local MENU_WIDE = 420
local function wordsWide(f, text, font)
	f.measure:SetFontObject(UI.Font(font))
	f.measure:SetText(text or "")
	return f.measure:GetStringWidth() or 0
end
local function menuWidth(f, items, asked)
	local w = asked
	for _, it in ipairs(items) do
		local need
		if it.title then need = wordsWide(f, it.text, "tinyBold") + 34
		elseif it.note or it.rule then need = nil
		elseif it.checked ~= nil then need = wordsWide(f, it.text, "body") + 24 + 34
		else need = wordsWide(f, it.text, "bold") + 20 + 34 end
		if need and need > w then w = need end
	end
	return math.min(MENU_WIDE, math.max(asked, math.ceil(w)))
end

function UI.Menu(anchor, items, width, refresh, opts)
	-- in a fight only a menu for looking around opens (opts.fight: the Filters, the List Sets and the tasks, decision
	-- 212), and a fight that starts closes an open one (below)
	local looks = opts and opts.fight or false
	if ns.InFight() and not looks then return end
	menu = menu or makeMenu()
	local f = menu
	-- it takes the keyboard only while other keys go on to the game, which can't be set in combat: there it takes none
	-- unless that was set before
	if not (InCombatLockdown and InCombatLockdown()) then f.passes = true; f:SetPropagateKeyboardInput(true) end
	f:EnableKeyboard(f.passes == true)
	if f:IsShown() and f.anchor == anchor and not f.redraw then f:Hide(); return end
	local again = f.redraw
	-- the width asked for is kept, so a menu redrawn as you tick or type works it out again from the same start
	f.asked = again and f.asked or width or 220
	f.anchor, f.items, f.refresh, f.opts = anchor, items, refresh, opts
	-- and it doesn't narrow while it's open, so the choices don't jump about as a search narrows them
	f.width = math.max(menuWidth(f, items, f.asked), again and f.width or 0)
	f.redraw = nil
	f:SetWidth(f.width)
	f:ClearAllPoints()
	-- the size of what opened it: the main window's or the crown's (decision 153)
	local rel = 1
	local pe = UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()
	if anchor.GetEffectiveScale and pe and pe > 0 then rel = anchor:GetEffectiveScale() / pe end
	f:SetScale(rel)
	-- opened from the right of the screen (the tasks icon), it grows to the left, so a wide menu stays by its button
	local ax = anchor.GetCenter and anchor:GetCenter()
	local sw = UIParent.GetWidth and UIParent:GetWidth()
	if ax and sw and sw > 0 and ax * rel > sw * 0.6 then
		f:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -2)
	else
		f:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
	end
	f:SetSize(f.width, 40)
	local find = opts and opts.find
	local top = find and 36 or 0
	if find then
		f.find:SetWidth(f.width - 16)
		if not again and f.find:GetText() ~= (find.text or "") then f.find:SetText(find.text or "") end
		UI.EditHint(f.find, find.hint or "")
		f.find:Show()
	else
		if f.find:HasFocus() then f.find:ClearFocus() end
		f.find:Hide()
	end
	f.body.scroll:ClearAllPoints()
	f.body.scroll:SetPoint("TOPLEFT", 4, -4 - top)
	f.body.scroll:SetPoint("BOTTOMRIGHT", -4, 4)
	f.body.scroll:SetWidth(f.width - 8)
	local b = f.body
	b:Begin()
	for _, it in ipairs(items) do
		if it.title then
			b:Label(it.text, T.gold)
		elseif it.note then
			b:Dim(it.text, { width = f.width - 32 })
		elseif it.rule then
			-- a thin line between parts of a menu (decision 136)
			b:Rule()
		elseif it.checked ~= nil then
			b:Check(it.text, it.checked, function(on)
				if ns.InFight() and not looks then f:Hide(); return end
				it.fn(on)
				if it.keep then f.redraw = true; UI.Menu(anchor, f.refresh and f.refresh() or items, f.width, f.refresh, f.opts) else f:Hide() end
			end, { disabled = it.disabled, tip = it.tip, radio = it.radio })
			-- why it can't be ticked, nested under its choice as in the mockup: small grey words with a small lock, lined
			-- up with the choice's label and close under it, with more room before the next choice (Shweep, 8 Dec)
			if it.disabled and it.why then
				b:Gap(-4)
				b:Indent(24)
				b:Row(13)
				b:Glyph(UI.ICON.lock, 9, T.dim)
				b:Text(it.why, { font = "small", color = T.dim, width = b:RowRoom() })
				b:EndRow()
				b:Indent(0)
				b:Gap(4)
			end
		else
			b:Button(it.text, function() f:Hide(); if looks or not ns.InFight() then it.fn() end end, { w = f.width - 32, h = 26, style = "ghost", disabled = it.disabled, why = it.why, tip = it.tip, left = true })
		end
	end
	b:End()
	local need = b.content:GetHeight() + 10
	local maxH = (opts and opts.maxH or 420) - top
	f:SetHeight(math.min(maxH, need) + top)
	-- a new search starts at the top of what it found
	if f.toTop then f.toTop = nil; f.body.scroll:SetVerticalScroll(0) end
	-- the bar was worked out at End, before the menu took its height: look again, and with everything in view there's
	-- no bar (a stale thumb showed in the Filter menu, Shweep, 8 Dec)
	UI.ScrollUpdate(f.body.scroll)
	if need <= maxH then
		f.body.scroll:SetVerticalScroll(0)
		if f.body.scroll.bar then f.body.scroll.bar:Hide() end
	end
	f:Show()
	f:Raise()
end
-- A menu that redraws itself after each tick: make() returns the items
function UI.LiveMenu(anchor, make, width, opts)
	UI.Menu(anchor, make(), width, make, opts)
end
function UI.HideMenu() if menu then menu:Hide() end end
ns.On("PLAYER_REGEN_DISABLED", UI.HideMenu)
-- a boss fight can start without combat: it closes the menu too
ns.On("ADDON_RESTRICTION_STATE_CHANGED", function() if ns.InFight() then UI.HideMenu() end end)
