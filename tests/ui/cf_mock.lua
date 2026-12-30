-- A small mock of the WoW: Forever client, enough to load every CrownFall file from the TOC and drive the window.
-- Strict: a frame method the mock doesn't know raises an error, so a typo in CrownFall shows up here.
-- Mock results show CrownFall's behaviour against this mock, not the real game.
local M = { frames = {}, events = {}, sent = {}, refused = {}, chat = {}, printed = {}, timers = {}, now = 1765000000, clock = 100,
	combat = false, restricted = {}, group = {}, roster = {}, guild = "Barrow Deeps", rank = 0, me = { "Ada", "Brightwater" },
	myClass = "PALADIN", instance = nil, loot = {}, equipped = {}, cursor = nil, items = {} }
_G.MOCK = M

local function noop() end
local unpack = unpack or table.unpack

-- ---------------------------------------------------------------- time and timers

_G.GetTime = function() return M.clock end
_G.GetFramerate = function() return 60 end
_G.securecallfunction = function(f, ...) return f(...) end
-- the game's xpcall passes extra arguments on, as Lua 5.2 does; plain Lua 5.1's doesn't
local xpcall51 = xpcall
_G.xpcall = function(f, h, ...)
	local n, args = select("#", ...), { ... }
	return xpcall51(function() return f(unpack(args, 1, n)) end, h)
end
_G.CallErrorHandler = function(e) return geterrorhandler()(e) end
_G.GetServerTime = function() return math.floor(M.now) end  -- the game gives whole seconds
-- Advance the clocks and run every timer that's due (tickers repeat)
function M.Advance(secs)
	local target = M.clock + secs
	while true do
		local next, idx
		for i, t in ipairs(M.timers) do
			if not t.cancelled and t.at <= target and (not next or t.at < next.at) then next, idx = t, i end
		end
		if not next then break end
		M.now = M.now + (next.at - M.clock)
		M.clock = next.at
		if next.every then next.at = next.at + next.every else table.remove(M.timers, idx) end
		next.fn(next)
	end
	M.now = M.now + (target - M.clock)
	M.clock = target
	-- OnUpdate runs on shown frames (ChatThrottleLib sends its queue from one)
	for _ = 1, 3 do
		for _, f in ipairs(M.frames) do
			if f.scripts.OnUpdate and f:IsVisible() then f.scripts.OnUpdate(f, secs / 3) end
		end
	end
end
_G.C_Timer = {
	After = function(secs, fn) M.timers[#M.timers + 1] = { at = M.clock + math.max(secs, 0.001), fn = function() fn() end } end,
	NewTicker = function(secs, fn)
		local t = { at = M.clock + secs, every = secs }
		t.fn = function(self) fn(self) end
		t.Cancel = function(self) self.cancelled = true end
		t.IsCancelled = function(self) return self.cancelled end
		M.timers[#M.timers + 1] = t
		return t
	end,
	NewTimer = function(secs, fn)
		local t = { at = M.clock + secs }
		t.fn = function(self) fn(self) end
		t.Cancel = function(self) self.cancelled = true end
		M.timers[#M.timers + 1] = t
		return t
	end,
}

-- ---------------------------------------------------------------- regions and frames

-- Text is measured from its font's size: Roboto Condensed is narrow, the game's own fonts a little wider
local function fontOf(r)
	local f = r.fontSize and { size = r.fontSize, file = r.fontFile } or r.font
	if type(f) == "string" then f = _G[f] end
	if type(f) == "table" and f.size then return f.size, f.file or "" end
	return 12, ""
end
M.FontOf = fontOf
-- the addon's fonts are sized per character from their measured widths; the game's own fonts are a little wider
local WIDTHS = require("cf_fontwidths")
-- wrap: the width its lines wrap at, each on its own as the game does, or nil
local function textSize(s, r, wrap)
	s = tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "  ")
	local size, file = 12, ""
	if r then size, file = fontOf(r) end
	local table_ = file:find("Condensed") and (file:find("Bold") and WIDTHS.bold or WIDTHS.regular) or (file:find("Marcellus") and WIDTHS.marcellus)
	local lines, longest = 0, 0
	for line in (s .. "\n"):gmatch("(.-)\n") do
		local w = 0
		if table_ then
			for i = 1, #line do w = w + (table_[line:byte(i) - 31] or 0.5) end
		else
			w = #line * 0.55
		end
		longest = math.max(longest, w)
		w = math.floor(w * size + 0.5)
		lines = lines + (wrap and w > wrap and math.ceil(w / wrap) or 1)
	end
	return math.floor(longest * size + 0.5), math.floor(lines * size * 1.25 + 0.5)
end

local REGION = {}
local function region(kind)
	local r = { kind = kind, shown = true, points = {} }
	return setmetatable(r, { __index = function(_, k)
		local f = REGION[k]
		if f then return f end
		if type(k) == "string" and k:find("^%u") then error("mock: unknown region method " .. tostring(k), 2) end
		return nil
	end })
end
function REGION.SetTexture(self, p) self.texture = p end
function REGION.SetAtlas(self, a) self.atlas = a end
function REGION.SetVertexColor(self, r, g, b, a) self.color = { r, g, b, a } end
-- the game's shading from one colour to another across a texture; the colours are ColorMixin objects
function REGION.SetGradient(self, orient, minC, maxC)
	self.gradient = { orient = orient, min = { minC:GetRGBA() }, max = { maxC:GetRGBA() } }
end
function REGION.SetSnapToPixelGrid(self, on) self.snap = on end
function REGION.SetTexelSnappingBias(self, b) self.snapBias = b end
function REGION.GetVertexColor(self) local c = self.color or { 1, 1, 1, 1 }; return c[1], c[2], c[3], c[4] end
function REGION.SetColorTexture(self, r, g, b, a) self.color = { r, g, b, a } end
function REGION.SetTexCoord(self, ...) self.tc = { ... } end
function REGION.SetAllPoints(self, rel) self.points = { { "TOPLEFT", rel or self.parent, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", rel or self.parent, "BOTTOMRIGHT", 0, 0 } } end
function REGION.SetPoint(self, ...) self.points[#self.points + 1] = { ... } end
function REGION.ClearAllPoints(self) self.points = {} end
function REGION.SetSize(self, w, h) self.w, self.h = w, h end
function REGION.SetWidth(self, w) self.w = w end
function REGION.SetHeight(self, h) self.h = h end
function REGION.GetWidth(self) return self.w or 20 end
function REGION.GetHeight(self) return self.h or 12 end
function REGION.Show(self) self.shown = true end
function REGION.Hide(self) self.shown = false end
function REGION.IsShown(self) return self.shown end
function REGION.SetShown(self, v) self.shown = v and true or false end
function REGION.SetAlpha(self, a) self.alpha = a end
function REGION.SetDrawLayer(self, layer, sub) self.layer, self.sub = layer, sub end
function REGION.SetBlendMode() end
function REGION.SetDesaturated() end
function REGION.GetParent(self) return self.parent end
function REGION.IsVisible(self) return self.shown and (not self.parent or self.parent:IsVisible()) end
-- font strings
function REGION.SetText(self, t) self.text = t end
function REGION.GetText(self) return self.text end
function REGION.SetFontObject(self, o) self.font = o; self.fontSize, self.fontFile = nil, nil end
function REGION.SetFont(self, file, size) self.fontFile, self.fontSize = file, size; return true end
function REGION.GetFont(self) local size, file = fontOf(self); return file, size, "" end
function REGION.SetShadowOffset() end
function REGION.SetShadowColor() end
function REGION.SetSpacing() end
function REGION.SetMaxLines() end
function REGION.SetTextColor(self, r, g, b) self.textColor = { r, g, b } end
function REGION.SetJustifyH(self, j) self.justify = j end
function REGION.SetJustifyV(self, v) self.justifyV = v end
function REGION.SetWordWrap(self, v) self.wordWrap = v end
function REGION.SetNonSpaceWrap() end
function REGION.GetStringWidth(self) local w = textSize(self.text, self); return w end
function REGION.GetUnboundedStringWidth(self) local w = textSize(self.text, self); return w end
function REGION.GetStringHeight(self)
	-- it wraps onto more lines, unless word wrap is off (then the game cuts it short with "...", on one line)
	local width = self.w or 0
	local _, h = textSize(self.text, self, width > 0 and self.wordWrap ~= false and width or nil)
	return h
end

local FRAME = {}
local function frame(kind, name, parent, template)
	local f = { kind = kind, name = name, parent = parent, template = template, scripts = {}, events = {}, points = {},
		children = {}, regions = {}, shown = true, w = 100, h = 20, level = parent and ((parent.level or 0) + 1) or 0 }
	setmetatable(f, { __index = function(_, k)
		local fn = FRAME[k]
		if fn then return fn end
		if type(k) == "string" and k:find("^%u") then error("mock: unknown " .. kind .. " method " .. tostring(k), 2) end
		return nil
	end })
	if parent then parent.children[#parent.children + 1] = f end
	if name then _G[name] = f end
	M.frames[#M.frames + 1] = f
	if template and template:find("UIPanelButtonTemplate") then
		f.fontString = region("FontString"); f.fontString.parent = f
	end
	if kind == "ScrollFrame" then f.ScrollBar = frame("Slider", nil, f) end
	if template == "UICheckButtonTemplate" then f.checked = false end
	if template == "UIPanelCloseButton" then f.scripts.OnClick = function() if f.parent then f.parent:Hide() end end end
	return f
end
function FRAME.SetScript(self, k, fn) self.scripts[k] = fn end
function FRAME.GetScript(self, k) return self.scripts[k] end
function FRAME.HookScript(self, k, fn)
	local old = self.scripts[k]
	self.scripts[k] = function(...) if old then old(...) end fn(...) end
end
function FRAME.RegisterEvent(self, e) self.events[e] = true end
function FRAME.UnregisterEvent(self, e) self.events[e] = nil end
function FRAME.UnregisterAllEvents(self) self.events = {} end
function FRAME.IsEventRegistered(self, e) return self.events[e] or false end
function FRAME.Show(self)
	local was = self:IsVisible()
	self.shown = true
	if not was and self:IsVisible() and self.scripts.OnShow then self.scripts.OnShow(self) end
end
function FRAME.Hide(self)
	local was = self:IsVisible()
	self.shown = false
	if was and self.scripts.OnHide then self.scripts.OnHide(self) end
	-- as in the game, a box that goes out of sight lets go of the keyboard
	if M.focus and not M.focus:IsVisible() then M.focus = nil end
end
function FRAME.SetShown(self, v) if v then self:Show() else self:Hide() end end
function FRAME.IsShown(self) return self.shown end
function FRAME.IsVisible(self)
	local x = self
	while x do if not x.shown then return false end x = x.parent end
	return true
end
function FRAME.SetPoint(self, ...) self.points[#self.points + 1] = { ... } end
function FRAME.ClearAllPoints(self) self.points = {} end
function FRAME.GetPoint(self, i) local p = self.points[i or 1]; if p then return unpack(p) end end
function FRAME.GetNumPoints(self) return #self.points end
function FRAME.SetAllPoints(self, rel) self.points = { { "TOPLEFT", rel or self.parent, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", rel or self.parent, "BOTTOMRIGHT", 0, 0 } } end
-- M.scrollClamp (decision 183's sets turn it on): the game's own scroll limit, worked out from the page when the child
-- is set, when the scroll frame's size changes and on UpdateScrollChildRect, and nowhere else; the scroll stops there
local function gameRange(self)
	local c = self.child
	return math.max(0, (c and c.h or 0) - (self.h or 0))
end
function FRAME.SetSize(self, w, h) self.w, self.h = w, h; if self.kind == "ScrollFrame" then self.grange = gameRange(self) end end
function FRAME.SetWidth(self, w) self.w = w end
function FRAME.SetHeight(self, h) self.h = h; if self.kind == "ScrollFrame" then self.grange = gameRange(self) end end
function FRAME.GetWidth(self) return self.w end
function FRAME.GetHeight(self) return self.h end
function FRAME.GetSize(self) return self.w, self.h end
-- A frame placed by its corner on the screen's bottom left reads its edges from there, in its own units, as the game
-- does (decision 153: sizes keep places); anything else reads as a fixed spot
local function cornerPoint(self)
	local p = self.points[1]
	if p and p[2] == _G.UIParent and p[3] == "BOTTOMLEFT" and (p[1] == "TOPLEFT" or p[1] == "BOTTOMLEFT") then return p end
end
function FRAME.GetLeft(self) local p = cornerPoint(self); if p then return p[4] end return 300 end
function FRAME.GetTop(self)
	local p = cornerPoint(self)
	if p then return p[1] == "TOPLEFT" and p[5] or (p[5] + (self.h or 0)) end
	return 800
end
function FRAME.GetBottom(self)
	local p = cornerPoint(self)
	if p then return p[1] == "BOTTOMLEFT" and p[5] or (p[5] - (self.h or 0)) end
	return 400
end
function FRAME.GetRight() return 900 end
function FRAME.GetCenter() return 600, 600 end
-- its own size times each parent's (decision 153)
function FRAME.GetEffectiveScale(self)
	local s, f = 1, self
	while f do s = s * (f.scale or 1); f = f.parent end
	return s
end
function FRAME.SetScale(self, s) self.scale = s end
function FRAME.GetScale(self) return self.scale or 1 end
function FRAME.SetParent(self, p) self.parent = p end
function FRAME.GetParent(self) return self.parent end
function FRAME.GetName(self) return self.name end
function FRAME.GetObjectType(self) return self.kind end
function FRAME.SetAlpha(self, a) self.alpha = a end
function FRAME.GetAlpha(self) return self.alpha or 1 end
function FRAME.SetFrameStrata(self, s) self.strata = s end
function FRAME.GetFrameStrata(self) return self.strata or "MEDIUM" end
function FRAME.SetFrameLevel(self, l) self.level = l end
function FRAME.GetFrameLevel(self) return self.level end
function FRAME.SetToplevel() end
function FRAME.SetFixedFrameStrata() end
function FRAME.SetFixedFrameLevel() end
function FRAME.SetDontSavePosition() end
function FRAME.SetClampedToScreen() end
function FRAME.SetClampRectInsets() end
function FRAME.EnableMouse(self, on) self.mouse = on end
function FRAME.EnableMouseWheel() end
function FRAME.SetMovable(self, v) self.movable = v end
function FRAME.SetResizable(self, v) self.resizable = v end
function FRAME.IsMovable(self) return self.movable end
function FRAME.SetUserPlaced() end
function FRAME.RegisterForDrag() end
function FRAME.RegisterForClicks() end
function FRAME.StartMoving() end
function FRAME.StopMovingOrSizing() end
function FRAME.Raise() end
function FRAME.Lower() end
function FRAME.IsMouseOver(self) return self.mouseOver or false end
function FRAME.SetHitRectInsets() end
function FRAME.EnableKeyboard(self, on) self.keyboard = on end
function FRAME.SetPropagateKeyboardInput() end
function FRAME.SetBackdrop(self, b) self.backdrop = b end
function FRAME.SetBackdropColor(self, ...) self.bg = { ... } end
function FRAME.SetBackdropBorderColor(self, ...) self.edge = { ... } end
function FRAME.SetClipsChildren() end
function FRAME.SetID(self, id) self.id = id end
function FRAME.GetID(self) return self.id or 0 end
function FRAME.CreateTexture(self, name, layer)
	local t = region("Texture"); t.parent = self; t.layer = layer
	self.regions[#self.regions + 1] = t
	if name then _G[name] = t end
	return t
end
function FRAME.CreateFontString(self, name, layer, font)
	local t = region("FontString"); t.parent = self; t.font = font
	self.regions[#self.regions + 1] = t
	if name then _G[name] = t end
	return t
end
function FRAME.CreateMaskTexture(self) return self:CreateTexture() end
local ANIM = {}
local function anim()
	return setmetatable({}, { __index = function(_, k)
		if ANIM[k] then return ANIM[k] end
		if type(k) == "string" and k:find("^%u") then return function() end end
	end })
end
function ANIM.CreateAnimation() return anim() end
function FRAME.CreateAnimationGroup() return anim() end
function FRAME.GetChildren(self) return unpack(self.children) end
function FRAME.GetRegions(self) return unpack(self.regions) end
function FRAME.SetAttribute(self, k, v) self.attr = self.attr or {}; self.attr[k] = v end
function FRAME.GetAttribute(self, k) return self.attr and self.attr[k] end
-- buttons
function FRAME.SetText(self, t) self.text = t; if self.fontString then self.fontString.text = t end end
function FRAME.GetText(self) return self.text end
function FRAME.GetFontString(self) return self.fontString end
function FRAME.SetFontString(self, fs) self.fontString = fs; fs.text = self.text end
function FRAME.SetCheckedTexture(self, t) self.checkedTex = t end
function FRAME.SetDisabledCheckedTexture() end
function FRAME.SetTextColor(self, r, g, b) self.textColor = { r, g, b } end
function FRAME.SetNormalTexture() end
function FRAME.SetPushedTexture() end
function FRAME.SetHighlightTexture() end
function FRAME.SetDisabledTexture() end
function FRAME.GetNormalTexture(self) return region("Texture") end
function FRAME.GetHighlightTexture(self) return region("Texture") end
function FRAME.SetNormalFontObject() end
function FRAME.SetHighlightFontObject() end
function FRAME.SetDisabledFontObject() end
-- Enabling or disabling fires OnEnable and OnDisable when the state changes, as the game does
function FRAME.SetEnabled(self, on)
	local was = self.enabled ~= false
	self.enabled = on and true or false
	if was ~= self.enabled then
		local fn = self.scripts[self.enabled and "OnEnable" or "OnDisable"]
		if fn then fn(self) end
	end
end
function FRAME.Enable(self) self:SetEnabled(true) end
function FRAME.Disable(self) self:SetEnabled(false) end
function FRAME.IsEnabled(self) return self.enabled ~= false end
function FRAME.SetMotionScriptsWhileDisabled() end
function FRAME.LockHighlight(self) self.locked = true end
function FRAME.UnlockHighlight(self) self.locked = false end
function FRAME.SetButtonState(self, s) self.state = s end
-- A press nudges a button's text by its pushed text offset and the release takes the nudge back off wherever the
-- text is then anchored, as the game does; so text re-anchored during the click ends up off by the nudge. The
-- game's default offset isn't documented; (1, -1) stands in for it here.
function FRAME.SetPushedTextOffset(self, x, y) self.pushedOffset = { x, y } end
function FRAME.GetPushedTextOffset(self) local o = self.pushedOffset or { 1, -1 }; return o[1], o[2] end
local function nudge(fs, x, y)
	local p = fs and fs.points and fs.points[1]
	if p and (x ~= 0 or y ~= 0) then
		local n = #p
		if type(p[n]) == "number" and type(p[n - 1]) == "number" then p[n - 1], p[n] = p[n - 1] + x, p[n] + y end
	end
end
function FRAME.Click(self, button)
	if self.enabled == false then return end
	if self.kind == "CheckButton" then self.checked = not self.checked end
	local fs = self.kind == "Button" and self.fontString or nil
	local ox, oy = self:GetPushedTextOffset()
	nudge(fs, ox, oy)
	if self.scripts.OnMouseDown then self.scripts.OnMouseDown(self, button or "LeftButton") end
	if self.scripts.OnClick then self.scripts.OnClick(self, button or "LeftButton", false) end
	nudge(self.fontString == fs and fs or nil, -ox, -oy)
	if self.scripts.OnMouseUp then self.scripts.OnMouseUp(self, button or "LeftButton") end
end
function FRAME.SetChecked(self, v) self.checked = v and true or false end
function FRAME.GetChecked(self) return self.checked end
-- edit boxes
function FRAME.SetAutoFocus() end
-- as in the game, a box out of sight can't take the keyboard (decision 177: the copy box asked before it showed)
function FRAME.SetFocus(self) if self:IsVisible() then M.focus = self end end
function FRAME.ClearFocus(self) if M.focus == self then M.focus = nil end end
function FRAME.HasFocus(self) return M.focus == self end
function FRAME.SetMaxLetters() end
function FRAME.SetMultiLine(self, v) self.multi = v end
function FRAME.SetFontObject(self, o) self.font = o end
function FRAME.SetTextInsets() end
function FRAME.SetCursorPosition() end
-- what's selected counts only while the box has the keyboard, as in the game
function FRAME.HighlightText(self) self.highlighted = M.focus == self end
function FRAME.SetNumeric() end
-- type into an edit box as a player would
function FRAME.Type(self, text)
	self.text = text
	if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self, true) end
end
-- scroll frames
function FRAME.SetScrollChild(self, c) self.child = c; self.grange = gameRange(self) end
function FRAME.GetScrollChild(self) return self.child end
function FRAME.SetVerticalScroll(self, v)
	if M.scrollClamp and self.grange then v = math.max(0, math.min(v, self.grange)) end
	self.scroll = v
end
function FRAME.GetVerticalScroll(self) return self.scroll or 0 end
function FRAME.UpdateScrollChildRect(self) self.grange = gameRange(self) end
function FRAME.GetVerticalScrollRange(self) return self.grange or 0 end
function FRAME.SetMinMaxValues() end
function FRAME.SetValue() end
-- tooltips
function FRAME.SetOwner(self) self.lines = {} end
function FRAME.AddLine(self, t) self.lines = self.lines or {}; self.lines[#self.lines + 1] = t end
function FRAME.AddDoubleLine(self, a) self:AddLine(a) end
function FRAME.SetHyperlink() end
function FRAME.SetItemByID() end
function FRAME.ClearLines(self) self.lines = {} end
function FRAME.NumLines(self) return #(self.lines or {}) end

_G.CreateFrame = function(kind, name, parent, template) return frame(kind, name, parent, template) end
_G.CreateColor = function(r, g, b, a)
	return { r = r, g = g, b = b, a = a or 1, GetRGBA = function(self) return self.r, self.g, self.b, self.a end }
end
M.FRAME, M.REGION = FRAME, REGION
_G.UIParent = frame("Frame", "UIParent")
UIParent.w, UIParent.h = 1920, 1080
_G.Minimap = frame("Frame", "Minimap", UIParent)
_G.GameTooltip = frame("GameTooltip", "GameTooltip", UIParent)
GameTooltip.SetText = function(self, t) self.lines = { t } end
_G.UISpecialFrames = {}
_G.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
-- A font object (CreateFont): the file and size it was given, and its colour
local FONT = {}
function FONT.SetFont(self, file, size, flags) self.file, self.size, self.flags = file, size, flags; return true end
function FONT.GetFont(self) return self.file, self.size, self.flags end
function FONT.SetTextColor(self, r, g, b, a) self.color = { r, g, b, a } end
function FONT.GetTextColor(self) local c = self.color or { 1, 1, 1, 1 }; return c[1], c[2], c[3], c[4] end
function FONT.SetShadowOffset() end
function FONT.SetShadowColor() end
function FONT.SetJustifyH() end
function FONT.SetJustifyV() end
function FONT.SetSpacing() end
function FONT.CopyFontObject(self, o) if type(o) == "string" then o = _G[o] end; if o then self.file, self.size = o.file, o.size end end
_G.CreateFont = function(name)
	local f = setmetatable({ name = name, size = 12, file = STANDARD_TEXT_FONT }, { __index = function(_, k)
		local fn = FONT[k]
		if fn then return fn end
		if type(k) == "string" and k:find("^%u") then error("mock: unknown font method " .. tostring(k), 2) end
	end })
	if name then _G[name] = f end
	return f
end
_G.ChatFontNormal = {}
_G.IsShiftKeyDown = function() return M.shift and true or false end
_G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, msg) M.printed[#M.printed + 1] = msg end }
_G.SlashCmdList = {}
_G.tinsert, _G.tremove, _G.wipe = table.insert, table.remove, function(t) for k in pairs(t) do t[k] = nil end return t end
-- the game has it under both names; ChatThrottleLib takes this one, to empty a queue it uses again
table.wipe = _G.wipe
_G.strsplit = function(sep, s)
	local out = {}
	for part in (s .. sep):gmatch("(.-)" .. sep:gsub("%p", "%%%0")) do out[#out + 1] = part end
	return unpack(out)
end
_G.strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
_G.date = os.date
_G.time = os.time
_G.hooksecurefunc = function(t, name, fn)
	if type(t) == "string" then t, name, fn = _G, t, name end
	if type(t) == "table" and t.GetObjectType then error("mock: hooksecurefunc on a frame object") end
	local orig = t[name]
	if type(orig) ~= "function" then error("mock: hooksecurefunc on a missing function " .. tostring(name)) end
	t[name] = function(...) local r = { orig(...) }; fn(...); return unpack(r) end
end
_G.issecretvalue = function() return false end
_G.C_BattleNet = { SendGameData = function() end } -- in Forever's API docs (BattleNetDocumentation)
-- sounds and the taskbar flash (decision 150): recorded, so a test can see them
M.sounds, M.flashes = {}, 0
_G.SOUNDKIT = { READY_CHECK = 8960 }
_G.PlaySound = function(id, channel) M.sounds[#M.sounds + 1] = { id = id, channel = channel }; return true end
_G.FlashClientIcon = function() M.flashes = M.flashes + 1 end
M.errors = {}
_G.geterrorhandler = function() return function(e) M.errors[#M.errors + 1] = tostring(e) end end
_G.GetLocale = function() return "enUS" end
_G.UNKNOWNOBJECT = "Unknown"
_G.ITEM_CLASSES_ALLOWED = "Classes: %s"
_G.LOCALIZED_CLASS_NAMES_MALE = { WARRIOR = "Warrior", PALADIN = "Paladin", HUNTER = "Hunter", ROGUE = "Rogue", PRIEST = "Priest",
	SHAMAN = "Shaman", MAGE = "Mage", WARLOCK = "Warlock", DRUID = "Druid" }
_G.LOCALIZED_CLASS_NAMES_FEMALE = LOCALIZED_CLASS_NAMES_MALE
_G.RAID_CLASS_COLORS = {}
for token in pairs(LOCALIZED_CLASS_NAMES_MALE) do RAID_CLASS_COLORS[token] = { r = 0.5, g = 0.5, b = 0.5, colorStr = "ff808080" } end
_G.ITEM_QUALITY_COLORS = {}
for q = 0, 7 do ITEM_QUALITY_COLORS[q] = { r = 1, g = 1, b = 1 } end
_G.Enum = { AddOnRestrictionType = { Combat = 1, Encounter = 2, ChallengeMode = 3, PvPMatch = 4, Map = 5, Chat = 6 } }
local RNAME = {}
for k, v in pairs(Enum.AddOnRestrictionType) do RNAME[v] = k end
_G.C_RestrictedActions = { IsAddOnRestrictionActive = function(t) return M.restricted[RNAME[t]] or false end }
-- The game's bit library: band, bor, bxor, bnot, lshift, rshift, arshift and mod, with signed results; no rotate (the
-- game has no bit.ror, found 8 Dec when SHA-256 called it). Every test runs CrownFall on it, as the game does.
do
	local W = 4294967296
	local function signed(x) x = x % W; if x >= 2147483648 then x = x - W end return x end
	local function bits(a, b, f)
		local r, p = 0, 1
		a, b = a % W, b % W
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
		bnot = function(a) return signed(W - 1 - a % W) end,
		lshift = function(a, n) return signed(a * 2 ^ n) end,
		rshift = function(a, n) return signed(math.floor((a % W) / 2 ^ n)) end,
		arshift = function(a, n) return math.floor(signed(a) / 2 ^ n) end,
		mod = function(a, b) return math.fmod(a, b) end,
	}
end
_G.InCombatLockdown = function() return M.combat end
_G.IsMouseButtonDown = function() return false end
_G.GetCursorPosition = function() return 600, 400 end
_G.GetCursorInfo = function() if M.cursor then return "item", M.cursor.id, M.cursor.link end end
_G.ClearCursor = function() M.cursor = nil end
_G.C_AddOns = { GetAddOnMetadata = function(_, key) return key == "Version" and "0.1.0-beta6" or nil end }
_G.C_CVar = { GetCVarBool = function(n) return n == "timeMgrUseMilitaryTime" end }
_G.C_DateAndTime = {
	GetWeeklyResetStartTime = function() return 1764684000 end,
	GetCurrentCalendarTime = function()
		local d = os.date("!*t", M.now - 5 * 3600)
		return { year = d.year, month = d.month, monthDay = d.day, hour = d.hour, minute = d.min }
	end,
}

-- ---------------------------------------------------------------- the player, the guild and the group

local function fullName(m) return m[1] .. " " .. m[2] end
_G.UnitName = function(unit)
	if unit == "player" then return M.me[1], M.me[2] end
	local m = M.group[unit]
	if m then return m.first, m.last end
	return nil
end
_G.UnitClass = function(unit)
	if unit == "player" then return LOCALIZED_CLASS_NAMES_MALE[M.myClass], M.myClass end
	local m = M.group[unit]
	if m then return LOCALIZED_CLASS_NAMES_MALE[m.class], m.class end
end
_G.UnitExists = function(unit) return unit == "player" or M.group[unit] ~= nil end
_G.UnitIsConnected = function() return true end
-- dead or a ghost: M.dead for the player (decision 174: a wipe's run back isn't leaving the raid)
_G.UnitIsDeadOrGhost = function(unit) return (unit == nil or unit == "player") and M.dead or false end
_G.UnitIsInMyGuild = function(unit) local m = M.group[unit]; return m and m.guild or false end
-- the player's combat is M.combat; a group member's, its own (M.group.party2.combat = true)
_G.UnitAffectingCombat = function(unit)
	if unit == nil or unit == "player" then return M.combat end
	local m = M.group[unit]
	return m and m.combat or false
end
_G.UnitFullName = function(unit) return UnitName(unit) end
_G.IsInGuild = function() return M.guild ~= nil end
_G.GetGuildInfo = function() if M.guild then return M.guild, "Rank", M.rank, nil end end
_G.GetNormalizedRealmName = function() return "Forever" end
_G.IsInGroup = function() return next(M.group) ~= nil end
_G.IsInRaid = function() return M.raid or false end
_G.GetNumGroupMembers = function() local n = 1; for _ in pairs(M.group) do n = n + 1 end return n end
_G.IsInInstance = function() if M.instance then return true, M.instance.type end return false, "none" end
_G.GetInstanceInfo = function()
	local i = M.instance
	if not i then return "Elwynn", "none", 0, "", 5, 0, false, 0 end
	return i.name, i.type, 1, "Normal", 5, 0, false, i.id
end
-- The Group Finder (decision 125): M.lfg[category] = { { name, players, instance ID } }, from what Forever listed on
-- 8 Dec (Dungeons 2, Raids 114 with nothing in it yet, Quests & Zones 116). Activity IDs are made up here.
M.lfg = {
	[2] = { { "Deadmines", 5, 36 }, { "Stormwind Stockades", 5, 34 }, { "Scarlet Monastery - Library", 5, 189 },
		{ "Scarlet Monastery - Cathedral", 5, 189 }, { "Upper Blackrock Spire", 10, 229 }, { "Lower Blackrock Spire", 5, 229 },
		{ "Hall of Thanes", 5, 3065 } },
	[114] = {},
	[116] = { { "Elwynn Forest", 0, 0 }, { "Durotar", 0, 1 } },
}
_G.C_LFGList = {
	GetAvailableCategories = function()
		local t = {}
		for c, l in pairs(M.lfg) do if #l > 0 then t[#t + 1] = c end end
		table.sort(t)
		return t
	end,
	GetAvailableActivities = function(cat)
		local t = {}
		for i in ipairs(M.lfg[cat] or {}) do t[#t + 1] = cat * 1000 + i end
		return t
	end,
	GetActivityInfoTable = function(a)
		local cat, i = math.floor(a / 1000), a % 1000
		local x = (M.lfg[cat] or {})[i]
		if not x then return nil end
		return { fullName = x[1], shortName = "", maxNumPlayers = x[2], mapID = x[3], categoryID = cat }
	end,
}
_G.GetNumGuildMembers = function() return #M.roster end
_G.GetGuildRosterInfo = function(i)
	local m = M.roster[i]
	if not m then return nil end
	return m.name:gsub(" ", "-"), m.rankName or ("Rank " .. m.rank), m.rank, 60, LOCALIZED_CLASS_NAMES_MALE[m.class], "", m.note or "",
		M.seeOfficer ~= false and m.onote or "", true, 0, m.class
end
_G.GuildControlGetNumRanks = function() return 4 end
_G.GuildControlGetRankName = function(i) return ({ "Guild Master", "Officer", "Raider", "Member" })[i] end
_G.C_GuildInfo = { GuildRoster = function() M.rosterAsked = true end, CanViewOfficerNote = function() return M.seeOfficer ~= false end }
_G.GetInventoryItemLink = function(_, slot) local id = M.equipped[slot]; return id and ("|cff0070dd|Hitem:" .. id .. "::::::::60:::::|h[Old]|h|r") or nil end
_G.GetLootThreshold = function() return M.threshold or 2 end
_G.GetNumLootItems = function() return #M.loot end
_G.GetLootSlotLink = function(i) return M.loot[i] and M.loot[i].link end
_G.GetLootSlotInfo = function(i) local l = M.loot[i]; return nil, l and l.name, 1, nil, l and l.q, false, false end
_G.GetLootSourceInfo = function(i) local l = M.loot[i]; return l and l.guid, 1 end
_G.GetLootRollItemInfo = function() return nil, "Thing", 1, 4 end
_G.GetLootRollItemLink = function() return nil end

-- Items: register an item for C_Item
local WEAPON_SUB = { [0] = "One-Handed Axes", "Two-Handed Axes", "Bows", "Guns", "One-Handed Maces", "Two-Handed Maces",
	"Polearms", "One-Handed Swords", "Two-Handed Swords", [10] = "Staves", [13] = "Fist Weapons", [15] = "Daggers", [19] = "Wands" }
local ARMOR_SUB = { [0] = "Miscellaneous", "Cloth", "Leather", "Mail", "Plate", [6] = "Shields" }
for k, v in pairs({ INVTYPE_WEAPON = "One-Hand", INVTYPE_2HWEAPON = "Two-Hand", INVTYPE_CHEST = "Chest", INVTYPE_CLOAK = "Back",
	INVTYPE_FINGER = "Finger", INVTYPE_HEAD = "Head", INVTYPE_LEGS = "Legs", INVTYPE_HAND = "Hands", INVTYPE_FEET = "Feet",
	INVTYPE_SHOULDER = "Shoulder", INVTYPE_WAIST = "Waist", INVTYPE_WRIST = "Wrist", INVTYPE_NECK = "Neck", INVTYPE_TRINKET = "Trinket" }) do
	if _G[k] == nil then _G[k] = v end
end
-- an item with a random affix ("of the Owl"): its link carries the affix's number, as the game's do (decision 173)
M.suffixes = {}
function M.SuffixLink(id, sfx, words)
	M.suffixes[tostring(sfx)] = words
	local it = M.items[id]
	return "|cff1eff00|Hitem:" .. id .. "::::::" .. sfx .. ":1234567:60:::::|h[" .. it.name .. " " .. words .. "]|h|r"
end
function M.Item(id, name, q, class, sub, loc, classes)
	M.items[id] = { id = id, name = name, q = q, class = class, sub = sub, loc = loc, classes = classes }
	return "|cffa335ee|Hitem:" .. id .. "::::::::60:::::|h[" .. name .. "]|h|r"
end
-- An item this client hasn't loaded yet (0.4.2): the game knows its type and slot at once, but its name and tooltip
-- (the Classes line on a token) come only once the server sends them; M.Load(id) sends them
function M.Unloaded(id) M.items[id].pending = true end
function M.Load(id)
	M.items[id].pending = nil
	M.Fire("GET_ITEM_INFO_RECEIVED", id, true)
end
_G.C_Item = {
	GetItemInfoInstant = function(id)
		local it = M.items[tonumber(id)]
		if not it then return nil end
		local typ = it.class == 2 and "Weapon" or it.class == 4 and "Armor" or "Miscellaneous"
		local sub = it.class == 2 and (WEAPON_SUB[it.sub] or "Weapon") or it.class == 4 and (ARMOR_SUB[it.sub] or "Miscellaneous") or "Junk"
		return it.id, typ, sub, it.loc, 134400, it.class, it.sub
	end,
	GetItemInfo = function(x)
		local id = tonumber(x) or tonumber(tostring(x):match("item:(%d+)"))
		local it = M.items[id or 0]
		if not it or it.pending then return nil end
		-- a random affix rides in the item string's seventh number, as in the game (decision 173)
		local sfx = tostring(x):match("item:%d+:[^:|]*:[^:|]*:[^:|]*:[^:|]*:[^:|]*:(%-?%d+)")
		local words = sfx and M.suffixes[sfx]
		if words then
			local name = it.name .. " " .. words
			return name, "|cff1eff00|Hitem:" .. id .. "::::::" .. sfx .. ":1234567:60:::::|h[" .. name .. "]|h|r", it.q
		end
		return it.name, "|cffa335ee|Hitem:" .. id .. "::::::::60:::::|h[" .. it.name .. "]|h|r", it.q
	end,
	GetItemIconByID = function() return 134400 end,
	RequestLoadItemDataByID = function() end,
}
_G.C_TooltipInfo = {
	GetItemByID = function(id)
		local it = M.items[id]
		if it and it.pending then return { lines = { { leftText = "Retrieving item information" } } } end
		if it and it.classes then return { lines = { { leftText = "Classes: " .. it.classes } } } end
		return { lines = {} }
	end,
}

-- ---------------------------------------------------------------- chat and addon messages

M.prefixes = {}
_G.C_ChatInfo = {
	RegisterAddonMessagePrefix = function(p) M.prefixes[p] = true; return true end,
	IsAddonMessagePrefixRegistered = function(p) return M.prefixes[p] or false end,
	-- M.refuse: a result code the game gives instead of sending (11 is AddOnMessageLockdown); nothing goes out
	SendAddonMessage = function(prefix, text, channel, target)
		if M.refuse then M.refused[#M.refused + 1] = { prefix = prefix, text = text, channel = channel, target = target }; return M.refuse end
		-- M.limit: the game's own limit, ten messages at once from an addon and then one a second, on every channel together
		-- (3 is AddonMessageThrottle: it didn't go out). M.limit = {} turns it on, full.
		if M.limit then
			local l = M.limit
			l.room = math.min(10, (l.room or 10) + (M.clock - (l.at or M.clock)))
			l.at = M.clock
			if l.room < 1 then l.over = (l.over or 0) + 1; return 3 end
			l.room = l.room - 1
		end
		M.sent[#M.sent + 1] = { prefix = prefix, text = text, channel = channel, target = target }
		return true
	end,
	SendAddonMessageLogged = function(prefix, text, channel, target)
		M.sent[#M.sent + 1] = { prefix = prefix, text = text, channel = channel, target = target }
		return true
	end,
	SendChatMessage = function(text, channel)
		if M.restricted.Chat then error("chat is restricted") end
		M.chat[#M.chat + 1] = { text = text, channel = channel }
	end,
}
_G.SendChatMessage = C_ChatInfo.SendChatMessage
-- Whole messages sent on a channel, with AceComm's pieces put back together (first \001, middle \002, last \003)
function M.Messages(channel)
	local out, buf = {}, nil
	for _, s in ipairs(M.sent) do
		if not channel or s.channel == channel then
			local c = s.text:sub(1, 1)
			if c == "\001" then buf = s.text:sub(2)
			elseif c == "\002" and buf then buf = buf .. s.text:sub(2)
			elseif c == "\003" and buf then out[#out + 1] = buf .. s.text:sub(2); buf = nil
			else out[#out + 1] = s.text end
		end
	end
	return out
end
_G.Ambiguate = function(name) return name end
_G.BNGetNumFriends = function() return 0 end

-- ---------------------------------------------------------------- events

function M.Fire(event, ...)
	for _, f in ipairs(M.frames) do
		if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
	end
end

-- Group helpers: members = { { "First", "Last", "CLASS", guild = true } }
function M.SetGroup(members, raid)
	M.group = {}
	for i, m in ipairs(members) do
		M.group[(raid and "raid" or "party") .. i] = { first = m[1], last = m[2], class = m[3], guild = m.guild ~= false }
	end
	M.raid = raid
end
function M.SetRoster(list)
	M.roster = {}
	-- { first, last, class, rank, public note, officer note }
	for _, m in ipairs(list) do M.roster[#M.roster + 1] = { name = m[1] .. " " .. m[2], class = m[3], rank = m[4] or 2, note = m[5], onote = m[6] } end
end
M.fullName = fullName

-- Find shown widgets by their text, in a frame tree
function M.Find(root, pattern, kind)
	local found, seen = {}, {}
	local function walk(f)
		if not f.shown or seen[f] then return end
		seen[f] = true
		local text = f.text or (f.label and f.label.text)
		-- an icon button (Close, Reset bids) is found by its tooltip's title, as a player finds it
		if (text == nil or text == "") and f.kind == "Button" then text = f.tipTitle end
		if (not kind or f.kind == kind) and type(text) == "string" and text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):find(pattern) then found[#found + 1] = f end
		for _, c in ipairs(f.children) do walk(c) end
		if f.child then walk(f.child) end
	end
	walk(root)
	return found
end
-- Every shown text under a frame, joined
function M.Texts(root)
	local out = {}
	local function walk(f)
		if not f.shown then return end
		if type(f.text) == "string" then out[#out + 1] = f.text end
		for _, r in ipairs(f.regions) do if r.shown and type(r.text) == "string" then out[#out + 1] = r.text end end
		for _, c in ipairs(f.children) do walk(c) end
	end
	walk(root)
	return table.concat(out, "\n")
end
-- Every shown tooltip under a frame (an (i), a button's tip), its title and text joined, as a player reads them by
-- pointing at each
function M.Tips(root)
	local out = {}
	local function walk(f)
		if not f.shown then return end
		if f.tipTitle then out[#out + 1] = tostring(f.tipTitle) end
		if f.tipText then out[#out + 1] = tostring(f.tipText) end
		for _, c in ipairs(f.children) do walk(c) end
		if f.child then walk(f.child) end
	end
	walk(root)
	return table.concat(out, "\n")
end
function M.Click(root, pattern)
	local b = M.Find(root, pattern, "Button")[1] or M.Find(root, pattern, "CheckButton")[1]
	if not b then error("mock: no shown button matching " .. pattern, 2) end
	b:Click()
	return b
end

return M
