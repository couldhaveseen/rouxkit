--[[
	Roux Kit  v1.3  (macOS build, single file, permission-safe)
	Native macOS window chrome: traffic lights, vibrancy sidebar, hairline separators.
	Portrait = real official White House photograph of Barack Obama, 44th President.

	ASSET RESOLUTION ORDER (first hit wins):
	  1. local file  RouxKit/obama.png
	  2. repo raw    CFG.RepoAsset
	  3. wikimedia   CFG.ObamaURLs
	  4. decal ids   CFG.ObamaAssets

	Traffic lights: red closes, yellow hides, green zooms.
	Toggle = RightShift. Ctrl+Enter runs the editor.
]]

local CFG = {
	Title   = "Roux Kit",
	Version = "v1.3",
	Keybind = Enum.KeyCode.RightShift,
	Root    = "RouxKit",
	LocalAsset = "RouxKit/obama.png",
	RepoAsset = "https://raw.githubusercontent.com/USER/REPO/main/assets/obama.png",
	ObamaURLs = {
		"https://upload.wikimedia.org/wikipedia/commons/thumb/8/8d/President_Barack_Obama.jpg/256px-President_Barack_Obama.jpg",
		"https://upload.wikimedia.org/wikipedia/commons/thumb/8/8d/President_Barack_Obama.jpg/512px-President_Barack_Obama.jpg",
		"https://upload.wikimedia.org/wikipedia/commons/thumb/8/8c/President_Barack_Obama_%28square%29.jpg/256px-President_Barack_Obama_%28square%29.jpg",
		"https://upload.wikimedia.org/wikipedia/commons/8/8d/President_Barack_Obama.jpg",
	},
	ObamaAssets = { "rbxassetid://7229442422" },
}

local Players    = game:GetService("Players")
local UIS        = game:GetService("UserInputService")
local Tween      = game:GetService("TweenService")
local LP         = Players.LocalPlayer

--=========================================================
--  SAFE HELPERS (the permission fix)
--=========================================================
local function global(name)
	local ok, fn = pcall(function() return getfenv()[name] end)
	if ok and type(fn) == "function" then return fn end
	local ok2, fn2 = pcall(function() return _G[name] end)
	if ok2 and type(fn2) == "function" then return fn2 end
	return nil
end

local FS = { root = CFG.Root, ok = false }
FS.writefile      = global("writefile")
FS.readfile       = global("readfile")
FS.isfile         = global("isfile")
FS.isfolder       = global("isfolder")
FS.listfiles      = global("listfiles")
FS.delfile        = global("delfile")
FS.makefolder     = global("makefolder")
FS.getcustomasset = global("getcustomasset")
FS.setclipboard   = global("setclipboard")

local function fsCall(fn, ...)
	if not fn then return false, "missing api" end
	local r = table.pack(pcall(fn, ...))
	return r[1], r[2]
end

local function fsInit()
	if not (FS.writefile and FS.makefolder and FS.isfolder and FS.listfiles) then return end
	fsCall(FS.makefolder, FS.root)
	fsCall(FS.makefolder, FS.root .. "/scripts")
	fsCall(FS.makefolder, FS.root .. "/autoexec")
	local ok, res = fsCall(FS.isfolder, FS.root)
	if ok and res == true then FS.ok = true end
end
fsInit()

local function httpGet(url)
	local ok, res = pcall(function() return game:HttpGet(url) end)
	if ok and type(res) == "string" and #res > 0 then return res end
	local ok2, res2 = pcall(function() return game:HttpGetAsync(url) end)
	if ok2 and type(res2) == "string" and #res2 > 0 then return res2 end
	local ok3, res3 = pcall(function() return game:GetService("HttpService"):GetAsync(url) end)
	if ok3 and type(res3) == "string" and #res3 > 0 then return res3 end
	return nil
end

local function resolveParent()
	local gethui = global("gethui")
	if gethui then
		local ok, hui = pcall(gethui)
		if ok and typeof(hui) == "Instance" then return hui end
	end
	local ok, cg = pcall(function() return game:GetService("CoreGui") end)
	if ok and cg then
		local ok2 = pcall(function() return #cg:GetChildren() end)
		if ok2 then return cg end
	end
	return LP:FindFirstChildOfClass("PlayerGui") or LP:WaitForChild("PlayerGui", 10)
end

local function make(class, props, parent)
	local inst = Instance.new(class)
	for k, v in pairs(props or {}) do inst[k] = v end
	if parent then inst.Parent = parent end
	return inst
end

local function corner(parent, r)
	make("UICorner", { CornerRadius = UDim.new(0, r or 6) }, parent)
end

local function hairline(parent, y)
	return make("Frame", {
		Size = UDim2.new(1, 0, 0, 1),
		Position = UDim2.new(0, 0, 0, y),
		BackgroundColor3 = Color3.fromRGB(58, 58, 62),
		BorderSizePixel = 0,
		ZIndex = 4,
	}, parent)
end

local Conns = {}
local function track(c) table.insert(Conns, c) return c end

--=========================================================
--  ROOT GUI
--=========================================================
local gui = Instance.new("ScreenGui")
gui.Name = "RouxKit"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 999

local parent = resolveParent()
if not pcall(function() gui.Parent = parent end) or not gui.Parent then
	pcall(function() gui.Parent = LP:FindFirstChildOfClass("PlayerGui") end)
end

--=========================================================
--  macOS PALETTE
--=========================================================
local C = {
	bg     = Color3.fromRGB(30, 30, 32),
	chrome = Color3.fromRGB(38, 38, 41),
	panel  = Color3.fromRGB(38, 38, 41),
	field  = Color3.fromRGB(24, 24, 26),
	raised = Color3.fromRGB(52, 52, 57),
	line   = Color3.fromRGB(58, 58, 62),
	text   = Color3.fromRGB(245, 245, 247),
	dim    = Color3.fromRGB(154, 154, 160),
	accent = Color3.fromRGB(10, 132, 255),
	good   = Color3.fromRGB(48, 209, 88),
	bad    = Color3.fromRGB(255, 69, 58),
	warn   = Color3.fromRGB(255, 214, 10),
	close  = Color3.fromRGB(255, 95, 87),
	min    = Color3.fromRGB(254, 188, 46),
	zoom   = Color3.fromRGB(40, 200, 64),
}

--=========================================================
--  PORTRAIT
--=========================================================
local resolvedAsset
local portraitFrames = {}

local function loadPortrait()
	if resolvedAsset then return resolvedAsset end

	if FS.ok and FS.isfile and FS.getcustomasset then
		local exists = fsCall(FS.isfile, CFG.LocalAsset)
		if exists then
			local ok, asset = pcall(FS.getcustomasset, CFG.LocalAsset)
			if ok and type(asset) == "string" then
				resolvedAsset = asset
				return asset
			end
		end
	end

	if CFG.RepoAsset and CFG.RepoAsset ~= "" and FS.writefile and FS.getcustomasset then
		local body = httpGet(CFG.RepoAsset)
		if body then
			local path = CFG.Root .. "/obama.png"
			local wrote = fsCall(FS.writefile, path, body)
			if wrote then
				local ok, asset = pcall(FS.getcustomasset, path)
				if ok and type(asset) == "string" then
					resolvedAsset = asset
					return asset
				end
			end
		end
	end

	if FS.writefile and FS.getcustomasset then
		for _, url in ipairs(CFG.ObamaURLs) do
			local body = httpGet(url)
			if body then
				local path = CFG.Root .. "/obama.png"
				local wrote = fsCall(FS.writefile, path, body)
				if wrote then
					local ok, asset = pcall(FS.getcustomasset, path)
					if ok and type(asset) == "string" then
						resolvedAsset = asset
						return asset
					end
				end
			end
		end
	end

	resolvedAsset = CFG.ObamaAssets[1]
	return resolvedAsset
end

local function applyPortrait()
	local asset = loadPortrait()
	if not asset then return end
	for _, img in ipairs(portraitFrames) do
		if img.Parent then img.Image = asset end
	end
end

local function buildPortrait(holder, size, position, parentFrame, radius)
	local frame = make("Frame", {
		Size = UDim2.fromOffset(size, size),
		Position = position,
		BackgroundColor3 = C.raised,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = 5,
	}, parentFrame)
	corner(frame, radius or math.floor(size / 3))

	make("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "44",
		Font = Enum.Font.GothamBold,
		TextSize = math.floor(size / 2.8),
		TextColor3 = C.dim,
		ZIndex = 5,
	}, frame)

	local img = make("ImageLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Image = resolvedAsset or "",
		ScaleType = Enum.ScaleType.Crop,
		ZIndex = 6,
	}, frame)

	table.insert(portraitFrames, img)
	table.insert(holder, frame)
	return img
end

--=========================================================
--  WINDOW
--=========================================================
local win = make("Frame", {
	Name = "Window",
	Size = UDim2.fromOffset(700, 500),
	Position = UDim2.new(0.5, -350, 0.5, -250),
	BackgroundColor3 = C.bg,
	BorderSizePixel = 0,
	ClipsDescendants = true,
	Active = true,
}, gui)
corner(win, 12)
make("UIStroke", { Color = Color3.fromRGB(70, 70, 76), Thickness = 1, Transparency = 0.25 }, win)

--=========================================================
--  TITLE BAR
--=========================================================
local bar = make("Frame", {
	Name = "Bar",
	Size = UDim2.new(1, 0, 0, 52),
	BackgroundColor3 = C.chrome,
	BorderSizePixel = 0,
	ZIndex = 3,
}, win)
hairline(bar, 51)

local lightRow = make("Frame", {
	Size = UDim2.fromOffset(70, 14),
	Position = UDim2.fromOffset(14, 19),
	BackgroundTransparency = 1,
	ZIndex = 6,
}, bar)

local lights = {}
local lightSpecs = {
	{ C.close, "✕", -34, function() end },
	{ C.min, "—", 0, function() end },
	{ C.zoom, "⤢", 34, function() end },
}

for index, spec in ipairs(lightSpecs) do
	local dot = make("TextButton", {
		Size = UDim2.fromOffset(13, 13),
		Position = UDim2.fromOffset((index - 1) * 20, 0),
		BackgroundColor3 = spec[1],
		Text = "",
		Font = Enum.Font.GothamBold,
		TextSize = 8,
		TextColor3 = Color3.fromRGB(40, 40, 40),
		AutoButtonColor = false,
		BorderSizePixel = 0,
		ZIndex = 6,
	}, lightRow)
	corner(dot, 7)
	lights[index] = dot

	dot.MouseEnter:Connect(function() dot.Text = spec[2] end)
	dot.MouseLeave:Connect(function() dot.Text = "" end)
end

-- centered title stack
local titleStack = make("Frame", {
	Size = UDim2.fromOffset(220, 40),
	Position = UDim2.new(0.5, 0, 0, 7),
	AnchorPoint = Vector2.new(0.5, 0),
	BackgroundTransparency = 1,
	ZIndex = 6,
}, bar)

local titleRow = make("Frame", {
	Size = UDim2.fromScale(1, 20),
	BackgroundTransparency = 1,
	ZIndex = 6,
}, titleStack)

local portraitImg = buildPortrait({}, 18, UDim2.fromOffset(52, 1), titleRow, 5)

local titleLabel = make("TextLabel", {
	Size = UDim2.new(1, -80, 0, 20),
	Position = UDim2.fromOffset(74, 0),
	BackgroundTransparency = 1,
	Text = CFG.Title,
	Font = Enum.Font.GothamBold,
	TextSize = 13,
	TextColor3 = C.text,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 6,
}, titleRow)

local tag = make("TextLabel", {
	Size = UDim2.fromScale(1, 13),
	Position = UDim2.fromOffset(0, 21),
	BackgroundTransparency = 1,
	Text = CFG.Version .. "  ·  macOS  ·  detecting…",
	Font = Enum.Font.Gotham,
	TextSize = 10,
	TextColor3 = C.dim,
	ZIndex = 6,
}, titleStack)

local function refreshTag()
	local identify = global("identifyexecutor")
	local name = "Unknown"
	if identify then
		local ok, a = pcall(identify)
		if ok then name = tostring(a) end
	end
	tag.Text = string.format("%s  ·  macOS  ·  %s  ·  fs:%s", CFG.Version, name, FS.ok and "on" or "off")
end
task.spawn(refreshTag)

--=========================================================
--  NOTIFICATIONS
--=========================================================
local toastHolder = make("Frame", {
	Size = UDim2.new(0, 260, 1, -20),
	Position = UDim2.new(1, 14, 0, 12),
	BackgroundTransparency = 1,
	ZIndex = 50,
}, gui)

local function notify(text, good)
	local card = make("Frame", {
		Size = UDim2.new(1, 0, 0, 34),
		BackgroundColor3 = Color3.fromRGB(48, 48, 52),
		BorderSizePixel = 0,
		ZIndex = 50,
	}, toastHolder)
	corner(card, 8)
	make("UIStroke", { Color = good and C.good or C.bad, Thickness = 1, Transparency = 0.4 }, card)

	make("TextLabel", {
		Size = UDim2.new(1, -16, 1, 0),
		Position = UDim2.fromOffset(10, 0),
		BackgroundTransparency = 1,
		Text = tostring(text),
		Font = Enum.Font.Gotham,
		TextSize = 11,
		TextColor3 = C.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 50,
	}, card)

	task.delay(2.4, function()
		Tween:Create(card, TweenInfo.new(0.25), { BackgroundTransparency = 1 }):Play()
		task.delay(0.3, function() card:Destroy() end)
	end)
end

--=========================================================
--  SIDEBAR
--=========================================================
local side = make("Frame", {
	Size = UDim2.new(0, 158, 1, -52),
	Position = UDim2.fromOffset(0, 52),
	BackgroundColor3 = Color3.fromRGB(33, 33, 35),
	BorderSizePixel = 0,
	ZIndex = 2,
}, win)
make("Frame", {
	Size = UDim2.new(0, 1, 1, 0),
	Position = UDim2.new(1, -1, 0, 0),
	BackgroundColor3 = C.line,
	BorderSizePixel = 0,
}, side)

local content = make("Frame", {
	Size = UDim2.new(1, -158, 1, -52),
	Position = UDim2.fromOffset(158, 52),
	BackgroundTransparency = 1,
	ZIndex = 2,
}, win)

local pages, sideButtons = {}, {}
local activePage

local function showPage(id)
	for key, page in pairs(pages) do
		page.Visible = (key == id)
		local btn = sideButtons[key]
		if btn then
			btn.BackgroundColor3 = (key == id) and C.accent or Color3.fromRGB(33, 33, 35)
			btn.TextLabel.TextColor3 = (key == id) and Color3.new(1, 1, 1) or C.text
			btn.Glyph.TextColor3 = btn.TextLabel.TextColor3
		end
	end
	activePage = id
end

local function addPage(id, label, glyph)
	local page = make("Frame", {
		Name = id,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
	}, content)
	pages[id] = page

	local btn = make("TextButton", {
		Size = UDim2.new(1, -20, 0, 28),
		Position = UDim2.fromOffset(10, 10 + (#sideButtons * 31)),
		BackgroundColor3 = Color3.fromRGB(33, 33, 35),
		Text = "",
		AutoButtonColor = false,
		BorderSizePixel = 0,
	}, side)
	corner(btn, 7)

	local text = make("TextLabel", {
		Size = UDim2.new(1, -34, 1, 0),
		Position = UDim2.fromOffset(30, 0),
		BackgroundTransparency = 1,
		Text = label,
		Font = Enum.Font.Gotham,
		TextSize = 12,
		TextColor3 = C.text,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, btn)
	btn.TextLabel = text

	local glyphLabel = make("TextLabel", {
		Size = UDim2.fromOffset(22, 22),
		Position = UDim2.fromOffset(7, 3),
		BackgroundTransparency = 1,
		Text = glyph,
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		TextColor3 = C.text,
	}, btn)
	btn.Glyph = glyphLabel

	btn.MouseButton1Click:Connect(function() showPage(id) end)
	return page, btn
end

local function smallButton(parentFrame, x, label, color, w)
	local b = make("TextButton", {
		Size = UDim2.fromOffset(w or 74, 28),
		Position = UDim2.fromOffset(x, 0),
		BackgroundColor3 = color or C.raised,
		Text = label,
		Font = Enum.Font.GothamMedium,
		TextSize = 11,
		TextColor3 = C.text,
		AutoButtonColor = false,
		BorderSizePixel = 0,
	}, parentFrame)
	corner(b, 7)
	return b
end

--=========================================================
--  PAGE: EDITOR
--=========================================================
local editorPage = addPage("Editor", "Editor", "›_")

local toolbar = make("Frame", {
	Size = UDim2.new(1, -28, 0, 28),
	Position = UDim2.fromOffset(14, 12),
	BackgroundTransparency = 1,
}, editorPage)

local editorBox = make("ScrollingFrame", {
	Size = UDim2.new(1, -28, 1, -186),
	Position = UDim2.fromOffset(14, 48),
	BackgroundColor3 = C.field,
	BorderSizePixel = 0,
	CanvasSize = UDim2.new(0, 0, 0, 0),
	ScrollBarThickness = 6,
	ScrollBarImageColor3 = C.line,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, editorPage)
corner(editorBox, 8)

local lineNums = make("TextLabel", {
	Size = UDim2.new(0, 30, 0, 0),
	Position = UDim2.fromOffset(0, 8),
	BackgroundTransparency = 1,
	Text = "1",
	Font = Enum.Font.Code,
	TextSize = 12,
	TextColor3 = Color3.fromRGB(96, 96, 102),
	TextXAlignment = Enum.TextXAlignment.Right,
	TextYAlignment = Enum.TextYAlignment.Top,
}, editorBox)

local editor = make("TextBox", {
	Size = UDim2.new(1, -44, 0, 0),
	Position = UDim2.fromOffset(38, 8),
	BackgroundTransparency = 1,
	Text = "-- Roux Kit\nprint(\"hello from the 44th\")\n",
	PlaceholderText = "-- paste a script here",
	PlaceholderColor3 = C.dim,
	Font = Enum.Font.Code,
	TextSize = 12,
	TextColor3 = C.text,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top,
	MultiLine = true,
	ClearTextOnFocus = false,
	TextWrapped = false,
}, editorBox)

local function refreshLines()
	local count = select(2, editor.Text:gsub("\n", "\n"))
	local nums = {}
	for i = 1, count + 1 do nums[i] = i end
	lineNums.Text = table.concat(nums, "\n")
	editor.Size = UDim2.new(1, -44, 0, editor.TextBounds.Y + 14)
	lineNums.Size = UDim2.new(0, 30, 0, editor.TextBounds.Y + 14)
end
track(editor:GetPropertyChangedSignal("Text"):Connect(refreshLines))
track(editor:GetPropertyChangedSignal("TextBounds"):Connect(refreshLines))
task.defer(refreshLines)

--=========================================================
--  CONSOLE
--=========================================================
local consoleBox = make("ScrollingFrame", {
	Size = UDim2.new(1, -28, 1, -216),
	Position = UDim2.fromOffset(14, 208),
	BackgroundColor3 = C.field,
	BorderSizePixel = 0,
	CanvasSize = UDim2.new(0, 0, 0, 0),
	ScrollBarThickness = 6,
	ScrollBarImageColor3 = C.line,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	Visible = false,
}, editorPage)
corner(consoleBox, 8)

local consoleInner = make("Frame", {
	Size = UDim2.new(1, 0, 0, 0),
	BackgroundTransparency = 1,
	AutomaticSize = Enum.AutomaticSize.Y,
}, consoleBox)

local logCount = 0

local function log(level, ...)
	local parts = {}
	for i = 1, select("#", ...) do
		parts[i] = tostring((select(i, ...)))
	end
	local message = table.concat(parts, " "):gsub("\n", " ")

	local colors = { print = C.text, warn = C.warn, error = C.bad, info = C.accent }
	local row = make("TextLabel", {
		Size = UDim2.new(1, -12, 0, 0),
		Position = UDim2.fromOffset(8, 0),
		BackgroundTransparency = 1,
		Text = string.format("[%s] %s", os.date("%H:%M:%S"), message),
		Font = Enum.Font.Code,
		TextSize = 11,
		TextColor3 = colors[level] or C.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
		AutomaticSize = Enum.AutomaticSize.Y,
	}, consoleInner)

	logCount = logCount + 1
	if logCount > 200 then
		local first = consoleInner:GetChildren()[1]
		if first then first:Destroy() end
		logCount = logCount - 1
	end

	task.defer(function()
		consoleBox.CanvasPosition = Vector2.new(0, math.max(0, consoleInner.AbsoluteSize.Y - consoleBox.AbsoluteSize.Y))
	end)
end

--=========================================================
--  EXECUTOR
--=========================================================
local function buildEnv()
	local base = getfenv(1)
	local env = setmetatable({}, { __index = base })

	env.print = function(...)
		log("print", ...)
		pcall(base.print, ...)
	end
	env.warn = function(...)
		log("warn", ...)
		pcall(base.warn, ...)
	end
	env.error = function(...)
		local parts = {}
		for i = 1, select("#", ...) do parts[i] = tostring((select(i, ...))) end
		log("error", table.concat(parts, " "))
		error(...)
	end
	return env
end

local function execute(code, quiet)
	if not code or code:gsub("%s", "") == "" then
		if not quiet then notify("Editor is empty", false) end
		return false
	end
	local loader = loadstring or load
	if not loader then
		log("error", "no loadstring in this executor")
		notify("No loadstring", false)
		return false
	end

	local ok, chunk, err = pcall(loader, code)
	if not ok or not chunk then
		log("error", "syntax: " .. tostring(chunk or err))
		if not quiet then notify("Syntax error", false) end
		return false
	end

	if setfenv then
		pcall(setfenv, chunk, buildEnv())
	end

	local ok2, err2 = pcall(chunk)
	if not ok2 then
		log("error", tostring(err2))
		if not quiet then notify("Runtime error", false) end
		return false
	end

	if not quiet then
		log("info", "executed")
		notify("Executed", true)
	end
	return true
end

local runBtn = smallButton(toolbar, 0, "Execute", C.accent, 84)
local clearBtn = smallButton(toolbar, 90, "Clear")
local saveBtn = smallButton(toolbar, 168, "Save")
local consoleBtn = smallButton(toolbar, 246, "Console")
local apiBtn = smallButton(toolbar, 324, "API Check")

runBtn.MouseButton1Click:Connect(function() execute(editor.Text) end)
clearBtn.MouseButton1Click:Connect(function() editor.Text = "" end)

saveBtn.MouseButton1Click:Connect(function()
	if not FS.ok then notify("No file access", false) return end
	local name = "script_" .. os.date("%H%M%S") .. ".lua"
	local ok = fsCall(FS.writefile, FS.root .. "/scripts/" .. name, editor.Text)
	notify(ok and ("Saved " .. name) or "Save failed", ok)
end)

local consoleOpen = false
local function setConsole(open)
	consoleOpen = open
	consoleBox.Visible = open
	editorBox.Size = open and UDim2.new(1, -28, 1, -216) or UDim2.new(1, -28, 1, -186)
	consoleBtn.BackgroundColor3 = open and C.accent or C.raised
end
consoleBtn.MouseButton1Click:Connect(function() setConsole(not consoleOpen) end)

apiBtn.MouseButton1Click:Connect(function()
	local probes = {
		"writefile", "readfile", "isfile", "isfolder", "listfiles", "delfile",
		"makefolder", "getcustomasset", "setclipboard", "getclipboard", "gethui",
		"identifyexecutor", "getgenv", "getgc", "getreg", "getupvalue", "setupvalue",
		"getrawmetatable", "hookfunction", "hookmetamethod", "getconnections",
		"firesignal", "fireclickdetector", "firetouchinterest", "getinstances",
		"getnilinstances", "getloadedmodules", "getscriptbytecode", "decompile",
		"checkcaller", "islclosure", "newcclosure", "cloneref", "compareinstances",
		"getnamecallmethod", "setreadonly", "makereadonly", "mousemoverel",
		"mouse1click", "keypress", "keyrelease", "http_request", "request",
		"getsenv", "getcallingscript", "loadstring", "setfenv", "getfenv",
	}

	local have, missing = 0, {}
	for _, name in ipairs(probes) do
		if global(name) then
			have = have + 1
		else
			table.insert(missing, name)
		end
	end

	setConsole(true)
	log("info", string.format("api check: %d/%d present", have, #probes))
	if #missing > 0 then
		log("warn", "missing: " .. table.concat(missing, ", "))
	end
	notify(string.format("%d/%d functions", have, #probes), have == #probes)
end)

local statusBar = make("Frame", {
	Size = UDim2.new(1, 0, 0, 22),
	Position = UDim2.new(0, 0, 1, -22),
	BackgroundColor3 = C.chrome,
	BorderSizePixel = 0,
	ZIndex = 3,
}, editorPage)
hairline(statusBar, 0)

make("TextLabel", {
	Size = UDim2.new(1, -24, 1, 0),
	Position = UDim2.fromOffset(14, 0),
	BackgroundTransparency = 1,
	Text = "Ctrl+Enter to execute  ·  RightShift to hide",
	Font = Enum.Font.Gotham,
	TextSize = 10,
	TextColor3 = C.dim,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 4,
}, statusBar)

--=========================================================
--  PAGE: HUB
--=========================================================
local hubPage = addPage("Hub", "Script Hub", "★")

local hubList = make("ScrollingFrame", {
	Size = UDim2.new(1, -28, 1, -66),
	Position = UDim2.fromOffset(14, 12),
	BackgroundTransparency = 1,
	CanvasSize = UDim2.new(0, 0, 0, 0),
	ScrollBarThickness = 6,
	ScrollBarImageColor3 = C.line,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, hubPage)

local urlBox = make("TextBox", {
	Size = UDim2.new(1, -104, 0, 28),
	Position = UDim2.new(0, 14, 1, -42),
	BackgroundColor3 = C.field,
	BorderSizePixel = 0,
	Text = "",
	PlaceholderText = "custom raw url",
	PlaceholderColor3 = C.dim,
	Font = Enum.Font.Code,
	TextSize = 11,
	TextColor3 = C.text,
	TextXAlignment = Enum.TextXAlignment.Left,
	ClearTextOnFocus = false,
}, hubPage)
corner(urlBox, 7)

local urlRun = make("TextButton", {
	Size = UDim2.fromOffset(80, 28),
	Position = UDim2.new(1, -94, 1, -42),
	BackgroundColor3 = C.accent,
	Text = "Run URL",
	Font = Enum.Font.GothamMedium,
	TextSize = 11,
	TextColor3 = C.text,
	AutoButtonColor = false,
	BorderSizePixel = 0,
}, hubPage)
corner(urlRun, 7)

urlRun.MouseButton1Click:Connect(function()
	local url = urlBox.Text
	if url == "" then notify("Paste a url first", false) return end
	task.spawn(function()
		local src = httpGet(url)
		if not src then notify("Download failed", false) return end
		execute(src)
	end)
end)

local hubScripts = {
	{ "Infinite Yield", "Admin command suite", "https://raw.githubusercontent.com/EdgeIY/infiniteyield/master/source" },
	{ "Hydroxide", "Upvalue / closure editor", "https://raw.githubusercontent.com/Upbolt/Hydroxide/master/src/init.lua" },
	{ "SimpleSpy", "Remote event logger", "https://raw.githubusercontent.com/exxtremestuffs/SimpleSpySource/master/SimpleSpy.lua" },
	{ "Dex Explorer", "Instance explorer", "https://raw.githubusercontent.com/Babyhamsta/RBX-Repo/main/Dex%20Explorer/out.lua" },
}

for index, entry in ipairs(hubScripts) do
	local card = make("Frame", {
		Size = UDim2.new(1, 0, 0, 50),
		Position = UDim2.fromOffset(0, (index - 1) * 56),
		BackgroundColor3 = C.panel,
		BorderSizePixel = 0,
	}, hubList)
	corner(card, 8)

	make("TextLabel", {
		Size = UDim2.new(1, -170, 0, 16),
		Position = UDim2.fromOffset(12, 9),
		BackgroundTransparency = 1,
		Text = entry[1],
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		TextColor3 = C.text,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, card)

	make("TextLabel", {
		Size = UDim2.new(1, -170, 0, 14),
		Position = UDim2.fromOffset(12, 26),
		BackgroundTransparency = 1,
		Text = entry[2],
		Font = Enum.Font.Gotham,
		TextSize = 10,
		TextColor3 = C.dim,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, card)

	local loadBtn = smallButton(card, 0, "Load", C.raised, 62)
	loadBtn.Position = UDim2.new(1, -142, 0, 11)
	loadBtn.MouseButton1Click:Connect(function()
		task.spawn(function()
			local src = httpGet(entry[3])
			if not src then notify("Download failed", false) return end
			editor.Text = src
			showPage("Editor")
			notify("Loaded into editor", true)
		end)
	end)

	local runScript = smallButton(card, 0, "Run", C.accent, 62)
	runScript.Position = UDim2.new(1, -74, 0, 11)
	runScript.MouseButton1Click:Connect(function()
		task.spawn(function()
			local src = httpGet(entry[3])
			if not src then notify("Download failed", false) return end
			execute(src)
		end)
	end)
end

--=========================================================
--  PAGE: TOOLS
--=========================================================
local toolsPage = addPage("Tools", "Tools", "≡")

local toolsList = make("ScrollingFrame", {
	Size = UDim2.new(1, -28, 1, -66),
	Position = UDim2.fromOffset(14, 12),
	BackgroundTransparency = 1,
	CanvasSize = UDim2.new(0, 0, 0, 0),
	ScrollBarThickness = 6,
	ScrollBarImageColor3 = C.line,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, toolsPage)

local function refreshFiles()
	for _, child in ipairs(toolsList:GetChildren()) do
		if child:IsA("Frame") or child:IsA("TextLabel") then child:Destroy() end
	end
	if not FS.ok then
		make("TextLabel", {
			Size = UDim2.new(1, 0, 0, 30),
			BackgroundTransparency = 1,
			Text = "No file access in this executor - save/load disabled",
			Font = Enum.Font.Gotham,
			TextSize = 11,
			TextColor3 = C.bad,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, toolsList)
		return
	end
	local ok, files = fsCall(FS.listfiles, FS.root .. "/scripts")
	if not ok or type(files) ~= "table" then return end
	if #files == 0 then
		make("TextLabel", {
			Size = UDim2.new(1, 0, 0, 24),
			BackgroundTransparency = 1,
			Text = "No saved scripts yet",
			Font = Enum.Font.Gotham,
			TextSize = 11,
			TextColor3 = C.dim,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, toolsList)
		return
	end
	for index, path in ipairs(files) do
		local name = path:match("[^/\\]+$") or path
		local row = make("Frame", {
			Size = UDim2.new(1, 0, 0, 38),
			Position = UDim2.fromOffset(0, (index - 1) * 44),
			BackgroundColor3 = C.panel,
			BorderSizePixel = 0,
		}, toolsList)
		corner(row, 8)

		make("TextLabel", {
			Size = UDim2.new(1, -150, 1, 0),
			Position = UDim2.fromOffset(12, 0),
			BackgroundTransparency = 1,
			Text = name,
			Font = Enum.Font.Code,
			TextSize = 11,
			TextColor3 = C.text,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, row)

		local open = smallButton(row, 0, "Open", C.raised, 60)
		open.Position = UDim2.new(1, -140, 0, 5)
		open.MouseButton1Click:Connect(function()
			local rok, src = fsCall(FS.readfile, path)
			if rok and type(src) == "string" then
				editor.Text = src
				showPage("Editor")
			else
				notify("Read failed", false)
			end
		end)

		local del = smallButton(row, 0, "Delete", C.bad, 60)
		del.Position = UDim2.new(1, -74, 0, 5)
		del.MouseButton1Click:Connect(function()
			fsCall(FS.delfile, path)
			task.defer(refreshFiles)
		end)
	end
end

local toolBar = make("Frame", {
	Size = UDim2.new(1, -28, 0, 28),
	Position = UDim2.new(0, 14, 1, -42),
	BackgroundTransparency = 1,
}, toolsPage)

local refreshBtn = smallButton(toolBar, 0, "Refresh", C.raised, 76)
refreshBtn.MouseButton1Click:Connect(refreshFiles)

local copyBtn = smallButton(toolBar, 82, "Copy JobId", C.raised, 90)
copyBtn.MouseButton1Click:Connect(function()
	if not FS.setclipboard then notify("No clipboard api", false) return end
	local ok = fsCall(FS.setclipboard, tostring(game.JobId))
	notify(ok and "JobId copied" or "Copy failed", ok)
end)

local rejoinBtn = smallButton(toolBar, 178, "Rejoin", C.accent, 76)
rejoinBtn.MouseButton1Click:Connect(function()
	local ok = pcall(function()
		game:GetService("TeleportService"):Teleport(game.PlaceId, LP)
	end)
	notify(ok and "Rejoining" or "Rejoin failed", ok)
end)

task.defer(refreshFiles)

--=========================================================
--  PAGE: SETTINGS
--=========================================================
local settingsPage = addPage("Settings", "Settings", "⚙")

local keyBtn = make("TextButton", {
	Size = UDim2.new(1, -28, 0, 32),
	Position = UDim2.fromOffset(14, 12),
	BackgroundColor3 = C.panel,
	Text = "Toggle key:  " .. CFG.Keybind.Name,
	Font = Enum.Font.Gotham,
	TextSize = 12,
	TextColor3 = C.text,
	AutoButtonColor = false,
	BorderSizePixel = 0,
}, settingsPage)
corner(keyBtn, 7)

local listening = false
keyBtn.MouseButton1Click:Connect(function()
	listening = true
	keyBtn.Text = "Press a key…"
end)
track(UIS.InputBegan:Connect(function(input)
	if not listening then return end
	if input.UserInputType == Enum.UserInputType.Keyboard then
		CFG.Keybind = input.KeyCode
		keyBtn.Text = "Toggle key:  " .. CFG.Keybind.Name
		listening = false
	end
end))

local accents = {
	{ "Blue", Color3.fromRGB(10, 132, 255) },
	{ "Graphite", Color3.fromRGB(142, 142, 147) },
	{ "Purple", Color3.fromRGB(191, 90, 242) },
	{ "Pink", Color3.fromRGB(255, 55, 95) },
	{ "Green", Color3.fromRGB(48, 209, 88) },
}

for index, entry in ipairs(accents) do
	local swatch = make("TextButton", {
		Size = UDim2.fromOffset(74, 28),
		Position = UDim2.fromOffset(14 + (index - 1) * 80, 54),
		BackgroundColor3 = entry[2],
		Text = entry[1],
		Font = Enum.Font.GothamMedium,
		TextSize = 10,
		TextColor3 = Color3.fromRGB(20, 20, 20),
		AutoButtonColor = false,
		BorderSizePixel = 0,
	}, settingsPage)
	corner(swatch, 7)
	swatch.MouseButton1Click:Connect(function()
		C.accent = entry[2]
		runBtn.BackgroundColor3 = entry[2]
		urlRun.BackgroundColor3 = entry[2]
		rejoinBtn.BackgroundColor3 = entry[2]
		showPage(activePage)
		notify("Accent applied", true)
	end)
end

make("TextLabel", {
	Size = UDim2.new(1, -28, 0, 14),
	Position = UDim2.fromOffset(14, 92),
	BackgroundTransparency = 1,
	Text = "Roux Kit " .. CFG.Version .. "  ·  macOS build  ·  Barack Obama, 44th President",
	Font = Enum.Font.Gotham,
	TextSize = 10,
	TextColor3 = C.dim,
	TextXAlignment = Enum.TextXAlignment.Left,
}, settingsPage)

local unloadBtn = smallButton(settingsPage, 14, "Unload", C.bad, 90)
unloadBtn.Position = UDim2.fromOffset(14, 112)

--=========================================================
--  BEHAVIOUR
--=========================================================
local function unload()
	for _, c in ipairs(Conns) do pcall(function() c:Disconnect() end) end
	pcall(function() gui:Destroy() end)
end
unloadBtn.MouseButton1Click:Connect(unload)

local hidden = false
local function hideWindow()
	hidden = true
	win.Visible = false
end

track(UIS.InputBegan:Connect(function(input, processed)
	if processed then return end
	if UIS:GetFocusedTextBox() then
		if input.KeyCode == Enum.KeyCode.Return and UIS:IsKeyDown(Enum.KeyCode.LeftControl) then
			execute(editor.Text)
		end
		return
	end
	if input.KeyCode == CFG.Keybind then
		hidden = not hidden
		win.Visible = not hidden
	end
end))

-- traffic light wiring
lights[1].MouseButton1Click:Connect(unload)
lights[2].MouseButton1Click:Connect(function()
	hideWindow()
	notify("Hidden — " .. CFG.Keybind.Name .. " to restore", true)
end)

local zoomed = false
local savedSize = UDim2.fromOffset(700, 500)
lights[3].MouseButton1Click:Connect(function()
	zoomed = not zoomed
	if zoomed then
		savedSize = win.Size
		local view = gui.AbsoluteSize
		win.Size = UDim2.fromOffset(math.floor(view.X * 0.92), math.floor(view.Y * 0.9))
		win.Position = UDim2.new(0.5, -math.floor(view.X * 0.46), 0.5, -math.floor(view.Y * 0.45))
	else
		win.Size = savedSize
		win.Position = UDim2.new(0.5, -math.floor(savedSize.X.Offset / 2), 0.5, -math.floor(savedSize.Y.Offset / 2))
	end
end)

-- drag
local dragging, dragStart, startPos
track(bar.InputBegan:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.MouseButton1 then
		dragging, dragStart, startPos = true, i.Position, win.Position
	end
end))
track(UIS.InputChanged:Connect(function(i)
	if dragging and i.UserInputType == Enum.UserInputType.MouseMovement then
		local d = i.Position - dragStart
		win.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
	end
end))
track(UIS.InputEnded:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end
end))

-- resize
local grip = make("Frame", {
	Size = UDim2.fromOffset(16, 16),
	Position = UDim2.new(1, -16, 1, -16),
	BackgroundTransparency = 1,
	ZIndex = 10,
}, win)

local resizing, resizeStart, sizeStart
track(grip.InputBegan:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.MouseButton1 then
		resizing, resizeStart, sizeStart = true, i.Position, win.AbsoluteSize
	end
end))
track(UIS.InputChanged:Connect(function(i)
	if resizing and i.UserInputType == Enum.UserInputType.MouseMovement then
		local d = i.Position - resizeStart
		win.Size = UDim2.fromOffset(math.max(600, sizeStart.X + d.X), math.max(420, sizeStart.Y + d.Y))
	end
end))
track(UIS.InputEnded:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.MouseButton1 then resizing = false end
end))

-- intro
win.Size = UDim2.fromOffset(700, 440)
Tween:Create(win, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
	Size = UDim2.fromOffset(700, 500),
}):Play()

showPage("Editor")
task.spawn(applyPortrait)
log("info", "Roux Kit " .. CFG.Version .. " (macOS) ready")
notify("Roux Kit loaded", true)

getgenv().RouxKit = { unload = unload, execute = execute, log = log }

-- autoexec
task.spawn(function()
	task.wait(0.4)
	if not FS.ok or not FS.listfiles or not FS.readfile then return end
	local ok, files = fsCall(FS.listfiles, FS.root .. "/autoexec")
	if not ok or type(files) ~= "table" then return end
	for _, path in ipairs(files) do
		local rok, src = fsCall(FS.readfile, path)
		if rok and type(src) == "string" and src ~= "" then
			task.spawn(execute, src, true)
		end
	end
end)
