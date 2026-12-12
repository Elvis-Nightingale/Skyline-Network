--!nocheck
-- ScriptNow UI v1 - a small, dependency-free UI library for Roblox executors.
-- Load: local SN = loadstring(game:HttpGet("https://scriptnow.net/ui/v1.luau"))()
-- Look (since 1.1): a see-through dark window with a sidebar, a
-- search box, a profile card, red-lit rows for toggles that are on, and
-- green switches. Its own look uses no images besides the player's avatar
-- (drawn icons everywhere else), so nothing breaks when asset fetches are
-- blocked. CreateImage (1.1.4) shows a picture the script picks.
-- Re-running a script that loads it destroys the previous ScriptNow UI window.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")
local HttpService = game:GetService("HttpService")

local env = (typeof(getgenv) == "function" and getgenv()) or _G
if env.__ScriptNowUI and type(env.__ScriptNowUI.Reset) == "function" then
	pcall(env.__ScriptNowUI.Reset, env.__ScriptNowUI)
end

local SN = { Version = "1.1.5", Flags = {}, _windows = {}, _guis = {} }
env.__ScriptNowUI = SN

----------------------------------------------------------------------------
-- Themes. Glass is how see-through the window is (0 = solid). Switch is the
-- colour of a toggle that's on. Everything else (row tints, rims) is worked
-- out from these in look(), so a custom theme table only needs the keys it
-- changes.
----------------------------------------------------------------------------

local THEMES = {
	Dark = {
		Background = Color3.fromRGB(10, 10, 11),
		Sidebar = Color3.fromRGB(5, 5, 6),
		Element = Color3.fromRGB(30, 30, 33),
		ElementHover = Color3.fromRGB(44, 44, 48),
		Well = Color3.fromRGB(62, 62, 67),
		Text = Color3.fromRGB(255, 255, 255),
		SubText = Color3.fromRGB(176, 176, 182),
		Accent = Color3.fromRGB(226, 44, 62),
		AccentText = Color3.fromRGB(255, 255, 255),
		Switch = Color3.fromRGB(52, 199, 89),
		Glass = 0.1,
	},
	Midnight = {
		Background = Color3.fromRGB(16, 18, 28),
		Sidebar = Color3.fromRGB(9, 10, 16),
		Element = Color3.fromRGB(36, 40, 58),
		ElementHover = Color3.fromRGB(48, 53, 76),
		Well = Color3.fromRGB(66, 72, 98),
		Text = Color3.fromRGB(255, 255, 255),
		SubText = Color3.fromRGB(196, 202, 222),
		Accent = Color3.fromRGB(129, 140, 248),
		AccentText = Color3.fromRGB(255, 255, 255),
		Switch = Color3.fromRGB(52, 199, 89),
		Glass = 0.14,
	},
	Light = {
		Background = Color3.fromRGB(246, 246, 248),
		Sidebar = Color3.fromRGB(232, 232, 236),
		Element = Color3.fromRGB(255, 255, 255),
		ElementHover = Color3.fromRGB(240, 240, 243),
		Well = Color3.fromRGB(205, 205, 210),
		Text = Color3.fromRGB(18, 18, 20),
		SubText = Color3.fromRGB(90, 90, 98),
		Accent = Color3.fromRGB(214, 36, 54),
		AccentText = Color3.fromRGB(255, 255, 255),
		Switch = Color3.fromRGB(40, 180, 80),
		Glass = 0.08,
	},
}
SN.Themes = THEMES

-- Derived look for a theme, cached on the theme table itself.
local function look(t)
	if rawget(t, "__look") then
		return rawget(t, "__look")
	end
	local bg = t.Background
	local light = (bg.R * 0.299 + bg.G * 0.587 + bg.B * 0.114) > 0.5
	local glass = math.clamp(tonumber(t.Glass) or 0.1, 0, 0.9)
	local L = {
		light = light,
		glass = glass,
		-- Rows are tinted glass too, a little less see-through than the window.
		rowT = light and 0.15 or 0.3,
		rowHoverT = light and 0.05 or 0.1,
		-- A toggle that's on lights its row with the accent, fading to the right.
		onFill = t.Accent:Lerp(bg, light and 0.2 or 0.5),
		sideT = math.clamp(glass + (light and 0.35 or 0.25), 0, 1),
		field = light and t.Sidebar or t.Sidebar:Lerp(bg, 0.2),
		rim = t.Text,
		rimT = light and 0.88 or 0.92,
		rimHoverT = light and 0.8 or 0.84,
		shadowT = light and 0.8 or 0.5,
		dim = t.SubText,
	}
	rawset(t, "__look", L)
	return L
end

local function font(weight)
	return Font.new("rbxasset://fonts/families/BuilderSans.json", weight, Enum.FontStyle.Normal)
end
local FONT = font(Enum.FontWeight.Medium)
local FONT_SEMI = font(Enum.FontWeight.SemiBold)
local FONT_BOLD = font(Enum.FontWeight.Bold)

local EASE = TweenInfo.new(0.18, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

----------------------------------------------------------------------------
-- Helpers
----------------------------------------------------------------------------

local function new(class, props, children)
	local obj = Instance.new(class)
	for k, v in pairs(props or {}) do
		if k ~= "Parent" then
			obj[k] = v
		end
	end
	for _, child in ipairs(children or {}) do
		child.Parent = obj
	end
	if props and props.Parent then
		obj.Parent = props.Parent
	end
	return obj
end

local function corner(r)
	return new("UICorner", { CornerRadius = UDim.new(0, r or 4) })
end

local function pad(t, r, b, l)
	return new("UIPadding", {
		PaddingTop = UDim.new(0, t),
		PaddingRight = UDim.new(0, r or t),
		PaddingBottom = UDim.new(0, b or t),
		PaddingLeft = UDim.new(0, l or r or t),
	})
end

local function list(gap, dir)
	return new("UIListLayout", {
		Padding = UDim.new(0, gap or 6),
		FillDirection = dir or Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
end

local function tween(obj, props, t, style)
	local info = (t == nil and style == nil) and EASE
		or TweenInfo.new(t or 0.18, style or Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	local tw = TweenService:Create(obj, info, props)
	tw:Play()
	return tw
end

-- Hairline rim instead of a hard edge.
local function rim(parent, t, transparency)
	local L = look(t)
	return new("UIStroke", {
		Parent = parent,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = L.rim,
		Transparency = transparency or L.rimT,
		Thickness = 1,
	})
end

-- A soft shadow from a few stacked, rounded, mostly clear black frames
-- behind `parent`'s content area. (The old 9-slice sprite could render as a
-- grey slab.) Returns the holder so callers can move it.
local function softShadow(parent, radius, z)
	local holder = new("Frame", {
		Parent = parent,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 1, 0),
		ZIndex = z or 0,
	})
	for i, step in ipairs({ { 2, 0.82 }, { 5, 0.88 }, { 9, 0.93 }, { 14, 0.96 } }) do
		local grow = step[1]
		new("Frame", {
			Parent = holder,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, math.floor(grow / 2)),
			Size = UDim2.new(1, grow * 2, 1, grow * 2),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = step[2],
			BorderSizePixel = 0,
			ZIndex = z or 0,
		}, { corner(radius + grow) })
	end
	return holder
end

-- A row's hover: its glass gets a little less see-through.
local function rowHover(area, f, t)
	local L = look(t)
	area.MouseEnter:Connect(function()
		if not f:GetAttribute("lit") then
			tween(f, { BackgroundTransparency = L.rowHoverT })
		end
	end)
	area.MouseLeave:Connect(function()
		if not f:GetAttribute("lit") then
			tween(f, { BackgroundTransparency = L.rowT })
		end
	end)
end

-- Icons drawn from small rotated bars, so they need no images.
local function bar(parent, color, w, h, x, y, rot)
	return new("Frame", {
		Parent = parent,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, x or 0, 0.5, y or 0),
		Size = UDim2.fromOffset(w, h),
		Rotation = rot or 0,
		BackgroundColor3 = color,
		BorderSizePixel = 0,
	}, { corner(1) })
end

-- A "v" chevron; rotate the returned holder 180 to point it up.
local function chevron(parent, color, transparency)
	local holder = new("Frame", {
		Parent = parent,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(12, 12),
	})
	local a = bar(holder, color, 7, 2, -2, 0, 45)
	local b = bar(holder, color, 7, 2, 2, 0, -45)
	a.BackgroundTransparency = transparency or 0
	b.BackgroundTransparency = transparency or 0
	return holder
end

----------------------------------------------------------------------------
-- Icons: Lucide, as uploaded to Roblox (the set Fluent uses). Icon accepts a
-- name from ICONS ("swords", "lucide-eye"), an rbxassetid / number, or an
-- emoji: known emojis become the matching icon, others show as text.
----------------------------------------------------------------------------

local ICONS = {
	["activity"] = 10709752035,
	["arrow-up"] = 10709768939,
	["axe"] = 10709769508,
	["bell"] = 10709775704,
	["bomb"] = 10709781460,
	["bot"] = 10709782230,
	["box"] = 10709782497,
	["bug"] = 10709782845,
	["camera"] = 10709789686,
	["car"] = 10709789810,
	["chevrons-up"] = 10709797622,
	["code"] = 10709810463,
	["coins"] = 10709811110,
	["crosshair"] = 10709818534,
	["eye"] = 10723346959,
	["flag"] = 10723375890,
	["flame"] = 10723376114,
	["gamepad-2"] = 10723395215,
	["gauge"] = 10723395708,
	["gem"] = 10723396000,
	["gift"] = 10723396402,
	["globe"] = 10723404337,
	["hand"] = 10723405649,
	["heart"] = 10723406885,
	["home"] = 10723407389,
	["info"] = 10723415903,
	["key"] = 10723416652,
	["layers"] = 10723424505,
	["layout-grid"] = 10723424838,
	["list"] = 10723433811,
	["lock"] = 10723434711,
	["map"] = 10734886202,
	["map-pin"] = 10734886004,
	["moon"] = 10734897102,
	["mouse-pointer-2"] = 10734898194,
	["move"] = 10734900011,
	["music"] = 10734905958,
	["navigation"] = 10734906744,
	["package"] = 10734909540,
	["palette"] = 10734910430,
	["person-standing"] = 10734920149,
	["plane"] = 10734922971,
	["rocket"] = 10734934585,
	["scan"] = 10734942565,
	["search"] = 10734943674,
	["settings"] = 10734950309,
	["shield"] = 10734951847,
	["shopping-cart"] = 10734952479,
	["skull"] = 10734962068,
	["sprout"] = 10734965572,
	["star"] = 10734966248,
	["sun"] = 10734974297,
	["sword"] = 10734975486,
	["swords"] = 10734975692,
	["target"] = 10734977012,
	["terminal"] = 10734982144,
	["trophy"] = 10747363809,
	["user"] = 10747373176,
	["users"] = 10747373426,
	["wind"] = 10747382750,
	["wrench"] = 10747383470,
}
-- Emojis older scripts pass as Icon, shown as the matching icon instead.
local EMOJI_ICONS = {
	["⚔"] = "swords",
	["🗡"] = "sword",
	["🏃"] = "person-standing",
	["🚶"] = "person-standing",
	["👤"] = "user",
	["👥"] = "users",
	["👁"] = "eye",
	["👀"] = "eye",
	["⚙"] = "settings",
	["🏠"] = "home",
	["🏡"] = "home",
	["⭐"] = "star",
	["🌟"] = "star",
	["🛡"] = "shield",
	["📦"] = "package",
	["🗺"] = "map",
	["📍"] = "map-pin",
	["🌍"] = "globe",
	["🌎"] = "globe",
	["🌐"] = "globe",
	["🎨"] = "palette",
	["🔥"] = "flame",
	["❤"] = "heart",
	["ℹ"] = "info",
	["📋"] = "list",
	["🎮"] = "gamepad-2",
	["💰"] = "coins",
	["🪙"] = "coins",
	["💵"] = "coins",
	["🛒"] = "shopping-cart",
	["🎵"] = "music",
	["🎶"] = "music",
	["🔔"] = "bell",
	["💻"] = "code",
	["⌨"] = "terminal",
	["🐛"] = "bug",
	["🔧"] = "wrench",
	["🛠"] = "wrench",
	["🔨"] = "wrench",
	["🔍"] = "search",
	["🔎"] = "search",
	["🚗"] = "car",
	["✈"] = "plane",
	["💀"] = "skull",
	["☠"] = "skull",
	["🏆"] = "trophy",
	["🎁"] = "gift",
	["🔑"] = "key",
	["🔒"] = "lock",
	["☀"] = "sun",
	["🌙"] = "moon",
	["📷"] = "camera",
	["🖱"] = "mouse-pointer-2",
	["🚀"] = "rocket",
	["🤖"] = "bot",
	["💎"] = "gem",
	["🚩"] = "flag",
	["🏁"] = "flag",
	["💣"] = "bomb",
	["🪓"] = "axe",
	["🌱"] = "sprout",
	["🌿"] = "sprout",
	["🎯"] = "target",
	["⚡"] = "activity",
	["💨"] = "wind",
	["🧭"] = "navigation",
	["📈"] = "activity",
	["📊"] = "layout-grid",
	["🧱"] = "box",
	["✋"] = "hand",
	["🖐"] = "hand",
	["⏱"] = "gauge",
	["🏎"] = "gauge",
	["⬆"] = "arrow-up",
}

-- Returns an image ("rbxassetid://...") or nil, plus emoji text to fall back
-- on when it isn't a known icon.
local function resolveIcon(icon)
	if type(icon) == "number" then
		return "rbxassetid://" .. tostring(icon)
	end
	if type(icon) ~= "string" or icon == "" then
		return nil
	end
	if string.find(icon, "^rbxassetid://") or string.find(icon, "^rbxthumb://") then
		return icon
	end
	local key = string.lower(string.gsub(icon, "^lucide%-", ""))
	if ICONS[key] then
		return "rbxassetid://" .. ICONS[key]
	end
	local bare = string.gsub(icon, "\239\184\143", "") -- drop the emoji variation selector
	bare = string.gsub(bare, "%s", "")
	-- Match on the first character too, so variants like a gendered or
	-- skin-toned emoji still find their icon.
	local ok, first = pcall(function()
		return utf8.char(utf8.codepoint(bare, 1))
	end)
	local name = EMOJI_ICONS[bare] or (ok and EMOJI_ICONS[first])
	if name then
		return "rbxassetid://" .. ICONS[name]
	end
	if (utf8.len(icon) or 99) <= 3 then
		return nil, icon
	end
	return nil
end
SN.Icons = ICONS

local function fire(cb, ...)
	if type(cb) ~= "function" then
		return
	end
	task.spawn(function(...)
		local ok, err = pcall(cb, ...)
		if not ok then
			warn("[scriptnow UI] callback error: " .. tostring(err))
		end
	end, ...)
end

local function opt(o, ...)
	if type(o) ~= "table" then
		return {}
	end
	return o
end

local function protect(gui)
	pcall(function()
		if typeof(syn) == "table" and typeof(syn.protect_gui) == "function" then
			syn.protect_gui(gui)
		elseif typeof(protectgui) == "function" then
			protectgui(gui)
		end
	end)
end

local function mountGui(name, order)
	local gui = new("ScreenGui", {
		Name = name,
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = order or 9999,
	})
	protect(gui)
	local parented = false
	-- gethui under the names different executors use for it.
	local hui = (typeof(gethui) == "function" and gethui)
		or (typeof(get_hidden_gui) == "function" and get_hidden_gui)
		or (typeof(gethiddengui) == "function" and gethiddengui)
	if hui then
		parented = pcall(function()
			gui.Parent = hui()
		end) and gui.Parent ~= nil
	end
	if not parented then
		parented = pcall(function()
			gui.Parent = CoreGui
		end) and gui.Parent ~= nil
	end
	if not parented then
		local lp = Players.LocalPlayer
		if not lp then
			Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
			lp = Players.LocalPlayer
		end
		gui.Parent = lp and lp:WaitForChild("PlayerGui")
	end
	table.insert(SN._guis, gui)
	return gui
end

-- Mouse buttons a Keybind can take (left click stays free for the UI).
local MOUSE_BINDS = {
	[Enum.UserInputType.MouseButton2] = "RMB",
	[Enum.UserInputType.MouseButton3] = "MMB",
}

local function keyName(key)
	if key == nil then
		return "None"
	end
	if MOUSE_BINDS[key] then
		return MOUSE_BINDS[key]
	end
	if typeof(key) == "EnumItem" then
		return key.Name
	end
	return tostring(key)
end


----------------------------------------------------------------------------
-- Notifications (work without a window)
----------------------------------------------------------------------------

local notifyHolder
local function getNotifyHolder()
	if notifyHolder and notifyHolder.Parent then
		return notifyHolder
	end
	local gui = mountGui("ScriptNowUI_Notify", 10000)
	notifyHolder = new("Frame", {
		Parent = gui,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -18, 1, -18),
		Size = UDim2.new(0, 270, 1, -36),
	}, {
		new("UIListLayout", {
			Padding = UDim.new(0, 8),
			SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Bottom,
		}),
	})
	return notifyHolder
end

local NOTIFY_MAX = 5
local notifyCount = 0
local notifyShown = {} -- oldest first
function SN:Notify(o)
	if type(o) == "string" then
		o = { Content = o }
	end
	o = opt(o)
	-- The newest open window's theme, so a Light hub gets light notices.
	local last = SN._windows[#SN._windows]
	local theme = last and last._theme or THEMES.Dark
	local L = look(theme)
	local duration = tonumber(o.Duration) or 4
	local holder = getNotifyHolder()
	notifyCount += 1
	local wrap = new("Frame", {
		Parent = holder,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		LayoutOrder = notifyCount,
	})
	local card = new("Frame", {
		Parent = wrap,
		BackgroundColor3 = theme.Background,
		BackgroundTransparency = L.glass,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Position = UDim2.new(1, 48, 0, 0),
		ZIndex = 1,
	}, { corner(8) })
	rim(card, theme)
	-- Soft drop shadow instead of an outline. A sibling, not a child: a
	-- child would draw over the card. sync() keeps it under the card.
	local shadow = softShadow(wrap, 8, 0)
	new("Frame", {
		Parent = card,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		ZIndex = 2,
	}, {
		pad(9, 12, 12, 12),
		list(3),
		new("TextLabel", {
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 16),
			FontFace = FONT_SEMI,
			TextSize = 14,
			TextColor3 = theme.Text,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Text = tostring(o.Title or "Notice"),
			LayoutOrder = 1,
			ZIndex = 2,
		}),
		new("TextLabel", {
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			FontFace = FONT,
			TextSize = 13,
			TextWrapped = true,
			TextColor3 = theme.SubText,
			TextTransparency = 0.15,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = tostring(o.Content or ""),
			LayoutOrder = 2,
			ZIndex = 2,
		}),
	})
	-- Time left, as a thin accent line along the bottom.
	local timer = new("Frame", {
		Parent = card,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 12, 1, -6),
		Size = UDim2.new(1, -24, 0, 2),
		BackgroundColor3 = theme.Accent,
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		ZIndex = 3,
	}, { corner(1) })
	-- Click to dismiss early.
	local hit = new("TextButton", {
		Parent = card,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 1, 0),
		Text = "",
		ZIndex = 4,
	})
	-- The wrap takes the card's height, so the shadow doesn't push the
	-- stack apart.
	local function sync()
		local hgt = card.AbsoluteSize.Y
		wrap.Size = UDim2.new(1, 0, 0, hgt)
		shadow.Size = UDim2.new(1, 0, 0, hgt)
		shadow.Position = card.Position
	end
	card:GetPropertyChangedSignal("AbsoluteSize"):Connect(sync)
	card:GetPropertyChangedSignal("Position"):Connect(sync)
	sync()

	local entry = { wrap = wrap }
	local function dismiss()
		if entry.gone then
			return
		end
		entry.gone = true
		for i, e in ipairs(notifyShown) do
			if e == entry then
				table.remove(notifyShown, i)
				break
			end
		end
		if not card.Parent then
			return
		end
		tween(card, { Position = UDim2.new(1, 48, 0, 0) }, 0.25, Enum.EasingStyle.Quint)
		task.delay(0.26, function()
			wrap:Destroy()
		end)
	end
	entry.dismiss = dismiss
	hit.MouseButton1Click:Connect(dismiss)
	table.insert(notifyShown, entry)
	while #notifyShown > NOTIFY_MAX do
		notifyShown[1].dismiss()
	end
	tween(card, { Position = UDim2.new(0, 0, 0, 0) }, 0.35, Enum.EasingStyle.Quint)
	TweenService:Create(timer, TweenInfo.new(duration, Enum.EasingStyle.Linear), { Size = UDim2.new(0, 0, 0, 2) }):Play()
	task.delay(duration, dismiss)
end

----------------------------------------------------------------------------
-- Elements (shared by Tab and Section containers)
----------------------------------------------------------------------------

local Elements = {}
Elements.__index = Elements

local ROW = 30

-- Rows the window's search box can filter, with the label to match on.
local function searchable(self, f, label)
	table.insert(self._window._searchables, { frame = f, label = label, tab = self._tab, section = self._section })
end

-- A row: rounded tinted glass.
local function row(self, height)
	local t = self._theme
	self._order += 1
	return new("Frame", {
		Parent = self._container,
		BackgroundColor3 = t.Element,
		BackgroundTransparency = look(t).rowT,
		Size = UDim2.new(1, 0, 0, height or ROW),
		LayoutOrder = self._order,
	}, { corner(4) })
end

local function rowLabel(parent, t, text, size)
	return new("TextLabel", {
		Parent = parent,
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 10, 0, 0),
		Size = size or UDim2.new(1, -20, 1, 0),
		FontFace = FONT,
		TextSize = 14,
		TextColor3 = t.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = tostring(text or ""),
	})
end

-- The dark inset used by inputs and keybinds. Its rim turns white while it
-- has focus or is listening.
local function field(parent, t, class, props)
	local L = look(t)
	props.Parent = parent
	props.BackgroundColor3 = L.field
	props.BackgroundTransparency = L.light and 0 or 0.25
	local box = new(class, props, { corner(4) })
	local st = rim(box, t)
	local function focus(on)
		tween(st, {
			Transparency = on and 0.45 or L.rimT,
			Color = on and (L.light and t.Text or Color3.new(1, 1, 1)) or L.rim,
		})
	end
	return box, focus
end

local function unflag(h)
	if h._flag and SN.Flags[h._flag] == h then
		SN.Flags[h._flag] = nil
	end
end

local function baseHandle(frame, label)
	local h = {}
	function h:SetText(text)
		if label then
			label.Text = tostring(text)
		end
	end
	function h:SetVisible(v)
		frame.Visible = v and true or false
	end
	function h:Destroy()
		unflag(h)
		frame:Destroy()
	end
	h.Instance = frame
	return h
end

-- Flagged elements are what configs save. `save` turns the value into
-- something JSON can hold; `load` puts a saved value back.
local function registerFlag(o, handle, window, save, load)
	if type(o.Flag) == "string" and o.Flag ~= "" then
		handle._flag = o.Flag
		handle._window = window
		handle._save = save or function()
			return handle:Get()
		end
		handle._load = load or function(v)
			if v ~= handle:Get() then
				handle:Set(v)
			end
		end
		SN.Flags[o.Flag] = handle
		table.insert(window._flagged, handle)
	end
end

-- AutoSave: a flagged value changed, so save the "default" config a second
-- later (one save per burst of changes). Off until the script's first
-- Window:LoadConfig(), so creating elements can't overwrite the saved file
-- with their defaults, and off while loading or closing.
local function markDirty(h)
	local w = h._window
	if not (w and h._flag and w._autoSave and w._autoArmed) or w._loading or w._destroyed then
		return
	end
	w._savePending = true
	w._saveToken += 1
	local token = w._saveToken
	task.delay(1, function()
		if w._saveToken == token and w._savePending and not w._destroyed then
			w:SaveConfig()
		end
	end)
end


function Elements:CreateButton(o)
	o = opt(o)
	local t = self._theme
	local L = look(t)
	local f = row(self)
	local label = rowLabel(f, t, o.Name or "Button", UDim2.new(1, -40, 1, 0))
	local icon = chevron(f, t.Text, 0.5)
	icon.Rotation = -90
	local btn = new("TextButton", {
		Parent = f,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 1, 0),
		Text = "",
		AutoButtonColor = false,
	})
	rowHover(btn, f, t)
	btn.MouseButton1Click:Connect(function()
		-- A quick red flash, like a toggle lighting up.
		f.BackgroundColor3 = L.onFill
		f.BackgroundTransparency = 0.15
		tween(f, { BackgroundColor3 = t.Element, BackgroundTransparency = L.rowHoverT }, 0.4)
		icon.Position = UDim2.new(1, -6, 0.5, 0)
		tween(icon, { Position = UDim2.new(1, -10, 0.5, 0) }, 0.3)
		fire(o.Callback)
	end)
	searchable(self, f, label)
	local h = baseHandle(f, label)
	function h:Fire()
		fire(o.Callback)
	end
	return h
end

function Elements:CreateToggle(o)
	o = opt(o)
	local t = self._theme
	local L = look(t)
	local f = row(self)
	-- On, the row lights up red from the left and fades out to the right.
	local lit = new("UIGradient", {
		Parent = f,
		Transparency = NumberSequence.new(0),
	})
	local label = rowLabel(f, t, o.Name or "Toggle", UDim2.new(1, -60, 1, 0))
	local track = new("Frame", {
		Parent = f,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.new(0, 32, 0, 18),
		BackgroundColor3 = t.Well,
	}, { corner(9) })
	local knob = new("Frame", {
		Parent = track,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, 9, 0.5, 0),
		Size = UDim2.new(0, 13, 0, 13),
		BackgroundColor3 = Color3.fromRGB(225, 225, 228),
		ZIndex = 2,
	}, { corner(7) })
	local btn = new("TextButton", {
		Parent = f,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 1, 0),
		Text = "",
		ZIndex = 3,
	})
	rowHover(btn, f, t)
	local value = false
	-- gen goes up on every change and every Callback run, so a loop started by
	-- an earlier turn-on sees its active() go false and exits; dead is set
	-- when the toggle or its window is destroyed.
	local gen = 0
	local dead = false
	local h = baseHandle(f, label)
	function h:Set(v, silent)
		v = v and true or false
		if v ~= value or not silent then
			gen += 1
		end
		value = v
		markDirty(h)
		f:SetAttribute("lit", value)
		lit.Transparency = value and NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.55, 0.45),
			NumberSequenceKeypoint.new(1, 0.85),
		}) or NumberSequence.new(0)
		tween(f, {
			BackgroundColor3 = value and L.onFill or t.Element,
			BackgroundTransparency = value and 0.05 or L.rowT,
		}, 0.25)
		label.FontFace = value and FONT_SEMI or FONT
		tween(track, { BackgroundColor3 = value and t.Switch or t.Well })
		tween(knob, {
			Position = UDim2.new(0, value and 23 or 9, 0.5, 0),
			BackgroundColor3 = value and Color3.new(1, 1, 1) or Color3.fromRGB(225, 225, 228),
		}, 0.25)
		if not silent then
			local mine = gen
			-- Callback(on, active): active() is true until this toggle is turned
			-- off, turned on again (a fresh Callback starts) or destroyed.
			fire(o.Callback, value, function()
				return value and gen == mine and not dead
			end)
		end
	end
	-- Turn off (running the Callback with false so scripts can undo their
	-- effects) and stop every loop; used by h:Destroy and Window:Destroy.
	function h:_shutdown()
		if dead then
			return
		end
		if value then
			h:Set(false)
		else
			gen += 1
		end
		dead = true
	end
	function h:Destroy()
		h:_shutdown()
		unflag(h)
		f:Destroy()
	end
	function h:Get()
		return value
	end
	btn.MouseButton1Click:Connect(function()
		h:Set(not value)
	end)
	if o.Default == true then
		h:Set(true)
	else
		h:Set(false, true)
	end
	searchable(self, f, label)
	table.insert(self._window._toggles, h)
	registerFlag(o, h, self._window)
	return h
end

function Elements:CreateSlider(o)
	o = opt(o)
	local t = self._theme
	local L = look(t)
	local min = tonumber(o.Min) or 0
	local max = tonumber(o.Max) or 100
	if max <= min then
		max = min + 1
	end
	local step = tonumber(o.Step) or 1
	if step <= 0 then
		step = 0.01
	end
	local suffix = tostring(o.Suffix or "")
	-- Decimal places in Step and Min, so values come out clean (0.3, not
	-- 0.30000000000000004).
	local function places(n)
		local d = 0
		while d < 6 and math.abs(n * 10 ^ d - math.floor(n * 10 ^ d + 0.5)) > 1e-9 do
			d += 1
		end
		return d
	end
	local decimals = math.max(places(step), places(min))
	local function clean(v)
		local m = 10 ^ decimals
		return math.floor(v * m + 0.5) / m
	end
	local f = row(self, 44)
	-- Name top left, value top right, a thin red track under both.
	local label = rowLabel(f, t, o.Name or "Slider", UDim2.new(0.6, -10, 0, 26))
	label.TextColor3 = L.dim
	local valueLabel = new("TextLabel", {
		Parent = f,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 0),
		Size = UDim2.new(0.4, -10, 0, 26),
		FontFace = FONT_SEMI,
		TextSize = 14,
		TextColor3 = t.Text,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = "",
	})
	local track = new("Frame", {
		Parent = f,
		Position = UDim2.new(0, 10, 0, 30),
		Size = UDim2.new(1, -20, 0, 3),
		BackgroundColor3 = t.Well,
		BackgroundTransparency = 0.3,
	}, { corner(2) })
	local fill = new("Frame", {
		Parent = track,
		Size = UDim2.new(0, 0, 1, 0),
		BackgroundColor3 = t.Accent,
		ZIndex = 2,
	}, {
		corner(2),
		new("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(150, 150, 150), Color3.new(1, 1, 1)) }),
	})
	local knob = new("Frame", {
		Parent = track,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.fromOffset(12, 12),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = 3,
	}, { corner(6) })
	new("UIStroke", { Parent = knob, Color = Color3.new(0, 0, 0), Transparency = 0.6, Thickness = 1 })
	rowHover(f, f, t)
	local hit = new("TextButton", {
		Parent = f,
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 0, 0, 20),
		Size = UDim2.new(1, 0, 1, -20),
		Text = "",
		ZIndex = 4,
	})

	local value = min
	local h = baseHandle(f, label)
	local function fmt(v)
		if step % 1 == 0 then
			return tostring(math.floor(v + 0.5))
		end
		local decimals = tostring(step):match("%.(%d+)$")
		return string.format("%." .. tostring(math.min(3, decimals and #decimals or 2)) .. "f", v)
	end
	function h:Set(v, silent)
		v = tonumber(v) or min
		v = clean(math.clamp(min + math.floor((v - min) / step + 0.5) * step, min, max))
		local changed = v ~= value
		value = v
		local rel = (value - min) / (max - min)
		fill.Size = UDim2.new(rel, 0, 1, 0)
		knob.Position = UDim2.new(rel, 0, 0.5, 0)
		valueLabel.Text = fmt(value) .. suffix
		if changed then
			markDirty(h)
		end
		if changed and not silent then
			fire(o.Callback, value)
		end
	end
	function h:Get()
		return value
	end

	local dragging = false
	local function fromX(x)
		local rel = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
		h:Set(min + rel * (max - min))
	end
	hit.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			tween(knob, { Size = UDim2.fromOffset(15, 15) })
			fromX(input.Position.X)
		end
	end)
	self._window:_connect(UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			fromX(input.Position.X)
		end
	end))
	self._window:_connect(UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			if dragging then
				tween(knob, { Size = UDim2.fromOffset(12, 12) })
			end
			dragging = false
		end
	end))

	value = min - 1 -- force first Set to render
	h:Set(o.Default ~= nil and o.Default or min, true)
	searchable(self, f, label)
	registerFlag(o, h, self._window)
	return h
end

-- Two or three options (single pick) show as a segmented switch, like
-- Single | Switch | Multi; more, or Multi, open a list under the row.
function Elements:CreateDropdown(o)
	o = opt(o)
	local t = self._theme
	local L = look(t)
	local multi = o.Multi == true
	local options = type(o.Options) == "table" and o.Options or {}
	local f = row(self)
	f.ClipsDescendants = true
	local label = rowLabel(f, t, o.Name or "Dropdown", UDim2.new(0.5, -10, 0, ROW))
	local body -- rebuilt by build()
	local selected = {} -- set of option -> true
	local single = nil
	local open = false
	local segmented = false
	local h = baseHandle(f, label)

	local valueLabel, arrow
	local optionButtons = {}
	local marks = {}
	local OPT_H, OPT_GAP, LIST_TOP, LIST_BOTTOM = 24, 2, 3, 4

	local function fit(instant)
		local hgt = ROW
		if segmented then
			hgt = 56
		elseif open and #options > 0 then
			hgt = ROW + LIST_TOP + #options * OPT_H + (#options - 1) * OPT_GAP + LIST_BOTTOM
		end
		local size = UDim2.new(1, 0, 0, hgt)
		if instant then
			f.Size = size
		else
			tween(f, { Size = size }, 0.25)
		end
		if arrow then
			tween(arrow, { Rotation = open and 180 or 0 })
		end
	end

	local function render()
		if valueLabel then
			if multi then
				local names = {}
				for _, opt_ in ipairs(options) do
					if selected[opt_] then
						table.insert(names, tostring(opt_))
					end
				end
				valueLabel.Text = #names > 0 and table.concat(names, ", ") or "None"
			else
				valueLabel.Text = single ~= nil and tostring(single) or "None"
			end
		end
		for opt_, b in pairs(optionButtons) do
			local on = multi and selected[opt_] or (not multi and single == opt_)
			b.BackgroundTransparency = on and 0 or 1
			b.TextTransparency = on and 0 or 0.4
			if marks[opt_] then
				marks[opt_].Visible = on and true or false
			end
		end
	end
	local function value()
		if multi then
			local out = {}
			for _, opt_ in ipairs(options) do
				if selected[opt_] then
					table.insert(out, opt_)
				end
			end
			return out
		end
		return single
	end
	local function pick(opt_)
		if multi then
			selected[opt_] = not selected[opt_] or nil
		else
			single = opt_
			if not segmented then
				open = false
				fit()
			end
		end
		render()
		markDirty(h)
		fire(o.Callback, value())
	end

	local function build()
		if body then
			body:Destroy()
		end
		optionButtons, marks, valueLabel, arrow = {}, {}, nil, nil
		segmented = not multi and #options >= 2 and #options <= 3
		body = new("Frame", {
			Parent = f,
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 1, 0),
		})
		if segmented then
			open = false
			label.Size = UDim2.new(1, -20, 0, 26)
			local seg = new("Frame", {
				Parent = body,
				Position = UDim2.new(0, 6, 0, 26),
				Size = UDim2.new(1, -12, 0, 24),
				BackgroundColor3 = L.field,
				BackgroundTransparency = L.light and 0 or 0.3,
			}, {
				corner(4),
				pad(2),
				new("UIListLayout", {
					Padding = UDim.new(0, 3),
					FillDirection = Enum.FillDirection.Horizontal,
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),
			})
			local n = #options
			for i, opt_ in ipairs(options) do
				local b = new("TextButton", {
					Parent = seg,
					BackgroundColor3 = t.Well,
					BackgroundTransparency = 1,
					Size = UDim2.new(1 / n, -(3 * (n - 1)) / n, 1, 0),
					FontFace = FONT_SEMI,
					TextSize = 13,
					TextColor3 = t.Text,
					TextTransparency = 0.4,
					TextTruncate = Enum.TextTruncate.AtEnd,
					Text = tostring(opt_),
					AutoButtonColor = false,
					LayoutOrder = i,
				}, { corner(3) })
				b.MouseEnter:Connect(function()
					b.TextTransparency = 0
				end)
				b.MouseLeave:Connect(render)
				b.MouseButton1Click:Connect(function()
					pick(opt_)
				end)
				optionButtons[opt_] = b
			end
		else
			label.Size = UDim2.new(0.5, -10, 0, ROW)
			local head = new("TextButton", {
				Parent = body,
				BackgroundTransparency = 1,
				Size = UDim2.new(1, 0, 0, ROW),
				Text = "",
			})
			valueLabel = new("TextLabel", {
				Parent = head,
				BackgroundTransparency = 1,
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -28, 0, 0),
				Size = UDim2.new(0.5, -28, 1, 0),
				FontFace = FONT,
				TextSize = 13,
				TextColor3 = L.dim,
				TextXAlignment = Enum.TextXAlignment.Right,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Text = "",
			})
			arrow = chevron(head, t.Text, 0.45)
			rowHover(head, f, t)
			head.MouseButton1Click:Connect(function()
				open = not open
				fit()
			end)
			local listFrame = new("Frame", {
				Parent = body,
				BackgroundTransparency = 1,
				Position = UDim2.new(0, 0, 0, ROW),
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
			}, { pad(LIST_TOP, 6, LIST_BOTTOM, 6), list(OPT_GAP) })
			for i, opt_ in ipairs(options) do
				local b = new("TextButton", {
					Parent = listFrame,
					BackgroundColor3 = t.Well,
					BackgroundTransparency = 1,
					Size = UDim2.new(1, 0, 0, OPT_H),
					FontFace = FONT,
					TextSize = 13,
					TextColor3 = t.Text,
					TextTransparency = 0.4,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextTruncate = Enum.TextTruncate.AtEnd,
					Text = tostring(opt_),
					AutoButtonColor = false,
					LayoutOrder = i,
				}, { corner(4), pad(0, 10, 0, 18) })
				marks[opt_] = new("Frame", {
					Parent = b,
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, -10, 0.5, 0),
					Size = UDim2.fromOffset(3, 12),
					BackgroundColor3 = t.Accent,
					Visible = false,
				}, { corner(2) })
				b.MouseEnter:Connect(function()
					b.TextTransparency = 0
				end)
				b.MouseLeave:Connect(render)
				b.MouseButton1Click:Connect(function()
					pick(opt_)
				end)
				optionButtons[opt_] = b
			end
		end
		render()
		fit(true)
	end

	function h:Set(v, silent)
		if multi then
			selected = {}
			if type(v) == "table" then
				for _, x in ipairs(v) do
					selected[x] = true
				end
			elseif v ~= nil then
				selected[v] = true
			end
		else
			single = v
		end
		render()
		markDirty(h)
		if not silent then
			fire(o.Callback, value())
		end
	end
	function h:Get()
		return value()
	end
	function h:Refresh(newOptions, keep)
		options = type(newOptions) == "table" and newOptions or {}
		local dropped = false
		if not keep then
			selected = {}
			single = nil
			markDirty(h)
		else
			-- Keep only choices that are still in the list.
			for x in pairs(selected) do
				if not table.find(options, x) then
					selected[x] = nil
					dropped = true
				end
			end
			if single ~= nil and not table.find(options, single) then
				single = nil
				dropped = true
			end
		end
		build()
		if dropped then
			markDirty(h)
			fire(o.Callback, value())
		end
	end

	build()
	if o.Default ~= nil then
		h:Set(o.Default, true)
	end
	searchable(self, f, label)
	registerFlag(o, h, self._window, nil, function(v)
		h:Set(v)
	end)
	return h
end

function Elements:CreateInput(o)
	o = opt(o)
	local t = self._theme
	local L = look(t)
	local f = row(self)
	local label = rowLabel(f, t, o.Name or "Input", UDim2.new(0.45, -12, 1, 0))
	local box, focus = field(f, t, "TextBox", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -4, 0.5, 0),
		Size = UDim2.new(0.55, -4, 0, 22),
		FontFace = FONT,
		TextSize = 13,
		TextColor3 = t.Text,
		PlaceholderColor3 = L.dim:Lerp(L.field, 0.35),
		PlaceholderText = tostring(o.Placeholder or "Type here..."),
		Text = tostring(o.Default or ""),
		ClearTextOnFocus = false,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	pad(0, 8).Parent = box
	rowHover(f, f, t)
	box.Focused:Connect(function()
		focus(true)
	end)
	-- Numeric: the value is a number everywhere (Callback, Get, Set), and
	-- text that isn't one is put back to the last good value.
	local function parse(text)
		if o.Numeric then
			return tonumber(text)
		end
		return text
	end
	local last = parse(box.Text)
	local h -- set below; the focus handler needs it
	box.FocusLost:Connect(function(enter)
		focus(false)
		if o.OnEnterOnly and not enter then
			return
		end
		local v = parse(box.Text)
		if v == nil then
			box.Text = last ~= nil and tostring(last) or ""
			return
		end
		last = v
		markDirty(h)
		fire(o.Callback, v)
		if o.ClearOnSubmit then
			box.Text = ""
		end
	end)
	h = baseHandle(f, label)
	function h:Set(v, silent)
		local text = v == nil and "" or tostring(v)
		local p = parse(text)
		if p == nil and o.Numeric then
			-- Not a number: keep the last good value.
			box.Text = last ~= nil and tostring(last) or ""
			return
		end
		box.Text = text
		if p ~= nil then
			last = p
		end
		markDirty(h)
		if not silent and p ~= nil then
			fire(o.Callback, p)
		end
	end
	function h:Get()
		return parse(box.Text)
	end
	searchable(self, f, label)
	registerFlag(o, h, self._window)
	return h
end

function Elements:CreateKeybind(o)
	o = opt(o)
	local t = self._theme
	local f = row(self)
	local label = rowLabel(f, t, o.Name or "Keybind", UDim2.new(1, -104, 1, 0))
	local btn, focus = field(f, t, "TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -4, 0.5, 0),
		Size = UDim2.new(0, 80, 0, 22),
		FontFace = FONT_SEMI,
		TextSize = 13,
		TextColor3 = t.Text,
		Text = "",
		AutoButtonColor = false,
	})
	rowHover(f, f, t)
	-- A KeyCode, MouseButton2/3, or their names as strings.
	local function toKey(k)
		if k == "MouseButton2" or k == "MouseButton3" then
			return Enum.UserInputType[k]
		end
		if type(k) == "string" then
			local ok, v = pcall(function()
				return Enum.KeyCode[k]
			end)
			k = ok and v or nil
		end
		if typeof(k) ~= "EnumItem" then
			return nil
		end
		if k.EnumType == Enum.UserInputType and not MOUSE_BINDS[k] then
			return nil
		end
		return k
	end
	local key = toKey(o.Default)
	local listening = false
	local h = baseHandle(f, label)
	local w = self._window
	local function render()
		btn.Text = listening and "..." or keyName(key)
		focus(listening)
		-- While listening, the window's show/hide key and other keybinds stand down.
		if listening then
			w._binding = h
		elseif w._binding == h then
			w._binding = nil
		end
	end
	function h:Set(k, silent)
		key = toKey(k)
		render()
		markDirty(h)
		if not silent then
			fire(o.Changed, key)
		end
	end
	function h:Get()
		return key
	end
	btn.MouseButton1Click:Connect(function()
		listening = true
		render()
	end)
	self._window:_connect(UserInputService.InputBegan:Connect(function(input, gp)
		if listening then
			local ty = input.UserInputType
			-- This press sets the key; nothing else should act on it.
			if ty == Enum.UserInputType.Keyboard or MOUSE_BINDS[ty] then
				w._bindInput = input
			end
			if ty == Enum.UserInputType.Keyboard then
				listening = false
				if input.KeyCode == Enum.KeyCode.Escape then
					render() -- cancel, keep the old key
				elseif input.KeyCode == Enum.KeyCode.Backspace then
					h:Set(nil)
				else
					h:Set(input.KeyCode)
				end
			elseif MOUSE_BINDS[ty] then
				listening = false
				h:Set(ty)
			elseif ty == Enum.UserInputType.MouseButton1 or ty == Enum.UserInputType.Touch then
				listening = false -- clicked somewhere else: cancel
				render()
			end
			return
		end
		if gp or key == nil or w._binding or input == w._bindInput then
			return
		end
		if input.KeyCode == key or input.UserInputType == key then
			fire(o.Callback)
		end
	end))
	render()
	searchable(self, f, label)
	registerFlag(o, h, self._window, function()
		return key and key.Name or ""
	end, function(v)
		if toKey(v) ~= key then
			h:Set(v)
		end
	end)
	return h
end

-- Labels take an optional colour (1.1.5): CreateLabel({ Text, Color }),
-- h:SetColor(c) and h:SetText(text, c). A rarity, a status, a warning -
-- the commonest thing scripts wanted and had to hack by repainting the
-- TextLabel underneath. nil puts the theme's own colour back.
function Elements:CreateLabel(text)
	local color = nil
	if type(text) == "table" then
		color = text.Color
		text = text.Text or text.Name
	end
	local t = self._theme
	self._order += 1
	local f = new("Frame", {
		Parent = self._container,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 22),
		LayoutOrder = self._order,
	})
	local label = rowLabel(f, t, text or "")
	label.Position = UDim2.new(0, 4, 0, 0)
	label.Size = UDim2.new(1, -8, 1, 0)
	local dim = look(t).dim
	label.TextColor3 = typeof(color) == "Color3" and color or dim
	label.TextSize = 13
	local h = baseHandle(f, label)
	function h:SetColor(c)
		label.TextColor3 = typeof(c) == "Color3" and c or dim
	end
	function h:SetText(newText, c)
		label.Text = tostring(newText)
		if c ~= nil then
			h:SetColor(c)
		end
	end
	return h
end

function Elements:CreateParagraph(o)
	o = opt(o)
	local t = self._theme
	local L = look(t)
	self._order += 1
	local f = new("Frame", {
		Parent = self._container,
		BackgroundColor3 = t.Element,
		BackgroundTransparency = L.rowT,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = self._order,
	}, { corner(4), pad(8, 10, 9, 10), list(3) })
	local title = new("TextLabel", {
		Parent = f,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 16),
		FontFace = FONT_SEMI,
		TextSize = 14,
		TextColor3 = t.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = tostring(o.Title or ""),
		LayoutOrder = 1,
	})
	local content = new("TextLabel", {
		Parent = f,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		FontFace = FONT,
		TextSize = 13,
		TextWrapped = true,
		TextColor3 = L.dim,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = tostring(o.Content or ""),
		LayoutOrder = 2,
	})
	local h = baseHandle(f, title)
	function h:SetContent(text)
		content.Text = tostring(text)
	end
	function h:Set(o2)
		o2 = opt(o2)
		if o2.Title ~= nil then
			title.Text = tostring(o2.Title)
		end
		if o2.Content ~= nil then
			content.Text = tostring(o2.Content)
		end
	end
	return h
end

-- A line across the page (or, with Space = true, just a gap).
function Elements:CreateDivider(o)
	o = opt(o)
	local t = self._theme
	local L = look(t)
	self._order += 1
	local f = new("Frame", {
		Parent = self._container,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, o.Space and 8 or 9),
		LayoutOrder = self._order,
	})
	if not o.Space then
		new("Frame", {
			Parent = f,
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 4, 0.5, 0),
			Size = UDim2.new(1, -8, 0, 1),
			BackgroundColor3 = L.rim,
			BackgroundTransparency = L.light and 0.85 or 0.9,
			BorderSizePixel = 0,
		})
	end
	return baseHandle(f, nil)
end

-- A picture: Image = an asset id (number or "rbxassetid://..."), an
-- rbxthumb:// thumbnail (avatars, game icons) or any Roblox image URL.
-- Fitted inside the row without stretching.
local function imageId(v)
	if type(v) == "number" then
		return "rbxassetid://" .. math.floor(v)
	end
	v = tostring(v or "")
	if v:match("^%d+$") then
		return "rbxassetid://" .. v
	end
	return v
end

function Elements:CreateImage(o)
	if type(o) ~= "table" then
		o = { Image = o }
	end
	local f = row(self, 140)
	local img = new("ImageLabel", {
		Parent = f,
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 8, 0, 8),
		Size = UDim2.new(1, -16, 1, -16),
		ScaleType = Enum.ScaleType.Fit,
		Image = imageId(o.Image),
	}, { corner(4) })
	local h = baseHandle(f, nil)
	function h:Set(v)
		img.Image = imageId(v)
	end
	function h:Get()
		return img.Image
	end
	h.Image = img
	return h
end

-- How far along something is: name, percent, and a bar that eases to the
-- new value.
function Elements:CreateProgress(o)
	o = opt(o)
	local t = self._theme
	local max = tonumber(o.Max) or 100
	if max <= 0 then
		max = 100
	end
	local f = row(self, 40)
	local label = rowLabel(f, t, o.Name or "Progress", UDim2.new(0.65, -10, 0, 24))
	label.TextColor3 = look(t).dim
	local valueLabel = new("TextLabel", {
		Parent = f,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 0),
		Size = UDim2.new(0.35, -10, 0, 24),
		FontFace = FONT_SEMI,
		TextSize = 14,
		TextColor3 = t.Text,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "",
	})
	local track = new("Frame", {
		Parent = f,
		Position = UDim2.new(0, 10, 0, 28),
		Size = UDim2.new(1, -20, 0, 4),
		BackgroundColor3 = t.Well,
		BackgroundTransparency = 0.3,
		ClipsDescendants = true,
	}, { corner(2) })
	local fill = new("Frame", {
		Parent = track,
		Size = UDim2.new(0, 0, 1, 0),
		BackgroundColor3 = t.Accent,
	}, {
		corner(2),
		new("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(150, 150, 150), Color3.new(1, 1, 1)) }),
	})
	local value = 0
	local h = baseHandle(f, label)
	function h:Set(v)
		value = math.clamp(tonumber(v) or 0, 0, max)
		local rel = value / max
		tween(fill, { Size = UDim2.new(rel, 0, 1, 0) }, 0.35)
		valueLabel.Text = tostring(math.floor(rel * 100 + 0.5)) .. "%"
	end
	function h:Get()
		return value
	end
	function h:SetMax(m)
		m = tonumber(m)
		if m and m > 0 then
			max = m
			h:Set(value)
		end
	end
	h:Set(o.Value or o.Default or 0)
	searchable(self, f, label)
	return h
end

-- A read-only number that counts up or down to its new value.
function Elements:CreateStat(o)
	o = opt(o)
	local t = self._theme
	local f = row(self)
	local label = rowLabel(f, t, o.Name or "Stat", UDim2.new(0.55, -10, 1, 0))
	local valueLabel = new("TextLabel", {
		Parent = f,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 0),
		Size = UDim2.new(0.45, -10, 1, 0),
		FontFace = FONT_BOLD,
		TextSize = 15,
		TextColor3 = t.Text,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = "",
	})
	local decimals = math.clamp(math.floor(tonumber(o.Decimals) or 0), 0, 4)
	local prefix, suffix = tostring(o.Prefix or ""), tostring(o.Suffix or "")
	-- Thousands get commas: 12500 -> 12,500.
	local function fmt(n)
		local s = string.format("%." .. decimals .. "f", n)
		local int, rest = s:match("^(-?%d+)(.*)$")
		if int then
			int = int:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^(-?),", "%1")
			s = int .. rest
		end
		return prefix .. s .. suffix
	end
	local shown = new("NumberValue", { Value = 0 })
	shown.Changed:Connect(function(v)
		valueLabel.Text = fmt(v)
	end)
	local value = tonumber(o.Value or o.Default) or 0
	shown.Value = value
	valueLabel.Text = fmt(value)
	local h = baseHandle(f, label)
	function h:Set(v)
		v = tonumber(v) or 0
		if v == value then
			return
		end
		-- Flash green going up, red going down, while it counts.
		local up = v > value
		value = v
		TweenService:Create(shown, TweenInfo.new(0.6, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Value = v }):Play()
		valueLabel.TextColor3 = up and t.Switch or t.Accent
		tween(valueLabel, { TextColor3 = t.Text }, 0.8)
	end
	function h:Add(n)
		h:Set(value + (tonumber(n) or 0))
	end
	function h:Get()
		return value
	end
	local destroy = h.Destroy
	function h:Destroy()
		shown:Destroy()
		destroy(h)
	end
	searchable(self, f, label)
	return h
end

-- Colour picker: a swatch on the row; click it to open a saturation/brightness
-- square, a hue strip and a hex box under the row.
function Elements:CreateColorPicker(o)
	o = opt(o)
	local t = self._theme
	local f = row(self)
	f.ClipsDescendants = true
	local label = rowLabel(f, t, o.Name or "Colour", UDim2.new(1, -70, 0, ROW))
	local head = new("TextButton", {
		Parent = f,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, ROW),
		Text = "",
	})
	rowHover(head, f, t)
	local swatch = new("Frame", {
		Parent = head,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(30, 16),
	}, { corner(4) })
	rim(swatch, t, 0.75)

	local PANEL = 118
	local panel = new("Frame", {
		Parent = f,
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 0, 0, ROW),
		Size = UDim2.new(1, 0, 0, PANEL),
	})
	-- Saturation runs left to right (white wash fades out), brightness top to
	-- bottom (black wash fades in), over the current hue.
	local sv = new("Frame", {
		Parent = panel,
		Position = UDim2.new(0, 10, 0, 4),
		Size = UDim2.new(1, -52, 0, 100),
		BackgroundColor3 = Color3.new(1, 0, 0),
	}, { corner(4) })
	new("Frame", {
		Parent = sv,
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundColor3 = Color3.new(1, 1, 1),
	}, {
		corner(4),
		new("UIGradient", { Transparency = NumberSequence.new(0, 1) }),
	})
	new("Frame", {
		Parent = sv,
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundColor3 = Color3.new(0, 0, 0),
	}, {
		corner(4),
		new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0) }),
	})
	local svDot = new("Frame", {
		Parent = sv,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(10, 10),
		BackgroundTransparency = 1,
		ZIndex = 3,
	}, { corner(5) })
	new("UIStroke", { Parent = svDot, Color = Color3.new(1, 1, 1), Thickness = 2 })
	local hueKeys = {}
	for i = 0, 6 do
		table.insert(hueKeys, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV((i % 6) / 6, 1, 1)))
	end
	local hueBar = new("Frame", {
		Parent = panel,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 4),
		Size = UDim2.new(0, 14, 0, 100),
		BackgroundColor3 = Color3.new(1, 1, 1),
	}, {
		corner(4),
		new("UIGradient", { Rotation = 90, Color = ColorSequence.new(hueKeys) }),
	})
	local hueMark = new("Frame", {
		Parent = hueBar,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, 0),
		Size = UDim2.new(1, 4, 0, 3),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = 3,
	}, { corner(1) })
	new("UIStroke", { Parent = hueMark, Color = Color3.new(0, 0, 0), Transparency = 0.5 })
	local hex, focus = field(panel, t, "TextBox", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 4),
		Size = UDim2.new(0, 0, 0, 0),
		Visible = false,
		Text = "",
	})
	-- The hex box sits on the row itself, left of the swatch, while open.
	hex.Parent = head
	hex.AnchorPoint = Vector2.new(1, 0.5)
	hex.Position = UDim2.new(1, -46, 0.5, 0)
	hex.Size = UDim2.fromOffset(68, 20)
	hex.FontFace = FONT
	hex.TextSize = 12
	hex.TextColor3 = t.Text
	hex.ClearTextOnFocus = false

	local hue, sat, val = 0, 1, 1
	local open = false
	local h = baseHandle(f, label)
	local function color()
		return Color3.fromHSV(hue, sat, val)
	end
	local function render()
		local c = color()
		swatch.BackgroundColor3 = c
		sv.BackgroundColor3 = Color3.fromHSV(hue, 1, 1)
		svDot.Position = UDim2.new(sat, 0, 1 - val, 0)
		hueMark.Position = UDim2.new(0.5, 0, hue, 0)
		if not hex:IsFocused() then
			hex.Text = "#" .. c:ToHex():upper()
		end
	end
	local function changed(silent)
		render()
		markDirty(h)
		if not silent then
			fire(o.Callback, color())
		end
	end
	function h:Set(c, silent)
		if type(c) == "string" then
			local ok, parsed = pcall(Color3.fromHex, c)
			c = ok and parsed or nil
		end
		if typeof(c) ~= "Color3" then
			return
		end
		local hh, ss, vv = c:ToHSV()
		-- Greys have no hue of their own; keep the strip where it was.
		if ss > 0 then
			hue = hh
		end
		sat, val = ss, vv
		changed(silent)
	end
	function h:Get()
		return color()
	end

	head.MouseButton1Click:Connect(function()
		open = not open
		hex.Visible = open
		tween(f, { Size = UDim2.new(1, 0, 0, open and ROW + PANEL or ROW) }, 0.25)
	end)
	hex.Focused:Connect(function()
		focus(true)
	end)
	hex.FocusLost:Connect(function()
		focus(false)
		local text = hex.Text:gsub("#", ""):gsub("%s", "")
		local ok, c = pcall(Color3.fromHex, text)
		if ok and #text == 6 then
			h:Set(c)
		else
			render()
		end
	end)

	-- Dragging on the square or the strip.
	local dragging -- "sv" | "hue" | nil
	local function update(pos)
		if dragging == "sv" then
			local p, s = sv.AbsolutePosition, sv.AbsoluteSize
			sat = math.clamp((pos.X - p.X) / math.max(s.X, 1), 0, 1)
			val = 1 - math.clamp((pos.Y - p.Y) / math.max(s.Y, 1), 0, 1)
			changed()
		elseif dragging == "hue" then
			local p, s = hueBar.AbsolutePosition, hueBar.AbsoluteSize
			hue = math.clamp((pos.Y - p.Y) / math.max(s.Y, 1), 0, 0.999)
			changed()
		end
	end
	local function begin(kind)
		return function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging = kind
				update(input.Position)
			end
		end
	end
	sv.InputBegan:Connect(begin("sv"))
	hueBar.InputBegan:Connect(begin("hue"))
	self._window:_connect(UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			update(input.Position)
		end
	end))
	self._window:_connect(UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = nil
		end
	end))

	h:Set(typeof(o.Default) == "Color3" and o.Default or (type(o.Default) == "string" and o.Default) or t.Accent, true)
	searchable(self, f, label)
	-- Saved as hex, e.g. "FF3B3B".
	registerFlag(o, h, self._window, function()
		return color():ToHex()
	end, function(v)
		if type(v) == "string" then
			h:Set(v)
		end
	end)
	return h
end

----------------------------------------------------------------------------
-- Sections and tabs
----------------------------------------------------------------------------

local function container(window, frame, tab)
	return setmetatable({
		_window = window,
		_tab = tab,
		_theme = window._theme,
		_container = frame,
		_order = 0,
	}, Elements)
end

local Tab = setmetatable({}, { __index = Elements })
Tab.__index = Tab

function Tab:CreateSection(name)
	if type(name) == "table" then
		name = name.Name or name.Title
	end
	local t = self._theme
	self._order += 1
	local f = new("Frame", {
		Parent = self._container,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = self._order,
	}, { list(4) })
	local header = new("TextLabel", {
		Parent = f,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 18),
		FontFace = FONT_SEMI,
		TextSize = 12,
		TextColor3 = look(t).dim,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = tostring(name or "Section"),
		LayoutOrder = 0,
	}, { pad(6, 0, 0, 3) })
	local s = container(self._window, f, self._tab)
	s._section = { frame = f }
	table.insert(self._window._sections, s._section)
	function s:SetText(text)
		header.Text = tostring(text)
	end
	function s:Destroy()
		f:Destroy()
	end
	s.Instance = f
	return s
end


-- A ready-made configs section: a name box, the saved list, and Save /
-- Load / Delete buttons. Its own elements have no Flag, so they aren't saved.
function Tab:CreateConfigSection(name)
	local w = self._window
	local sec = self:CreateSection(name or "Configs")
	local nameBox = sec:CreateInput({ Name = "Config name", Placeholder = "default" })
	local saved
	saved = sec:CreateDropdown({
		Name = "Saved configs",
		Options = w:ListConfigs(),
		Callback = function(v)
			if v ~= nil then
				nameBox:Set(v, true)
			end
		end,
	})
	local function picked()
		local n = nameBox:Get()
		return (n == nil or n == "") and "default" or n
	end
	local function report(ok, err, done)
		SN:Notify({ Title = ok and done or "Couldn't do that", Content = ok and picked() or tostring(err), Duration = 3 })
	end
	sec:CreateButton({
		Name = "Save",
		Callback = function()
			local ok, err = w:SaveConfig(picked())
			saved:Refresh(w:ListConfigs(), true)
			report(ok, err, "Saved")
		end,
	})
	sec:CreateButton({
		Name = "Load",
		Callback = function()
			local ok, err = w:LoadConfig(picked())
			report(ok, err, "Loaded")
		end,
	})
	sec:CreateButton({
		Name = "Delete",
		Callback = function()
			local ok, err = w:DeleteConfig(picked())
			saved:Refresh(w:ListConfigs())
			report(ok, err, "Deleted")
		end,
	})
	return sec
end


----------------------------------------------------------------------------
-- Window
----------------------------------------------------------------------------

local Window = {}
Window.__index = Window

function Window:_connect(conn)
	table.insert(self._conns, conn)
	return conn
end

-- Pops the window's scale from `from` to `to` (open / close animation).
function Window:_pop(from, to, dur)
	local v = self._popValue
	if not v then
		return
	end
	v.Value = from
	TweenService:Create(v, TweenInfo.new(dur or 0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Value = to }):Play()
end

function Window:Toggle(v)
	if v == nil then
		v = not self._shown
	end
	v = v and true or false
	if v == self._shown then
		return
	end
	self._shown = v
	self._visToken += 1
	local token = self._visToken
	if v then
		self._main.Visible = true
		self:_pop(0.94, 1, 0.3)
	else
		self:_pop(1, 0.95, 0.12)
		task.delay(0.12, function()
			if self._visToken == token and not self._shown and not self._destroyed then
				self._main.Visible = false
			end
		end)
	end
end


function Window:SetTitle(text)
	self._title.Text = tostring(text)
end

function Window:Destroy()
	if self._destroyed then
		return
	end
	self._destroyed = true
	-- A change from the last second that AutoSave hasn't written yet is saved
	-- now, before the toggles below are switched off.
	if self._savePending then
		pcall(self.SaveConfig, self)
	end
	-- Toggles first, while the GUI still exists: their loops stop and their
	-- Callbacks run with false (this also covers re-running the script).
	for _, tg in ipairs(self._toggles) do
		pcall(tg._shutdown, tg)
	end
	self._toggles = {}
	for _, c in ipairs(self._conns) do
		pcall(function()
			c:Disconnect()
		end)
	end
	self._conns = {}
	for flag, fh in pairs(SN.Flags) do
		if fh._window == self then
			SN.Flags[flag] = nil
		end
	end
	for i, w in ipairs(SN._windows) do
		if w == self then
			table.remove(SN._windows, i)
			break
		end
	end
	if self._gui then
		self._gui:Destroy()
	end
end


-- Search: hides rows whose label doesn't contain the text, in every tab. A
-- row the script hid itself (h:SetVisible(false)) stays hidden. If the open
-- tab has no matches and another tab does, that tab opens.
function Window:_search(q)
	q = string.lower(tostring(q or ""))
	local hits = {}
	local sectionHits = {} -- section -> has a visible searchable row
	for i = #self._searchables, 1, -1 do
		local e = self._searchables[i]
		if not e.frame.Parent then
			table.remove(self._searchables, i)
		else
			local match = q == "" or string.find(string.lower(e.label.Text), q, 1, true) ~= nil
			if not match and e.frame.Visible then
				e.frame.Visible = false
				e.searchHid = true
			elseif match and e.searchHid then
				e.frame.Visible = true
				e.searchHid = nil
			end
			if match and q ~= "" and e.frame.Visible and e.tab then
				hits[e.tab] = true
			end
			if e.section then
				sectionHits[e.section] = sectionHits[e.section] or (match and e.frame.Visible)
			end
		end
	end
	-- A section whose rows are all filtered out hides with them, header and all.
	for i = #self._sections, 1, -1 do
		local sec = self._sections[i]
		if not sec.frame.Parent then
			table.remove(self._sections, i)
		elseif q ~= "" and sectionHits[sec] == false and sec.frame.Visible then
			sec.frame.Visible = false
			sec.searchHid = true
		elseif sec.searchHid and (q == "" or sectionHits[sec]) then
			sec.frame.Visible = true
			sec.searchHid = nil
		end
	end
	if q ~= "" and self._current and not hits[self._current] then
		for _, tab in ipairs(self._tabs) do
			if hits[tab] then
				self:SelectTab(tab)
				break
			end
		end
	end
end

function Window:SelectTab(tab)
	local t = self._theme
	local L = look(t)
	for _, other in ipairs(self._tabs) do
		local on = other == tab
		other._selected = on
		tween(other._button, { BackgroundTransparency = on and 0.05 or 1 })
		tween(other._buttonLabel, { TextColor3 = on and t.Text or L.dim })
		if other._icon then
			tween(other._icon, { ImageColor3 = on and t.Text or L.dim })
		end
		tween(other._stroke, { Transparency = on and L.rimT or 1 })
		other._buttonLabel.FontFace = on and FONT_SEMI or FONT
		if on and not other._page.Visible then
			-- The new page rises into place.
			other._page.Position = UDim2.new(0, 0, 0, 8)
			other._page.Visible = true
			tween(other._page, { Position = UDim2.new(0, 0, 0, 0) }, 0.3)
		elseif not on then
			other._page.Visible = false
		end
	end
	self._current = tab
end

function Window:CreateTab(o)
	if type(o) == "string" then
		o = { Name = o }
	end
	o = opt(o)
	local t = self._theme
	local L = look(t)
	local index = #self._tabs + 1
	-- Sidebar row; the open one is lit red from the left, like a toggle.
	local button = new("TextButton", {
		Parent = self._tabList,
		BackgroundColor3 = L.onFill,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 28),
		Text = "",
		AutoButtonColor = false,
		LayoutOrder = index,
	}, {
		corner(5),
		new("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(1, 0.55),
			}),
		}),
	})
	local stroke = rim(button, t, 1)
	local image, emoji = resolveIcon(o.Icon)
	local textX = image and 32 or 10
	local iconImage
	if image then
		iconImage = new("ImageLabel", {
			Parent = button,
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 10, 0.5, 0),
			Size = UDim2.fromOffset(15, 15),
			Image = image,
			ImageColor3 = L.dim,
		})
	end
	local buttonLabel = new("TextLabel", {
		Parent = button,
		BackgroundTransparency = 1,
		Position = UDim2.new(0, textX, 0, 0),
		Size = UDim2.new(1, -textX - 4, 1, 0),
		FontFace = FONT,
		TextSize = 14,
		TextColor3 = L.dim,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = (emoji and (emoji .. "  ") or "") .. tostring(o.Name or ("Tab " .. index)),
	})
	local page = new("ScrollingFrame", {
		Parent = self._pages,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 1, 0),
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 2,
		ScrollBarImageColor3 = t.Text,
		ScrollBarImageTransparency = 0.75,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Visible = false,
	}, { pad(1, 10, 10, 8), list(4) })

	local tab = container(self, page)
	setmetatable(tab, Tab)
	tab._tab = tab
	tab._page = page
	tab._button = button
	tab._buttonLabel = buttonLabel
	tab._stroke = stroke
	tab._icon = iconImage
	function tab:Select()
		self._window:SelectTab(self)
	end
	button.MouseButton1Click:Connect(function()
		self:SelectTab(tab)
	end)
	button.MouseEnter:Connect(function()
		if not tab._selected then
			tween(buttonLabel, { TextColor3 = t.Text })
			if iconImage then
				tween(iconImage, { ImageColor3 = t.Text })
			end
		end
	end)
	button.MouseLeave:Connect(function()
		if not tab._selected then
			tween(buttonLabel, { TextColor3 = L.dim })
			if iconImage then
				tween(iconImage, { ImageColor3 = L.dim })
			end
		end
	end)
	table.insert(self._tabs, tab)
	if index == 1 then
		self:SelectTab(tab)
	end
	return tab
end

----------------------------------------------------------------------------
-- Configs: every flagged element's value, saved as JSON in the executor's
-- workspace at ScriptNowUI/<ConfigFolder>/<name>.json
----------------------------------------------------------------------------

local CONFIG_ROOT = "ScriptNowUI"

-- Letters, digits, spaces, - and _ only, so a name can't leave the folder.
local function cleanName(s, fallback)
	s = tostring(s or ""):gsub("[^%w%-_ ]", ""):gsub("^%s+", ""):gsub("%s+$", "")
	if s == "" then
		return fallback
	end
	return s:sub(1, 60)
end

local function canFiles()
	return type(writefile) == "function" and type(readfile) == "function"
end

function Window:_configPath(name)
	return self._configDir .. "/" .. cleanName(name, "default") .. ".json"
end

function Window:SaveConfig(name)
	self._savePending = false
	if not canFiles() then
		return false, "This executor can't save files"
	end
	local values = {}
	for _, h in ipairs(self._flagged) do
		if SN.Flags[h._flag] == h then
			local ok, v = pcall(h._save)
			if ok and v ~= nil then
				values[h._flag] = v
			end
		end
	end
	local ok, err = pcall(function()
		if type(isfolder) == "function" and type(makefolder) == "function" then
			if not isfolder(CONFIG_ROOT) then
				makefolder(CONFIG_ROOT)
			end
			if not isfolder(self._configDir) then
				makefolder(self._configDir)
			end
		end
		writefile(self:_configPath(name), HttpService:JSONEncode({ Version = 1, Flags = values }))
	end)
	if not ok then
		return false, tostring(err)
	end
	return true
end

function Window:LoadConfig(name)
	self._autoArmed = true
	if not canFiles() then
		return false, "This executor can't read files"
	end
	local path = self:_configPath(name)
	local exists = true
	if type(isfile) == "function" then
		local ok, res = pcall(isfile, path)
		exists = ok and res
	end
	if not exists then
		return false, "No saved config called " .. cleanName(name, "default")
	end
	local ok, data = pcall(function()
		return HttpService:JSONDecode(readfile(path))
	end)
	if not ok or type(data) ~= "table" or type(data.Flags) ~= "table" then
		return false, "That config file couldn't be read"
	end
	self._loading = true
	for _, h in ipairs(self._flagged) do
		local v = data.Flags[h._flag]
		if v ~= nil and SN.Flags[h._flag] == h then
			pcall(h._load, v)
		end
	end
	self._loading = false
	return true
end

function Window:ListConfigs()
	local out = {}
	if type(listfiles) ~= "function" then
		return out
	end
	local ok, files = pcall(listfiles, self._configDir)
	if not ok or type(files) ~= "table" then
		return out
	end
	for _, f in ipairs(files) do
		local n = tostring(f):match("([^/\\]+)%.json$")
		if n then
			table.insert(out, n)
		end
	end
	table.sort(out)
	return out
end

function Window:DeleteConfig(name)
	if type(delfile) ~= "function" then
		return false, "This executor can't delete files"
	end
	local path = self:_configPath(name)
	if type(isfile) == "function" then
		local ok, res = pcall(isfile, path)
		if not (ok and res) then
			return false, "No saved config called " .. cleanName(name, "default")
		end
	end
	local ok, err = pcall(delfile, path)
	if not ok then
		return false, tostring(err)
	end
	return true
end


function SN:CreateWindow(o)
	o = opt(o)
	local theme = THEMES.Dark
	if type(o.Theme) == "string" and THEMES[o.Theme] then
		theme = THEMES[o.Theme]
	elseif type(o.Theme) == "table" then
		theme = setmetatable(o.Theme, { __index = THEMES.Dark })
	end
	local L = look(theme)
	local size = typeof(o.Size) == "UDim2" and o.Size or UDim2.fromOffset(470, 360)
	if size.X.Scale ~= 0 or size.Y.Scale ~= 0 then
		-- Resize, search placement and fit-to-screen work in pixels.
		local cam = workspace.CurrentCamera
		local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
		size = UDim2.fromOffset(
			math.max(380, math.floor(size.X.Scale * vp.X + size.X.Offset)),
			math.max(240, math.floor(size.Y.Scale * vp.Y + size.Y.Offset))
		)
	end
	local toggleKey = typeof(o.ToggleKey) == "EnumItem" and o.ToggleKey or Enum.KeyCode.RightShift
	local HEADER, SIDE = 44, 122
	local titleText = tostring(o.Title or "scriptnow UI")

	local gui = mountGui("ScriptNowUI")
	local self = setmetatable({
		_theme = theme,
		_conns = {},
		_tabs = {},
		_toggles = {},
		_searchables = {},
		_sections = {},
		_gui = gui,
		_flagged = {},
		_saveToken = 0,
		_shown = true,
		_visToken = 0,
		_autoSave = o.AutoSave == true,
		_configDir = CONFIG_ROOT .. "/" .. cleanName(o.ConfigFolder or o.Title, "Default"),
	}, Window)

	-- root is what moves, scales and hides; it holds the shadow and the
	-- see-through window.
	local root = new("Frame", {
		Parent = gui,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = size,
		BackgroundTransparency = 1,
	})
	self._main = root
	softShadow(root, 10, 0)
	local main = new("Frame", {
		Parent = root,
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundColor3 = theme.Background,
		BackgroundTransparency = L.glass,
		ClipsDescendants = true,
		ZIndex = 1,
	}, { corner(10) })
	rim(main, theme, L.light and 0.85 or 0.9)

	-- Scale = fit-to-screen x the open/close pop.
	local scale = new("UIScale", { Parent = root })
	local fitScale, popScale = 1, 1
	local function applyScale()
		scale.Scale = fitScale * popScale
	end
	local function rescale()
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local vp = cam.ViewportSize
		local w, h = size.X.Offset + 40, size.Y.Offset + 40
		fitScale = math.clamp(math.min(vp.X / w, vp.Y / h), 0.5, 1)
		applyScale()
	end
	rescale()
	if workspace.CurrentCamera then
		self:_connect(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale))
	end
	self._popValue = new("NumberValue", { Value = 1 })
	self._popValue.Changed:Connect(function(v)
		popScale = v
		applyScale()
	end)

	-- Header across the top (the drag area): logo + title over the sidebar,
	-- the search box over the pages, then - and X.
	local top = new("Frame", {
		Parent = main,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, HEADER),
	})
	local logo = new("Frame", {
		Parent = top,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 12, 0.5, 0),
		Size = UDim2.fromOffset(22, 22),
		BackgroundColor3 = theme.Accent,
	}, { corner(5) })
	new("TextLabel", {
		Parent = logo,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 1, 0),
		FontFace = FONT_BOLD,
		TextSize = 14,
		TextColor3 = theme.AccentText,
		Text = string.upper(string.sub(titleText:gsub("^%s+", ""), 1, 1)),
	})
	local titles = new("Frame", {
		Parent = top,
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 41, 0, 0),
		Size = UDim2.new(0, SIDE - 45, 1, 0),
	}, {
		new("UIListLayout", {
			Padding = UDim.new(0, 0),
			SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Center,
		}),
	})
	self._title = new("TextLabel", {
		Parent = titles,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 17),
		FontFace = FONT_BOLD,
		TextSize = 16,
		TextColor3 = theme.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = titleText,
		LayoutOrder = 1,
	})
	local subtitleText = tostring(o.Subtitle or "")
	new("TextLabel", {
		Parent = titles,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 12),
		FontFace = FONT,
		TextSize = 11,
		TextColor3 = L.dim,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = subtitleText,
		Visible = subtitleText ~= "",
		LayoutOrder = 2,
	})

	local search, searchFocus = field(top, theme, "TextBox", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.new(0, 200, 0, 26),
		FontFace = FONT,
		TextSize = 13,
		TextColor3 = theme.Text,
		PlaceholderColor3 = L.dim:Lerp(L.field, 0.35),
		PlaceholderText = "Search",
		Text = "",
		ClearTextOnFocus = false,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	search:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(0, 7)
	pad(0, 10, 0, 28).Parent = search
	-- Magnifier drawn from a ring and a bar.
	local lens = new("Frame", {
		Parent = search,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, -19, 0.5, -1),
		Size = UDim2.fromOffset(9, 9),
		BackgroundTransparency = 1,
	}, { corner(5) })
	new("UIStroke", { Parent = lens, Color = L.dim, Thickness = 1.6, Transparency = 0.2 })
	local handleBar = bar(search, L.dim, 4, 2, 0, 0, 45)
	handleBar.AnchorPoint = Vector2.new(0.5, 0.5)
	handleBar.Position = UDim2.new(0, -9, 0.5, 4)
	handleBar.BackgroundTransparency = 0.2
	-- Centred between the sidebar and the - / X buttons; redone on resize.
	local function placeSearch()
		local w = size.X.Offset
		search.Position = UDim2.new(0, SIDE + (w - SIDE - 70) / 2, 0.5, 0)
		search.Size = UDim2.new(0, math.clamp(w - SIDE - 110, 90, 260), 0, 26)
	end
	placeSearch()
	search.Focused:Connect(function()
		searchFocus(true)
	end)
	search.FocusLost:Connect(function()
		searchFocus(false)
	end)
	search:GetPropertyChangedSignal("Text"):Connect(function()
		self:_search(search.Text)
	end)

	local function topButton(x)
		local b = new("TextButton", {
			Parent = top,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, x, 0.5, 0),
			Size = UDim2.new(0, 26, 0, 26),
			BackgroundColor3 = theme.Text,
			BackgroundTransparency = 1,
			Text = "",
			AutoButtonColor = false,
		}, { corner(5) })
		b.MouseEnter:Connect(function()
			tween(b, { BackgroundTransparency = 0.9 })
		end)
		b.MouseLeave:Connect(function()
			tween(b, { BackgroundTransparency = 1 })
		end)
		return b
	end
	local function icon(b, ...)
		local i = bar(b, theme.Text, ...)
		i.BackgroundTransparency = 0.3
		return i
	end
	local closeBtn = topButton(-9)
	closeBtn.Name = "Close"
	icon(closeBtn, 11, 2, 0, 0, 45)
	icon(closeBtn, 11, 2, 0, 0, -45)
	local minBtn = topButton(-37)
	minBtn.Name = "Minimize"
	icon(minBtn, 10, 2)
	closeBtn.MouseButton1Click:Connect(function()
		if type(o.OnClose) == "function" then
			fire(o.OnClose)
		end
		self:Destroy()
	end)

	-- Sidebar: tabs, a divider, and the player's card at the bottom.
	local divider = new("Frame", {
		Parent = main,
		Position = UDim2.new(0, SIDE, 0, HEADER),
		Size = UDim2.new(0, 1, 1, -HEADER),
		BackgroundColor3 = L.rim,
		BackgroundTransparency = L.rimT,
		BorderSizePixel = 0,
	})
	-- Auto-execute can run before the player exists; wait for it.
	local lp = Players.LocalPlayer
	if not lp then
		pcall(function()
			Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
		end)
		lp = Players.LocalPlayer
	end
	local PROFILE = lp and 52 or 0
	self._tabList = new("ScrollingFrame", {
		Parent = main,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 0, 0, HEADER),
		Size = UDim2.new(0, SIDE, 1, -HEADER - PROFILE),
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 0,
	}, { pad(1, 8, 6, 8), list(3) })
	local profile
	if lp then
		profile = new("Frame", {
			Parent = main,
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 8, 1, -8),
			Size = UDim2.new(0, SIDE - 16, 0, 38),
			BackgroundColor3 = theme.Element,
			BackgroundTransparency = L.rowT,
		}, { corner(6) })
		local avatar = new("Frame", {
			Parent = profile,
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 6, 0.5, 0),
			Size = UDim2.fromOffset(26, 26),
			BackgroundColor3 = theme.Accent,
		}, { corner(13) })
		local initial = new("TextLabel", {
			Parent = avatar,
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 1, 0),
			FontFace = FONT_BOLD,
			TextSize = 15,
			TextColor3 = theme.AccentText,
			Text = string.upper(string.sub(lp.Name, 1, 1)),
		})
		local pic = new("ImageLabel", {
			Parent = avatar,
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 1, 0),
			Image = "",
			ZIndex = 2,
		}, { corner(13) })
		task.spawn(function()
			local ok, url = pcall(function()
				return Players:GetUserThumbnailAsync(lp.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
			end)
			if ok and url and pic.Parent then
				pic.Image = url
			end
		end)
		local nameLabel = new("TextLabel", {
			Parent = profile,
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 38, 0, 5),
			Size = UDim2.new(1, -42, 0, 15),
			FontFace = FONT_SEMI,
			TextSize = 13,
			TextColor3 = theme.Text,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Text = lp.DisplayName,
		})
		local subLabel = new("TextLabel", {
			Parent = profile,
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 38, 0, 20),
			Size = UDim2.new(1, -42, 0, 13),
			FontFace = FONT,
			TextSize = 11,
			TextColor3 = L.dim,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Text = "@" .. lp.Name,
		})
		-- Click the card to hide the avatar and names (for recording), click
		-- again to show them. Remembered between runs when the executor can
		-- write files.
		local HIDE_FILE = CONFIG_ROOT .. "/profile-hidden.txt"
		local hidden = false
		pcall(function()
			hidden = type(isfile) == "function" and isfile(HIDE_FILE) and readfile(HIDE_FILE) == "1"
		end)
		local loaded = false
		local function showProfile()
			nameLabel.Text = hidden and "Hidden" or lp.DisplayName
			subLabel.Text = hidden and "Click to show" or ("@" .. lp.Name)
			pic.Visible = not hidden
			initial.Visible = hidden or not loaded
			initial.Text = hidden and "?" or string.upper(string.sub(lp.Name, 1, 1))
			avatar.BackgroundColor3 = hidden and theme.Well or theme.Accent
		end
		pic:GetPropertyChangedSignal("Image"):Connect(function()
			loaded = pic.Image ~= ""
			showProfile()
		end)
		local hit = new("TextButton", {
			Parent = profile,
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 1, 0),
			Text = "",
			ZIndex = 3,
		})
		rowHover(hit, profile, theme)
		hit.MouseButton1Click:Connect(function()
			hidden = not hidden
			showProfile()
			pcall(function()
				if type(writefile) == "function" then
					if type(isfolder) == "function" and type(makefolder) == "function" and not isfolder(CONFIG_ROOT) then
						makefolder(CONFIG_ROOT)
					end
					writefile(HIDE_FILE, hidden and "1" or "0")
				end
			end)
		end)
		showProfile()
	end
	self._pages = new("Frame", {
		Parent = main,
		BackgroundTransparency = 1,
		Position = UDim2.new(0, SIDE + 1, 0, HEADER),
		Size = UDim2.new(1, -SIDE - 1, 1, -HEADER),
		ClipsDescendants = true,
	})
	local bodyParts = { divider, self._tabList, self._pages, profile }

	local grip -- the resize corner, made below
	local minimized = false
	minBtn.MouseButton1Click:Connect(function()
		minimized = not minimized
		for _, part in pairs(bodyParts) do
			part.Visible = not minimized
		end
		search.Visible = not minimized
		grip.Visible = not minimized
		tween(root, { Size = minimized and UDim2.new(size.X.Scale, size.X.Offset, 0, HEADER) or size }, 0.3)
	end)

	-- Resize from the bottom-right corner (mouse and touch). The top-left
	-- corner stays put while dragging.
	local MIN_W, MIN_H = 380, 240
	grip = new("TextButton", {
		Parent = root,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, 0, 1, 0),
		Size = UDim2.fromOffset(18, 18),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 5,
	})
	local gripLines = {
		bar(grip, theme.Text, 10, 2, 0, 0, -45),
		bar(grip, theme.Text, 5, 2, 3, 3, -45),
	}
	for _, g in ipairs(gripLines) do
		g.ZIndex = 5
		g.BackgroundTransparency = 0.7
	end
	local function gripLook(on)
		for _, g in ipairs(gripLines) do
			tween(g, { BackgroundTransparency = on and 0.2 or 0.7, BackgroundColor3 = on and theme.Accent or theme.Text })
		end
	end
	local resizing, resizeStart, resizeFrom, resizePos
	grip.MouseEnter:Connect(function()
		gripLook(true)
	end)
	grip.MouseLeave:Connect(function()
		if not resizing then
			gripLook(false)
		end
	end)
	grip.InputBegan:Connect(function(input)
		if minimized then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			resizing = true
			resizeStart = input.Position
			resizeFrom = Vector2.new(size.X.Offset, size.Y.Offset)
			resizePos = root.Position
			gripLook(true)
		end
	end)
	self:_connect(UserInputService.InputChanged:Connect(function(input)
		if resizing and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local s = math.max(scale.Scale, 0.01)
			local d = (input.Position - resizeStart) / s
			local vp = gui.AbsoluteSize / s
			local w = math.floor(math.clamp(resizeFrom.X + d.X, MIN_W, math.max(MIN_W, vp.X - 20)))
			local h = math.floor(math.clamp(resizeFrom.Y + d.Y, MIN_H, math.max(MIN_H, vp.Y - 20)))
			size = UDim2.fromOffset(w, h)
			root.Size = size
			-- The window is centred on its position, so move it by half the
			-- growth to keep the top-left corner where it was.
			local dw, dh = (w - resizeFrom.X) * s / 2, (h - resizeFrom.Y) * s / 2
			root.Position = UDim2.new(resizePos.X.Scale, resizePos.X.Offset + dw, resizePos.Y.Scale, resizePos.Y.Offset + dh)
			placeSearch()
		end
	end))
	self:_connect(UserInputService.InputEnded:Connect(function(input)
		if resizing and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			resizing = false
			gripLook(false)
		end
	end))

	-- Keeps the header reachable: at least 80px of it on screen sideways,
	-- top edge below 0 and the header above the bottom.
	local function clampPos(pos)
		local vp = gui.AbsoluteSize
		local sz = root.AbsoluteSize
		if vp.X <= 0 or vp.Y <= 0 then
			return pos
		end
		local keep = math.min(80, sz.X / 2)
		local cx = vp.X * pos.X.Scale + pos.X.Offset
		local cy = vp.Y * pos.Y.Scale + pos.Y.Offset
		cx = math.clamp(cx, keep - sz.X / 2, vp.X - keep + sz.X / 2)
		cy = math.clamp(cy, sz.Y / 2, math.max(sz.Y / 2, vp.Y - HEADER * scale.Scale + sz.Y / 2))
		return UDim2.new(pos.X.Scale, cx - vp.X * pos.X.Scale, pos.Y.Scale, cy - vp.Y * pos.Y.Scale)
	end
	self:_connect(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		root.Position = clampPos(root.Position)
	end))

	-- Dragging by the header (mouse and touch)
	local dragging, dragStart, startPos
	top.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			-- Not when the press is on the search box (selecting text).
			local p, sp, ss = input.Position, search.AbsolutePosition, search.AbsoluteSize
			if search.Visible and p.X >= sp.X and p.X <= sp.X + ss.X and p.Y >= sp.Y and p.Y <= sp.Y + ss.Y then
				return
			end
			dragging = true
			dragStart = input.Position
			startPos = root.Position
		end
	end)
	self:_connect(UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local d = input.Position - dragStart
			root.Position = clampPos(UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y))
		end
	end))
	self:_connect(UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end))

	-- Show/hide key
	self:_connect(UserInputService.InputBegan:Connect(function(input, gp)
		if not gp and input.KeyCode == toggleKey and not self._binding and input ~= self._bindInput then
			self:Toggle()
		end
	end))

	-- Touch devices get a small pill to reopen the window: tap to show or
	-- hide, drag to move it out of the way.
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		local mobile = new("TextButton", {
			Parent = gui,
			Position = UDim2.new(0, 12, 0, 60),
			Size = UDim2.new(0, 104, 0, 36),
			BackgroundColor3 = theme.Background,
			BackgroundTransparency = L.glass,
			FontFace = FONT_SEMI,
			TextSize = 15,
			TextColor3 = theme.Text,
			Text = "Open Script",
			AutoButtonColor = false,
		}, { corner(8) })
		rim(mobile, theme, L.rimHoverT)
		local pressAt, pressFrom, moved
		mobile.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				pressAt, pressFrom, moved = input.Position, mobile.Position, false
			end
		end)
		self:_connect(UserInputService.InputChanged:Connect(function(input)
			if pressAt and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseMovement) then
				local d = input.Position - pressAt
				if d.Magnitude > 6 then
					moved = true
				end
				if moved then
					mobile.Position = UDim2.new(0, pressFrom.X.Offset + d.X, 0, pressFrom.Y.Offset + d.Y)
				end
			end
		end))
		self:_connect(UserInputService.InputEnded:Connect(function(input)
			if pressAt and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) then
				if not moved then
					self:Toggle()
				end
				pressAt = nil
			end
		end))
	end

	table.insert(SN._windows, self)
	self:_pop(0.92, 1, 0.35)
	return self
end

function SN:Reset()
	-- A copy: Destroy removes each window from self._windows as it goes.
	for _, w in ipairs(table.clone(self._windows)) do
		pcall(function()
			w:Destroy()
		end)
	end
	for _, g in ipairs(self._guis) do
		pcall(function()
			g:Destroy()
		end)
	end
	self._windows = {}
	self._guis = {}
	self.Flags = {}
	notifyHolder = nil
	notifyShown = {}
end

----------------------------------------------------------------------------
-- Thread identity guard. The window lives in gethui()/CoreGui, which only a
-- thread at the executor's own identity may touch. Calling require() on a
-- game ModuleScript (and some game callbacks) leaves the calling thread at a
-- lower identity, so a later SetText/SetValue from it would throw "lacking
-- capability Plugin". Every public method below is wrapped: it raises the
-- thread back to the identity the library loaded with for the call, or, on
-- executors without setthreadidentity, hands the call to a library-owned
-- signal (which runs at that identity) and applies it a moment later.
----------------------------------------------------------------------------

local function pickFn(...)
	for i = 1, select("#", ...) do
		local f = select(i, ...)
		if typeof(f) == "function" then
			return f
		end
	end
	return nil
end
local synT = typeof(syn) == "table" and syn or {}
local getIdentity = pickFn(
	rawget(env, "getthreadidentity") or getthreadidentity,
	rawget(env, "get_thread_identity"),
	rawget(env, "getidentity"),
	rawget(env, "getthreadcontext") or getthreadcontext,
	rawget(env, "get_thread_context"),
	synT.get_thread_identity,
	synT.get_thread_context
)
local setIdentity = pickFn(
	rawget(env, "setthreadidentity") or setthreadidentity,
	rawget(env, "set_thread_identity"),
	rawget(env, "setidentity"),
	rawget(env, "setthreadcontext") or setthreadcontext,
	rawget(env, "set_thread_context"),
	synT.set_thread_identity,
	synT.set_thread_context
)
local LIB_IDENTITY = nil
if getIdentity then
	local ok, id = pcall(getIdentity)
	if ok and type(id) == "number" then
		LIB_IDENTITY = id
	end
end

local relayJobs, relayId = {}, 0
-- A BindableFunction rather than an event: Invoke waits for the call, so
-- the caller still gets its return value (a Create* call gets its handle).
local relay = Instance.new("BindableFunction")
relay.OnInvoke = function(id)
	local job = relayJobs[id]
	relayJobs[id] = nil
	if job then
		job()
	end
end

local function isCapabilityError(err)
	err = tostring(err)
	return err:find("lacking capability", 1, true) ~= nil
		or err:find("cannot access", 1, true) ~= nil
		or err:find("lacking permission", 1, true) ~= nil
		or err:find("current identity", 1, true) ~= nil
end

local function elevated(fn)
	return function(...)
		local firstErr
		-- 1. Raise the thread to the library's identity for the call.
		if setIdentity and LIB_IDENTITY and getIdentity then
			local okId, cur = pcall(getIdentity)
			if okId and type(cur) == "number" and cur ~= LIB_IDENTITY then
				local raised = pcall(setIdentity, LIB_IDENTITY)
				local res = table.pack(pcall(fn, ...))
				if raised then
					pcall(setIdentity, cur)
				end
				if res[1] then
					return table.unpack(res, 2, res.n)
				end
				if not isCapabilityError(res[2]) then
					error(res[2], 0)
				end
				-- setthreadidentity exists but didn't help (blocked or a stub).
				firstErr = res[2]
			end
		end
		-- 2. Already at the right identity (or no way to tell): just call.
		if not firstErr then
			local res = table.pack(pcall(fn, ...))
			if res[1] then
				return table.unpack(res, 2, res.n)
			end
			if not isCapabilityError(res[2]) then
				error(res[2], 0)
			end
			firstErr = res[2]
		end
		-- 3. Run the call through the library's BindableFunction, whose
		-- callback runs at the identity the library loaded with.
		local args = table.pack(...)
		local out
		relayId += 1
		local id = relayId
		relayJobs[id] = function()
			out = table.pack(pcall(fn, table.unpack(args, 1, args.n)))
		end
		local invoked = pcall(function()
			relay:Invoke(id)
		end)
		relayJobs[id] = nil
		if not invoked or not out then
			error(firstErr, 0)
		end
		if out[1] then
			return table.unpack(out, 2, out.n)
		end
		error(out[2], 0)
	end
end

local guarded = setmetatable({}, { __mode = "k" })
local function guard(obj)
	if type(obj) ~= "table" or guarded[obj] then
		return obj
	end
	guarded[obj] = true
	for k, v in pairs(obj) do
		if type(k) == "string" and type(v) == "function" and k:sub(1, 1) ~= "_" then
			obj[k] = elevated(v)
		end
	end
	return obj
end

local function guardMethods(tbl)
	for k, v in pairs(tbl) do
		if type(k) == "string" and type(v) == "function" and k:sub(1, 1) ~= "_" then
			local call = elevated(v)
			tbl[k] = function(...)
				local res = table.pack(call(...))
				guard(res[1])
				return table.unpack(res, 1, res.n)
			end
		end
	end
end

guardMethods(Elements)
guardMethods(Tab)
guardMethods(Window)
guardMethods(SN)

return SN
