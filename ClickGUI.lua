--[[
	NovaUI v1.0.0
	Libreria de UI + automatizacion declarativa para Roblox (Luau)
	Uso: local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/USUARIO/REPO/main/Library.lua"))()
]]

-- ===== Servicios =====
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local CollectionService = game:GetService("CollectionService")
local PathfindingService = game:GetService("PathfindingService")
local Lighting = game:GetService("Lighting")
local TeleportService = game:GetService("TeleportService")
local GuiService = game:GetService("GuiService")
local MarketplaceService = game:GetService("MarketplaceService")
local LocalPlayer = Players.LocalPlayer

local AY, AX, AXY = Enum.AutomaticSize.Y, Enum.AutomaticSize.X, Enum.AutomaticSize.XY
local HCenter, VCenter = Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center

-- ===== Evitar doble carga =====
local genv = (getgenv and getgenv()) or _G
if genv.NovaUI then
	if genv.NovaUIReuse then
		return genv.NovaUI
	end
	pcall(function() genv.NovaUI:Unload() end)
end

local Lib = {
	Version = "1.0.0", Flags = {}, Options = {}, Windows = {}, Logs = {},
	Language = "en", Languages = {en = {}}, Palette = {}, _groups = {}, _lockWatchers = {},
}
Lib.Settings = {Particles = true, ReduceAnimations = false, Debug = false, Scale = 1, NotifyPosition = "BottomRight", Font = "Gotham"}
genv.NovaUI = Lib

-- ===== Log y ejecucion segura =====
local function Log(level, ...)
	local parts = {}
	for i, v in ipairs({...}) do parts[i] = tostring(v) end
	local line = {Level = level, Text = table.concat(parts, " "), Time = os.time()}
	table.insert(Lib.Logs, line)
	if #Lib.Logs > 200 then table.remove(Lib.Logs, 1) end
	if Lib.LogAdded then Lib.LogAdded:Fire(line) end
	if level == "Error" then
		warn("[NovaUI] " .. line.Text)
	elseif Lib.Settings.Debug then
		print("[NovaUI] " .. line.Text)
	end
end

local function Safe(fn, ...)
	if type(fn) ~= "function" then return nil end
	local r = table.pack(xpcall(fn, function(e) return debug.traceback(tostring(e), 2) end, ...))
	if not r[1] then
		Log("Error", r[2])
		return nil
	end
	return table.unpack(r, 2, r.n)
end

-- ===== Maid: limpia conexiones, instancias, tareas =====
local Maid = {}
Maid.__index = Maid
function Maid.new() return setmetatable({_t = {}}, Maid) end
function Maid:Give(x)
	table.insert(self._t, x)
	return x
end
function Maid:Clean()
	for i = #self._t, 1, -1 do
		local x = self._t[i]
		self._t[i] = nil
		local t = typeof(x)
		if t == "RBXScriptConnection" then
			pcall(function() x:Disconnect() end)
		elseif t == "Instance" then
			pcall(function() x:Destroy() end)
		elseif t == "function" then
			pcall(x)
		elseif t == "thread" then
			pcall(task.cancel, x)
		elseif t == "table" then
			if x.Destroy then pcall(x.Destroy, x) elseif x.Disconnect then pcall(x.Disconnect, x) end
		end
	end
end
Maid.Destroy = Maid.Clean

-- ===== Signal: eventos propios =====
local Signal = {}
Signal.__index = Signal
function Signal.new() return setmetatable({_h = {}}, Signal) end
function Signal:Connect(fn)
	local c = {fn = fn, Connected = true}
	local owner = self
	function c.Disconnect()
		c.Connected = false
		local i = table.find(owner._h, c)
		if i then table.remove(owner._h, i) end
	end
	table.insert(self._h, c)
	return c
end
function Signal:Once(fn)
	local c
	c = self:Connect(function(...)
		c.Disconnect()
		fn(...)
	end)
	return c
end
function Signal:Wait()
	local th = coroutine.running()
	self:Once(function(...) task.spawn(th, ...) end)
	return coroutine.yield()
end
function Signal:Fire(...)
	for _, c in ipairs(table.clone(self._h)) do
		if c.Connected then task.spawn(Safe, c.fn, ...) end
	end
end
function Signal:Destroy() self._h = {} end

Lib.Maid = Maid.new()
Lib.FlagChanged = Signal.new()
Lib.ThemeChanged = Signal.new()
Lib.LogAdded = Signal.new()
Lib.Unloaded = Signal.new()

-- ===== Compatibilidad con ejecutores =====
local Compat = {}
Compat.request = (syn and syn.request) or request or http_request or (http and http.request)
Compat.clipboard = setclipboard or toclipboard or (Clipboard and Clipboard.set)
Compat.hasFS = (writefile ~= nil and readfile ~= nil and isfile ~= nil and makefolder ~= nil)
Compat.queue = queue_on_teleport or (syn and syn.queue_on_teleport)

function Compat.HttpGet(url)
	local ok, res = pcall(function() return game:HttpGet(url) end)
	if ok and type(res) == "string" then return res end
	ok, res = pcall(function() return game:HttpGetAsync(url) end)
	if ok and type(res) == "string" then return res end
	return nil
end
function Compat.Clip(text)
	if Compat.clipboard then return (pcall(Compat.clipboard, text)) end
	return false
end
function Compat.Read(path)
	if not Compat.hasFS then return nil end
	local ok, r = pcall(function() if isfile(path) then return readfile(path) end end)
	return ok and r or nil
end
function Compat.Write(path, data)
	if not Compat.hasFS then return false end
	local dir = path:match("^(.*)/[^/]+$")
	if dir then
		local acc = ""
		for part in dir:gmatch("[^/]+") do
			acc = (acc == "") and part or (acc .. "/" .. part)
			pcall(function() if not (isfolder and isfolder(acc)) then makefolder(acc) end end)
		end
	end
	return (pcall(writefile, path, data))
end
function Compat.Delete(path) pcall(function() delfile(path) end) end
function Compat.List(folder)
	local ok, r = pcall(function() return listfiles(folder) end)
	return ok and r or {}
end
function Compat.GetParent()
	if gethui then
		local ok, h = pcall(gethui)
		if ok and h then return h end
	end
	local ok, cg = pcall(function() return cloneref and cloneref(game:GetService("CoreGui")) or game:GetService("CoreGui") end)
	if ok and cg then
		local probe = Instance.new("Folder")
		local ok2 = pcall(function() probe.Parent = cg end)
		if ok2 and probe.Parent == cg then
			probe:Destroy()
			return cg
		end
		pcall(function() probe:Destroy() end)
	end
	return LocalPlayer:WaitForChild("PlayerGui")
end
function Compat.Protect(gui)
	pcall(function()
		if syn and syn.protect_gui then syn.protect_gui(gui) elseif protect_gui then protect_gui(gui) end
	end)
end
function Compat.HWID()
	local ok, id = pcall(function()
		if gethwid then return gethwid() end
		return game:GetService("RbxAnalyticsService"):GetClientId()
	end)
	return ok and tostring(id) or "unknown"
end
local function Viewport()
	local cam = workspace.CurrentCamera
	return cam and cam.ViewportSize or Vector2.new(1280, 720)
end

-- ===== Utilidades =====
local function Create(class, props, children)
	local inst = Instance.new(class)
	local parent
	for k, v in pairs(props or {}) do
		if k == "Parent" then parent = v else inst[k] = v end
	end
	for _, c in ipairs(children or {}) do c.Parent = inst end
	if parent then inst.Parent = parent end
	return inst
end

local function Tween(inst, props, t, style, dir)
	if Lib.Settings.ReduceAnimations then t = 0 end
	local tw = TweenService:Create(inst, TweenInfo.new(t or 0.18, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function Round(v, step)
	step = step or 1
	return math.floor(v / step + 0.5) * step
end
local function Decimals(step)
	local d = tostring(step):match("%.(%d+)")
	return d and #d or 0
end
local function Pos(input)
	if input.UserInputType == Enum.UserInputType.Touch then
		return Vector2.new(input.Position.X, input.Position.Y + GuiService:GetGuiInset().Y)
	end
	return UserInputService:GetMouseLocation()
end

-- ===== Localizacion =====
local Localized = setmetatable({}, {__mode = "k"})
local function T(s)
	local l = Lib.Languages[Lib.Language]
	return (l and l[s]) or s
end
local function Loc(label, text)
	text = tostring(text or "")
	Localized[label] = text
	label.Text = T(text)
end
function Lib:SetLanguage(code)
	self.Language = code
	for lb, orig in pairs(Localized) do
		if lb.Parent then lb.Text = T(orig) end
	end
end

-- ===== Temas =====
local function H(s) return Color3.fromHex(s) end
local R = {Small = 6, Medium = 10, Large = 14, Full = 999}

local function MakeTheme(c)
	local t = {}
	for k, v in pairs(c) do t[k] = (type(v) == "string") and H(v) or v end
	t.ShadowAlpha = c.ShadowAlpha or 0.45
	t.OnAccent = t.OnAccent or H("FFFFFF")
	t.Success = t.Success or H("3DDC84")
	t.Warning = t.Warning or H("FFB84D")
	t.Danger = t.Danger or H("FF5D6C")
	t.Shadow = t.Shadow or H("000000")
	return t
end

local Themes = {
	Nova = MakeTheme({Background = "0B0B10", Sidebar = "0F0F15", Panel = "13131A", Element = "1A1A23", ElementHover = "23232F", Stroke = "292936", Accent = "8B5CF6", AccentDark = "5B34C4", Text = "F2F2F7", SubText = "8E8EA2", Muted = "565668"}),
	Terminal = MakeTheme({Background = "111111", Sidebar = "151515", Panel = "191919", Element = "222222", ElementHover = "2C2C2C", Stroke = "333333", Accent = "7B4DFF", AccentDark = "5A32D1", Text = "E6E6E6", SubText = "8C8C8C", Muted = "5A5A5A"}),
	Ocean = MakeTheme({Background = "090E15", Sidebar = "0D131C", Panel = "111823", Element = "18212F", ElementHover = "202B3C", Stroke = "253246", Accent = "3B9EFF", AccentDark = "1E6FD1", Text = "EEF4FB", SubText = "8394AB", Muted = "52627A"}),
	Crimson = MakeTheme({Background = "100B0D", Sidebar = "150F11", Panel = "1A1316", Element = "241A1E", ElementHover = "2F2328", Stroke = "3A2B31", Accent = "FF4D6A", AccentDark = "C92B49", Text = "F7EEF0", SubText = "A28A90", Muted = "6D5A5F"}),
	Emerald = MakeTheme({Background = "0A100D", Sidebar = "0E1511", Panel = "121A16", Element = "19241E", ElementHover = "213029", Stroke = "283A31", Accent = "2ED47A", AccentDark = "179A56", Text = "EEF7F2", SubText = "86A194", Muted = "546A5E", OnAccent = "07140D"}),
	Light = MakeTheme({Background = "F3F3F8", Sidebar = "FFFFFF", Panel = "FFFFFF", Element = "ECECF3", ElementHover = "E1E1EA", Stroke = "D6D6E0", Accent = "7C4DFF", AccentDark = "5B34C4", Text = "1A1A24", SubText = "6B6B80", Muted = "A0A0B2", ShadowAlpha = 0.8}),
}
local Theme = {Name = "Nova", Current = Themes.Nova}
local bound = setmetatable({}, {__mode = "k"})

local function Resolve(k)
	if type(k) == "function" then return k(Theme.Current) end
	return Theme.Current[k]
end
local function Bind(inst, props)
	local m = bound[inst] or {}
	for p, k in pairs(props) do
		m[p] = k
		inst[p] = Resolve(k)
	end
	bound[inst] = m
	return inst
end
local function ApplyTheme(instant)
	for inst, props in pairs(bound) do
		if inst.Parent then
			for p, k in pairs(props) do
				local v = Resolve(k)
				if typeof(v) == "Color3" and not instant then Tween(inst, {[p] = v}, 0.25) else pcall(function() inst[p] = v end) end
			end
		end
	end
end

function Lib:SetTheme(name, instant)
	local t = Themes[name]
	if not t then return false end
	Theme.Name, Theme.Current = name, t
	for k, v in pairs(t.Radius or {}) do R[k] = v end
	ApplyTheme(instant)
	self.ThemeChanged:Fire(name)
	return true
end
function Lib:CreateTheme(name, colors, base)
	local t = {}
	for k, v in pairs(Themes[base or "Nova"]) do t[k] = v end
	for k, v in pairs(colors or {}) do t[k] = (type(v) == "string") and H(v) or v end
	Themes[name] = t
	return t
end
function Lib:GetThemes()
	local out = {}
	for k in pairs(Themes) do table.insert(out, k) end
	table.sort(out)
	return out
end
function Lib:GetTheme() return Theme.Name, Theme.Current end
function Lib:SetThemeColor(key, color)
	if Theme.Name ~= "Custom" then
		local t = {}
		for k, v in pairs(Theme.Current) do t[k] = v end
		Themes.Custom, Theme.Name, Theme.Current = t, "Custom", t
	end
	Theme.Current[key] = color
	ApplyTheme()
	self.ThemeChanged:Fire("Custom")
end
function Lib:ExportTheme()
	local out = {}
	for k, v in pairs(Theme.Current) do
		if typeof(v) == "Color3" then out[k] = v:ToHex() end
	end
	return HttpService:JSONEncode(out)
end
function Lib:ImportTheme(str)
	local ok, d = pcall(HttpService.JSONDecode, HttpService, str)
	if not ok or type(d) ~= "table" then return false end
	self:CreateTheme("Imported", d, Theme.Name)
	return self:SetTheme("Imported")
end

local Fonts = {
	Gotham = {Regular = Enum.Font.GothamMedium, Bold = Enum.Font.GothamBold},
	Code = {Regular = Enum.Font.Code, Bold = Enum.Font.Code},
	Builder = {Regular = Enum.Font.BuilderSansMedium, Bold = Enum.Font.BuilderSansBold},
}
local function F(weight)
	local set = Fonts[Lib.Settings.Font] or Fonts.Gotham
	return set[weight or "Regular"] or set.Regular
end

-- ===== Helpers visuales: esquinas, strokes, padding, listas, labels =====
local HasPerCorner = false
do
	local ok, c = pcall(Instance.new, "UICorner")
	if ok then HasPerCorner = (pcall(function() return c.TopLeftRadius end)) end
end
local function SetCorner(c, r)
	if type(r) == "table" then
		if HasPerCorner then
			pcall(function()
				c.TopLeftRadius, c.TopRightRadius = UDim.new(0, r[1]), UDim.new(0, r[2])
				c.BottomLeftRadius, c.BottomRightRadius = UDim.new(0, r[3]), UDim.new(0, r[4])
			end)
		else
			c.CornerRadius = UDim.new(0, math.max(r[1], r[2], r[3], r[4]))
		end
	else
		c.CornerRadius = UDim.new(0, r or R.Small)
	end
end
local function Corner(parent, r)
	local c = Instance.new("UICorner")
	SetCorner(c, r)
	c.Parent = parent
	return c
end
local function Stroke(parent, key, thick, transp)
	local s = Create("UIStroke", {Thickness = thick or 1, Transparency = transp or 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = parent})
	Bind(s, {Color = key or "Stroke"})
	return s
end
local function Pad(parent, t, r, b, l)
	return Create("UIPadding", {PaddingTop = UDim.new(0, t or 0), PaddingRight = UDim.new(0, r or 0), PaddingBottom = UDim.new(0, b or 0), PaddingLeft = UDim.new(0, l or 0), Parent = parent})
end
local function List(parent, dir, pad, ha, va)
	return Create("UIListLayout", {
		FillDirection = dir == "Horizontal" and Enum.FillDirection.Horizontal or Enum.FillDirection.Vertical,
		Padding = UDim.new(0, pad or 0), SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = ha or Enum.HorizontalAlignment.Left, VerticalAlignment = va or Enum.VerticalAlignment.Top, Parent = parent,
	})
end
local function Label(parent, text, size, key, weight, props)
	local l = Create("TextLabel", {
		BackgroundTransparency = 1, Text = "", TextSize = size or 13, Font = F(weight),
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center,
		Size = UDim2.new(1, 0, 0, (size or 13) + 4), Parent = parent,
	})
	Bind(l, {TextColor3 = key or "Text"})
	for k, v in pairs(props or {}) do l[k] = v end
	if text ~= nil then Loc(l, text) end
	return l
end
local function AccentGradient(parent, rot)
	local g = Create("UIGradient", {Rotation = rot or 0, Parent = parent})
	Bind(g, {Color = function(t) return ColorSequence.new(t.Accent, t.AccentDark) end})
	return g
end

-- ===== Sombras: UIShadow nativo con fallback =====
local HasShadow = (pcall(Instance.new, "UIShadow"))
local Shadows = {}
local function noop() end
function Shadows:Apply(frame, o)
	o = o or {}
	local h = {Set = noop, SetEnabled = noop, Destroy = noop}
	local color = o.Color or Theme.Current.Shadow
	local alpha = o.Transparency or Theme.Current.ShadowAlpha or 0.5
	local off = o.Offset or UDim2.fromOffset(0, 6)
	if HasShadow then
		local ok, s = pcall(Instance.new, "UIShadow")
		if ok then
			local function try(p, v) pcall(function() s[p] = v end) end
			try("BlurRadius", UDim.new(0, o.Blur or 24))
			try("Color", color)
			try("Transparency", alpha)
			try("Offset", off)
			try("Spread", o.Spread or 0)
			try("ZIndex", o.ZIndex or -1)
			s.Parent = frame
			function h:Set(p, t)
				local g = {}
				if p.Blur then g.BlurRadius = UDim.new(0, p.Blur) end
				if p.Transparency then g.Transparency = p.Transparency end
				if p.Offset then g.Offset = p.Offset end
				if p.Color then g.Color = p.Color end
				pcall(Tween, s, g, t or 0.18)
			end
			function h:SetEnabled(b) pcall(function() s.Enabled = b end) end
			function h:Destroy() pcall(function() s:Destroy() end) end
			h.Instance = s
			return h
		end
	end
	local parent = frame.Parent
	if not parent or parent:FindFirstChildWhichIsA("UIListLayout") or parent:FindFirstChildWhichIsA("UIGridLayout") or parent:FindFirstChildWhichIsA("UIPageLayout") then
		return h
	end
	local pad = o.Blur or 24
	local img = Create("ImageLabel", {
		Name = "ShadowFallback", BackgroundTransparency = 1, Image = "rbxassetid://6014261993", ImageColor3 = color,
		ImageTransparency = alpha, ScaleType = Enum.ScaleType.Slice, SliceCenter = Rect.new(49, 49, 450, 450),
		ZIndex = frame.ZIndex - 1, Parent = parent,
	})
	local on = true
	local function sync()
		img.Visible = frame.Visible and on
		local a, s, pa = frame.AbsolutePosition, frame.AbsoluteSize, parent.AbsolutePosition
		img.Position = UDim2.fromOffset(a.X - pa.X - pad + off.X.Offset, a.Y - pa.Y - pad + off.Y.Offset)
		img.Size = UDim2.fromOffset(s.X + pad * 2, s.Y + pad * 2)
	end
	frame:GetPropertyChangedSignal("AbsolutePosition"):Connect(sync)
	frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(sync)
	frame:GetPropertyChangedSignal("Visible"):Connect(sync)
	frame.Destroying:Connect(function() img:Destroy() end)
	sync()
	function h:Set(p, t)
		if p.Transparency then Tween(img, {ImageTransparency = p.Transparency}, t or 0.18) end
		if p.Color then img.ImageColor3 = p.Color end
	end
	function h:SetEnabled(b) on = b; sync() end
	function h:Destroy() img:Destroy() end
	return h
end

-- ===== Iconos: Icon Manager sobre la libreria externa =====
local Icons = {Cache = {}, Registry = {}, Type = "lucide", Default = {Image = ""}}
Lib.Icons = Icons
function Icons:Load()
	if self.Lib then return end
	local src = Compat.HttpGet("https://raw.githubusercontent.com/Footagesus/Icons/main/Main-v2.lua")
	local ok, res = pcall(function() return loadstring(src)() end)
	if ok and type(res) == "table" then
		self.Lib = res
		pcall(function() res.SetIconsType(self.Type) end)
	else
		Log("Warn", "Iconos externos no disponibles; se usaran glifos de texto")
	end
end
function Icons:FromUrl(url)
	if not (Compat.hasFS and getcustomasset) then return nil end
	local path = "NovaUI/icons/" .. tostring(#url) .. "_" .. url:sub(-12):gsub("[^%w]", "") .. ".png"
	if not Compat.Read(path) then
		local body = Compat.HttpGet(url)
		if not body or not Compat.Write(path, body) then return nil end
	end
	local ok, id = pcall(getcustomasset, path)
	return ok and {Image = id} or nil
end
function Icons:Resolve(icon)
	if icon == nil or icon == false or icon == "" then return nil end
	local t = type(icon)
	if t == "table" then return icon end
	if t == "number" then return {Image = "rbxassetid://" .. icon} end
	if t ~= "string" then return nil end
	if self.Registry[icon] then return {Image = self.Registry[icon]} end
	if icon:match("^rbxassetid://") or icon:match("^rbxasset://") or icon:match("^rbxthumb://") then return {Image = icon} end
	if icon:match("^https?://") then return self:FromUrl(icon) or self.Default end
	local key = self.Type .. ":" .. icon
	if self.Cache[key] then return self.Cache[key] end
	local out
	if self.Lib then
		local ok, res = pcall(self.Lib.GetIcon, icon)
		if ok and res then
			if type(res) == "string" then out = {Image = res}
			elseif type(res) == "table" then out = res end
		end
	end
	out = out or self.Default
	self.Cache[key] = out
	return out
end
function Icons:Get(name)
	local r = self:Resolve(name)
	return r and r.Image or ""
end
function Icons:Has(name)
	local r = self:Resolve(name)
	return r ~= nil and r ~= self.Default and (r.Image or "") ~= ""
end
Icons.Exists = Icons.Has
function Icons:SetType(t)
	self.Type = t
	self.Cache = {}
	if self.Lib then pcall(function() self.Lib.SetIconsType(t) end) end
end
function Icons:Register(name, id)
	self.Registry[name] = type(id) == "number" and ("rbxassetid://" .. id) or id
end
function Icons:Apply(img, icon, color)
	local r = self:Resolve(icon)
	if not r then
		img.Image = ""
		return false
	end
	img.Image = r.Image or ""
	local off = r.ImageRectOffset or r.ImageRectPosition
	if off then
		img.ImageRectOffset, img.ImageRectSize = off, r.ImageRectSize or Vector2.zero
	else
		img.ImageRectOffset, img.ImageRectSize = Vector2.zero, Vector2.zero
	end
	if r.Rotation then img.Rotation = r.Rotation end
	if color then
		if typeof(color) == "Color3" then img.ImageColor3 = color else Bind(img, {ImageColor3 = color}) end
	end
	return r ~= self.Default
end
function Icons:List()
	if self._names then return self._names end
	local names = {}
	local src = Compat.HttpGet("https://raw.githubusercontent.com/Footagesus/Icons/refs/heads/main/lucide/dist/Icons.lua")
	local ok, db = pcall(function() return loadstring(src)() end)
	if ok and type(db) == "table" then
		local base = (type(db.Icons) == "table") and db.Icons or db
		for k in pairs(base) do
			if type(k) == "string" then table.insert(names, k) end
		end
	end
	for k in pairs(self.Registry) do table.insert(names, k) end
	table.sort(names)
	self._names = names
	return names
end
function Icons:Search(q)
	q = tostring(q or ""):lower()
	local out = {}
	for _, n in ipairs(self:List()) do
		if n:lower():find(q, 1, true) then
			table.insert(out, n)
			if #out >= 50 then break end
		end
	end
	return out
end
function Icons:Preload(list)
	for _, n in ipairs(list or {}) do self:Resolve(n) end
end
Icons:Load()

-- Icono con glifo de texto de respaldo
local function Ico(parent, name, glyph, size, key, props)
	local f = Create("Frame", {Name = "Icon", BackgroundTransparency = 1, Size = UDim2.fromOffset(size, size), Parent = parent})
	local img = Create("ImageLabel", {BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false, Parent = f})
	local txt = Create("TextLabel", {BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = glyph or "", TextSize = size, Font = Enum.Font.GothamBold, Visible = false, Parent = f})
	if name and Icons:Has(name) then
		Icons:Apply(img, name)
		img.Visible = true
	else
		txt.Visible = glyph ~= nil
	end
	Bind(img, {ImageColor3 = key or "SubText"})
	Bind(txt, {TextColor3 = key or "SubText"})
	for k, v in pairs(props or {}) do f[k] = v end
	return f
end

-- ===== GUI raiz y capas =====
local Gui, Layers
local function EnsureGui()
	if Gui and Gui.Parent then return end
	Gui = Create("ScreenGui", {Name = HttpService:GenerateGUID(false), ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 999})
	Compat.Protect(Gui)
	Gui.Parent = Compat.GetParent()
	Layers = {}
	for i, n in ipairs({"Windows", "Popups", "Notifs", "Overlay", "Tooltip"}) do
		Layers[n] = Create("Frame", {Name = n, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = i * 10, Parent = Gui})
	end
	Lib.Gui = Gui
end
Lib.Maid:Give(function() if Gui then Gui:Destroy() end end)

-- ===== Spinner (carga) =====
local Spinners = setmetatable({}, {__mode = "k"})
local function Spinner(parent, size, key)
	local f = Create("Frame", {Name = "Spinner", BackgroundTransparency = 1, Size = UDim2.fromOffset(size, size), Parent = parent})
	Corner(f, R.Full)
	local st = Create("UIStroke", {Thickness = math.max(2, size / 8), Parent = f})
	Bind(st, {Color = key or "Accent"})
	local g = Create("UIGradient", {Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0.25), NumberSequenceKeypoint.new(0.51, 1), NumberSequenceKeypoint.new(1, 1)}), Parent = st})
	Spinners[g] = true
	return f
end
Lib.Maid:Give(RunService.RenderStepped:Connect(function()
	if next(Spinners) == nil then return end
	local r = (os.clock() * 300) % 360
	for g in pairs(Spinners) do
		if g.Parent then g.Rotation = r end
	end
end))

-- ===== Overlay de bloqueo/deshabilitado =====
local function Overlay(host, big, radius)
	local f = Create("Frame", {Name = "Lock", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 20, Parent = host})
	Bind(f, {BackgroundColor3 = "Background"})
	Corner(f, radius or R.Small)
	local ico = Ico(f, "lock", "L", big and 30 or 14, "SubText")
	ico.AnchorPoint = big and Vector2.new(0.5, 1) or Vector2.new(1, 0.5)
	ico.Position = big and UDim2.new(0.5, 0, 0.5, -4) or UDim2.new(1, -8, 0.5, 0)
	local txt = Label(f, "", big and 13 or 11, "SubText", "Regular", {
		AutomaticSize = AXY, Size = UDim2.fromOffset(0, 0), AnchorPoint = big and Vector2.new(0.5, 0) or Vector2.new(1, 0.5),
		Position = big and UDim2.new(0.5, 0, 0.5, 4) or UDim2.new(1, -28, 0.5, 0),
		TextXAlignment = big and Enum.TextXAlignment.Center or Enum.TextXAlignment.Right,
	})
	local ov = {Frame = f}
	function ov:Set(mode, reason)
		self.mode = mode
		if mode then
			f.Visible, f.Active = true, true
			Tween(f, {BackgroundTransparency = mode == "lock" and 0.3 or 0.5}, 0.2)
			ico.Visible, txt.Visible = mode == "lock", mode == "lock"
			if reason then Loc(txt, reason) end
		else
			f.Active = false
			Tween(f, {BackgroundTransparency = 1}, 0.2)
			ico.Visible, txt.Visible = false, false
			task.delay(0.22, function() if not ov.mode then f.Visible = false end end)
		end
	end
	return ov
end

-- ===== Popups con pila (dropdowns, color picker, ajustes) =====
local PopupStack = {}
local function CloseAllPopups()
	for i = #PopupStack, 1, -1 do PopupStack[i]:Close() end
end
local function NewPopup(anchor, w, h, o)
	o = o or {}
	local P = {Opened = false}
	local catcher = Create("TextButton", {Name = "Catcher", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false, Parent = Layers.Popups})
	local frame = Create("Frame", {Name = "Popup", Size = UDim2.fromOffset(w, h), Visible = false, Active = true, Parent = Layers.Popups})
	if o.AutoY then frame.AutomaticSize = AY end
	Bind(frame, {BackgroundColor3 = "Panel"})
	Corner(frame, R.Medium)
	Stroke(frame, "Stroke")
	Create("UIScale", {Scale = Lib.Settings.Scale, Parent = frame})
	local shadow = Shadows:Apply(frame, {Blur = 28, Transparency = Theme.Current.ShadowAlpha, Offset = UDim2.fromOffset(0, 8)})
	P.Frame = frame
	function P:Place()
		local s = Lib.Settings.Scale
		local vp = Viewport()
		local ap, as = anchor.AbsolutePosition, anchor.AbsoluteSize
		local pw = frame.Size.X.Offset * s
		local ph = (frame.AbsoluteSize.Y > 0) and frame.AbsoluteSize.Y or frame.Size.Y.Offset * s
		local x = (o.Align == "Left") and ap.X or (ap.X + as.X - pw)
		local y = ap.Y + as.Y + 6
		if y + ph > vp.Y - 8 then y = ap.Y - ph - 6 end
		frame.Position = UDim2.fromOffset(math.clamp(x, 8, math.max(8, vp.X - pw - 8)), math.max(8, y))
	end
	function P:Open()
		if self.Opened then return end
		self.Opened = true
		PopupStack[#PopupStack + 1] = self
		local d = #PopupStack
		catcher.ZIndex, frame.ZIndex = d * 2 - 1, d * 2
		self:Place()
		catcher.Visible, frame.Visible = true, true
		local p = frame.Position
		frame.Position = p - UDim2.fromOffset(0, 6)
		Tween(frame, {Position = p}, 0.15)
		task.defer(function() if self.Opened then self:Place() end end)
		if o.OnOpen then Safe(o.OnOpen) end
	end
	function P:Close()
		if not self.Opened then return end
		self.Opened = false
		local i = table.find(PopupStack, self)
		if i then table.remove(PopupStack, i) end
		catcher.Visible, frame.Visible = false, false
		if o.OnClose then Safe(o.OnClose) end
	end
	function P:Toggle() if self.Opened then self:Close() else self:Open() end end
	function P:SetSize(w2, h2)
		frame.Size = UDim2.fromOffset(w2, h2)
		if self.Opened then self:Place() end
	end
	function P:Destroy()
		self:Close()
		catcher:Destroy()
		frame:Destroy()
		shadow:Destroy()
	end
	catcher.MouseButton1Click:Connect(function() P:Close() end)
	catcher.MouseButton2Click:Connect(function() P:Close() end)
	return P
end

-- ===== Tooltips =====
local Tip = {}
function Tip.Build()
	if Tip.Frame and Tip.Frame.Parent then return end
	local f = Create("Frame", {Name = "Tooltip", Visible = false, AutomaticSize = AXY, Size = UDim2.fromOffset(0, 0), Parent = Layers.Tooltip})
	Bind(f, {BackgroundColor3 = "Element"})
	Corner(f, R.Small)
	Stroke(f, "Stroke")
	Pad(f, 5, 8, 5, 8)
	Tip.Label = Label(f, "", 12, "Text", "Regular", {AutomaticSize = AXY, Size = UDim2.fromOffset(0, 0), TextWrapped = true})
	Create("UISizeConstraint", {MaxSize = Vector2.new(240, 400), Parent = Tip.Label})
	Tip.Frame = f
end
function Tip.Follow()
	local m = UserInputService:GetMouseLocation()
	Tip.Frame.Position = UDim2.fromOffset(m.X + 14, m.Y + 14)
end
function Tip.Show(text)
	Tip.Build()
	Tip.Label.Text = T(text)
	Tip.Frame.Visible = true
	if not Tip.Conn then Tip.Conn = RunService.RenderStepped:Connect(Tip.Follow) end
	Tip.Follow()
end
function Tip.Hide()
	if Tip.Frame then Tip.Frame.Visible = false end
	if Tip.Conn then
		Tip.Conn:Disconnect()
		Tip.Conn = nil
	end
end
function Tip.Attach(obj, fn, maid)
	local hovering = false
	maid:Give(obj.MouseEnter:Connect(function()
		hovering = true
		task.delay(0.45, function()
			if hovering then
				local t = fn()
				if t and t ~= "" then Tip.Show(t) end
			end
		end)
	end))
	maid:Give(obj.MouseLeave:Connect(function()
		hovering = false
		Tip.Hide()
	end))
end

-- ===== Boton reutilizable (primary, secondary, danger, ghost) =====
local function MakeButton(parent, o)
	local v = o.Variant or "secondary"
	local solid = (v == "primary" or v == "danger")
	local btn = Create("TextButton", {Name = "Button", Text = "", AutoButtonColor = false, Size = o.Size or UDim2.new(1, 0, 0, 30), ClipsDescendants = true, Parent = parent})
	Corner(btn, o.Radius or R.Small)
	local function base()
		local t = Theme.Current
		if v == "primary" then return t.Accent elseif v == "danger" then return t.Danger elseif v == "ghost" then return t.Panel end
		return t.Element
	end
	Bind(btn, {BackgroundColor3 = base})
	if v == "ghost" then btn.BackgroundTransparency = 1 end
	if not solid then Stroke(btn, "Stroke") end
	local inner = Create("Frame", {BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = btn})
	List(inner, "Horizontal", 6, HCenter, VCenter)
	local ico = Create("ImageLabel", {BackgroundTransparency = 1, Size = UDim2.fromOffset(16, 16), Visible = false, LayoutOrder = 1, Parent = inner})
	Bind(ico, {ImageColor3 = solid and "OnAccent" or "Text"})
	local spin = Spinner(inner, 14, solid and "OnAccent" or "Accent")
	spin.Visible, spin.LayoutOrder = false, 2
	local lbl = Label(inner, o.Text or "", 13, solid and "OnAccent" or "Text", solid and "Bold" or "Regular", {AutomaticSize = AXY, Size = UDim2.fromOffset(0, 16), LayoutOrder = 3, TextXAlignment = Enum.TextXAlignment.Center})
	if o.Icon and Icons:Apply(ico, o.Icon) then ico.Visible = true end
	local obj = {Button = btn, Label = lbl}
	function obj.SetText(t) Loc(lbl, t) end
	function obj.SetLoading(b)
		spin.Visible = b
		lbl.TextTransparency = b and 0.4 or 0
	end
	btn.MouseEnter:Connect(function()
		if v == "ghost" then
			Tween(btn, {BackgroundTransparency = 0, BackgroundColor3 = Theme.Current.Element}, 0.12)
		else
			Tween(btn, {BackgroundColor3 = base():Lerp(Color3.new(1, 1, 1), 0.1)}, 0.12)
		end
	end)
	btn.MouseLeave:Connect(function()
		if v == "ghost" then
			Tween(btn, {BackgroundTransparency = 1}, 0.12)
		else
			Tween(btn, {BackgroundColor3 = base()}, 0.12)
		end
	end)
	btn.MouseButton1Down:Connect(function()
		if v ~= "ghost" then Tween(btn, {BackgroundColor3 = base():Lerp(Color3.new(0, 0, 0), 0.15)}, 0.08) end
		local m = UserInputService:GetMouseLocation()
		local rp = m - btn.AbsolutePosition
		local ripple = Create("Frame", {BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.85, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(rp.X, rp.Y), Size = UDim2.fromOffset(0, 0), Parent = btn})
		Corner(ripple, R.Full)
		local d = math.max(btn.AbsoluteSize.X, btn.AbsoluteSize.Y) * 2.4
		Tween(ripple, {Size = UDim2.fromOffset(d, d), BackgroundTransparency = 1}, 0.45)
		task.delay(0.5, function() ripple:Destroy() end)
	end)
	btn.MouseButton1Up:Connect(function()
		if v ~= "ghost" then Tween(btn, {BackgroundColor3 = base():Lerp(Color3.new(1, 1, 1), 0.1)}, 0.1) end
	end)
	if o.Callback then btn.MouseButton1Click:Connect(function() Safe(o.Callback) end) end
	return obj
end

-- ===== Switch / checkbox =====
local function MakeSwitch(parent, style)
	local sw = {}
	if style == "Checkbox" then
		local b = Create("TextButton", {Name = "Checkbox", Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(20, 20), Parent = parent})
		Corner(b, 5)
		local st = Create("UIStroke", {Thickness = 1, Parent = b})
		local mark = Ico(b, "check", "v", 14, "OnAccent")
		mark.AnchorPoint, mark.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
		function sw.Render(on, instant)
			local t = Theme.Current
			Tween(b, {BackgroundColor3 = on and t.Accent or t.Element}, instant and 0 or 0.15)
			Tween(st, {Color = on and t.Accent or t.Stroke}, instant and 0 or 0.15)
			mark.Visible = on
		end
		sw.Button, sw.Frame = b, b
		return sw
	end
	local b = Create("TextButton", {Name = "Switch", Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(38, 20), Parent = parent})
	Corner(b, R.Full)
	local st = Create("UIStroke", {Thickness = 1, Parent = b})
	local knob = Create("Frame", {BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.fromOffset(14, 14), Position = UDim2.fromOffset(3, 3), Parent = b})
	Corner(knob, R.Full)
	local mark = Ico(knob, "check", "v", 10, "Accent")
	mark.AnchorPoint, mark.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	local glow = Shadows:Apply(b, {Color = Theme.Current.Accent, Blur = 14, Transparency = 0.6, Offset = UDim2.new()})
	function sw.Render(on, instant)
		local t = Theme.Current
		local d = instant and 0 or 0.18
		Tween(b, {BackgroundColor3 = on and t.Accent or t.Element}, d)
		Tween(st, {Color = on and t.Accent or t.Stroke}, d)
		Tween(knob, {Position = UDim2.fromOffset(on and 21 or 3, 3)}, d, Enum.EasingStyle.Back)
		mark.Visible = on
		glow:Set({Color = t.Accent})
		glow:SetEnabled(on)
	end
	sw.Button, sw.Frame = b, b
	return sw
end

-- ===== Arrastre de areas (sliders, color picker) =====
local function DragArea(frame, maid, cb, onStart, onEnd)
	local dragging = false
	local function upd(input)
		local p, a, s = Pos(input), frame.AbsolutePosition, frame.AbsoluteSize
		cb(math.clamp((p.X - a.X) / math.max(s.X, 1), 0, 1), math.clamp((p.Y - a.Y) / math.max(s.Y, 1), 0, 1))
	end
	local function isPress(i) return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch end
	maid:Give(frame.InputBegan:Connect(function(i)
		if isPress(i) then
			dragging = true
			if onStart then onStart() end
			upd(i)
		end
	end))
	maid:Give(UserInputService.InputChanged:Connect(function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then upd(i) end
	end))
	maid:Give(UserInputService.InputEnded:Connect(function(i)
		if dragging and isPress(i) then
			dragging = false
			if onEnd then onEnd() end
		end
	end))
	return function() return dragging end
end

-- ===== Keybind: nucleo reutilizable (chip + modos) =====
local function KeyName(k)
	if not k then return "None" end
	return (k.Name:gsub("MouseButton", "MB"):gsub("Button", "Btn"))
end
local function KeybindCore(parent, cfg, maid)
	local core = {Key = cfg.Default, Mode = cfg.Mode or "Toggle", Listening = false, State = false, Signal = Signal.new()}
	local modes = cfg.Modes or {"Toggle", "Hold", "Always", "Press"}
	local chip = Create("TextButton", {Name = "Keybind", AutoButtonColor = false, Size = UDim2.fromOffset(0, 22), AutomaticSize = AX, Font = F("Regular"), TextSize = 11, Text = "", Parent = parent})
	Bind(chip, {BackgroundColor3 = "Element", TextColor3 = "SubText"})
	Corner(chip, R.Small)
	Stroke(chip, "Stroke")
	Pad(chip, 0, 8, 0, 8)
	local function refresh()
		chip.Text = core.Listening and "..." or KeyName(core.Key)
		chip.Visible = not cfg.Hidden
	end
	function core:Set(key, mode)
		core.Key = key
		if mode then core.Mode = mode end
		refresh()
		core.Signal:Fire("changed", key)
	end
	function core:SetMode(m)
		core.Mode = m
		core.Signal:Fire("mode", m)
	end
	local function matches(input)
		local k = core.Key
		if not k then return false end
		if k.EnumType == Enum.KeyCode then return input.KeyCode == k end
		return input.UserInputType == k
	end
	maid:Give(chip.MouseButton1Click:Connect(function()
		core.Listening = true
		refresh()
	end))
	maid:Give(chip.MouseButton2Click:Connect(function()
		local i = table.find(modes, core.Mode) or 1
		core:SetMode(modes[i % #modes + 1])
		chip.Text = core.Mode
		task.delay(0.8, refresh)
	end))
	maid:Give(UserInputService.InputBegan:Connect(function(input, gpe)
		if core.Listening then
			local k
			local ut = input.UserInputType
			if ut == Enum.UserInputType.Keyboard then
				k = input.KeyCode
				if k == Enum.KeyCode.Escape or k == Enum.KeyCode.Backspace then k = nil end
			elseif ut == Enum.UserInputType.MouseButton2 or ut == Enum.UserInputType.MouseButton3 then
				k = ut
			elseif ut.Name:find("Gamepad") and input.KeyCode ~= Enum.KeyCode.Unknown then
				k = input.KeyCode
			else
				return
			end
			core.Listening = false
			core:Set(k)
			return
		end
		if gpe or not core.Key or UserInputService:GetFocusedTextBox() or not matches(input) then return end
		if core.Mode == "Hold" then
			core.Signal:Fire("hold", true)
		elseif core.Mode == "Press" then
			core.Signal:Fire("press")
		elseif core.Mode == "Toggle" then
			core.Signal:Fire("toggle")
		end
	end))
	maid:Give(UserInputService.InputEnded:Connect(function(input)
		if core.Mode == "Hold" and core.Key and matches(input) then core.Signal:Fire("hold", false) end
	end))
	refresh()
	core.Chip = chip
	return core
end

-- ===== Config: codificacion de valores =====
local function Encode(v)
	local t = typeof(v)
	if t == "Color3" then return {__t = "C3", v:ToHex()}
	elseif t == "EnumItem" then return {__t = "E", (tostring(v.EnumType):gsub("^Enum%.", "")), v.Name}
	elseif t == "Vector3" then return {__t = "V3", v.X, v.Y, v.Z}
	elseif t == "table" then
		local o = {}
		for k, x in pairs(v) do o[k] = Encode(x) end
		return o
	end
	return v
end
local function Decode(v)
	if type(v) ~= "table" then return v end
	if v.__t == "C3" then return H(v[1])
	elseif v.__t == "E" then
		local ok, r = pcall(function() return Enum[v[1]][v[2]] end)
		return ok and r or nil
	elseif v.__t == "V3" then return Vector3.new(v[2], v[3], v[4]) end
	local o = {}
	for k, x in pairs(v) do o[k] = Decode(x) end
	return o
end
local function PseudoOption(flag, get, set)
	Lib.Options[flag] = {
		Flag = flag, Get = get, Set = function(_, v) set(v) end,
		Serialize = function() return Encode(get()) end,
		Deserialize = function(_, v) set(Decode(v)) end,
	}
end

-- ===== Notificaciones =====
local NotifHolders, NotifCount = {}, 0
local function GetHolder(pos)
	EnsureGui()
	if NotifHolders[pos] and NotifHolders[pos].Parent then return NotifHolders[pos] end
	local right, bottom = pos:find("Right") ~= nil, pos:find("Bottom") ~= nil
	local h = Create("Frame", {
		Name = "Notif" .. pos, BackgroundTransparency = 1, Size = UDim2.new(0, 320, 1, -32),
		AnchorPoint = Vector2.new(right and 1 or 0, bottom and 1 or 0),
		Position = UDim2.new(right and 1 or 0, right and -16 or 16, bottom and 1 or 0, bottom and -16 or 16), Parent = Layers.Notifs,
	})
	List(h, "Vertical", 8, right and Enum.HorizontalAlignment.Right or Enum.HorizontalAlignment.Left, bottom and Enum.VerticalAlignment.Bottom or Enum.VerticalAlignment.Top)
	NotifHolders[pos] = h
	return h
end

function Lib:Notify(o)
	if type(o) ~= "table" then o = {Content = tostring(o)} end
	local typ = o.Type or "info"
	local colorKey = ({info = "Accent", success = "Success", warning = "Warning", error = "Danger"})[typ] or "Accent"
	local iconName = ({info = "info", success = "circle-check", warning = "triangle-alert", error = "circle-x"})[typ]
	local glyph = ({info = "i", success = "v", warning = "!", error = "x"})[typ] or "i"
	local pos = o.Position or Lib.Settings.NotifyPosition
	local holder = GetHolder(pos)
	local right = pos:find("Right") ~= nil
	local out = right and 340 or -340
	NotifCount = NotifCount + 1
	local wrap = Create("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = AY, LayoutOrder = NotifCount, Parent = holder})
	local card = Create("Frame", {Name = "Notification", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = AY, Position = UDim2.fromOffset(out, 0), Parent = wrap})
	Bind(card, {BackgroundColor3 = "Panel"})
	Corner(card, R.Medium)
	Stroke(card, "Stroke")
	Shadows:Apply(card, {Blur = 22, Transparency = Theme.Current.ShadowAlpha, Offset = UDim2.fromOffset(0, 6)})
	local strip = Create("Frame", {Size = UDim2.new(0, 3, 1, -16), Position = UDim2.fromOffset(0, 8), Parent = card})
	Bind(strip, {BackgroundColor3 = colorKey})
	Corner(strip, {0, 3, 0, 3})
	local body = Create("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = AY, Parent = card})
	List(body, "Vertical", 8)
	Pad(body, 10, 12, 10, 14)
	local row = Create("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 22), AutomaticSize = AY, LayoutOrder = 1, Parent = body})
	local badge = Create("Frame", {BackgroundTransparency = 0.8, Size = UDim2.fromOffset(22, 22), Parent = row})
	Bind(badge, {BackgroundColor3 = colorKey})
	Corner(badge, R.Full)
	if o.Icon then
		local im = Create("ImageLabel", {BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(13, 13), Parent = badge})
		Icons:Apply(im, o.Icon, colorKey)
	else
		local ic = Ico(badge, iconName, glyph, 13, colorKey)
		ic.AnchorPoint, ic.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	end
	local tb = Create("Frame", {BackgroundTransparency = 1, Position = UDim2.fromOffset(30, 0), Size = UDim2.new(1, -30, 0, 0), AutomaticSize = AY, Parent = row})
	List(tb, "Vertical", 2)
	if o.Title then Label(tb, o.Title, 13, "Text", "Bold", {AutomaticSize = AY, Size = UDim2.new(1, 0, 0, 18), TextWrapped = true, LayoutOrder = 1}) end
	if o.Content then Label(tb, o.Content, 12, "SubText", "Regular", {AutomaticSize = AY, Size = UDim2.new(1, 0, 0, 16), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = 2}) end
	local obj, closed = {}, false
	function obj:Close()
		if closed then return end
		closed = true
		Tween(card, {Position = UDim2.fromOffset(out, 0)}, 0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.delay(0.26, function() wrap:Destroy() end)
	end
	if o.Actions and #o.Actions > 0 then
		local ar = Create("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 24), LayoutOrder = 2, Parent = body})
		List(ar, "Horizontal", 6)
		for _, a in ipairs(o.Actions) do
			MakeButton(ar, {Text = a.Text or "OK", Variant = a.Variant or "secondary", Size = UDim2.fromOffset(a.Width or 84, 24), Callback = function()
				Safe(a.Callback)
				obj:Close()
			end})
		end
	end
	local bar
	if o.Progress ~= false then
		local track = Create("Frame", {Size = UDim2.new(1, 0, 0, 3), LayoutOrder = 3, Parent = body})
		Bind(track, {BackgroundColor3 = "Element"})
		Corner(track, R.Full)
		bar = Create("Frame", {Size = UDim2.new(type(o.Progress) == "number" and o.Progress or 1, 0, 1, 0), Parent = track})
		Bind(bar, {BackgroundColor3 = colorKey})
		Corner(bar, R.Full)
	end
	function obj:SetProgress(p) if bar then bar.Size = UDim2.new(math.clamp(p, 0, 1), 0, 1, 0) end end
	Tween(card, {Position = UDim2.fromOffset(0, 0)}, 0.3, Enum.EasingStyle.Back)
	local kids = {}
	for _, c in ipairs(holder:GetChildren()) do
		if c:IsA("Frame") then table.insert(kids, c) end
	end
	if #kids > 6 then
		table.sort(kids, function(a, b) return a.LayoutOrder < b.LayoutOrder end)
		kids[1]:Destroy()
	end
	if not o.Persistent then
		local d = o.Duration or 4
		if bar and type(o.Progress) ~= "number" then Tween(bar, {Size = UDim2.new(0, 0, 1, 0)}, d, Enum.EasingStyle.Linear) end
		task.delay(d, function() obj:Close() end)
	end
	return obj
end

-- ===== Dialogos, prompt, toast y loading =====
function Lib:Dialog(o)
	EnsureGui()
	o = o or {}
	local back = Create("TextButton", {Name = "DialogBackdrop", Text = "", AutoButtonColor = false, BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = Layers.Overlay})
	local card = Create("Frame", {Size = UDim2.fromOffset(o.Width or 340, 0), AutomaticSize = AY, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = back})
	Bind(card, {BackgroundColor3 = "Panel"})
	Corner(card, R.Large)
	Stroke(card, "Stroke")
	Shadows:Apply(card, {Blur = 36, Transparency = Theme.Current.ShadowAlpha, Offset = UDim2.fromOffset(0, 10)})
	local sc = Create("UIScale", {Scale = 0.92 * Lib.Settings.Scale, Parent = card})
	List(card, "Vertical", 10)
	Pad(card, 16, 16, 16, 16)
	Tween(back, {BackgroundTransparency = 0.5}, 0.2)
	Tween(sc, {Scale = Lib.Settings.Scale}, 0.25, Enum.EasingStyle.Back)
	Label(card, o.Title or "", 15, "Text", "Bold", {LayoutOrder = 1})
	if o.Content then Label(card, o.Content, 12, "SubText", "Regular", {AutomaticSize = AY, Size = UDim2.new(1, 0, 0, 16), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = 2}) end
	local d = {}
	if o.Input then
		local box = Create("TextBox", {Text = o.Input.Default or "", PlaceholderText = o.Input.Placeholder or "", ClearTextOnFocus = false, Size = UDim2.new(1, 0, 0, 30), Font = F("Regular"), TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 3, Parent = card})
		Bind(box, {BackgroundColor3 = "Element", TextColor3 = "Text", PlaceholderColor3 = "Muted"})
		Corner(box, R.Small)
		Stroke(box, "Stroke")
		Pad(box, 0, 8, 0, 8)
		d.Input = box
	end
	function d:Close()
		Tween(back, {BackgroundTransparency = 1}, 0.15)
		Tween(sc, {Scale = 0.92 * Lib.Settings.Scale}, 0.15)
		task.delay(0.17, function() back:Destroy() end)
	end
	local br = Create("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 30), LayoutOrder = 4, Parent = card})
	List(br, "Horizontal", 8, Enum.HorizontalAlignment.Right, VCenter)
	for _, b in ipairs(o.Buttons or {{Text = "OK", Variant = "primary"}}) do
		MakeButton(br, {Text = b.Text, Variant = b.Variant or "secondary", Size = UDim2.fromOffset(b.Width or 90, 30), Callback = function()
			Safe(b.Callback, d.Input and d.Input.Text or nil)
			if not b.Keep then d:Close() end
		end})
	end
	return d
end
function Lib:Prompt(o)
	o = o or {}
	return self:Dialog({
		Title = o.Title or "Input", Content = o.Content, Input = {Placeholder = o.Placeholder, Default = o.Default},
		Buttons = {{Text = o.Cancel or "Cancel"}, {Text = o.Confirm or "OK", Variant = "primary", Callback = o.Callback}},
	})
end
function Lib:Toast(text, dur)
	EnsureGui()
	local f = Create("Frame", {AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 30), AutomaticSize = AXY, Size = UDim2.fromOffset(0, 0), Parent = Layers.Notifs})
	Bind(f, {BackgroundColor3 = "Element"})
	Corner(f, R.Full)
	Stroke(f, "Stroke")
	Pad(f, 8, 16, 8, 16)
	Label(f, text, 12, "Text", "Regular", {AutomaticSize = AXY, Size = UDim2.fromOffset(0, 0)})
	Tween(f, {Position = UDim2.new(0.5, 0, 1, -24)}, 0.25, Enum.EasingStyle.Back)
	task.delay(dur or 2.5, function()
		Tween(f, {Position = UDim2.new(0.5, 0, 1, 40)}, 0.2)
		task.delay(0.25, function() f:Destroy() end)
	end)
end
function Lib:ShowLoading(text)
	EnsureGui()
	local back = Create("Frame", {BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, Size = UDim2.fromScale(1, 1), Active = true, Parent = Layers.Overlay})
	local box = Create("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), AutomaticSize = AXY, Size = UDim2.fromOffset(0, 0), Parent = back})
	Bind(box, {BackgroundColor3 = "Panel"})
	Corner(box, R.Medium)
	Stroke(box, "Stroke")
	Pad(box, 14, 18, 14, 18)
	List(box, "Horizontal", 12, HCenter, VCenter)
	Spinner(box, 22).LayoutOrder = 1
	local l = Label(box, text or "Loading...", 13, "Text", "Regular", {AutomaticSize = AXY, Size = UDim2.fromOffset(0, 0), LayoutOrder = 2})
	local h = {}
	function h:SetText(t) Loc(l, t) end
	function h:Hide() back:Destroy() end
	return h
end

-- ===== Splash =====
function Lib:Splash(o)
	EnsureGui()
	o = o or {}
	local card = Create("Frame", {Size = UDim2.fromOffset(300, 160), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = Layers.Overlay})
	Bind(card, {BackgroundColor3 = "Panel"})
	Corner(card, R.Large)
	Stroke(card, "Stroke")
	Shadows:Apply(card, {Blur = 40, Transparency = Theme.Current.ShadowAlpha, Offset = UDim2.fromOffset(0, 10)})
	local logo = Create("ImageLabel", {BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 18), Size = UDim2.fromOffset(40, 40), Parent = card})
	if not (o.Icon and Icons:Apply(logo, o.Icon, "Accent")) then logo.Visible = false end
	Label(card, o.Title or "NovaUI", 18, "Text", "Bold", {Position = UDim2.new(0, 0, 0, logo.Visible and 64 or 28), Size = UDim2.new(1, 0, 0, 24), TextXAlignment = Enum.TextXAlignment.Center})
	local status = Label(card, "", 12, "SubText", "Regular", {Position = UDim2.new(0, 0, 1, -50), Size = UDim2.new(1, 0, 0, 16), TextXAlignment = Enum.TextXAlignment.Center})
	local track = Create("Frame", {Position = UDim2.new(0, 24, 1, -26), Size = UDim2.new(1, -48, 0, 5), Parent = card})
	Bind(track, {BackgroundColor3 = "Element"})
	Corner(track, R.Full)
	local fill = Create("Frame", {BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.fromScale(0, 1), Parent = track})
	Corner(fill, R.Full)
	AccentGradient(fill)
	local steps = o.Steps or {"Cargando modulos...", "Preparando interfaz...", "Listo"}
	local per = (o.Duration or 1.6) / #steps
	for i, s in ipairs(steps) do
		Loc(status, s)
		Tween(fill, {Size = UDim2.fromScale(i / #steps, 1)}, per, Enum.EasingStyle.Quad)
		task.wait(per)
	end
	card:Destroy()
end

-- ===== Bloqueos: grupos, condiciones y watchers =====
local function Group(name)
	local g = Lib._groups[name]
	if not g then
		g = {locked = false, reason = nil, members = {}, Unlocked = Signal.new()}
		Lib._groups[name] = g
	end
	return g
end
local function JoinGroup(obj, name)
	local g = Group(name)
	table.insert(g.members, obj)
	if g.locked then obj:Lock(g.reason) end
end
function Lib:LockGroup(name, reason)
	local g = Group(name)
	g.locked, g.reason = true, reason or "Locked"
	for _, m in ipairs(g.members) do
		if m.Frame and m.Frame.Parent then m:Lock(g.reason) end
	end
end
function Lib:UnlockGroup(name)
	local g = Group(name)
	g.locked = false
	for _, m in ipairs(g.members) do
		if m.Locked then m:Unlock() end
	end
	g.Unlocked:Fire()
end
function Lib:IsGroupLocked(name) return Group(name).locked end
function Lib:OnGroupUnlocked(name, fn) return Group(name).Unlocked:Connect(fn) end

local function WatchLock(obj, fn)
	local ok, r = pcall(fn)
	if not (ok and r) then obj:Lock(obj.Opts and obj.Opts.LockReason) end
	table.insert(Lib._lockWatchers, {obj = obj, fn = fn})
end
local lockAcc = 0
Lib.Maid:Give(RunService.Heartbeat:Connect(function(dt)
	lockAcc = lockAcc + dt
	if lockAcc < 1 then return end
	lockAcc = 0
	for i = #Lib._lockWatchers, 1, -1 do
		local w = Lib._lockWatchers[i]
		if not (w.obj.Frame and w.obj.Frame.Parent) then
			table.remove(Lib._lockWatchers, i)
		else
			local ok, r = pcall(w.fn)
			r = ok and r
			if r and w.obj.Locked then
				w.obj:Unlock()
				Safe(w.obj.Opts and w.obj.Opts.OnUnlocked)
			elseif not r and not w.obj.Locked then
				w.obj:Lock(w.obj.Opts and w.obj.Opts.LockReason)
			end
		end
	end
end))

local StartClock = os.clock()
Lib.Conditions = {
	PlayTime = function(sec) return function() return os.clock() - StartClock >= sec end end,
	Stat = function(name, min)
		return function()
			local ls = LocalPlayer:FindFirstChild("leaderstats")
			local s = ls and ls:FindFirstChild(name)
			return s ~= nil and tonumber(s.Value) ~= nil and tonumber(s.Value) >= min
		end
	end,
	Attribute = function(name, value) return function() return LocalPlayer:GetAttribute(name) == value end end,
	Gamepass = function(id)
		local cache
		return function()
			if cache == nil then
				local ok, r = pcall(function() return MarketplaceService:UserOwnsGamePassAsync(LocalPlayer.UserId, id) end)
				cache = ok and r or false
			end
			return cache
		end
	end,
}

-- ===== Config: guardar, cargar, importar, exportar =====
local Config = {Folder = "NovaUI", Memory = {}}
Lib.Config = Config
local function cfgPath(name) return ("%s/%s/%s.json"):format(Config.Folder, tostring(game.PlaceId), name) end
function Config:Collect()
	local d = {}
	for flag, opt in pairs(Lib.Options) do
		if opt.Serialize and not (opt.Opts and opt.Opts.NoSave) then
			local ok, v = pcall(opt.Serialize, opt)
			if ok then d[flag] = v end
		end
	end
	return d
end
function Config:Apply(data)
	for flag, v in pairs(data) do
		local opt = Lib.Options[flag]
		if opt and opt.Deserialize then Safe(opt.Deserialize, opt, v) end
	end
end
function Config:Export() return HttpService:JSONEncode(self:Collect()) end
function Config:Import(str)
	local ok, d = pcall(HttpService.JSONDecode, HttpService, str)
	if ok and type(d) == "table" then
		self:Apply(d)
		return true
	end
	return false
end
function Config:Save(name)
	if not name or name == "" then return false, "nombre vacio" end
	local json = self:Export()
	if Compat.Write(cfgPath(name), json) then return true end
	self.Memory[name] = json
	return true, "memoria"
end
function Config:Load(name)
	local json = Compat.Read(cfgPath(name)) or self.Memory[name]
	if not json then return false, "no existe" end
	return self:Import(json)
end
function Config:Delete(name)
	Compat.Delete(cfgPath(name))
	self.Memory[name] = nil
end
function Config:List()
	local out, seen = {}, {}
	for _, p in ipairs(Compat.List(("%s/%s"):format(self.Folder, tostring(game.PlaceId)))) do
		local n = tostring(p):match("([^/\\]+)%.json$")
		if n and n ~= "" and not seen[n] then
			seen[n] = true
			table.insert(out, n)
		end
	end
	for n in pairs(self.Memory) do
		if not seen[n] then table.insert(out, n) end
	end
	table.sort(out)
	return out
end
function Config:Duplicate(name, newName)
	local json = Compat.Read(cfgPath(name)) or self.Memory[name]
	if not json or not newName or newName == "" then return false end
	if not Compat.Write(cfgPath(newName), json) then self.Memory[newName] = json end
	return true
end
function Config:SetAutoLoad(name)
	Compat.Write(("%s/%s/autoload.txt"):format(self.Folder, tostring(game.PlaceId)), name or "")
end
function Config:GetAutoLoad()
	local n = Compat.Read(("%s/%s/autoload.txt"):format(self.Folder, tostring(game.PlaceId)))
	return (n and n ~= "") and n or nil
end
function Config:AutoLoad()
	local n = self:GetAutoLoad()
	if n then return self:Load(n) end
	return false
end
function Config:AutoSave(name, interval)
	if self._autoThread then task.cancel(self._autoThread) end
	if not name then return end
	self._autoThread = task.spawn(function()
		while true do
			task.wait(interval or 30)
			self:Save(name)
		end
	end)
	Lib.Maid:Give(self._autoThread)
end

-- ===== Key System =====
function Lib:KeySystem(o)
	EnsureGui()
	o = o or {}
	local done = Signal.new()
	local savedPath = ("%s/key_%s.txt"):format(Config.Folder, o.Id or "default")
	local usedPath = ("%s/used_%s.json"):format(Config.Folder, o.Id or "default")
	local used = {}
	local rawUsed = Compat.Read(usedPath)
	if rawUsed then
		local ok, d = pcall(HttpService.JSONDecode, HttpService, rawUsed)
		if ok and type(d) == "table" then used = d end
	end
	local function validate(key)
		key = (key:gsub("^%s+", ""):gsub("%s+$", ""))
		if key == "" then return false, "Escribe una key" end
		if o.Validate then
			local ok, r1, r2 = pcall(o.Validate, key)
			if ok and r1 then return true, r2 or "Key valida", {} end
			return false, (ok and r2) or "Key invalida"
		elseif o.Keys then
			for _, k in ipairs(o.Keys) do
				local e = type(k) == "table" and k or {Key = k}
				if e.Key == key then
					if e.Expires and os.time() > e.Expires then return false, "Key expirada" end
					if e.OneUse and used[key] then return false, "Key ya utilizada" end
					if e.HWID and e.HWID ~= Compat.HWID() then return false, "Key de otro dispositivo" end
					if e.User and e.User ~= LocalPlayer.UserId and e.User ~= LocalPlayer.Name then return false, "Key de otro usuario" end
					if e.OneUse then
						used[key] = true
						Compat.Write(usedPath, HttpService:JSONEncode(used))
					end
					return true, "Key valida", e
				end
			end
			return false, "Key invalida"
		elseif o.Url then
			local url = o.Url:gsub("{key}", HttpService:UrlEncode(key)):gsub("{hwid}", HttpService:UrlEncode(Compat.HWID()))
			local body = Compat.HttpGet(url)
			if not body then return false, "No se pudo conectar" end
			local ok, d = pcall(HttpService.JSONDecode, HttpService, body)
			if ok and type(d) == "table" then
				if d.valid == true or d.success == true then return true, "Key valida", d end
				return false, d.message or "Key invalida"
			end
			if body:lower():find("true") then return true, "Key valida", {} end
			return false, "Key invalida"
		end
		return false, "Sin metodo de validacion"
	end
	local function success(key, entry)
		if o.SaveKey ~= false then Compat.Write(savedPath, key) end
		if o.Unlock then Lib:UnlockGroup(o.Unlock) end
		Safe(o.OnSuccess, key, entry)
		done:Fire(true, key)
	end
	local saved = Compat.Read(savedPath)
	if saved and saved ~= "" then
		local ok, _, entry = validate(saved)
		if ok then
			success(saved, entry)
			return {Signal = done, Skipped = true, Close = function() end}
		end
	end
	local back = Create("TextButton", {Text = "", AutoButtonColor = false, BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = Layers.Overlay})
	local card = Create("Frame", {Size = UDim2.fromOffset(360, 0), AutomaticSize = AY, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = back})
	Bind(card, {BackgroundColor3 = "Panel"})
	Corner(card, R.Large)
	local cst = Stroke(card, "Stroke")
	Shadows:Apply(card, {Blur = 40, Transparency = Theme.Current.ShadowAlpha, Offset = UDim2.fromOffset(0, 12)})
	local sc = Create("UIScale", {Scale = 0.92 * Lib.Settings.Scale, Parent = card})
	List(card, "Vertical", 10)
	Pad(card, 18, 18, 18, 18)
	Tween(back, {BackgroundTransparency = 0.5}, 0.25)
	Tween(sc, {Scale = Lib.Settings.Scale}, 0.3, Enum.EasingStyle.Back)
	Label(card, o.Title or "Key System", 17, "Text", "Bold", {LayoutOrder = 1})
	Label(card, o.Subtitle or "Introduce tu key para continuar", 12, "SubText", "Regular", {AutomaticSize = AY, Size = UDim2.new(1, 0, 0, 16), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = 2})
	local box = Create("TextBox", {Text = "", PlaceholderText = "Key", ClearTextOnFocus = false, Size = UDim2.new(1, 0, 0, 34), Font = F("Regular"), TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 3, Parent = card})
	Bind(box, {BackgroundColor3 = "Element", TextColor3 = "Text", PlaceholderColor3 = "Muted"})
	Corner(box, R.Small)
	Stroke(box, "Stroke")
	Pad(box, 0, 10, 0, 10)
	local status = Label(card, "", 12, "SubText", "Regular", {LayoutOrder = 4})
	local br = Create("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 32), LayoutOrder = 5, Parent = card})
	List(br, "Horizontal", 8)
	local ctl = {Signal = done}
	function ctl.Close()
		Tween(back, {BackgroundTransparency = 1}, 0.2)
		Tween(sc, {Scale = 0.92 * Lib.Settings.Scale}, 0.2)
		task.delay(0.22, function() back:Destroy() end)
	end
	local function setStatus(text, key)
		status.Text = text
		Tween(status, {TextColor3 = Theme.Current[key or "SubText"]}, 0.15)
	end
	local attempts, cooling = 0, false
	local verifyBtn
	local function verify()
		if cooling then return end
		setStatus("Verificando...", "SubText")
		verifyBtn.SetLoading(true)
		local ok, msg, entry = validate(box.Text)
		verifyBtn.SetLoading(false)
		if ok then
			setStatus(msg, "Success")
			Tween(cst, {Color = Theme.Current.Success}, 0.2)
			task.wait(0.6)
			ctl.Close()
			success((box.Text:gsub("^%s+", ""):gsub("%s+$", "")), entry)
		else
			attempts = attempts + 1
			setStatus(msg, "Danger")
			Tween(cst, {Color = Theme.Current.Danger}, 0.15)
			task.delay(0.6, function() Tween(cst, {Color = Theme.Current.Stroke}, 0.3) end)
			if attempts >= (o.MaxAttempts or 5) then
				cooling = true
				task.spawn(function()
					for s = (o.Cooldown or 30), 1, -1 do
						if not back.Parent then return end
						setStatus(("Demasiados intentos. Espera %ds"):format(s), "Warning")
						task.wait(1)
					end
					cooling, attempts = false, 0
					setStatus("", "SubText")
				end)
			end
		end
	end
	if o.GetKeyUrl then
		MakeButton(br, {Text = "Obtener key", Size = UDim2.new(0.34, -6, 1, 0), Callback = function()
			if Compat.Clip(o.GetKeyUrl) then setStatus("Link copiado al portapapeles", "Success") else setStatus(o.GetKeyUrl, "SubText") end
		end})
	end
	verifyBtn = MakeButton(br, {Text = "Verificar", Variant = "primary", Size = UDim2.new(o.GetKeyUrl and 0.34 or 0.68, -6, 1, 0), Callback = verify})
	for _, l in ipairs(o.Links or {}) do
		MakeButton(br, {Text = l.Text, Size = UDim2.new(0.3, -6, 1, 0), Callback = function()
			if l.Url then Compat.Clip(l.Url) end
			setStatus("Link copiado: " .. tostring(l.Text), "Success")
		end})
	end
	box.FocusLost:Connect(function(enter) if enter then verify() end end)
	MakeButton(card, {Text = "Cerrar", Variant = "ghost", Size = UDim2.new(1, 0, 0, 26)}).Button.LayoutOrder = 6
	card:FindFirstChild("Button").MouseButton1Click:Connect(function()
		ctl.Close()
		done:Fire(false)
	end)
	if o.Wait then done:Wait() end
	return ctl
end

-- ===== Extras de libreria =====
local Components, Container, Tab, Section, Window, Component = {}, {}, {}, {}, {}, {}
function Lib:SetScale(s)
	Lib.Settings.Scale = s
	for _, w in ipairs(Lib.Windows) do w:SetScale(s) end
end
function Lib:BindKey(key, fn)
	local c = UserInputService.InputBegan:Connect(function(i, gpe)
		if not gpe and i.KeyCode == key and not UserInputService:GetFocusedTextBox() then Safe(fn) end
	end)
	Lib.Maid:Give(c)
	return c
end
function Lib:Unload()
	for _, w in ipairs(table.clone(self.Windows)) do pcall(function() w:Destroy() end) end
	CloseAllPopups()
	Tip.Hide()
	if self.Auto then self.Auto.Maid:Clean() end
	self.Maid:Clean()
	genv.NovaUI = nil
	self.Unloaded:Fire()
end

-- ===== Contenedores y registro de componentes =====
local function NewContainer(win, content, tab)
	return setmetatable({Window = win, Content = content, Tab = tab, _n = 0}, Container)
end
Container.__index = Container
function Container:_next()
	self._n = self._n + 1
	return self._n
end
local function Register(name, fn)
	Components[name] = fn
	Container[name] = function(self, o) return fn(self, o) end
	Container["Add" .. name] = Container[name]
	Tab[name] = function(self, o) return fn(self:_default(), o) end
	Tab["Add" .. name] = Tab[name]
end
function Lib:Extend(name, fn) Register(name, fn) end

-- Fila en columnas (varios componentes en la misma linea)
function Container:AddRow(n)
	n = n or 2
	local row = Create("Frame", {Name = "Row", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 32), AutomaticSize = AY, LayoutOrder = self:_next(), Parent = self.Content})
	Create("UIGridLayout", {FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder, CellPadding = UDim2.fromOffset(6, 2), CellSize = UDim2.new(1 / n, -(6 * (n - 1)) / n, 0, 32), Parent = row})
	return NewContainer(self.Window, row, self.Tab)
end

-- ===== Base de componente =====
Component.__index = Component
function Component:_commit(v, silent)
	self.Value = v
	if self.Flag then Lib.Flags[self.Flag] = v end
	if silent then return end
	if self.Flag then Lib.FlagChanged:Fire(self.Flag, v) end
	Safe(self.Opts.Callback, v)
	self.Changed:Fire(v)
end
function Component:Get() return self.Value end
function Component:Serialize() return Encode(self.Value) end
function Component:Deserialize(v) self:Set(Decode(v)) end
function Component:Reset()
	if self.Set then self:Set(self.Default) end
	return self
end
function Component:OnChanged(fn) return self.Changed:Connect(fn) end
function Component:Focus() return self end
function Component:GetInstance() return self.Frame end
function Component:SetTitle(t)
	self.Opts.Title = t
	if self.TitleLabel then Loc(self.TitleLabel, t) end
	return self
end
function Component:SetDescription(t)
	self.Opts.Description = t
	if self.DescLabel then
		Loc(self.DescLabel, t or "")
		self.DescLabel.Visible = t ~= nil and t ~= ""
	end
	return self
end
function Component:SetIcon(i)
	self.Opts.Icon = i
	local img = self.IconImg
	if not img then return self end
	if i and Icons:Apply(img, i, "SubText") then
		img.Visible = true
		self.TitleLabel.Position, self.TitleLabel.Size = UDim2.fromOffset(22, 0), UDim2.new(1, -22, 1, 0)
	else
		img.Visible = false
		self.TitleLabel.Position, self.TitleLabel.Size = UDim2.fromOffset(0, 0), UDim2.new(1, 0, 1, 0)
	end
	return self
end
function Component:SetVisible(b)
	self.Frame.Visible = b
	return self
end
function Component:_syncOverlay()
	if not self._ov then
		if not (self.Locked or self.Disabled) then return end
		self._ov = Overlay(self.Frame, false, R.Small)
	end
	if self.Locked then self._ov:Set("lock", self.LockReason)
	elseif self.Disabled then self._ov:Set("dim")
	else self._ov:Set(nil) end
end
function Component:SetDisabled(d)
	self.Disabled = d and true or false
	self:_syncOverlay()
	return self
end
function Component:Lock(reason)
	self.Locked = true
	self.LockReason = reason or self.Opts.LockReason or "Locked"
	self:_syncOverlay()
	return self
end
function Component:Unlock()
	if self.Locked then
		self.Locked = false
		self:_syncOverlay()
	end
	return self
end
function Component:IsLocked() return self.Locked end
function Component:_setCtrlW(w)
	self.ctrlW = w
	if self.Left then self.Left.Size = UDim2.new(1, -(w + 8), 0, 0) end
end
function Component:Destroy()
	self.Maid:Clean()
	self.Changed:Destroy()
	if self.Flag and Lib.Options[self.Flag] == self then
		Lib.Options[self.Flag], Lib.Flags[self.Flag] = nil, nil
	end
	if self.Window then
		local i = table.find(self.Window._components, self)
		if i then table.remove(self.Window._components, i) end
	end
	self.Frame:Destroy()
end
function Component:_finish()
	local o = self.Opts
	if self.Window then table.insert(self.Window._components, self) end
	Tip.Attach(self.Frame, function()
		if self.Locked then return self.LockReason end
		return o.Tooltip
	end, self.Maid)
	if self.Flag then
		if Lib.Options[self.Flag] then Log("Warn", "Flag duplicada: " .. self.Flag) end
		Lib.Options[self.Flag] = self
		Lib.Flags[self.Flag] = self.Value
	end
	if o.Visible == false then self:SetVisible(false) end
	if o.Disabled then self:SetDisabled(true) end
	if o.OnChanged then self:OnChanged(o.OnChanged) end
	if o.Locked then self:Lock(o.LockReason) end
	if o.LockGroup then JoinGroup(self, o.LockGroup) end
	if o.LockedUntil then WatchLock(self, o.LockedUntil) end
	return self
end

-- Fila estandar: icono + titulo + descripcion a la izquierda, control a la derecha
local function NewRow(sec, kind, o, ctrlW, bare)
	o = o or {}
	local self = setmetatable({
		Kind = kind, Section = sec, Window = sec.Window, Tab = sec.Tab, Opts = o, Maid = Maid.new(), Changed = Signal.new(),
		Flag = o.Flag, Default = o.Default, ctrlW = ctrlW or 0, Locked = false, Disabled = false,
	}, Component)
	local row = Create("Frame", {Name = kind, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, bare and 8 or 32), AutomaticSize = AY, LayoutOrder = sec:_next(), Parent = sec.Content})
	local inner = Create("Frame", {Name = "Inner", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = AY, Parent = row})
	List(inner, "Vertical", 2)
	Pad(inner, 4, 0, 4, 0)
	self.Frame, self.Inner = row, inner
	if bare then return self end
	local head = Create("Frame", {Name = "Head", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = AY, LayoutOrder = 1, Parent = inner})
	local left = Create("Frame", {Name = "Left", BackgroundTransparency = 1, Size = UDim2.new(1, -(self.ctrlW + 8), 0, 0), AutomaticSize = AY, Parent = head})
	List(left, "Vertical", 0)
	local titleRow = Create("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 24), LayoutOrder = 1, Parent = left})
	self.IconImg = Create("ImageLabel", {Name = "Icon", BackgroundTransparency = 1, Size = UDim2.fromOffset(16, 16), Position = UDim2.fromOffset(0, 4), Visible = false, Parent = titleRow})
	self.TitleLabel = Label(titleRow, o.Title or "", 13, "Text", "Regular", {Size = UDim2.new(1, 0, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd})
	self.DescLabel = Label(left, o.Description or "", 11, "SubText", "Regular", {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = AY, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = 2, Visible = (o.Description ~= nil and o.Description ~= "")})
	local control = Create("Frame", {Name = "Control", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(0, 24), AutomaticSize = AX, Parent = head})
	List(control, "Horizontal", 6, Enum.HorizontalAlignment.Right, VCenter)
	self.Left, self.Control, self.Head = left, control, head
	if o.Icon then self:SetIcon(o.Icon) end
	return self
end

-- ===== Label / Paragraph / Divider / Spacer =====
Register("Label", function(sec, o)
	if type(o) == "string" then o = {Title = o} end
	local self = NewRow(sec, "Label", o, 0, true)
	self.TitleLabel = Label(self.Inner, o.Title or o.Text or "", o.Size or 13, o.Color or "Text", "Regular", {AutomaticSize = AY, Size = UDim2.new(1, 0, 0, 20), TextWrapped = true, LayoutOrder = 1, RichText = o.RichText == true})
	function self:Set(t) self:SetTitle(t) end
	function self:Get() return self.Opts.Title end
	return self:_finish()
end)
Register("Paragraph", function(sec, o)
	local self = NewRow(sec, "Paragraph", o, 0, true)
	self.TitleLabel = Label(self.Inner, o.Title or "", 13, "Text", "Bold", {Size = UDim2.new(1, 0, 0, 18), LayoutOrder = 1})
	self.DescLabel = Label(self.Inner, o.Description or o.Content or "", 12, "SubText", "Regular", {AutomaticSize = AY, Size = UDim2.new(1, 0, 0, 0), TextWrapped = true, RichText = true, TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = 2})
	if o.Link then
		local mb = MakeButton(self.Inner, {Text = o.Link.Text or "Copiar enlace", Variant = "ghost", Size = UDim2.new(1, 0, 0, 24), Callback = function()
			Compat.Clip(o.Link.Url)
			Lib:Toast("Enlace copiado")
		end})
		mb.Button.LayoutOrder = 3
	end
	function self:Set(t) self:SetDescription(t) end
	return self:_finish()
end)
Register("Divider", function(sec, o)
	o = o or {}
	local self = NewRow(sec, "Divider", o, 0, true)
	local line = Create("Frame", {Size = UDim2.new(1, 0, 0, 1), LayoutOrder = 1, Parent = self.Inner})
	Bind(line, {BackgroundColor3 = "Stroke"})
	return self:_finish()
end)
Register("Spacer", function(sec, o)
	o = o or {}
	local self = NewRow(sec, "Spacer", o, 0, true)
	Create("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, o.Height or 6), LayoutOrder = 1, Parent = self.Inner})
	return self:_finish()
end)

-- ===== Button =====
Register("Button", function(sec, o)
	o = o or {}
	local self = NewRow(sec, "Button", o, 0, true)
	local mb = MakeButton(self.Inner, {Text = o.Title, Variant = o.Variant or "secondary", Icon = o.Icon, Size = UDim2.new(1, 0, 0, 30)})
	mb.Button.LayoutOrder = 1
	self.TitleLabel = mb.Label
	if o.Description and o.Description ~= "" then
		self.DescLabel = Label(self.Inner, o.Description, 11, "SubText", "Regular", {AutomaticSize = AY, Size = UDim2.new(1, 0, 0, 0), TextWrapped = true, LayoutOrder = 2})
	end
	function self:SetLoading(b)
		self._loading = b
		mb.SetLoading(b)
		return self
	end
	local function fire()
		if self.Locked or self.Disabled or self._busy then return end
		self._busy = true
		if o.AutoLoading then mb.SetLoading(true) end
		Safe(o.Callback)
		self.Changed:Fire()
		if o.AutoLoading then mb.SetLoading(false) end
		if o.Cooldown and o.Cooldown > 0 then
			task.spawn(function()
				local t = o.Cooldown
				while t > 0 and mb.Button.Parent do
					mb.SetText(("%s (%.1f)"):format(o.Title or "", t))
					task.wait(0.1)
					t = t - 0.1
				end
				mb.SetText(o.Title or "")
				self._busy = false
			end)
		else
			self._busy = false
		end
	end
	function self:Click()
		fire()
		return self
	end
	self.Maid:Give(mb.Button.MouseButton1Click:Connect(fire))
	return self:_finish()
end)

-- ===== Toggle (switch / checkbox) con ajustes y keybind =====
Register("Toggle", function(sec, o)
	o = o or {}
	local self = NewRow(sec, "Toggle", o, o.Style == "Checkbox" and 24 or 42)
	local sw = MakeSwitch(self.Control, o.Style)
	sw.Frame.LayoutOrder = 2
	self.Default = o.Default == true
	local function render(instant) sw.Render(self.Value == true, instant) end
	function self:Set(v, silent)
		v = v and true or false
		if self._init and v == self.Value then return self end
		self._init = true
		self:_commit(v, silent)
		render()
		return self
	end
	self.Maid:Give(sw.Button.MouseButton1Click:Connect(function()
		if not self.Locked and not self.Disabled then self:Set(not self.Value) end
	end))
	self.Maid:Give(Lib.ThemeChanged:Connect(function() render(true) end))
	function self:AddSettings(so)
		so = so or {}
		if not self._settings then
			local gear = Create("TextButton", {Name = "Gear", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromOffset(22, 22), LayoutOrder = 3, Parent = self.Control})
			local gi = Ico(gear, "settings", "*", 15, "SubText")
			gi.AnchorPoint, gi.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
			local P = self.Maid:Give(NewPopup(gear, so.Width or 240, 0, {Align = "Right", AutoY = true}))
			List(P.Frame, "Vertical", 2)
			Pad(P.Frame, 8, 10, 8, 10)
			self._settings = NewContainer(self.Window, P.Frame, self.Tab)
			self.Maid:Give(gear.MouseButton1Click:Connect(function() P:Toggle() end))
			self:_setCtrlW(self.ctrlW + 28)
		end
		return self._settings
	end
	if o.Keybind then
		local kb = (typeof(o.Keybind) == "EnumItem") and {Default = o.Keybind} or o.Keybind
		kb.Modes = {"Toggle", "Hold", "Always"}
		local core = KeybindCore(self.Control, kb, self.Maid)
		core.Chip.LayoutOrder = 1
		self.Keybind = core
		self:_setCtrlW(self.ctrlW + 56)
		core.Signal:Connect(function(ev, v)
			if self.Locked or self.Disabled then return end
			if ev == "toggle" then self:Set(not self.Value)
			elseif ev == "hold" then self:Set(v)
			elseif ev == "mode" and v == "Always" then self:Set(true) end
		end)
		if self.Flag then
			PseudoOption(self.Flag .. "_Bind", function() return {Key = core.Key, Mode = core.Mode} end, function(v)
				if type(v) == "table" then core:Set(v.Key, v.Mode) end
			end)
		end
	end
	self:Set(self.Default, true)
	render(true)
	return self:_finish()
end)
Register("Checkbox", function(sec, o)
	o = o or {}
	o.Style = "Checkbox"
	return Components.Toggle(sec, o)
end)

-- ===== Slider (simple y rango doble) =====
Register("Slider", function(sec, o)
	o = o or {}
	local min, max, step = o.Min or 0, o.Max or 100, o.Step or 1
	local range = o.Range == true or type(o.Default) == "table"
	local dec = o.Decimals or Decimals(step)
	local self = NewRow(sec, "Slider", o, range and 100 or 60)
	local function fmt(v) return string.format("%." .. dec .. "f", v) end
	local function show(v)
		if o.Format then return tostring(o.Format(v)) end
		return (o.Prefix or "") .. fmt(v) .. (o.Suffix or "")
	end
	local vbox = Create("TextBox", {Name = "Value", Size = UDim2.fromOffset(range and 96 or 56, 22), LayoutOrder = 1, Font = F("Regular"), TextSize = 12, ClearTextOnFocus = false, Text = "", Parent = self.Control})
	Bind(vbox, {BackgroundColor3 = "Element", TextColor3 = "Text"})
	Corner(vbox, R.Small)
	Stroke(vbox, "Stroke")
	local bar = Create("Frame", {Name = "Bar", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), LayoutOrder = 2, Parent = self.Inner})
	local track = Create("Frame", {AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(1, 0, 0, 6), Parent = bar})
	Bind(track, {BackgroundColor3 = "Element"})
	Corner(track, R.Full)
	local fill = Create("Frame", {BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.fromScale(0, 1), Parent = track})
	Corner(fill, {R.Full, 0, R.Full, 0})
	AccentGradient(fill)
	for _, m in ipairs(o.Marks or {}) do
		local t = Create("Frame", {AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new((m - min) / math.max(max - min, 1e-9), 0, 1, 2), Size = UDim2.fromOffset(2, 4), Parent = track})
		Bind(t, {BackgroundColor3 = "Muted"})
	end
	local function knob()
		local k = Create("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(14, 14), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 2, Parent = track})
		Corner(k, R.Full)
		Stroke(k, "Accent", 2)
		return k
	end
	local k1, k2 = knob(), range and knob() or nil
	local function rel(v) return (max - min) == 0 and 0 or math.clamp((v - min) / (max - min), 0, 1) end
	local function render()
		if range then
			local a, b = rel(self.Value[1]), rel(self.Value[2])
			fill.Position, fill.Size = UDim2.fromScale(a, 0), UDim2.fromScale(b - a, 1)
			k1.Position, k2.Position = UDim2.fromScale(a, 0.5), UDim2.fromScale(b, 0.5)
			vbox.Text = show(self.Value[1]) .. " - " .. show(self.Value[2])
		else
			local a = rel(self.Value)
			fill.Size = UDim2.fromScale(a, 1)
			k1.Position = UDim2.fromScale(a, 0.5)
			vbox.Text = show(self.Value)
		end
	end
	local function clampv(v) return math.clamp(Round(tonumber(v) or min, step), min, max) end
	function self:Set(v, silent)
		if range then
			if type(v) ~= "table" then v = {min, max} end
			local a, b = clampv(v[1] or min), clampv(v[2] or max)
			if a > b then a, b = b, a end
			if self._init and self.Value[1] == a and self.Value[2] == b then
				render()
				return self
			end
			v = {a, b}
		else
			v = clampv(v)
			if self._init and v == self.Value then
				render()
				return self
			end
		end
		self._init = true
		self:_commit(v, silent)
		render()
		return self
	end
	local picked
	DragArea(bar, self.Maid, function(x)
		if self.Locked or self.Disabled then return end
		local v = min + x * (max - min)
		if range then
			picked = picked or ((math.abs(x - rel(self.Value[1])) <= math.abs(x - rel(self.Value[2]))) and 1 or 2)
			local nv = {self.Value[1], self.Value[2]}
			nv[picked] = clampv(v)
			if picked == 1 then nv[1] = math.min(nv[1], nv[2]) else nv[2] = math.max(nv[2], nv[1]) end
			self:Set(nv)
		else
			self:Set(v)
		end
	end, nil, function() picked = nil end)
	self.Maid:Give(vbox.FocusLost:Connect(function()
		if self.Locked then return render() end
		if range then
			local nums = {}
			for n in vbox.Text:gmatch("%-?%d+%.?%d*") do table.insert(nums, tonumber(n)) end
			if #nums >= 2 then self:Set({nums[1], nums[2]}) else render() end
		else
			local n = tonumber((vbox.Text:gsub("[^%d%.%-]", "")))
			if n then self:Set(n) else render() end
		end
	end))
	self.Default = o.Default or (range and {min, max} or min)
	self:Set(self.Default, true)
	return self:_finish()
end)

-- ===== Stepper (+/-) =====
Register("Stepper", function(sec, o)
	o = o or {}
	local min, max, step = o.Min or 0, o.Max or 100, o.Step or 1
	local self = NewRow(sec, "Stepper", o, 100)
	local function mk(text, order)
		local b = Create("TextButton", {Text = text, AutoButtonColor = false, Size = UDim2.fromOffset(24, 24), LayoutOrder = order, Font = F("Bold"), TextSize = 14, Parent = self.Control})
		Bind(b, {BackgroundColor3 = "Element", TextColor3 = "Text"})
		Corner(b, R.Small)
		Stroke(b, "Stroke")
		return b
	end
	local minus = mk("-", 1)
	local val = Label(self.Control, "", 12, "Text", "Regular", {Size = UDim2.fromOffset(34, 24), TextXAlignment = Enum.TextXAlignment.Center, LayoutOrder = 2})
	local plus = mk("+", 3)
	local dec = o.Decimals or Decimals(step)
	function self:Set(v, silent)
		v = math.clamp(Round(tonumber(v) or min, step), min, max)
		self:_commit(v, silent)
		val.Text = string.format("%." .. dec .. "f", v)
		return self
	end
	self.Maid:Give(minus.MouseButton1Click:Connect(function() if not self.Locked then self:Set(self.Value - step) end end))
	self.Maid:Give(plus.MouseButton1Click:Connect(function() if not self.Locked then self:Set(self.Value + step) end end))
	self.Default = o.Default or min
	self:Set(self.Default, true)
	return self:_finish()
end)

-- ===== Dropdown (simple, multiple, busqueda, dinamico) =====
local function normOptions(list)
	local out = {}
	for _, v in ipairs(list or {}) do
		if type(v) == "table" then
			table.insert(out, {Name = v.Name or v.Text or tostring(v.Value), Value = (v.Value ~= nil) and v.Value or v.Name, Icon = v.Icon, Group = v.Group})
		else
			table.insert(out, {Name = tostring(v), Value = v})
		end
	end
	return out
end
Register("Dropdown", function(sec, o)
	o = o or {}
	local multi = o.Multi == true
	local width = o.Width or 130
	local self = NewRow(sec, "Dropdown", o, width)
	local btn = Create("TextButton", {Name = "Dropdown", Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(width, 24), LayoutOrder = 1, Parent = self.Control})
	Bind(btn, {BackgroundColor3 = "Element"})
	Corner(btn, R.Small)
	Stroke(btn, "Stroke")
	local txt = Label(btn, "", 12, "Text", "Regular", {Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -26, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd})
	local chev = Ico(btn, "chevron-down", "v", 12, "SubText")
	chev.AnchorPoint, chev.Position = Vector2.new(1, 0.5), UDim2.new(1, -6, 0.5, 0)
	self.Options, self._sel = {}, {}
	self.Value = multi and {} or nil
	self.Default = o.Default
	local filter = ""
	local P = self.Maid:Give(NewPopup(btn, math.max(width, 170), 120, {Align = "Right", OnClose = function() chev.Rotation = 0 end, OnOpen = function() chev.Rotation = 180 end}))
	local pf = P.Frame
	List(pf, "Vertical", 4)
	Pad(pf, 6, 6, 6, 6)
	local search = Create("TextBox", {Text = "", PlaceholderText = "Buscar...", ClearTextOnFocus = false, Size = UDim2.new(1, 0, 0, 26), Font = F("Regular"), TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 1, Visible = false, Parent = pf})
	Bind(search, {BackgroundColor3 = "Element", TextColor3 = "Text", PlaceholderColor3 = "Muted"})
	Corner(search, R.Small)
	Pad(search, 0, 8, 0, 8)
	local actions = Create("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 24), LayoutOrder = 2, Visible = multi, Parent = pf})
	List(actions, "Horizontal", 4)
	local scroll = Create("ScrollingFrame", {BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 100), CanvasSize = UDim2.new(), AutomaticCanvasSize = AY, ScrollBarThickness = 3, LayoutOrder = 3, Parent = pf})
	Bind(scroll, {ScrollBarImageColor3 = "Stroke"})
	List(scroll, "Vertical", 2)
	local function selList()
		local l = {}
		for _, op in ipairs(self.Options) do
			if self._sel[op.Value] then table.insert(l, op.Value) end
		end
		return l
	end
	local function updateText()
		local t
		if multi then
			local ns = {}
			for _, op in ipairs(self.Options) do
				if self._sel[op.Value] then table.insert(ns, tostring(op.Name)) end
			end
			t = (#ns == 0) and (o.Placeholder or "None") or ((#ns <= 2) and table.concat(ns, ", ") or (#ns .. " selected"))
		else
			local name
			for _, op in ipairs(self.Options) do
				if op.Value == self.Value then name = op.Name end
			end
			t = name or (self.Value ~= nil and tostring(self.Value)) or (o.Placeholder or "Select...")
		end
		txt.Text = T(t)
	end
	local rebuild
	function self:Set(v, silent)
		if multi then
			local sel, list = {}, {}
			if type(v) == "table" then
				for _, x in ipairs(v) do sel[x] = true end
			elseif v ~= nil then
				sel[v] = true
			end
			if #self.Options == 0 and type(v) == "table" then
				for _, x in ipairs(v) do table.insert(list, x) end
			else
				for _, op in ipairs(self.Options) do
					if sel[op.Value] then table.insert(list, op.Value) end
				end
			end
			if o.MaxSelect then
				while #list > o.MaxSelect do table.remove(list) end
			end
			self._sel = {}
			for _, x in ipairs(list) do self._sel[x] = true end
			self:_commit(list, silent)
		else
			self:_commit(v, silent)
		end
		updateText()
		if rebuild then rebuild() end
		return self
	end
	function rebuild()
		for _, c in ipairs(scroll:GetChildren()) do
			if c:IsA("GuiObject") then c:Destroy() end
		end
		local q, lastG, rows, groups = filter:lower(), nil, 0, 0
		for i, op in ipairs(self.Options) do
			if q == "" or tostring(op.Name):lower():find(q, 1, true) then
				if op.Group and op.Group ~= lastG then
					lastG = op.Group
					groups = groups + 1
					Label(scroll, string.upper(op.Group), 10, "Muted", "Bold", {Size = UDim2.new(1, 0, 0, 18), LayoutOrder = i * 2 - 1})
				end
				rows = rows + 1
				local ob = Create("TextButton", {Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 26), LayoutOrder = i * 2, Parent = scroll})
				Bind(ob, {BackgroundColor3 = "Element"})
				Corner(ob, R.Small)
				local selected = multi and self._sel[op.Value] or (not multi and self.Value == op.Value)
				if op.Icon then
					local im = Create("ImageLabel", {BackgroundTransparency = 1, Size = UDim2.fromOffset(14, 14), Position = UDim2.fromOffset(8, 6), Parent = ob})
					Icons:Apply(im, op.Icon, "SubText")
				end
				Label(ob, tostring(op.Name), 12, selected and "Accent" or "Text", "Regular", {Position = UDim2.fromOffset(op.Icon and 28 or 8, 0), Size = UDim2.new(1, op.Icon and -50 or -30, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd})
				if selected then
					local ck = Ico(ob, "check", "v", 12, "Accent")
					ck.AnchorPoint, ck.Position = Vector2.new(1, 0.5), UDim2.new(1, -8, 0.5, 0)
				end
				ob.MouseEnter:Connect(function() Tween(ob, {BackgroundTransparency = 0}, 0.1) end)
				ob.MouseLeave:Connect(function() Tween(ob, {BackgroundTransparency = 1}, 0.1) end)
				ob.MouseButton1Click:Connect(function()
					if multi then
						local cur, new, had = selList(), {}, false
						for _, x in ipairs(cur) do
							if x == op.Value then had = true else table.insert(new, x) end
						end
						if not had then table.insert(new, op.Value) end
						self:Set(new)
					else
						self:Set(op.Value)
						P:Close()
					end
				end)
			end
		end
		local h = math.max(math.min(rows * 28 + groups * 20, 200), 28)
		scroll.Size = UDim2.new(1, 0, 0, h)
		P:SetSize(math.max(width, 170), 12 + h + (search.Visible and 30 or 0) + (multi and 28 or 0))
	end
	local function apply(list)
		self.Options = normOptions(list)
		if multi then
			self:Set(self.Value, true)
		else
			local found = false
			for _, op in ipairs(self.Options) do
				if op.Value == self.Value then found = true end
			end
			if not found and self.Value ~= nil and not o.AllowCustom then self:Set(nil, true) end
		end
		updateText()
		rebuild()
	end
	function self:Refresh(src, sync)
		if type(src) == "function" then
			local function run()
				local ok, list = pcall(src)
				if ok then apply(list) else Log("Error", "Dropdown:Refresh " .. tostring(list)) end
			end
			if sync then run() else
				txt.Text = "Loading..."
				task.spawn(run)
			end
		else
			apply(src)
		end
		return self
	end
	function self:SelectAll()
		if multi then
			local l = {}
			for _, op in ipairs(self.Options) do table.insert(l, op.Value) end
			self:Set(l)
		end
		return self
	end
	function self:ClearAll()
		self:Set(multi and {} or nil)
		return self
	end
	MakeButton(actions, {Text = "Todo", Size = UDim2.new(0.5, -2, 1, 0), Callback = function() self:SelectAll() end})
	MakeButton(actions, {Text = "Ninguno", Size = UDim2.new(0.5, -2, 1, 0), Callback = function() self:ClearAll() end})
	self.Maid:Give(search:GetPropertyChangedSignal("Text"):Connect(function()
		filter = search.Text
		rebuild()
	end))
	self.Maid:Give(btn.MouseButton1Click:Connect(function()
		if self.Locked or self.Disabled then return end
		search.Visible = (o.Search == true) or (o.Search ~= false and #self.Options > 7)
		search.Text, filter = "", ""
		rebuild()
		P:Toggle()
	end))
	if type(o.Options) == "function" then
		self:Refresh(o.Options, not o.Async)
	else
		self.Options = normOptions(o.Options)
	end
	self:Set(self.Default ~= nil and self.Default or (multi and {} or nil), true)
	return self:_finish()
end)
Register("PlayerDropdown", function(sec, o)
	o = o or {}
	local function getList()
		local t = {}
		for _, p in ipairs(Players:GetPlayers()) do
			if o.IncludeSelf or p ~= LocalPlayer then
				table.insert(t, {Name = (p.DisplayName == p.Name) and p.Name or (p.DisplayName .. " (@" .. p.Name .. ")"), Value = p.Name})
			end
		end
		table.sort(t, function(a, b) return a.Name:lower() < b.Name:lower() end)
		return t
	end
	o.Options = getList
	local dd = Components.Dropdown(sec, o)
	dd.Maid:Give(Players.PlayerAdded:Connect(function() dd:Refresh(getList, true) end))
	dd.Maid:Give(Players.PlayerRemoving:Connect(function() task.delay(0.2, function() dd:Refresh(getList, true) end) end))
	function dd:GetPlayer()
		local v = self.Value
		if type(v) == "table" then v = v[1] end
		return v and Players:FindFirstChild(v)
	end
	return dd
end)

-- ===== Input / TextBox =====
Register("Input", function(sec, o)
	o = o or {}
	local multiline = o.Multiline == true
	local stacked = multiline or o.Wide == true
	local self = NewRow(sec, "Input", o, stacked and 0 or (o.Width or 140))
	local host = stacked and self.Inner or self.Control
	local box = Create("TextBox", {
		Name = "Input", Text = "", PlaceholderText = o.Placeholder or "", ClearTextOnFocus = false, MultiLine = multiline, TextWrapped = multiline,
		Size = stacked and UDim2.new(1, 0, 0, multiline and (o.Height or 80) or 26) or UDim2.fromOffset(o.Width or 140, 24),
		Font = F("Regular"), TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = multiline and Enum.TextYAlignment.Top or Enum.TextYAlignment.Center,
		LayoutOrder = 2, Parent = host,
	})
	Bind(box, {BackgroundColor3 = "Element", TextColor3 = "Text", PlaceholderColor3 = "Muted"})
	Corner(box, R.Small)
	local st = Stroke(box, "Stroke")
	Pad(box, multiline and 6 or 0, 8, 0, 8)
	local mask
	if o.Password then
		box.TextTransparency = 1
		mask = Label(box, "", 12, "Text", "Regular", {Size = UDim2.fromScale(1, 1)})
		box:GetPropertyChangedSignal("Text"):Connect(function() mask.Text = string.rep("*", #box.Text) end)
	end
	local function valid(t)
		if o.Numeric and tonumber(t) == nil then return false end
		if o.Pattern and not t:match(o.Pattern) then return false end
		if o.Validate then
			local ok, r = pcall(o.Validate, t)
			if not (ok and r) then return false end
		end
		return true
	end
	function self:Set(v, silent)
		v = tostring(v or "")
		if o.MaxLength then v = v:sub(1, o.MaxLength) end
		box.Text = v
		self:_commit(v, silent)
		return self
	end
	function self:Focus()
		box:CaptureFocus()
		return self
	end
	self.Maid:Give(box:GetPropertyChangedSignal("Text"):Connect(function()
		if o.Numeric then
			local c = box.Text:gsub("[^%d%.%-]", "")
			if c ~= box.Text then box.Text = c end
		end
		if o.MaxLength and #box.Text > o.MaxLength then box.Text = box.Text:sub(1, o.MaxLength) end
		if o.Live and valid(box.Text) then self:_commit(box.Text) end
	end))
	self.Maid:Give(box.Focused:Connect(function() Tween(st, {Color = Theme.Current.Accent}, 0.15) end))
	self.Maid:Give(box.FocusLost:Connect(function(enter)
		Tween(st, {Color = Theme.Current.Stroke}, 0.15)
		if self.Locked then
			box.Text = self.Value or ""
			return
		end
		if valid(box.Text) then
			if box.Text ~= self.Value then self:_commit(box.Text) end
			if enter then Safe(o.OnEnter, box.Text) end
		else
			Tween(st, {Color = Theme.Current.Danger}, 0.1)
			task.delay(0.5, function() Tween(st, {Color = Theme.Current.Stroke}, 0.3) end)
			box.Text = self.Value or ""
		end
	end))
	self.Box = box
	self.Default = o.Default or ""
	self:Set(self.Default, true)
	return self:_finish()
end)

-- ===== Keybind =====
Register("Keybind", function(sec, o)
	o = o or {}
	local self = NewRow(sec, "Keybind", o, 70)
	local core = KeybindCore(self.Control, {Default = o.Default, Mode = o.Mode, Modes = o.Modes, Hidden = o.Hidden}, self.Maid)
	self.Core, self.Default = core, o.Default
	self.Value = {Key = core.Key, Mode = core.Mode}
	core.Signal:Connect(function(ev, v)
		if ev == "changed" or ev == "mode" then
			self:_commit({Key = core.Key, Mode = core.Mode}, true)
			if self.Flag then Lib.FlagChanged:Fire(self.Flag, self.Value) end
			self.Changed:Fire(self.Value)
			if ev == "mode" and v == "Always" then Safe(o.Callback, true) end
			return
		end
		if self.Locked or self.Disabled then return end
		if ev == "toggle" then
			core.State = not core.State
			Safe(o.Callback, core.State)
		elseif ev == "hold" then
			core.State = v
			Safe(o.Callback, v)
		elseif ev == "press" then
			Safe(o.Callback)
		end
	end)
	function self:Set(v)
		if typeof(v) == "EnumItem" then core:Set(v)
		elseif type(v) == "table" then core:Set(v.Key, v.Mode) end
		return self
	end
	function self:Get() return core.Key end
	function self:GetState() return core.State end
	function self:Reset()
		core:Set(self.Default)
		return self
	end
	return self:_finish()
end)

-- ===== ColorPicker (HSV, hex, alpha, rainbow, paletas) =====
Register("ColorPicker", function(sec, o)
	o = o or {}
	local self = NewRow(sec, "ColorPicker", o, 38)
	local h, s, v = (o.Default or Color3.fromRGB(139, 92, 246)):ToHSV()
	local alphaOn = o.Alpha ~= nil
	self.Alpha, self.Rainbow = o.Alpha or 0, false
	local sw = Create("TextButton", {Name = "Swatch", Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(30, 18), LayoutOrder = 1, Parent = self.Control})
	Corner(sw, 5)
	Stroke(sw, "Stroke")
	local P = self.Maid:Give(NewPopup(sw, 214, 0, {Align = "Right", AutoY = true}))
	local pf = P.Frame
	List(pf, "Vertical", 8)
	Pad(pf, 10, 10, 10, 10)
	local kp = ColorSequenceKeypoint.new
	local sv = Create("Frame", {Size = UDim2.new(1, 0, 0, 110), LayoutOrder = 1, Parent = pf})
	Corner(sv, R.Small)
	local white = Create("Frame", {Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), Parent = sv})
	Corner(white, R.Small)
	Create("UIGradient", {Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1)}), Parent = white})
	local black = Create("Frame", {Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), Parent = sv})
	Corner(black, R.Small)
	Create("UIGradient", {Rotation = 90, Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0)}), Parent = black})
	local cur = Create("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(12, 12), BackgroundTransparency = 1, Parent = sv})
	Corner(cur, R.Full)
	Create("UIStroke", {Color = Color3.new(1, 1, 1), Thickness = 2, Parent = cur})
	local function slider(order)
		local f = Create("Frame", {Size = UDim2.new(1, 0, 0, 12), BackgroundColor3 = Color3.new(1, 1, 1), LayoutOrder = order, Parent = pf})
		Corner(f, R.Full)
		local k = Create("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(14, 14), BackgroundColor3 = Color3.new(1, 1, 1), Position = UDim2.fromScale(0, 0.5), Parent = f})
		Corner(k, R.Full)
		Create("UIStroke", {Color = Color3.new(0, 0, 0), Transparency = 0.5, Thickness = 1, Parent = k})
		return f, k
	end
	local hue, hk = slider(2)
	Create("UIGradient", {Color = ColorSequence.new({kp(0, Color3.fromHSV(0, 1, 1)), kp(1 / 6, Color3.fromHSV(1 / 6, 1, 1)), kp(2 / 6, Color3.fromHSV(2 / 6, 1, 1)), kp(3 / 6, Color3.fromHSV(3 / 6, 1, 1)), kp(4 / 6, Color3.fromHSV(4 / 6, 1, 1)), kp(5 / 6, Color3.fromHSV(5 / 6, 1, 1)), kp(1, Color3.fromHSV(1, 1, 1))}), Parent = hue})
	local alpha, ak, agrad
	if alphaOn then
		alpha, ak = slider(3)
		agrad = Create("UIGradient", {Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 0.9)}), Parent = alpha})
	end
	local row = Create("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 24), LayoutOrder = 4, Parent = pf})
	List(row, "Horizontal", 8, Enum.HorizontalAlignment.Left, VCenter)
	local hexBox = Create("TextBox", {Text = "", ClearTextOnFocus = false, Size = UDim2.fromOffset(80, 24), Font = F("Regular"), TextSize = 12, LayoutOrder = 1, Parent = row})
	Bind(hexBox, {BackgroundColor3 = "Element", TextColor3 = "Text"})
	Corner(hexBox, R.Small)
	Stroke(hexBox, "Stroke")
	Label(row, "Rainbow", 12, "SubText", "Regular", {Size = UDim2.fromOffset(52, 24), LayoutOrder = 2})
	local rsw = MakeSwitch(row)
	rsw.Frame.LayoutOrder = 3
	local presets = Create("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = AY, LayoutOrder = 5, Parent = pf})
	Create("UIGridLayout", {CellSize = UDim2.fromOffset(18, 18), CellPadding = UDim2.fromOffset(5, 5), SortOrder = Enum.SortOrder.LayoutOrder, Parent = presets})
	local function apply(fire)
		local c = Color3.fromHSV(h, s, v)
		sv.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
		cur.Position = UDim2.fromScale(s, 1 - v)
		hk.Position = UDim2.fromScale(h, 0.5)
		sw.BackgroundColor3 = c
		if alphaOn then
			alpha.BackgroundColor3 = c
			ak.Position = UDim2.fromScale(self.Alpha, 0.5)
		end
		if not hexBox:IsFocused() then hexBox.Text = "#" .. c:ToHex():upper() end
		self:_commit(c, not fire)
	end
	local rconn, acc = nil, 0
	local function setRainbow(on)
		self.Rainbow = on
		rsw.Render(on, false)
		if rconn then
			rconn:Disconnect()
			rconn = nil
		end
		if on then
			rconn = RunService.RenderStepped:Connect(function(dt)
				h = (h + dt * (o.RainbowSpeed or 0.2)) % 1
				acc = acc + dt
				apply(false)
				if acc > 0.08 then
					acc = 0
					Safe(o.Callback, self.Value)
					self.Changed:Fire(self.Value)
				end
			end)
		end
	end
	self.Maid:Give(function() if rconn then rconn:Disconnect() end end)
	local function drawPresets()
		for _, c in ipairs(presets:GetChildren()) do
			if c:IsA("GuiObject") then c:Destroy() end
		end
		local all = {}
		for _, c in ipairs(o.Presets or {}) do table.insert(all, c) end
		for _, c in ipairs(Lib.Palette) do table.insert(all, c) end
		for i, c in ipairs(all) do
			local b = Create("TextButton", {Text = "", AutoButtonColor = false, BackgroundColor3 = c, LayoutOrder = i, Parent = presets})
			Corner(b, 4)
			b.MouseButton1Click:Connect(function() self:Set(c) end)
		end
		local add = Create("TextButton", {Text = "+", Font = F("Bold"), TextSize = 14, AutoButtonColor = false, LayoutOrder = 999, Parent = presets})
		Bind(add, {BackgroundColor3 = "Element", TextColor3 = "SubText"})
		Corner(add, 4)
		add.MouseButton1Click:Connect(function()
			table.insert(Lib.Palette, self.Value)
			drawPresets()
		end)
	end
	drawPresets()
	DragArea(sv, self.Maid, function(x, y)
		if self.Locked then return end
		s, v = x, 1 - y
		apply(true)
	end)
	DragArea(hue, self.Maid, function(x)
		if self.Locked then return end
		h = math.min(x, 0.999)
		apply(true)
	end)
	if alphaOn then
		DragArea(alpha, self.Maid, function(x)
			if self.Locked then return end
			self.Alpha = x
			apply(true)
		end)
	end
	self.Maid:Give(hexBox.FocusLost:Connect(function()
		local ok, c = pcall(Color3.fromHex, hexBox.Text)
		if ok and c then self:Set(c) else apply(false) end
	end))
	self.Maid:Give(rsw.Button.MouseButton1Click:Connect(function() setRainbow(not self.Rainbow) end))
	self.Maid:Give(sw.MouseButton1Click:Connect(function()
		if not (self.Locked or self.Disabled) then P:Toggle() end
	end))
	function self:Set(c, silent)
		if typeof(c) == "Color3" then
			h, s, v = c:ToHSV()
			apply(not silent)
		end
		return self
	end
	function self:GetAlpha() return self.Alpha end
	function self:SetRainbow(b)
		setRainbow(b)
		return self
	end
	function self:Serialize() return {c = self.Value:ToHex(), a = self.Alpha, r = self.Rainbow} end
	function self:Deserialize(d)
		if type(d) ~= "table" then return end
		if d.c then self:Set(H(d.c)) end
		if d.a then self.Alpha = d.a end
		setRainbow(d.r == true)
	end
	self.Default = o.Default or Color3.fromRGB(139, 92, 246)
	apply(false)
	return self:_finish()
end)

-- ===== ProgressBar =====
Register("ProgressBar", function(sec, o)
	o = o or {}
	local self = NewRow(sec, "ProgressBar", o, 50)
	local pct = Label(self.Control, "0%", 12, "SubText", "Regular", {Size = UDim2.fromOffset(46, 24), TextXAlignment = Enum.TextXAlignment.Right})
	local track = Create("Frame", {Size = UDim2.new(1, 0, 0, 8), LayoutOrder = 2, Parent = self.Inner})
	Bind(track, {BackgroundColor3 = "Element"})
	Corner(track, R.Full)
	local fill = Create("Frame", {BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.fromScale(0, 1), Parent = track})
	Corner(fill, R.Full)
	AccentGradient(fill)
	function self:SetProgress(p, text)
		p = math.clamp(tonumber(p) or 0, 0, 1)
		Tween(fill, {Size = UDim2.fromScale(p, 1)}, 0.25)
		pct.Text = text or (math.floor(p * 100 + 0.5) .. "%")
		self.Value = p
		return self
	end
	self.Set = function(s, v, silent)
		s:SetProgress(v)
		if not silent then s.Changed:Fire(v) end
		return s
	end
	self.Default = o.Default or 0
	self:SetProgress(self.Default)
	return self:_finish()
end)

-- ===== CodeBlock y Console =====
Register("CodeBlock", function(sec, o)
	o = o or {}
	local self = NewRow(sec, "CodeBlock", o, 0, true)
	local box = Create("Frame", {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = AY, LayoutOrder = 1, Parent = self.Inner})
	Bind(box, {BackgroundColor3 = "Background"})
	Corner(box, R.Small)
	Stroke(box, "Stroke")
	Pad(box, 8, 34, 8, 8)
	local code = Create("TextBox", {BackgroundTransparency = 1, Text = o.Code or "", TextEditable = false, ClearTextOnFocus = false, MultiLine = true, TextWrapped = true, Font = Enum.Font.Code, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, AutomaticSize = AY, Size = UDim2.new(1, 0, 0, 16), Parent = box})
	Bind(code, {TextColor3 = "Text"})
	local mb = MakeButton(box, {Text = "Copy", Variant = "ghost", Size = UDim2.fromOffset(46, 22), Callback = function()
		Compat.Clip(code.Text)
		Lib:Toast("Copiado")
	end})
	mb.Button.AnchorPoint, mb.Button.Position = Vector2.new(1, 0), UDim2.new(1, 30, 0, -4)
	function self:Set(t) code.Text = tostring(t) end
	function self:Get() return code.Text end
	self.Value = o.Code or ""
	return self:_finish()
end)
local LevelKey = {Info = "Text", Warn = "Warning", Error = "Danger", Debug = "Muted", Success = "Success"}
Register("Console", function(sec, o)
	o = o or {}
	local self = NewRow(sec, "Console", o, 0, true)
	local sf = Create("ScrollingFrame", {Size = UDim2.new(1, 0, 0, o.Height or 120), CanvasSize = UDim2.new(), AutomaticCanvasSize = AY, ScrollBarThickness = 3, BorderSizePixel = 0, LayoutOrder = 1, Parent = self.Inner})
	Bind(sf, {BackgroundColor3 = "Background", ScrollBarImageColor3 = "Stroke"})
	Corner(sf, R.Small)
	Stroke(sf, "Stroke")
	List(sf, "Vertical", 1)
	Pad(sf, 6, 6, 6, 8)
	local count = 0
	function self:Log(text, level)
		count = count + 1
		Label(sf, ("[%s] %s"):format(os.date("%H:%M:%S"), tostring(text)), 11, LevelKey[level or "Info"] or "Text", "Regular", {Font = Enum.Font.Code, AutomaticSize = AY, Size = UDim2.new(1, 0, 0, 14), TextWrapped = true, LayoutOrder = count})
		local kids = sf:GetChildren()
		local n = 0
		for _, c in ipairs(kids) do
			if c:IsA("TextLabel") then n = n + 1 end
		end
		if n > (o.MaxLines or 120) then
			for _, c in ipairs(kids) do
				if c:IsA("TextLabel") then
					c:Destroy()
					break
				end
			end
		end
		task.defer(function() sf.CanvasPosition = Vector2.new(0, 1e6) end)
		return self
	end
	function self:Clear()
		for _, c in ipairs(sf:GetChildren()) do
			if c:IsA("TextLabel") then c:Destroy() end
		end
	end
	function self:AttachLogs()
		self.Maid:Give(Lib.LogAdded:Connect(function(l) self:Log(l.Text, l.Level) end))
		return self
	end
	self.Value = ""
	return self:_finish()
end)

-- ===== Clases: Section / Tab / Window =====
Section.__index = Section
setmetatable(Section, {__index = Container})
Tab.__index = Tab
Window.__index = Window

function Window:_regPanel(frame)
	table.insert(self._panels, {frame = frame, base = frame.BackgroundTransparency})
	if self.Transparency and self.Transparency > 0 then frame.BackgroundTransparency = math.clamp(frame.BackgroundTransparency + self.Transparency, 0, 1) end
end

-- ===== Section =====
function Tab:AddSection(o)
	if type(o) == "string" then o = {Title = o} end
	o = o or {}
	local win = self.Window
	local side = o.Side
	if not side then
		if self.Columns == 1 then side = "Left" else side = (#self.Sections % 2 == 0) and "Left" or "Right" end
	end
	local parent = (side == "Full" and self.Full) or (side == "Right" and self.Right) or self.Left
	local sec = setmetatable({Window = win, Tab = self, Opts = o, Maid = Maid.new(), Collapsed = false, _n = 0, Locked = false, Kind = "Section"}, Section)
	table.insert(self.Sections, sec)
	local frame = Create("Frame", {Name = "Section", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = AY, LayoutOrder = #self.Sections, Parent = parent})
	Bind(frame, {BackgroundColor3 = "Panel"})
	Corner(frame, R.Medium)
	Stroke(frame, "Stroke", 1, 0.3)
	win:_regPanel(frame)
	local body = Create("Frame", {Name = "Body", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = AY, Parent = frame})
	List(body, "Vertical", 0)
	sec.Frame = frame
	local content = Create("Frame", {Name = "Content", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = AY, LayoutOrder = 2, Parent = body})
	List(content, "Vertical", 2)
	Pad(content, o.NoHeader and 8 or 4, 12, 8, 12)
	sec.Content = content
	if not o.NoHeader then
		local header = Create("TextButton", {Name = "Header", Text = "", AutoButtonColor = false, BackgroundTransparency = 0.55, Size = UDim2.new(1, 0, 0, o.Description and 48 or 38), LayoutOrder = 1, Parent = body})
		Bind(header, {BackgroundColor3 = "Element"})
		local hc = Corner(header, {R.Medium, R.Medium, 0, 0})
		local tx = 12
		if o.Icon then
			local im = Create("ImageLabel", {BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0), Size = UDim2.fromOffset(16, 16), Parent = header})
			if Icons:Apply(im, o.Icon, "Accent") then tx = 34 else im:Destroy() end
		end
		sec.TitleLabel = Label(header, o.Title or "", 13, "Text", "Bold", {Position = UDim2.new(0, tx, 0, o.Description and 8 or 0), Size = UDim2.new(1, -tx - 90, 0, o.Description and 18 or 38), TextTruncate = Enum.TextTruncate.AtEnd})
		if o.Description then Label(header, o.Description, 11, "SubText", "Regular", {Position = UDim2.new(0, tx, 0, 26), Size = UDim2.new(1, -tx - 90, 0, 16), TextTruncate = Enum.TextTruncate.AtEnd}) end
		local chev = Ico(header, "chevron-down", "v", 14, "SubText")
		chev.AnchorPoint, chev.Position = Vector2.new(1, 0.5), UDim2.new(1, -10, 0.5, 0)
		if o.Toggle then
			local tcfg = type(o.Toggle) == "table" and o.Toggle or {}
			local sw = MakeSwitch(header)
			sw.Frame.AnchorPoint, sw.Frame.Position = Vector2.new(1, 0.5), UDim2.new(1, -34, 0.5, 0)
			local ht = {Value = false, Changed = Signal.new(), Opts = tcfg, Flag = tcfg.Flag, Default = tcfg.Default == true}
			function ht:Set(v, silent)
				v = v and true or false
				self.Value = v
				sw.Render(v)
				if self.Flag then Lib.Flags[self.Flag] = v end
				if not silent then
					Safe(tcfg.Callback, v)
					self.Changed:Fire(v)
					if self.Flag then Lib.FlagChanged:Fire(self.Flag, v) end
				end
				return self
			end
			function ht:Get() return self.Value end
			function ht:OnChanged(fn) return self.Changed:Connect(fn) end
			function ht:Serialize() return self.Value end
			function ht:Deserialize(v) self:Set(v) end
			function ht:Reset() return self:Set(self.Default) end
			sw.Button.MouseButton1Click:Connect(function() ht:Set(not ht.Value) end)
			sec.Maid:Give(Lib.ThemeChanged:Connect(function() sw.Render(ht.Value, true) end))
			ht:Set(ht.Default, true)
			if ht.Flag then Lib.Options[ht.Flag] = ht end
			sec.HeaderToggle = ht
		end
		function sec:Collapse()
			self.Collapsed = true
			content.Visible = false
			SetCorner(hc, R.Medium)
			Tween(chev, {Rotation = -90}, 0.15)
			return self
		end
		function sec:Expand()
			self.Collapsed = false
			content.Visible = true
			SetCorner(hc, {R.Medium, R.Medium, 0, 0})
			Tween(chev, {Rotation = 0}, 0.15)
			return self
		end
		if o.Collapsible ~= false then
			header.MouseButton1Click:Connect(function()
				if sec.Collapsed then sec:Expand() else sec:Collapse() end
			end)
		end
		if o.Collapsed then sec:Collapse() end
	else
		function sec:Collapse() return self end
		function sec:Expand() return self end
	end
	function sec:SetTitle(t)
		if self.TitleLabel then Loc(self.TitleLabel, t) end
		return self
	end
	function sec:SetVisible(b)
		frame.Visible = b
		return self
	end
	function sec:_syncOverlay()
		if not self._ov then
			if not self.Locked then return end
			self._ov = Overlay(frame, true, R.Medium)
		end
		self._ov:Set(self.Locked and "lock" or nil, self.LockReason)
	end
	function sec:Lock(reason)
		self.Locked, self.LockReason = true, reason or o.LockReason or "Locked"
		self:_syncOverlay()
		return self
	end
	function sec:Unlock()
		if self.Locked then
			self.Locked = false
			self:_syncOverlay()
		end
		return self
	end
	function sec:IsLocked() return self.Locked end
	function sec:Destroy()
		self.Maid:Clean()
		frame:Destroy()
	end
	if o.Locked then sec:Lock(o.LockReason) end
	if o.LockGroup then JoinGroup(sec, o.LockGroup) end
	if o.LockedUntil then WatchLock(sec, o.LockedUntil) end
	return sec
end

-- ===== Tab =====
function Tab:_default()
	if not self._def then self._def = self:AddSection({NoHeader = true, Side = "Full"}) end
	return self._def
end
function Tab:_setSel(on, instant)
	self.Selected = on
	local t, d = Theme.Current, instant and 0 or 0.15
	Tween(self.Btn, {BackgroundTransparency = on and 0 or 1}, d)
	Tween(self.Ind, {BackgroundTransparency = on and 0 or 1}, d)
	Tween(self.BtnLabel, {TextColor3 = on and t.Text or t.SubText}, d)
	if self.BtnIcon then Tween(self.BtnIcon, {ImageColor3 = on and t.Accent or t.SubText}, d) end
end
function Tab:Select()
	local w = self.Window
	if #self.SubTabs > 0 then
		self.SubList.Visible = not self.SubList.Visible
		if self.Chev then Tween(self.Chev, {Rotation = self.SubList.Visible and 180 or 0}, 0.15) end
		if self.SubList.Visible and not (w.Current and w.Current.Parent == self) then self.SubTabs[1]:Select() end
		return self
	end
	w:_select(self)
	return self
end
function Tab:SetTitle(t)
	self.Title = t
	Loc(self.BtnLabel, t)
	return self
end
function Tab:SetIcon(i)
	if self.BtnIcon then Icons:Apply(self.BtnIcon, i) end
	return self
end
function Tab:SetVisible(b)
	(self.Parent and self.Btn or self.Holder).Visible = b
	if not b then self.PageHolder.Visible = false end
	return self
end
function Tab:SetBadge(text)
	if text == nil or text == "" then
		self.Badge.Visible = false
	else
		self.BadgeLabel.Text = tostring(text)
		self.Badge.Visible = true
	end
	return self
end
function Tab:_syncOverlay()
	if not self._ov then
		if not self.Locked then return end
		self._ov = Overlay(self.PageHolder, true, R.Medium)
	end
	self._ov:Set(self.Locked and "lock" or nil, self.LockReason)
	self.LockIcon.Visible = self.Locked
end
function Tab:Lock(reason)
	self.Locked, self.LockReason = true, reason or self.Opts.LockReason or "Locked"
	self:_syncOverlay()
	return self
end
function Tab:Unlock()
	if self.Locked then
		self.Locked = false
		self:_syncOverlay()
	end
	return self
end
function Tab:IsLocked() return self.Locked end
function Tab:AddSubTab(o) return self.Window:_newTab(o, self) end
function Tab:Destroy()
	self.Maid:Clean()
	self.PageHolder:Destroy()
	if self.Holder then self.Holder:Destroy() else self.Btn:Destroy() end
end

function Window:_groupFor(name)
	if not name then return 0 end
	local g = self._groupIdx[name]
	if g then return g end
	self._groupN = self._groupN + 1
	g = self._groupN
	self._groupIdx[name] = g
	local l = Label(self.TabList, string.upper(name), 10, "Muted", "Bold", {Size = UDim2.new(1, 0, 0, 20), LayoutOrder = g * 1000})
	Pad(l, 0, 0, 0, 8)
	return g
end

function Window:_newTab(o, parentTab)
	if type(o) == "string" then o = {Title = o} end
	o = o or {}
	local sub = parentTab ~= nil
	local tab = setmetatable({
		Window = self, Opts = o, Title = o.Title or "Tab", Sections = {}, SubTabs = {}, Parent = parentTab, Maid = Maid.new(),
		Columns = o.Columns or self.DefaultColumns, Locked = false, Selected = false, Kind = "Tab",
	}, Tab)
	local btnParent, btnOrder
	if sub then
		btnParent, btnOrder = parentTab.SubList, #parentTab.SubTabs + 1
		table.insert(parentTab.SubTabs, tab)
		if parentTab.Chev then parentTab.Chev.Visible = true end
	else
		local g = self:_groupFor(o.Group)
		tab.Holder = Create("Frame", {Name = tab.Title, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = AY, LayoutOrder = g * 1000 + (o.Order or (#self.Tabs + 1)) + 1, Parent = self.TabList})
		List(tab.Holder, "Vertical", 2)
		btnParent, btnOrder = tab.Holder, 1
		table.insert(self.Tabs, tab)
	end
	table.insert(self._allTabs, tab)
	local btn = Create("TextButton", {Name = "TabButton", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, sub and 30 or 36), LayoutOrder = btnOrder, Parent = btnParent})
	Bind(btn, {BackgroundColor3 = "Element"})
	Corner(btn, R.Small)
	local ind = Create("Frame", {Name = "Indicator", BackgroundTransparency = 1, Size = UDim2.fromOffset(3, 16), Position = UDim2.new(0, 0, 0.5, -8), Parent = btn})
	Bind(ind, {BackgroundColor3 = "Accent"})
	Corner(ind, {0, 3, 0, 3})
	local ix = sub and 14 or 12
	local icon = Create("ImageLabel", {BackgroundTransparency = 1, Size = UDim2.fromOffset(16, 16), Position = UDim2.new(0, ix, 0.5, -8), Parent = btn})
	local hasIcon = o.Icon and Icons:Apply(icon, o.Icon)
	local tx = hasIcon and (ix + 24) or (ix + 4)
	if not hasIcon then icon:Destroy() icon = nil end
	local lbl = Label(btn, tab.Title, sub and 12 or 13, "SubText", "Regular", {Position = UDim2.fromOffset(tx, 0), Size = UDim2.new(1, -tx - 34, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd})
	bound[lbl] = nil
	lbl.TextColor3 = Theme.Current.SubText
	if icon then icon.ImageColor3 = Theme.Current.SubText end
	local badge = Create("Frame", {Visible = false, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, sub and -8 or -28, 0.5, 0), Size = UDim2.fromOffset(0, 16), AutomaticSize = AX, Parent = btn})
	Bind(badge, {BackgroundColor3 = "Accent"})
	Corner(badge, R.Full)
	Pad(badge, 0, 6, 0, 6)
	local badgeLabel = Label(badge, "", 10, "OnAccent", "Bold", {AutomaticSize = AX, Size = UDim2.fromOffset(0, 16), TextXAlignment = Enum.TextXAlignment.Center})
	local lockIcon = Ico(btn, "lock", "L", 12, "Muted")
	lockIcon.AnchorPoint, lockIcon.Position, lockIcon.Visible = Vector2.new(1, 0.5), UDim2.new(1, -10, 0.5, 0), false
	tab.Btn, tab.Ind, tab.BtnLabel, tab.BtnIcon, tab.Badge, tab.BadgeLabel, tab.LockIcon = btn, ind, lbl, icon, badge, badgeLabel, lockIcon
	if not sub then
		tab.SubList = Create("Frame", {Name = "SubTabs", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = AY, LayoutOrder = 2, Visible = false, Parent = tab.Holder})
		List(tab.SubList, "Vertical", 2)
		Pad(tab.SubList, 0, 0, 0, 12)
		tab.Chev = Ico(btn, "chevron-down", "v", 12, "Muted")
		tab.Chev.AnchorPoint, tab.Chev.Position, tab.Chev.Visible = Vector2.new(1, 0.5), UDim2.new(1, -10, 0.5, 0), false
	end
	btn.MouseEnter:Connect(function() if not tab.Selected then Tween(btn, {BackgroundTransparency = 0.6}, 0.12) end end)
	btn.MouseLeave:Connect(function() if not tab.Selected then Tween(btn, {BackgroundTransparency = 1}, 0.12) end end)
	btn.MouseButton1Click:Connect(function() tab:Select() end)
	-- pagina con dos columnas
	local ph = Create("Frame", {Name = tab.Title, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false, Parent = self.Pages})
	local page = Create("ScrollingFrame", {Name = "Page", BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), CanvasSize = UDim2.new(), AutomaticCanvasSize = AY, ScrollBarThickness = 3, Parent = ph})
	Bind(page, {ScrollBarImageColor3 = "Stroke"})
	List(page, "Vertical", 8)
	Pad(page, 0, 6, 8, 0)
	tab.PageHolder, tab.Page = ph, page
	tab.Frame = ph
	tab.Full = Create("Frame", {Name = "Full", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = AY, LayoutOrder = 1, Parent = page})
	List(tab.Full, "Vertical", 8)
	local cols = Create("Frame", {Name = "Columns", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = AY, LayoutOrder = 2, Parent = page})
	List(cols, "Horizontal", 8)
	local function col(w)
		local c = Create("Frame", {BackgroundTransparency = 1, Size = w, AutomaticSize = AY, Parent = cols})
		List(c, "Vertical", 8)
		return c
	end
	if tab.Columns == 1 then
		tab.Left = col(UDim2.new(1, 0, 0, 0))
		tab.Right = tab.Left
	else
		tab.Left, tab.Right = col(UDim2.new(0.5, -4, 0, 0)), col(UDim2.new(0.5, -4, 0, 0))
	end
	if o.Locked then tab:Lock(o.LockReason) end
	if o.LockGroup then JoinGroup(tab, o.LockGroup) end
	if o.LockedUntil then WatchLock(tab, o.LockedUntil) end
	if o.Badge then tab:SetBadge(o.Badge) end
	task.defer(function()
		if not self.Current and #tab.SubTabs == 0 then self:_select(tab) end
	end)
	return tab
end
function Window:AddTab(o) return self:_newTab(o, nil) end

function Window:_select(tab)
	if self.Current == tab then return end
	CloseAllPopups()
	local prev = self.Current
	if prev then
		prev:_setSel(false)
		prev.PageHolder.Visible = false
		if prev.Parent then prev.Parent:_setSel(false) end
	end
	self.Current = tab
	tab:_setSel(true)
	if tab.Parent then
		tab.Parent:_setSel(true)
		tab.Parent.SubList.Visible = true
	end
	tab.PageHolder.Visible = true
	tab.PageHolder.Position = UDim2.fromOffset(0, 10)
	Tween(tab.PageHolder, {Position = UDim2.fromOffset(0, 0)}, 0.22)
	Loc(self.PageTitle, tab.Title)
	self.TabChanged:Fire(tab)
end

-- ===== Window =====
function Lib:CreateWindow(o)
	o = o or {}
	if o.Font then Lib.Settings.Font = o.Font end
	if o.Theme then Lib:SetTheme(o.Theme, true) end
	EnsureGui()
	if o.Splash then Lib:Splash(type(o.Splash) == "table" and o.Splash or {Title = o.Title, Icon = o.Icon}) end
	local mobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local vp = Viewport()
	local w, h = 640, 440
	if typeof(o.Size) == "UDim2" then w, h = o.Size.X.Offset, o.Size.Y.Offset elseif typeof(o.Size) == "Vector2" then w, h = o.Size.X, o.Size.Y end
	if mobile then w, h = math.min(w, vp.X - 24), math.min(h, vp.Y - 24) end
	local minSize = o.MinSize or Vector2.new(480, 320)
	local sideW = mobile and 140 or 176
	local win = setmetatable({
		Opts = o, Maid = Maid.new(), Tabs = {}, _allTabs = {}, _components = {}, _panels = {}, _stats = {}, Visible = false, Title = o.Title or "NovaUI",
		_groupIdx = {}, _groupN = 0, Transparency = o.Transparent and 0.15 or 0, DefaultColumns = (w < 520) and 1 or 2,
		ToggleKey = o.Keybind == nil and Enum.KeyCode.RightShift or o.Keybind, Resizable = o.Resizable ~= false, Draggable = o.Draggable ~= false,
	}, Window)
	win.VisibilityChanged, win.TabChanged = Signal.new(), Signal.new()
	local main = Create("Frame", {Name = "Window", Size = UDim2.fromOffset(w, h), Position = o.Position or UDim2.fromOffset(math.floor((vp.X - w) / 2), math.floor((vp.Y - h) / 2)), Visible = false, Active = true, Parent = Layers.Windows})
	Bind(main, {BackgroundColor3 = "Background"})
	Corner(main, R.Large)
	Stroke(main, "Stroke")
	local scaleObj = Create("UIScale", {Scale = Lib.Settings.Scale, Parent = main})
	win.Main, win.Scale = main, scaleObj
	win.Shadow = Shadows:Apply(main, {Blur = 40, Transparency = Theme.Current.ShadowAlpha, Offset = UDim2.fromOffset(0, 10)})
	win:_regPanel(main)
	-- sidebar
	local side = Create("Frame", {Name = "Sidebar", Size = UDim2.new(0, sideW, 1, 0), Parent = main})
	Bind(side, {BackgroundColor3 = "Sidebar"})
	Corner(side, R.Large)
	local filler = Create("Frame", {Name = "Filler", Position = UDim2.new(1, -R.Large, 0, 0), Size = UDim2.new(0, R.Large, 1, 0), Parent = side})
	Bind(filler, {BackgroundColor3 = "Sidebar"})
	win:_regPanel(side)
	win:_regPanel(filler)
	local sline = Create("Frame", {Position = UDim2.new(0, sideW - 1, 0, 0), Size = UDim2.new(0, 1, 1, 0), Parent = main})
	Bind(sline, {BackgroundColor3 = "Stroke"})
	local head = Create("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 60), Parent = side})
	local logo = Create("ImageLabel", {BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 17), Size = UDim2.fromOffset(26, 26), Parent = head})
	local hasLogo = o.Icon and Icons:Apply(logo, o.Icon, "Accent")
	if not hasLogo then logo.Visible = false end
	local hx = hasLogo and 48 or 16
	win.TitleLabel = Label(head, win.Title, 15, "Text", "Bold", {Position = UDim2.fromOffset(hx, o.SubTitle and 13 or 20), Size = UDim2.new(1, -hx - 8, 0, 18), TextTruncate = Enum.TextTruncate.AtEnd})
	if o.SubTitle then win.SubTitleLabel = Label(head, o.SubTitle, 11, "SubText", "Regular", {Position = UDim2.fromOffset(hx, 31), Size = UDim2.new(1, -hx - 8, 0, 14), TextTruncate = Enum.TextTruncate.AtEnd}) end
	win.Logo = logo
	win.TabList = Create("ScrollingFrame", {Name = "Tabs", BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 60), Size = UDim2.new(1, 0, 1, -124), CanvasSize = UDim2.new(), AutomaticCanvasSize = AY, ScrollBarThickness = 0, Parent = side})
	List(win.TabList, "Vertical", 4)
	Pad(win.TabList, 4, 8, 4, 8)
	-- tarjeta de usuario
	local ucard = Create("Frame", {Position = UDim2.new(0, 8, 1, -60), Size = UDim2.new(1, -16, 0, 52), Parent = side})
	Bind(ucard, {BackgroundColor3 = "Element"})
	Corner(ucard, R.Medium)
	local av = Create("ImageLabel", {BackgroundTransparency = 1, Position = UDim2.fromOffset(9, 9), Size = UDim2.fromOffset(34, 34), Image = ("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150"):format(LocalPlayer.UserId), Parent = ucard})
	Corner(av, R.Full)
	Label(ucard, LocalPlayer.DisplayName, 12, "Text", "Bold", {Position = UDim2.fromOffset(51, 9), Size = UDim2.new(1, -58, 0, 16), TextTruncate = Enum.TextTruncate.AtEnd})
	win.RoleLabel = Label(ucard, "@" .. LocalPlayer.Name, 11, "SubText", "Regular", {Position = UDim2.fromOffset(51, 26), Size = UDim2.new(1, -58, 0, 14), TextTruncate = Enum.TextTruncate.AtEnd})
	-- barra superior
	local top = Create("Frame", {Name = "TopBar", BackgroundTransparency = 1, Position = UDim2.fromOffset(sideW, 0), Size = UDim2.new(1, -sideW, 0, 48), Parent = main})
	win.PageTitle = Label(top, "", 15, "Text", "Bold", {Position = UDim2.fromOffset(16, 0), Size = UDim2.new(1, -330, 1, 0)})
	local tline = Create("Frame", {Position = UDim2.new(0, 0, 1, -1), Size = UDim2.new(1, 0, 0, 1), Parent = top})
	Bind(tline, {BackgroundColor3 = "Stroke"})
	local ctl = Create("Frame", {BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(86, 26), Parent = top})
	List(ctl, "Horizontal", 4)
	local function ctlBtn(name, glyph, order, cb)
		local b = Create("TextButton", {Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromOffset(26, 26), LayoutOrder = order, Parent = ctl})
		Bind(b, {BackgroundColor3 = "Element"})
		Corner(b, R.Small)
		local ic = Ico(b, name, glyph, 14, "SubText")
		ic.AnchorPoint, ic.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
		b.MouseEnter:Connect(function() Tween(b, {BackgroundTransparency = 0}, 0.1) end)
		b.MouseLeave:Connect(function() Tween(b, {BackgroundTransparency = 1}, 0.1) end)
		b.MouseButton1Click:Connect(cb)
	end
	ctlBtn("minus", "-", 1, function() win:Minimize() end)
	ctlBtn("square", "o", 2, function() win:Maximize() end)
	ctlBtn("x", "x", 3, function() win:Hide() end)
	-- buscador global
	local sw = (w < 560) and 120 or 180
	local sbox = Create("Frame", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -106, 0.5, 0), Size = UDim2.fromOffset(sw, 28), Parent = top})
	Bind(sbox, {BackgroundColor3 = "Element"})
	Corner(sbox, R.Small)
	Stroke(sbox, "Stroke")
	local sic = Ico(sbox, "search", "?", 13, "Muted")
	sic.AnchorPoint, sic.Position = Vector2.new(0, 0.5), UDim2.new(0, 8, 0.5, 0)
	local stext = Create("TextBox", {BackgroundTransparency = 1, Text = "", PlaceholderText = T("Search"), ClearTextOnFocus = false, Position = UDim2.fromOffset(28, 0), Size = UDim2.new(1, -34, 1, 0), Font = F("Regular"), TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, Parent = sbox})
	Bind(stext, {TextColor3 = "Text", PlaceholderColor3 = "Muted"})
	win.SearchBox = stext
	-- paginas
	win.Pages = Create("Frame", {Name = "Pages", BackgroundTransparency = 1, ClipsDescendants = true, Position = UDim2.fromOffset(sideW, 48), Size = UDim2.new(1, -sideW, 1, -48), Parent = main})
	Pad(win.Pages, 10, 10, 6, 10)
	-- resultados de busqueda
	local sp = win.Maid:Give(NewPopup(sbox, 280, 0, {AutoY = true, Align = "Right"}))
	List(sp.Frame, "Vertical", 2)
	Pad(sp.Frame, 6, 6, 6, 6)
	stext:GetPropertyChangedSignal("Text"):Connect(function()
		for _, c in ipairs(sp.Frame:GetChildren()) do
			if c:IsA("GuiObject") then c:Destroy() end
		end
		local q = stext.Text:lower()
		if q == "" then return sp:Close() end
		local n = 0
		for _, c in ipairs(win._components) do
			local t = tostring(c.Opts.Title or ""):lower()
			local d = tostring(c.Opts.Description or ""):lower()
			if c.Tab and c.Frame.Parent and c.Kind ~= "Divider" and c.Kind ~= "Spacer" and (t:find(q, 1, true) or d:find(q, 1, true)) then
				n = n + 1
				if n > 8 then break end
				local b = Create("TextButton", {Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 28), LayoutOrder = n, Parent = sp.Frame})
				Bind(b, {BackgroundColor3 = "Element"})
				Corner(b, R.Small)
				Label(b, tostring(c.Opts.Title or c.Kind), 12, "Text", "Regular", {Position = UDim2.fromOffset(8, 0), Size = UDim2.new(0.6, -8, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd})
				Label(b, c.Tab.Title, 11, "Muted", "Regular", {Position = UDim2.new(0.6, 0, 0, 0), Size = UDim2.new(0.4, -8, 1, 0), TextXAlignment = Enum.TextXAlignment.Right})
				b.MouseEnter:Connect(function() Tween(b, {BackgroundTransparency = 0}, 0.1) end)
				b.MouseLeave:Connect(function() Tween(b, {BackgroundTransparency = 1}, 0.1) end)
				b.MouseButton1Click:Connect(function()
					sp:Close()
					stext.Text = ""
					local tab = c.Tab
					if tab.Parent then tab.Parent.SubList.Visible = true end
					win:_select(tab)
					if c.Section.Expand then c.Section:Expand() end
					task.defer(function()
						task.wait()
						local page = tab.Page
						local y = c.Frame.AbsolutePosition.Y - page.AbsolutePosition.Y + page.CanvasPosition.Y
						page.CanvasPosition = Vector2.new(0, math.max(0, y - 30))
						c.Frame.BackgroundColor3 = Theme.Current.Accent
						c.Frame.BackgroundTransparency = 0.75
						Tween(c.Frame, {BackgroundTransparency = 1}, 1.2)
					end)
				end)
			end
		end
		if n > 0 then sp:Open() else sp:Close() end
	end)
	-- arrastrar y redimensionar
	local function press(i) return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch end
	local dragging, dStart, dPos
	for _, hd in ipairs({top, head}) do
		win.Maid:Give(hd.InputBegan:Connect(function(i)
			if press(i) and win.Draggable then
				dragging, dStart, dPos = true, Pos(i), main.Position
				win.ZCounter = (win.ZCounter or 1) + 1
			end
		end))
	end
	local grip = Create("TextButton", {Text = "", AutoButtonColor = false, BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -3, 1, -3), Size = UDim2.fromOffset(16, 16), ZIndex = 5, Visible = win.Resizable, Parent = main})
	local gi = Ico(grip, "move-diagonal-2", "/", 12, "Muted")
	gi.AnchorPoint, gi.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	local resizing, rStart, rSize
	win.Maid:Give(grip.InputBegan:Connect(function(i)
		if press(i) then resizing, rStart, rSize = true, Pos(i), main.Size end
	end))
	win.Maid:Give(UserInputService.InputChanged:Connect(function(i)
		if i.UserInputType ~= Enum.UserInputType.MouseMovement and i.UserInputType ~= Enum.UserInputType.Touch then return end
		local s = scaleObj.Scale
		if dragging then
			local d = (Pos(i) - dStart) / s
			main.Position = UDim2.new(dPos.X.Scale, dPos.X.Offset + d.X, dPos.Y.Scale, dPos.Y.Offset + d.Y)
		elseif resizing then
			local d = (Pos(i) - rStart) / s
			main.Size = UDim2.fromOffset(math.max(minSize.X, rSize.X.Offset + d.X), math.max(minSize.Y, rSize.Y.Offset + d.Y))
		end
	end))
	win.Maid:Give(UserInputService.InputEnded:Connect(function(i)
		if press(i) then dragging, resizing = false, false end
	end))
	-- atajo de teclado
	win.Maid:Give(UserInputService.InputBegan:Connect(function(i, gpe)
		if gpe or not win.ToggleKey or UserInputService:GetFocusedTextBox() then return end
		local k = win.ToggleKey
		if (k.EnumType == Enum.KeyCode and i.KeyCode == k) or (k.EnumType == Enum.UserInputType and i.UserInputType == k) then win:Toggle() end
	end))
	-- blur de fondo
	if o.Blur then
		local ok, b = pcall(Instance.new, "BlurEffect")
		if ok then
			b.Size = 0
			b.Name = HttpService:GenerateGUID(false)
			b.Parent = Lighting
			win.BlurEffect = win.Maid:Give(b)
		end
	end
	-- boton flotante (movil / minimizado)
	local dock = Create("TextButton", {Name = "Dock", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 14, 0.5, 0), Size = UDim2.fromOffset(44, 44), Visible = false, Parent = Layers.Windows})
	dock.BackgroundColor3 = Color3.new(1, 1, 1)
	Corner(dock, R.Full)
	AccentGradient(dock, 45)
	Shadows:Apply(dock, {Blur = 16, Transparency = 0.5, Offset = UDim2.fromOffset(0, 4)})
	local di = Ico(dock, o.Icon, string.sub(win.Title, 1, 1), 22, "OnAccent")
	di.AnchorPoint, di.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	win.Maid:Give(dock)
	win.Dock = dock
	local dragDock, dockStart, dockPos, dockMoved = false, nil, nil, false
	dock.InputBegan:Connect(function(i)
		if press(i) then dragDock, dockStart, dockPos, dockMoved = true, Pos(i), dock.Position, false end
	end)
	win.Maid:Give(UserInputService.InputChanged:Connect(function(i)
		if dragDock and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			local d = Pos(i) - dockStart
			if d.Magnitude > 6 then dockMoved = true end
			if dockMoved then dock.Position = UDim2.new(dockPos.X.Scale, dockPos.X.Offset + d.X, dockPos.Y.Scale, dockPos.Y.Offset + d.Y) end
		end
	end))
	win.Maid:Give(UserInputService.InputEnded:Connect(function(i)
		if dragDock and press(i) then
			dragDock = false
			if not dockMoved then win:Toggle() end
		end
	end))
	win.ShowDock = (o.ToggleButton == true) or (o.ToggleButton == nil and mobile)
	win.Maid:Give(Lib.ThemeChanged:Connect(function()
		for _, t in ipairs(win._allTabs) do t:_setSel(t.Selected, true) end
	end))
	table.insert(Lib.Windows, win)
	if o.Watermark then win:AddWatermark(type(o.Watermark) == "table" and o.Watermark or {}) end
	if o.AutoShow ~= false then win:Show() end
	return win
end

function Window:Show()
	local s = Lib.Settings.Scale
	self.Minimized = false
	self.Main.Visible = true
	self.Scale.Scale = s * 0.94
	Tween(self.Scale, {Scale = s}, 0.25, Enum.EasingStyle.Back)
	if self.BlurEffect then Tween(self.BlurEffect, {Size = 14}, 0.3) end
	self.Dock.Visible = self.ShowDock
	self.Visible = true
	self.VisibilityChanged:Fire(true)
	return self
end
function Window:Hide()
	CloseAllPopups()
	Tip.Hide()
	self.Visible = false
	Tween(self.Scale, {Scale = Lib.Settings.Scale * 0.94}, 0.18)
	if self.BlurEffect then Tween(self.BlurEffect, {Size = 0}, 0.25) end
	task.delay(0.18, function() if not self.Visible then self.Main.Visible = false end end)
	if self.ShowDock then self.Dock.Visible = true end
	self.VisibilityChanged:Fire(false)
	return self
end
function Window:Toggle()
	if self.Visible then return self:Hide() end
	return self:Show()
end
function Window:Minimize()
	self:Hide()
	self.Minimized = true
	self.Dock.Visible = true
	return self
end
function Window:Maximize()
	local vp = Viewport()
	if self._max then
		self.Main.Size, self.Main.Position = self._max.size, self._max.pos
		self._max = nil
	else
		self._max = {size = self.Main.Size, pos = self.Main.Position}
		local s = self.Scale.Scale
		self.Main.Size = UDim2.fromOffset((vp.X - 40) / s, (vp.Y - 40) / s)
		self.Main.Position = UDim2.fromOffset(20, 20)
	end
	return self
end
function Window:SetSize(v)
	self.Main.Size = typeof(v) == "Vector2" and UDim2.fromOffset(v.X, v.Y) or v
	return self
end
function Window:SetPosition(p)
	self.Main.Position = typeof(p) == "Vector2" and UDim2.fromOffset(p.X, p.Y) or p
	return self
end
function Window:Center()
	local vp, s = Viewport(), self.Scale.Scale
	local sz = self.Main.AbsoluteSize
	self.Main.Position = UDim2.fromOffset(math.floor((vp.X - sz.X) / 2 / s), math.floor((vp.Y - sz.Y) / 2 / s))
	return self
end
function Window:SetTitle(t)
	self.Title = t
	Loc(self.TitleLabel, t)
	return self
end
function Window:SetIcon(i)
	if Icons:Apply(self.Logo, i, "Accent") then self.Logo.Visible = true end
	return self
end
function Window:SetScale(s)
	self.Scale.Scale = s
	return self
end
function Window:SetTransparency(t)
	self.Transparency = t
	for _, p in ipairs(self._panels) do
		if p.frame.Parent then p.frame.BackgroundTransparency = math.clamp(p.base + t, 0, 1) end
	end
	return self
end
function Window:SetBackground(bg)
	if self._bg then
		self._bg:Destroy()
		self._bg = nil
	end
	local t = typeof(bg)
	if t == "Color3" then
		Bind(self.Main, {BackgroundColor3 = function() return bg end})
	elseif t == "ColorSequence" then
		self._bg = Create("UIGradient", {Color = bg, Rotation = 90, Parent = self.Main})
	elseif bg ~= nil then
		local img = Create("ImageLabel", {Name = "Background", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 0, ImageTransparency = 0.82, ScaleType = Enum.ScaleType.Crop, Parent = self.Main})
		Icons:Apply(img, bg)
		Corner(img, R.Large)
		self._bg = img
	end
	return self
end
function Window:SetUserRole(text)
	Loc(self.RoleLabel, text)
	return self
end
function Window:Notify(o) return Lib:Notify(o) end
function Window:Destroy()
	for _, c in ipairs(table.clone(self._components)) do pcall(function() c:Destroy() end) end
	self.Maid:Clean()
	self.Main:Destroy()
	local i = table.find(Lib.Windows, self)
	if i then table.remove(Lib.Windows, i) end
end

-- ===== Watermark / barra de estado =====
function Window:AddStat(name, fn)
	if not self._wm then self:AddWatermark({Stats = {}}) end
	local f = Create("Frame", {BackgroundTransparency = 1, Size = UDim2.fromOffset(0, 24), AutomaticSize = AX, LayoutOrder = #self._stats + 10, Parent = self._wm.Frame})
	local l = Label(f, "", 12, "SubText", "Regular", {AutomaticSize = AX, Size = UDim2.fromOffset(0, 24)})
	table.insert(self._stats, {name = name, fn = fn, label = l})
	return self
end
function Window:AddWatermark(wo)
	if self._wm then return self end
	wo = wo or {}
	local f = Create("Frame", {Name = "Watermark", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 12), Size = UDim2.fromOffset(0, 30), AutomaticSize = AX, Parent = Layers.Windows})
	Bind(f, {BackgroundColor3 = "Panel"})
	Corner(f, R.Medium)
	Stroke(f, "Stroke")
	List(f, "Horizontal", 14, HCenter, VCenter)
	Pad(f, 0, 14, 0, 14)
	Shadows:Apply(f, {Blur = 16, Transparency = Theme.Current.ShadowAlpha, Offset = UDim2.fromOffset(0, 4)})
	Label(f, wo.Text or (self.Title .. "  v" .. Lib.Version), 12, "Accent", "Bold", {AutomaticSize = AX, Size = UDim2.fromOffset(0, 24), LayoutOrder = 1})
	self._wm = {Frame = f}
	self.Maid:Give(f)
	local fps, frames, last = 0, 0, os.clock()
	self.Maid:Give(RunService.RenderStepped:Connect(function()
		frames = frames + 1
		local n = os.clock()
		if n - last >= 1 then
			fps, frames, last = frames, 0, n
		end
	end))
	local list = wo.Stats or {"Player", "FPS", "Ping", "Time"}
	for _, s in ipairs(list) do
		if s == "Player" then self:AddStat("Player", function() return LocalPlayer.DisplayName end)
		elseif s == "FPS" then self:AddStat("FPS", function() return fps .. " fps" end)
		elseif s == "Ping" then
			self:AddStat("Ping", function()
				local ok, v = pcall(function() return game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue() end)
				return ok and (math.floor(v) .. " ms") or "-"
			end)
		elseif s == "Time" then self:AddStat("Time", function() return os.date("%H:%M:%S") end) end
	end
	self.Maid:Give(task.spawn(function()
		while f.Parent do
			for _, st in ipairs(self._stats) do
				local ok, v = pcall(st.fn)
				st.label.Text = ok and tostring(v) or "?"
			end
			task.wait(0.5)
		end
	end))
	return self
end

-- ===== Gestores de config y tema (UI lista para usar) =====
function Container:AddConfigManager()
	local name = self:AddInput({Title = "Nombre", Placeholder = "mi-config", Width = 150})
	local list = self:AddDropdown({Title = "Guardadas", Options = function() return Config:List() end, Placeholder = "Seleccionar", Width = 150})
	local function cur()
		local n = name:Get()
		if n == nil or n == "" then n = list:Get() end
		return n
	end
	local function refresh() list:Refresh(function() return Config:List() end, true) end
	self:AddButton({Title = "Guardar", Variant = "primary", Callback = function()
		local n = cur()
		if not n or n == "" then return Lib:Notify({Type = "warning", Title = "Config", Content = "Escribe un nombre"}) end
		local ok, where = Config:Save(n)
		Lib:Notify({Type = ok and "success" or "error", Title = "Config", Content = ok and ("Guardada: " .. n .. (where and " (memoria)" or "")) or "No se pudo guardar"})
		refresh()
	end})
	self:AddButton({Title = "Cargar", Callback = function()
		local n = cur()
		local ok, err = Config:Load(n or "")
		Lib:Notify({Type = ok and "success" or "error", Title = "Config", Content = ok and ("Cargada: " .. n) or tostring(err or "invalida")})
	end})
	self:AddButton({Title = "Duplicar", Callback = function()
		Lib:Prompt({Title = "Duplicar config", Placeholder = "nuevo nombre", Callback = function(t)
			if Config:Duplicate(cur() or "", t) then refresh() end
		end})
	end})
	self:AddButton({Title = "Eliminar", Variant = "danger", Callback = function()
		local n = cur()
		if not n or n == "" then return end
		Lib:Dialog({Title = "Eliminar", Content = "Eliminar la config '" .. n .. "'?", Buttons = {{Text = "Cancelar"}, {Text = "Eliminar", Variant = "danger", Callback = function()
			Config:Delete(n)
			refresh()
		end}}})
	end})
	self:AddButton({Title = "Exportar al portapapeles", Callback = function()
		Lib:Toast(Compat.Clip(Config:Export()) and "Config copiada" or "Portapapeles no disponible")
	end})
	self:AddButton({Title = "Importar", Callback = function()
		Lib:Prompt({Title = "Importar config", Placeholder = "pega el JSON", Callback = function(t)
			Lib:Notify({Type = Config:Import(t or "") and "success" or "error", Title = "Config", Content = "Importacion"})
		end})
	end})
	self:AddToggle({Title = "Cargar automaticamente", Default = Config:GetAutoLoad() ~= nil, Tooltip = "Carga la config seleccionada al iniciar", Callback = function(v)
		Config:SetAutoLoad(v and cur() or "")
	end})
	return self
end
function Tab:AddConfigManager() return self:AddSection({Title = "Configuraciones", Icon = "save"}):AddConfigManager() end

function Container:AddThemeManager()
	local pickers, busy = {}, false
	self:AddDropdown({Title = "Tema", Options = Lib:GetThemes(), Default = Theme.Name, Width = 140, Callback = function(v)
		if v then Lib:SetTheme(v) end
	end})
	for _, k in ipairs({"Accent", "Background", "Panel", "Element", "Stroke", "Text"}) do
		pickers[k] = self:AddColorPicker({Title = k, Default = Theme.Current[k], Callback = function(c)
			busy = true
			Lib:SetThemeColor(k, c)
			busy = false
		end})
	end
	self.Maid = self.Maid or Maid.new()
	Lib.ThemeChanged:Connect(function()
		if busy then return end
		for k, p in pairs(pickers) do
			if p.Frame.Parent then p:Set(Theme.Current[k], true) end
		end
	end)
	self:AddButton({Title = "Copiar tema", Callback = function() Lib:Toast(Compat.Clip(Lib:ExportTheme()) and "Tema copiado" or "Portapapeles no disponible") end})
	self:AddButton({Title = "Importar tema", Callback = function()
		Lib:Prompt({Title = "Importar tema", Placeholder = "pega el JSON", Callback = function(t) Lib:ImportTheme(t or "") end})
	end})
	return self
end
function Tab:AddThemeManager() return self:AddSection({Title = "Tema", Icon = "palette"}):AddThemeManager() end

-- Pestana de ajustes lista (tema, escala, animaciones, config, descargar)
function Window:CreateSettingsTab(so)
	so = so or {}
	local tab = self:AddTab({Title = so.Title or "Settings", Icon = "settings", Group = so.Group or "System", Order = 900})
	local ui = tab:AddSection({Title = "Interfaz", Icon = "layout-dashboard", Side = "Left"})
	ui:AddSlider({Title = "Escala de UI", Min = 0.7, Max = 1.4, Step = 0.05, Default = Lib.Settings.Scale, Suffix = "x", Callback = function(v) Lib:SetScale(v) end})
	ui:AddSlider({Title = "Transparencia", Min = 0, Max = 0.6, Step = 0.05, Default = self.Transparency, Callback = function(v) self:SetTransparency(v) end})
	ui:AddToggle({Title = "Reducir animaciones", Default = Lib.Settings.ReduceAnimations, Callback = function(v) Lib.Settings.ReduceAnimations = v end})
	ui:AddKeybind({Title = "Tecla de la ventana", Default = self.ToggleKey, Mode = "Press", Modes = {"Press"}, OnChanged = function(val) self.ToggleKey = val.Key end})
	ui:AddDropdown({Title = "Idioma", Options = {"en", "es"}, Default = Lib.Language, Callback = function(v) if v then Lib:SetLanguage(v) end end})
	ui:AddDropdown({Title = "Notificaciones", Options = {"BottomRight", "BottomLeft", "TopRight", "TopLeft"}, Default = Lib.Settings.NotifyPosition, Callback = function(v) if v then Lib.Settings.NotifyPosition = v end end})
	tab:AddSection({Title = "Tema", Icon = "palette", Side = "Right"}):AddThemeManager()
	tab:AddSection({Title = "Configuraciones", Icon = "save", Side = "Left"}):AddConfigManager()
	local lib = tab:AddSection({Title = "Libreria", Icon = "info", Side = "Right"})
	lib:AddLabel({Title = "NovaUI v" .. Lib.Version, Color = "SubText"})
	lib:AddButton({Title = "Descargar libreria (Unload)", Variant = "danger", Callback = function() Lib:Unload() end})
	return tab
end

-- ============================================================
-- ===== MODULO DE AUTOMATIZACION (Library.Auto) =====
-- ============================================================
local Auto = {Maid = Maid.new(), Pipelines = {}, Waypoints = {}}
Lib.Auto = Auto

-- Helpers de personaje
local Char = {}
Auto.Character = Char
function Char.Get() return LocalPlayer.Character end
function Char.Humanoid()
	local c = LocalPlayer.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end
function Char.Root()
	local c = LocalPlayer.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end
function Char.IsAlive()
	local h = Char.Humanoid()
	return h ~= nil and h.Health > 0 and Char.Root() ~= nil
end
function Char.WaitRespawn(timeout)
	local t = os.clock()
	while not Char.IsAlive() do
		if timeout and os.clock() - t > timeout then return false end
		task.wait(0.2)
	end
	return true
end
function Char.GetTool(name)
	local c, bp = LocalPlayer.Character, LocalPlayer:FindFirstChildOfClass("Backpack")
	return (c and c:FindFirstChild(name)) or (bp and bp:FindFirstChild(name))
end
function Char.EquipTool(name)
	local h, tool = Char.Humanoid(), Char.GetTool(name)
	if h and tool and tool:IsA("Tool") and tool.Parent ~= LocalPlayer.Character then
		h:EquipTool(tool)
		return true
	end
	return tool ~= nil
end
local function PosOf(x)
	local t = typeof(x)
	if t == "Vector3" then return x end
	if t == "CFrame" then return x.Position end
	if t == "Instance" then
		if x:IsA("BasePart") then return x.Position end
		if x:IsA("Model") then return x:GetPivot().Position end
		if x:IsA("Attachment") then return x.WorldPosition end
	end
	return nil
end
function Char.DistanceTo(x)
	local r, p = Char.Root(), PosOf(x)
	if not (r and p) then return math.huge end
	return (r.Position - p).Magnitude
end
function Char.SafeTeleport(x)
	local r = Char.Root()
	local p = PosOf(x)
	if not (r and p) then return false end
	r.AssemblyLinearVelocity = Vector3.zero
	r.CFrame = typeof(x) == "CFrame" and x or CFrame.new(p)
	return true
end

-- Input helper
local Input = {}
Auto.Input = Input
local VIM
pcall(function() VIM = game:GetService("VirtualInputManager") end)
function Input.Click(x, y)
	if mouse1click then
		pcall(mouse1click)
		return true
	end
	if not VIM then return false end
	local vp = Viewport()
	pcall(function()
		VIM:SendMouseButtonEvent(x or vp.X / 2, y or vp.Y / 2, 0, true, game, 0)
		task.wait(0.02)
		VIM:SendMouseButtonEvent(x or vp.X / 2, y or vp.Y / 2, 0, false, game, 0)
	end)
	return true
end
function Input.Key(code, hold)
	if not VIM then return false end
	pcall(function()
		VIM:SendKeyEvent(true, code, false, game)
		task.wait(hold or 0.05)
		VIM:SendKeyEvent(false, code, false, game)
	end)
	return true
end
function Input.HoldKey(code, state)
	if VIM then pcall(function() VIM:SendKeyEvent(state, code, false, game) end) end
end
function Input.ClickGui(gui)
	local p, s = gui.AbsolutePosition, gui.AbsoluteSize
	local c = p + s / 2
	return Input.Click(c.X, c.Y + GuiService:GetGuiInset().Y)
end

-- Remotes helper
local function ResolvePath(path)
	if typeof(path) == "Instance" then return path end
	if type(path) ~= "string" then return nil end
	local cur = game
	for part in path:gsub("^game%.", ""):gmatch("[^%.]+") do
		cur = cur and (cur:FindFirstChild(part) or (cur == game and pcall(game.GetService, game, part) and game:GetService(part)))
		if not cur then return nil end
	end
	return cur
end
function Auto:Remote(path, opts)
	opts = opts or {}
	local inst = ResolvePath(path)
	local r = {Instance = inst, Last = 0, RateLimit = opts.RateLimit or 0, Retries = opts.Retries or 1}
	local function gate()
		local w = r.RateLimit - (os.clock() - r.Last)
		if w > 0 then task.wait(w) end
		r.Last = os.clock()
	end
	function r:Fire(...)
		if not inst then return false end
		local args = table.pack(...)
		for _ = 1, self.Retries do
			gate()
			if pcall(function() inst:FireServer(table.unpack(args, 1, args.n)) end) then return true end
			task.wait(0.2)
		end
		return false
	end
	function r:Invoke(...)
		if not inst then return false end
		local args = table.pack(...)
		for _ = 1, self.Retries do
			gate()
			local ok, res = pcall(function() return inst:InvokeServer(table.unpack(args, 1, args.n)) end)
			if ok then return true, res end
			task.wait(0.2)
		end
		return false
	end
	return r
end

-- Webhooks
function Auto:Webhook(url, data)
	if not Compat.request or not url or url == "" then return false end
	if type(data) == "string" then data = {Content = data} end
	local body = {content = data.Content}
	if data.Title or data.Description then
		body.embeds = {{title = data.Title, description = data.Description, color = data.Color or 9133302, fields = data.Fields}}
	end
	local ok = pcall(Compat.request, {Url = url, Method = "POST", Headers = {["Content-Type"] = "application/json"}, Body = HttpService:JSONEncode(body)})
	return ok
end

-- Loop manager
local Loops = {All = {}, _frame = 0, _count = 0, MaxPerFrame = 40}
Auto.Loops = Loops
Auto.Maid:Give(RunService.Heartbeat:Connect(function() Loops._count = 0 end))
function Loops:Create(name, o)
	o = o or {}
	local loop = {Name = name, Interval = o.Interval or 0, Mode = o.Mode or "Heartbeat", Fn = o.Fn, Running = false, Paused = false, Priority = o.Priority or 0, Maid = Maid.new()}
	function loop:Start()
		if self.Running then return self end
		self.Running = true
		if self.Mode == "Wait" then
			self.Maid:Give(task.spawn(function()
				while self.Running do
					if not self.Paused then Safe(self.Fn, self.Interval) end
					task.wait(self.Interval)
				end
			end))
		else
			local ev = RunService[self.Mode] or RunService.Heartbeat
			local acc = 0
			self.Maid:Give(ev:Connect(function(dt)
				if self.Paused then return end
				acc = acc + (type(dt) == "number" and dt or 0)
				if acc >= self.Interval then
					if self.Priority < 1 and Loops._count >= Loops.MaxPerFrame then return end
					Loops._count = Loops._count + 1
					local d = acc
					acc = 0
					Safe(self.Fn, d)
				end
			end))
		end
		return self
	end
	function loop:Stop()
		self.Running = false
		self.Maid:Clean()
		return self
	end
	function loop:Pause()
		self.Paused = true
		return self
	end
	function loop:Resume()
		self.Paused = false
		return self
	end
	function loop:Destroy()
		self:Stop()
		Loops.All[name] = nil
	end
	Loops.All[name] = loop
	return loop
end
Auto.Maid:Give(function()
	for _, l in pairs(Loops.All) do l:Stop() end
end)

-- Watchers y scheduler
function Auto:Every(sec, fn)
	local l = Loops:Create("every_" .. HttpService:GenerateGUID(false), {Interval = sec, Mode = "Wait", Fn = fn})
	l:Start()
	self.Maid:Give(l)
	return l
end
function Auto:When(cond, action, interval)
	local prev = false
	local l = Loops:Create("when_" .. HttpService:GenerateGUID(false), {Interval = interval or 0.1, Mode = "Wait", Fn = function()
		local ok, r = pcall(cond)
		r = ok and r and true or false
		if r and not prev then Safe(action) end
		prev = r
	end})
	l:Start()
	self.Maid:Give(l)
	return l
end
function Auto:Once(cond, fn)
	local h
	h = self:When(cond, function()
		h:Destroy()
		Safe(fn)
	end)
	return h
end
function Auto:WaitFor(cond, timeout)
	local t = os.clock()
	while true do
		local ok, r = pcall(cond)
		if ok and r then return true end
		if timeout and os.clock() - t > timeout then return false end
		task.wait(0.1)
	end
end
Auto.Until = Auto.WaitFor
function Auto:OnChange(getter, fn)
	local last = getter()
	return self:Every(0.1, function()
		local v = getter()
		if v ~= last then
			local old = last
			last = v
			Safe(fn, v, old)
		end
	end)
end
function Auto:OnPropertyChanged(inst, prop, fn) return self.Maid:Give(inst:GetPropertyChangedSignal(prop):Connect(function() Safe(fn, inst[prop]) end)) end
function Auto:OnAttributeChanged(inst, attr, fn) return self.Maid:Give(inst:GetAttributeChangedSignal(attr):Connect(function() Safe(fn, inst:GetAttribute(attr)) end)) end
function Auto:OnCharacterAdded(fn)
	if LocalPlayer.Character then task.spawn(Safe, fn, LocalPlayer.Character) end
	return self.Maid:Give(LocalPlayer.CharacterAdded:Connect(function(c) Safe(fn, c) end))
end
Auto.Scheduler = {}
function Auto.Scheduler:After(sec, fn) return task.delay(sec, Safe, fn) end
function Auto.Scheduler:Every(sec, fn) return Auto:Every(sec, fn) end
function Auto.Scheduler:At(hhmm, fn)
	local fired
	return Auto:Every(15, function()
		local now = os.date("%H:%M")
		if now == hhmm and fired ~= now then
			fired = now
			Safe(fn)
		elseif now ~= hhmm then
			fired = nil
		end
	end)
end
function Auto.Scheduler:Cooldown(sec)
	local last = 0
	return function()
		if os.clock() - last >= sec then
			last = os.clock()
			return true
		end
		return false
	end
end
function Auto.Scheduler:RateLimiter(max, per)
	local stamps = {}
	return function()
		local n = os.clock()
		for i = #stamps, 1, -1 do
			if n - stamps[i] > per then table.remove(stamps, i) end
		end
		if #stamps < max then
			table.insert(stamps, n)
			return true
		end
		return false
	end
end

-- Pipeline: secuencias con reintentos, ramas, bucles y paralelo
local Pipeline = {}
Pipeline.__index = Pipeline
function Auto:Pipeline(name)
	local p = setmetatable({Name = name, Steps = {}, Running = false}, Pipeline)
	if name then self.Pipelines[name] = p end
	return p
end
function Pipeline:Step(name, fn, o)
	table.insert(self.Steps, {Name = name, Fn = fn, Retries = (o and o.Retries) or 0, Timeout = o and o.Timeout, OnError = o and o.OnError})
	return self
end
function Pipeline:If(cond, thenFn, elseFn) return self:Step("if", function(ctx) if cond(ctx) then return thenFn(ctx) elseif elseFn then return elseFn(ctx) end end) end
function Pipeline:Repeat(n, fn) return self:Step("repeat", function(ctx) for i = 1, n do if not self.Running then break end fn(ctx, i) end end) end
function Pipeline:While(cond, fn) return self:Step("while", function(ctx) while self.Running and cond(ctx) do fn(ctx) task.wait() end end) end
function Pipeline:Parallel(list)
	return self:Step("parallel", function(ctx)
		local pending = #list
		for _, fn in ipairs(list) do
			task.spawn(function()
				Safe(fn, ctx)
				pending = pending - 1
			end)
		end
		while pending > 0 and self.Running do task.wait() end
	end)
end
function Pipeline:Run(ctx)
	ctx = ctx or {}
	self.Running = true
	for _, st in ipairs(self.Steps) do
		if not self.Running then break end
		local done, ok, err = false, false, nil
		for attempt = 0, st.Retries do
			done = false
			task.spawn(function()
				ok, err = pcall(st.Fn, ctx)
				done = true
			end)
			local t = os.clock()
			while not done and self.Running do
				if st.Timeout and os.clock() - t > st.Timeout then
					ok, err = false, "timeout"
					break
				end
				task.wait()
			end
			if ok then break end
			task.wait(0.3 * (attempt + 1))
		end
		if not ok then
			Log("Warn", "Pipeline " .. tostring(self.Name) .. " paso '" .. st.Name .. "' fallo: " .. tostring(err))
			if st.OnError then Safe(st.OnError, err) end
			if not st.OnError then break end
		end
	end
	self.Running = false
end
function Pipeline:Stop() self.Running = false end

-- Target Finder
local Finder = {}
Finder.__index = Finder
Auto.Finder = Finder
local function NameMatch(c, name)
	local n = c.Name
	local mode = c.NameMode or "Exact"
	if mode == "Partial" then return name:lower():find(n:lower(), 1, true) ~= nil end
	if mode == "Pattern" then return name:find(n) ~= nil end
	return name == n
end
function Finder.new(cfg)
	local self = setmetatable({Cfg = cfg or {}, Cache = {}, Black = {}, Maid = Maid.new(), FB = {}}, Finder)
	local c = self.Cfg
	local function add(i)
		if (not c.Class or i:IsA(c.Class)) and (not c.Name or NameMatch(c, i.Name)) then self.Cache[i] = true end
	end
	if c.Tag and not c.Folder then
		for _, i in ipairs(CollectionService:GetTagged(c.Tag)) do add(i) end
		self.Maid:Give(CollectionService:GetInstanceAddedSignal(c.Tag):Connect(add))
		self.Maid:Give(CollectionService:GetInstanceRemovedSignal(c.Tag):Connect(function(i) self.Cache[i] = nil end))
	else
		local root = c.Folder or workspace
		local deep = c.Deep
		if deep == nil then deep = (c.Folder == nil) end
		for _, i in ipairs(deep and root:GetDescendants() or root:GetChildren()) do add(i) end
		self.Maid:Give((deep and root.DescendantAdded or root.ChildAdded):Connect(add))
		self.Maid:Give((deep and root.DescendantRemoving or root.ChildRemoved):Connect(function(i) self.Cache[i] = nil end))
	end
	for i, fb in ipairs(c.Fallback or {}) do
		local merged = {Folder = fb.Folder or c.Folder, MaxDistance = fb.MaxDistance or c.MaxDistance, Priority = fb.Priority or c.Priority}
		for k, v in pairs(fb) do merged[k] = v end
		self.FB[i] = Finder.new(merged)
		self.Maid:Give(self.FB[i])
	end
	return self
end
function Finder:Valid(inst)
	if not inst or not inst.Parent then return false end
	local c = self.Cfg
	if c.Attribute then
		for k, v in pairs(c.Attribute) do
			if inst:GetAttribute(k) ~= v then return false end
		end
	end
	if c.Tag and not CollectionService:HasTag(inst, c.Tag) then return false end
	if c.Properties then
		for k, v in pairs(c.Properties) do
			local ok, val = pcall(function() return inst[k] end)
			if not ok or val ~= v then return false end
		end
	end
	local hum = inst:IsA("Model") and inst:FindFirstChildOfClass("Humanoid")
	if hum and c.CheckAlive ~= false and hum.Health <= 0 then return false end
	if c.Filter then
		local ok, r = pcall(c.Filter, inst)
		if not (ok and r) then return false end
	end
	return true
end
function Finder:All()
	local c = self.Cfg
	local root = Char.Root()
	local origin = root and root.Position or Vector3.zero
	local out, now = {}, os.clock()
	for inst in pairs(self.Cache) do
		if (self.Black[inst] or 0) < now and self:Valid(inst) then
			local p = PosOf(inst)
			if p then
				local d = (p - origin).Magnitude
				if not c.MaxDistance or d <= c.MaxDistance then
					local hum = inst:FindFirstChildOfClass("Humanoid")
					table.insert(out, {Instance = inst, Distance = d, Position = p, Health = hum and hum.Health or math.huge})
				end
			end
		end
	end
	local pr = c.Priority or "Closest"
	if pr == "Closest" then table.sort(out, function(a, b) return a.Distance < b.Distance end)
	elseif pr == "Farthest" then table.sort(out, function(a, b) return a.Distance > b.Distance end)
	elseif pr == "LowestHealth" then table.sort(out, function(a, b) return a.Health < b.Health end)
	elseif pr == "HighestHealth" then table.sort(out, function(a, b) return a.Health > b.Health end)
	elseif pr == "Random" then
		for i = #out, 2, -1 do
			local j = math.random(i)
			out[i], out[j] = out[j], out[i]
		end
	elseif pr == "Custom" and c.Sort then table.sort(out, c.Sort) end
	return out
end
function Finder:Pick(fallbackFirst)
	local order = {self}
	if fallbackFirst and #self.FB > 0 then
		order = {}
		for _, f in ipairs(self.FB) do table.insert(order, f) end
		table.insert(order, self)
	else
		for _, f in ipairs(self.FB) do table.insert(order, f) end
	end
	for _, f in ipairs(order) do
		local all = (f == self) and self:All() or f:All()
		if all[1] then return all[1], f end
	end
	return nil
end
function Finder:Blacklist(inst, seconds) self.Black[inst] = os.clock() + (seconds or 3) end
function Finder:Destroy() self.Maid:Clean() end

-- Movement Engine
local Movement = {}
Movement.__index = Movement
Auto.Movement = Movement
function Movement.new(cfg) return setmetatable({Cfg = cfg or {}, token = 0}, Movement) end
function Movement:Cancel()
	self.token = self.token + 1
	if self.tween then
		self.tween:Cancel()
		self.tween = nil
	end
	local r = Char.Root()
	if r and self.anchored then
		r.Anchored = false
		self.anchored = false
	end
end
local function HasGround(p)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = {LocalPlayer.Character}
	params.FilterType = Enum.RaycastFilterType.Exclude
	return workspace:Raycast(p + Vector3.new(0, 5, 0), Vector3.new(0, -500, 0), params) ~= nil
end
function Movement:MoveTo(getGoal, isValid)
	local c = self.Cfg
	local root, hum = Char.Root(), Char.Humanoid()
	if not root then return false, "respawn" end
	self:Cancel()
	local tok = self.token
	isValid = isValid or function() return true end
	local off = c.Offset or Vector3.zero
	local function goal()
		local g = getGoal()
		local p = g and PosOf(g)
		if not p then return nil end
		return p + off
	end
	local g0 = goal()
	if not g0 then return false, "lost" end
	if c.AvoidVoid and not HasGround(g0) then return false, "void" end
	local mode, speed, stop = c.Mode or "Tween", c.Speed or 60, c.Distance or 4
	local function alive() return tok == self.token and Char.IsAlive() and isValid() end
	local function look()
		if c.LookAt then
			local raw = getGoal()
			raw = raw and PosOf(raw)
			local r = Char.Root()
			if raw and r then r.CFrame = CFrame.lookAt(r.Position, Vector3.new(raw.X, r.Position.Y, raw.Z)) end
		end
	end
	if mode == "Teleport" then
		Char.SafeTeleport(g0)
		look()
		return true
	elseif mode == "Tween" then
		local dist = (root.Position - g0).Magnitude
		if dist < 1 then return true end
		if c.Anchor ~= false then
			root.Anchored = true
			self.anchored = true
		end
		local tw = TweenService:Create(root, TweenInfo.new(math.max(dist / speed, 0.05), Enum.EasingStyle.Linear), {CFrame = CFrame.new(g0)})
		self.tween = tw
		tw:Play()
		while tw.PlaybackState ~= Enum.PlaybackState.Completed and tw.PlaybackState ~= Enum.PlaybackState.Cancelled do
			if not alive() then
				tw:Cancel()
				break
			end
			task.wait(0.05)
		end
		local ok = tw.PlaybackState == Enum.PlaybackState.Completed
		if self.anchored then
			local r = Char.Root()
			if r then r.Anchored = false end
			self.anchored = false
		end
		self.tween = nil
		look()
		if ok then return true end
		return false, "lost"
	elseif mode == "CFrame" or mode == "Velocity" then
		local t0 = os.clock()
		while alive() and os.clock() - t0 < (c.Timeout or 20) do
			local r, g = Char.Root(), goal()
			if not (r and g) then break end
			local d = g - r.Position
			if d.Magnitude <= math.max(stop, 1) then
				if mode == "Velocity" then r.AssemblyLinearVelocity = Vector3.zero end
				look()
				return true
			end
			local dt = RunService.Heartbeat:Wait()
			if mode == "CFrame" then
				r.CFrame = r.CFrame + d.Unit * math.min(speed * dt, d.Magnitude)
			else
				r.AssemblyLinearVelocity = d.Unit * speed
			end
		end
		local r = Char.Root()
		if r and mode == "Velocity" then r.AssemblyLinearVelocity = Vector3.zero end
		return false, alive() and "timeout" or "lost"
	elseif mode == "Walk" then
		if not hum then return false, "respawn" end
		if c.Speed then hum.WalkSpeed = c.Speed end
		local t0, lastPos, lastT = os.clock(), root.Position, os.clock()
		local path = PathfindingService:CreatePath({AgentCanJump = true})
		while alive() and os.clock() - t0 < (c.Timeout or 25) do
			local r, g = Char.Root(), goal()
			if not (r and g) then break end
			if (g - r.Position).Magnitude <= stop then
				look()
				return true
			end
			local ok = pcall(function() path:ComputeAsync(r.Position, g) end)
			if ok and path.Status == Enum.PathStatus.Success then
				for _, wp in ipairs(path:GetWaypoints()) do
					if not alive() then break end
					if wp.Action == Enum.PathWaypointAction.Jump then hum.Jump = true end
					hum:MoveTo(wp.Position)
					local w0 = os.clock()
					repeat task.wait(0.05) until not alive() or (r.Position - wp.Position).Magnitude < 4 or os.clock() - w0 > 2
					if os.clock() - lastT > 1.2 then
						if (r.Position - lastPos).Magnitude < 1 then
							hum.Jump = true
							break
						end
						lastPos, lastT = r.Position, os.clock()
					end
				end
			else
				hum:MoveTo(g)
				task.wait(0.3)
			end
		end
		return false, alive() and "timeout" or "lost"
	end
	return false, "modo invalido"
end
function Movement:Queue(points, o)
	o = o or {}
	local list = {}
	for _, p in ipairs(points) do table.insert(list, p) end
	local dir, i = 1, 1
	while #list > 0 do
		local target = list[i]
		self:MoveTo(function() return target end)
		if o.Wait then task.wait(o.Wait) end
		if o.PingPong then
			if i + dir > #list or i + dir < 1 then dir = -dir end
			i = i + dir
		else
			i = i + 1
			if i > #list then
				if o.Loop then i = 1 else break end
			end
		end
		if o.Stop and o.Stop() then break end
	end
end

-- Waypoints
function Auto.Waypoints:Add(name, pos)
	local r = Char.Root()
	self[name] = pos or (r and r.Position)
	return self[name]
end
function Auto.Waypoints:GoTo(name) return self[name] and Char.SafeTeleport(self[name]) end
function Auto.Waypoints:Export()
	local o = {}
	for k, v in pairs(self) do
		if typeof(v) == "Vector3" then o[k] = Encode(v) end
	end
	return o
end

-- Acciones
local Actions = {}
Actions.Click = function() Input.Click() end
Actions.Key = function(a) Input.Key(a.Key or Enum.KeyCode.E, a.Hold) end
Actions.Wait = function(a) task.wait(a.Time or 0.1) end
Actions.Equip = function(a) Char.EquipTool(a.Tool) end
Actions.Custom = function(a, t) a.Run(t and t.Instance, t) end
Actions.FireRemote = function(a, t)
	a._r = a._r or Auto:Remote(a.Remote, {RateLimit = a.RateLimit})
	local args = a.Args
	if type(args) == "function" then args = args(t and t.Instance) end
	a._r:Fire(table.unpack(args or {}))
end
Actions.ClickDetector = function(_, t)
	local cd = t and t.Instance:FindFirstChildWhichIsA("ClickDetector", true)
	if cd and fireclickdetector then fireclickdetector(cd) end
end
Actions.Prompt = function(_, t)
	local pp = t and t.Instance:FindFirstChildWhichIsA("ProximityPrompt", true)
	if pp and fireproximityprompt then fireproximityprompt(pp) end
end
Actions.Touch = function(_, t)
	local r, part = Char.Root(), t and (t.Instance:IsA("BasePart") and t.Instance or t.Instance:FindFirstChildWhichIsA("BasePart", true))
	if r and part and firetouchinterest then
		firetouchinterest(r, part, 0)
		firetouchinterest(r, part, 1)
	end
end
Auto.Actions = Actions

-- Estado compartido de cada automatizacion
local function NewStats() return {Kills = 0, Actions = 0, Started = os.clock(), Errors = 0, Status = "Detenido", Action = "-", Target = "-"} end

-- Ejecutor declarativo (el corazon del AutomatedToggle)
local function Runner(cfg, st, isRunning, stop)
	local search = (cfg.Target and cfg.Target.Search) or {}
	search.Fallback = search.Fallback or (cfg.Target and cfg.Target.Fallback)
	local finder = Finder.new(search)
	local mover = Movement.new(cfg.Movement)
	local retry = cfg.Retry or {Attempts = 1, Backoff = 0.5}
	local st0 = os.clock()
	local highlight
	local function cleanup()
		finder:Destroy()
		mover:Cancel()
		if highlight then highlight:Destroy() end
	end
	local function stopCheck()
		local s = cfg.Stop
		if not s then return false end
		if s.Health then
			local h = Char.Humanoid()
			if h and h.MaxHealth > 0 and h.Health / h.MaxHealth < s.Health then return true, "salud baja" end
		end
		if s.Duration and os.clock() - st0 > s.Duration then return true, "duracion" end
		if s.MaxTargets and st.Kills >= s.MaxTargets then return true, "limite de objetivos" end
		if s.Condition then
			local ok, r = pcall(s.Condition)
			if ok and r then return true, "condicion" end
		end
		return false
	end
	local function noTargets()
		local a = cfg.OnNoTargets or "Wait"
		local act = type(a) == "table" and a.Action or a
		st.Status = "Sin objetivos"
		if act == "Stop" then return stop("sin objetivos")
		elseif act == "Teleport" then
			local z = type(a) == "table" and (a.Position or a.Zone) or cfg.Zone
			if z then Char.SafeTeleport(z) end
		elseif act == "Hop" and Auto.ServerHop then return Auto.ServerHop() end
		task.wait(math.max(cfg.Interval or 0.1, 0.5))
	end
	task.spawn(function()
		while isRunning() do
			if not Char.IsAlive() then
				st.Status = "Esperando respawn"
				mover:Cancel()
				Char.WaitRespawn()
			end
			local halt, why = stopCheck()
			if halt then return stop(why) end
			local fb = cfg.OnTargetLost == "Fallback"
			local target = finder:Pick(fb)
			if not target then
				noTargets()
			else
				local inst = target.Instance
				st.Target, st.Status = inst.Name, "Moviendo"
				if cfg.Debug then
					if highlight then highlight:Destroy() end
					highlight = Create("Highlight", {Adornee = inst, FillColor = Theme.Current.Accent, Parent = Gui})
				end
				local function valid() return isRunning() and finder:Valid(inst) end
				local ok, reason = false, nil
				for attempt = 1, (retry.Attempts or 1) do
					ok, reason = mover:MoveTo(function() return inst end, valid)
					if ok or not valid() then break end
					task.wait((retry.Backoff or 0.5) * attempt)
				end
				if not ok and valid() then
					finder:Blacklist(inst, 3)
					st.Errors = st.Errors + 1
					Log("Debug", "AutoFarm no pudo llegar a " .. inst.Name .. ": " .. tostring(reason))
				elseif not valid() then
					local ol = cfg.OnTargetLost or "NextTarget"
					if ol == "Stop" then return stop("objetivo perdido") elseif ol == "Wait" then task.wait(1) end
				end
				local t0 = os.clock()
				while ok and valid() and os.clock() - t0 < (cfg.TargetTimeout or 15) do
					if cfg.Movement and cfg.Movement.Follow ~= false and Char.DistanceTo(inst) > (cfg.Movement.Distance or 8) + 4 and (cfg.Movement.Mode ~= "Walk") then
						mover:MoveTo(function() return inst end, valid)
					end
					st.Status = "Actuando"
					for _, a in ipairs(cfg.Actions or {}) do
						if not valid() then break end
						local fn = Actions[a.Type]
						if fn then
							st.Action = a.Type
							local aok, err = pcall(fn, a, target)
							if not aok then
								st.Errors = st.Errors + 1
								Log("Debug", "Accion " .. a.Type .. ": " .. tostring(err))
							end
						end
					end
					st.Actions = st.Actions + 1
					halt, why = stopCheck()
					if halt then return stop(why) end
					task.wait(cfg.Interval or 0.1)
				end
				if ok and not finder:Valid(inst) then st.Kills = st.Kills + 1 end
			end
			task.wait(cfg.Interval or 0.1)
		end
		cleanup()
	end)
	return cleanup
end

-- AutomatedToggle: toggle que ejecuta una automatizacion declarativa
Register("AutomatedToggle", function(sec, o)
	o = o or {}
	local cfg = o
	local tog = Components.Toggle(sec, {Title = o.Title, Description = o.Description, Icon = o.Icon, Flag = o.Flag, Default = false, Tooltip = o.Tooltip, Keybind = o.Keybind, Locked = o.Locked, LockReason = o.LockReason, LockGroup = o.LockGroup, LockedUntil = o.LockedUntil, Visible = o.Visible, Disabled = o.Disabled})
	tog.Stats = NewStats()
	local cleanupFn
	local running = false
	local function stop(why)
		if not running then return end
		running = false
		tog.Stats.Status = "Detenido"
		if cleanupFn then
			cleanupFn()
			cleanupFn = nil
		end
		if why then
			Lib:Notify({Type = "warning", Title = o.Title or "Automatizacion", Content = "Detenido: " .. tostring(why)})
			Safe(o.OnStop, why)
		end
		tog:Set(false, true)
		tog.Changed:Fire(false)
	end
	local function start()
		if running then return end
		running = true
		tog.Stats = NewStats()
		tog.Stats.Status = "Iniciando"
		if o.Run then
			cleanupFn = function() end
			task.spawn(function()
				while running do
					Safe(o.Run, tog.Stats)
					task.wait(o.Interval or 0.1)
				end
			end)
		else
			cleanupFn = Runner(cfg, tog.Stats, function() return running end, stop)
		end
		Safe(o.OnStart)
	end
	tog.Changed:Connect(function(v)
		if v then start() elseif running then stop() end
	end)
	function tog:Status()
		local s = self.Stats
		local mins = math.max((os.clock() - s.Started) / 60, 1e-3)
		return {Status = s.Status, Target = s.Target, Action = s.Action, Kills = s.Kills, Actions = s.Actions, Errors = s.Errors, Uptime = os.clock() - s.Started, PerMinute = s.Kills / mins}
	end
	function tog:IsRunning() return running end
	tog.Maid:Give(function() running = false; if cleanupFn then cleanupFn() end end)
	if o.Settings then
		local ss = tog:AddSettings()
		for _, s in ipairs(o.Settings) do
			local kind = s.Type or "Slider"
			if ss[kind] then ss[kind](ss, s) end
		end
	end
	if o.Default then tog:Set(true) end
	return tog
end)

-- Panel de estado para una automatizacion
function Container:AddAutoStatus(toggle)
	local labels = {}
	for _, k in ipairs({"Estado", "Objetivo", "Accion", "Eliminados", "Acciones", "Tiempo", "Por minuto"}) do
		labels[k] = self:AddLabel({Title = k .. ": -", Size = 12, Color = "SubText"})
	end
	local con = self:AddConsole({Height = 90})
	con:AttachLogs()
	local l = Auto:Every(1, function()
		local s = toggle:Status()
		labels["Estado"]:SetTitle("Estado: " .. s.Status)
		labels["Objetivo"]:SetTitle("Objetivo: " .. s.Target)
		labels["Accion"]:SetTitle("Accion: " .. s.Action)
		labels["Eliminados"]:SetTitle("Eliminados: " .. s.Kills)
		labels["Acciones"]:SetTitle("Acciones: " .. s.Actions)
		labels["Tiempo"]:SetTitle(("Tiempo: %dm %ds"):format(math.floor(s.Uptime / 60), math.floor(s.Uptime % 60)))
		labels["Por minuto"]:SetTitle(("Por minuto: %.1f"):format(s.PerMinute))
	end)
	toggle.Maid:Give(l)
	return self
end
function Tab:AddAutoStatus(toggle) return self:AddSection({Title = "Estado"}):AddAutoStatus(toggle) end

-- ESP
local ESP = {}
ESP.__index = ESP
Auto.ESP = ESP
function ESP.new(cfg)
	local self = setmetatable({Cfg = cfg or {}, Items = {}, Maid = Maid.new(), Enabled = false}, ESP)
	self.Folder = Create("Folder", {Name = HttpService:GenerateGUID(false), Parent = Compat.GetParent()})
	self.Maid:Give(self.Folder)
	return self
end
function ESP:_targets()
	local c, out = self.Cfg, {}
	if c.Mode == "Players" or not c.Mode then
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= LocalPlayer and p.Character and not (c.TeamCheck and p.Team == LocalPlayer.Team) then table.insert(out, {Inst = p.Character, Name = p.DisplayName}) end
		end
	else
		self.Finder = self.Finder or Finder.new(c)
		for _, e in ipairs(self.Finder:All()) do table.insert(out, {Inst = e.Instance, Name = e.Instance.Name}) end
	end
	return out
end
function ESP:Enable()
	if self.Enabled then return self end
	self.Enabled = true
	local c = self.Cfg
	local acc = 0
	self.Conn = RunService.Heartbeat:Connect(function(dt)
		acc = acc + dt
		if acc < (c.Interval or 0.2) then return end
		acc = 0
		local seen = {}
		for _, t in ipairs(self:_targets()) do
			local inst = t.Inst
			local part = inst:IsA("Model") and (inst:FindFirstChild("HumanoidRootPart") or inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart")) or inst
			if part then
				local d = Char.DistanceTo(part)
				if not c.MaxDistance or d <= c.MaxDistance then
					seen[inst] = true
					local it = self.Items[inst]
					if not it then
						it = {}
						if c.Highlight ~= false then
							it.H = Create("Highlight", {Adornee = inst, FillColor = c.Color or Theme.Current.Accent, FillTransparency = c.FillTransparency or 0.75, OutlineColor = c.Color or Theme.Current.Accent, Parent = self.Folder})
						end
						if c.ShowName ~= false or c.ShowDistance or c.ShowHealth then
							it.B = Create("BillboardGui", {Adornee = part, AlwaysOnTop = true, Size = UDim2.fromOffset(160, 36), StudsOffset = Vector3.new(0, 3, 0), Parent = self.Folder})
							it.L = Create("TextLabel", {BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = c.Color or Color3.new(1, 1, 1), TextStrokeTransparency = 0.5, Parent = it.B})
						end
						self.Items[inst] = it
					end
					if it.L then
						local txt = (c.ShowName ~= false) and t.Name or ""
						if c.ShowDistance then txt = txt .. " [" .. math.floor(d) .. "m]" end
						local hum = inst:IsA("Model") and inst:FindFirstChildOfClass("Humanoid")
						if c.ShowHealth and hum then txt = txt .. " " .. math.floor(hum.Health) .. "hp" end
						it.L.Text = txt
					end
				end
			end
		end
		for inst, it in pairs(self.Items) do
			if not seen[inst] then
				if it.H then it.H:Destroy() end
				if it.B then it.B:Destroy() end
				self.Items[inst] = nil
			end
		end
	end)
	self.Maid:Give(self.Conn)
	return self
end
function ESP:Disable()
	self.Enabled = false
	if self.Conn then
		self.Conn:Disconnect()
		self.Conn = nil
	end
	for inst, it in pairs(self.Items) do
		if it.H then it.H:Destroy() end
		if it.B then it.B:Destroy() end
		self.Items[inst] = nil
	end
	return self
end
function ESP:Destroy()
	self:Disable()
	if self.Finder then self.Finder:Destroy() end
	self.Maid:Clean()
end

-- Utilidades de jugador (secciones con toggles/sliders listos)
Auto.Player = {}
function Auto.Player:Section(c)
	local defaults = {}
	local hum = Char.Humanoid()
	defaults.WalkSpeed, defaults.JumpPower = hum and hum.WalkSpeed or 16, hum and hum.JumpPower or 50
	local ws, jp = defaults.WalkSpeed, defaults.JumpPower
	local wsT = c:AddToggle({Title = "WalkSpeed", Flag = "Nova_WalkSpeed"})
	local wsS = c:AddSlider({Title = "Velocidad", Min = 16, Max = 200, Default = 50, Flag = "Nova_WalkSpeedValue"})
	local jpT = c:AddToggle({Title = "JumpPower", Flag = "Nova_JumpPower"})
	local jpS = c:AddSlider({Title = "Fuerza de salto", Min = 50, Max = 300, Default = 100, Flag = "Nova_JumpPowerValue"})
	local loop = Loops:Create("playerstats", {Interval = 0.1, Mode = "Wait", Fn = function()
		local h = Char.Humanoid()
		if not h then return end
		if wsT.Value then h.WalkSpeed = wsS.Value end
		if jpT.Value then
			h.UseJumpPower = true
			h.JumpPower = jpS.Value
		end
	end})
	loop:Start()
	wsT:OnChanged(function(v) if not v then local h = Char.Humanoid() if h then h.WalkSpeed = ws end end end)
	jpT:OnChanged(function(v) if not v then local h = Char.Humanoid() if h then h.JumpPower = jp end end end)
	local noclip = Loops:Create("noclip", {Mode = "Stepped", Fn = function()
		local ch = Char.Get()
		if ch then
			for _, p in ipairs(ch:GetDescendants()) do
				if p:IsA("BasePart") and p.CanCollide then p.CanCollide = false end
			end
		end
	end})
	c:AddToggle({Title = "Noclip", Flag = "Nova_Noclip", Callback = function(v) if v then noclip:Start() else noclip:Stop() end end})
	local jconn
	c:AddToggle({Title = "Salto infinito", Flag = "Nova_InfJump", Callback = function(v)
		if jconn then jconn:Disconnect() jconn = nil end
		if v then
			jconn = UserInputService.JumpRequest:Connect(function()
				local h = Char.Humanoid()
				if h then h:ChangeState(Enum.HumanoidStateType.Jumping) end
			end)
		end
	end}).Maid:Give(function() if jconn then jconn:Disconnect() end end)
	-- Fly con LinearVelocity + AlignOrientation
	local flySpeed = c:AddSlider({Title = "Velocidad de vuelo", Min = 10, Max = 200, Default = 60, Flag = "Nova_FlySpeed"})
	local flyObjs, flyConn
	local function stopFly()
		if flyConn then flyConn:Disconnect() flyConn = nil end
		for _, o2 in ipairs(flyObjs or {}) do o2:Destroy() end
		flyObjs = nil
		local h = Char.Humanoid()
		if h then h.PlatformStand = false end
	end
	c:AddToggle({Title = "Volar", Flag = "Nova_Fly", Keybind = Enum.KeyCode.F, Callback = function(v)
		stopFly()
		if not v then return end
		local r, h = Char.Root(), Char.Humanoid()
		if not (r and h) then return end
		local att = Create("Attachment", {Parent = r})
		local lv = Create("LinearVelocity", {Attachment0 = att, MaxForce = 1e7, VelocityConstraintMode = Enum.VelocityConstraintMode.Vector, VectorVelocity = Vector3.zero, RelativeTo = Enum.ActuatorRelativeTo.World, Parent = r})
		local ao = Create("AlignOrientation", {Attachment0 = att, Mode = Enum.OrientationAlignmentMode.OneAttachment, MaxTorque = 1e7, Responsiveness = 50, Parent = r})
		flyObjs = {att, lv, ao}
		h.PlatformStand = true
		flyConn = RunService.RenderStepped:Connect(function()
			local cam = workspace.CurrentCamera
			local d = Vector3.zero
			if UserInputService:IsKeyDown(Enum.KeyCode.W) then d = d + cam.CFrame.LookVector end
			if UserInputService:IsKeyDown(Enum.KeyCode.S) then d = d - cam.CFrame.LookVector end
			if UserInputService:IsKeyDown(Enum.KeyCode.D) then d = d + cam.CFrame.RightVector end
			if UserInputService:IsKeyDown(Enum.KeyCode.A) then d = d - cam.CFrame.RightVector end
			if UserInputService:IsKeyDown(Enum.KeyCode.Space) then d = d + Vector3.yAxis end
			if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then d = d - Vector3.yAxis end
			lv.VectorVelocity = d.Magnitude > 0 and d.Unit * flySpeed.Value or Vector3.zero
			ao.CFrame = cam.CFrame
		end)
	end}).Maid:Give(stopFly)
	-- Spectate y teleport a jugador
	local pd = c:AddPlayerDropdown({Title = "Jugador"})
	c:AddToggle({Title = "Espectear", Callback = function(v)
		local cam = workspace.CurrentCamera
		local p = pd:GetPlayer()
		if v and p and p.Character then cam.CameraSubject = p.Character:FindFirstChildOfClass("Humanoid") else cam.CameraSubject = Char.Humanoid() end
	end})
	c:AddButton({Title = "Teleport al jugador", Callback = function()
		local p = pd:GetPlayer()
		local r = p and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if r then Char.SafeTeleport(r.CFrame * CFrame.new(0, 0, 3)) else Lib:Notify({Type = "warning", Content = "Selecciona un jugador"}) end
	end})
	return c
end

-- ServerHop
function Auto.ServerHop()
	local url = ("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100"):format(game.PlaceId)
	local body = Compat.HttpGet(url)
	if not body then return false end
	local ok, d = pcall(HttpService.JSONDecode, HttpService, body)
	if not ok or not d or not d.data then return false end
	for _, s in ipairs(d.data) do
		if s.id ~= game.JobId and s.playing < s.maxPlayers then
			if Compat.queue and Lib.ReloadUrl then pcall(Compat.queue, ("loadstring(game:HttpGet(%q))()"):format(Lib.ReloadUrl)) end
			pcall(TeleportService.TeleportToPlaceInstance, TeleportService, game.PlaceId, s.id, LocalPlayer)
			return true
		end
	end
	return false
end

-- Presets: automatizaciones prediseñadas
Auto.Presets = {}
local P = Auto.Presets
function P.AntiAFK(c, o)
	o = o or {}
	local conn
	return c:AddToggle({Title = o.Title or "Anti AFK", Default = o.Default, Flag = o.Flag or "Nova_AntiAFK", Callback = function(v)
		if conn then conn:Disconnect() conn = nil end
		if v then
			conn = LocalPlayer.Idled:Connect(function()
				pcall(function()
					local vu = game:GetService("VirtualUser")
					vu:CaptureController()
					vu:ClickButton2(Vector2.zero)
				end)
			end)
		end
	end}).Maid:Give(function() if conn then conn:Disconnect() end end)
end
function P.AutoClick(c, o)
	o = o or {}
	local tog = c:AddToggle({Title = o.Title or "Auto Click", Flag = o.Flag or "Nova_AutoClick"})
	local cps = c:AddSlider({Title = "Clicks por segundo", Min = 1, Max = 30, Default = o.CPS or 10, Flag = (o.Flag or "Nova_AutoClick") .. "_CPS"})
	local loop
	loop = Loops:Create("autoclick_" .. (o.Flag or "x"), {Mode = "Wait", Interval = 0.1, Fn = function()
		Input.Click()
		loop.Interval = 1 / cps.Value
	end})
	tog:OnChanged(function(v) if v then loop:Start() else loop:Stop() end end)
	tog.Maid:Give(loop)
	return tog
end
function P.AutoRejoin(c, o)
	o = o or {}
	local conn
	return c:AddToggle({Title = o.Title or "Auto Rejoin", Flag = o.Flag or "Nova_AutoRejoin", Callback = function(v)
		if conn then conn:Disconnect() conn = nil end
		if v then
			conn = GuiService.ErrorMessageChanged:Connect(function()
				task.wait(2)
				pcall(TeleportService.Teleport, TeleportService, game.PlaceId, LocalPlayer)
			end)
		end
	end}).Maid:Give(function() if conn then conn:Disconnect() end end)
end
function P.ServerHop(c, o)
	return c:AddButton({Title = (o and o.Title) or "Server Hop", Callback = function()
		if not Auto.ServerHop() then Lib:Notify({Type = "error", Content = "No se encontro otro servidor"}) end
	end})
end
function P.AutoEquip(c, o)
	o = o or {}
	local loop
	return c:AddToggle({Title = o.Title or "Auto Equip", Flag = o.Flag or "Nova_AutoEquip", Callback = function(v)
		if loop then loop:Destroy() loop = nil end
		if v then
			loop = Loops:Create("autoequip", {Mode = "Wait", Interval = o.Interval or 1, Fn = function() Char.EquipTool(o.Tool) end})
			loop:Start()
		end
	end}).Maid:Give(function() if loop then loop:Destroy() end end)
end
function P.AutoCollect(c, o)
	o = o or {}
	return c:AddAutomatedToggle({
		Title = o.Title or "Auto Collect", Flag = o.Flag or "Nova_AutoCollect", Icon = o.Icon or "coins", Interval = o.Interval or 0.15,
		Target = {Search = o.Search or {Name = "Coin", NameMode = "Partial"}},
		Movement = o.Movement or {Mode = "Tween", Speed = 120, Distance = 2},
		Actions = o.Actions or {{Type = "Touch"}, {Type = "Prompt"}, {Type = "ClickDetector"}},
		OnNoTargets = o.OnNoTargets or "Wait",
	})
end
function P.AutoTeleport(c, o)
	o = o or {}
	return c:AddAutomatedToggle({
		Title = o.Title or "Auto Teleport", Flag = o.Flag or "Nova_AutoTeleport", Interval = o.Interval or 2,
		Run = function()
			for _, p in ipairs(o.Points or {}) do
				if not Char.SafeTeleport(p) then break end
				task.wait(o.Wait or 1)
			end
		end,
	})
end
-- Bucles de remote: AutoSell, AutoUpgrade, AutoRebirth, AutoClaim, AutoOpen, AutoHeal, AutoBuy...
local function RemoteLoop(defaultTitle)
	return function(c, o)
		o = o or {}
		local r = Auto:Remote(o.Remote, {RateLimit = o.RateLimit})
		return c:AddAutomatedToggle({
			Title = o.Title or defaultTitle, Flag = o.Flag or ("Nova_" .. defaultTitle:gsub("%s", "")), Interval = o.Interval or 1,
			Run = function() r:Fire(table.unpack(o.Args or {})) end,
		})
	end
end
for _, n in ipairs({"Auto Sell", "Auto Upgrade", "Auto Rebirth", "Auto Claim", "Auto Quest", "Auto Open", "Auto Heal", "Auto Buy"}) do
	P[n:gsub("%s", "")] = RemoteLoop(n)
end
P.AutoRespawn = function(c, o)
	o = o or {}
	local conn
	return c:AddToggle({Title = o.Title or "Auto Respawn", Flag = o.Flag or "Nova_AutoRespawn", Callback = function(v)
		if conn then conn:Disconnect() conn = nil end
		if v then
			conn = LocalPlayer.CharacterAdded:Connect(function(ch)
				task.wait(0.5)
				if o.Position then Char.SafeTeleport(o.Position) end
			end)
		end
	end}).Maid:Give(function() if conn then conn:Disconnect() end end)
end

Lib.Maid:Give(function() Auto.Maid:Clean() end)
Lib.Components = Components
return Lib
