--[[
	Roux Kit  v1.2  (single file, permission-safe)
	Layout modelled on Opiumware Silicon: Editor / Hub / Tools / Settings.
	Portrait = real official White House photograph of Barack Obama, 44th President.

	EXECUTOR TAB: sandboxed run env, live console, api check, resize grip.
	ASSET RESOLUTION ORDER (first hit wins):
	  1. local file  RouxKit/obama.png
	  2. repo raw    CFG.RepoAsset
	  3. wikimedia   CFG.ObamaURLs
	  4. decal ids   CFG.ObamaAssets

	Toggle = RightShift. Ctrl+Enter runs the editor.
]]

local CFG = {
	Title   = "Roux Kit",
	Version = "v1.2",
	Keybind = Enum.KeyCode.RightShift,
	Accent  = Color3.fromRGB(152, 112, 255),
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

local function stroke(parent, color, thick)
	make("UIStroke", { Color = color or Color3.fromRGB(52, 52, 64), Thickness = thick or 1, Transparency = 0.35 }, parent)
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
--  THEME
--=========================================================
local C = {
	bg     = Color3.fromRGB(20, 20, 26),
	panel  = Color3.fromRGB(26, 26, 34),
	raised = Color3.fromRGB(33, 33, 43),
	line   = Color3.fromRGB(48, 48, 62),
	text   = Color3.fromRGB(236, 236, 244),
	dim    = Color3.fromRGB(140, 140, 160),
	accent = CFG.Accent,
	good   = Color3.fromRGB(112, 214, 148),
	bad    = Color3.fromRGB(238, 108, 116),
	warn   = Color3.fromRGB(226, 190, 112),
}

--=========================================================
--  PORTRAIT LOADER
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

local function buildPortrait(holder, size, position, parentFrame)
	local frame = make("Frame", {
		Size = UDim2.fromOffset(size, size),
		Position = position,
		BackgroundColor3 = C.raised,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = 5,
	}, parentFrame)
	corner(frame, math.floor(size / 4))
	stroke(frame, C.accent, 1)

	make("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "44",
		Font = Enum.Font.GothamBold,
		TextSize = math.floor(size / 2.6),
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
	Size = UDim2.fromOffset(660, 480),
	Position = UDim2.new(0.5, -330, 0.5, -240),
	BackgroundColor3 = C.bg,
	BorderSizePixel = 0,
	ClipsDescendants = true,
	Active = true,
}, gui)
corner(win, 10)
stroke(win, C.line)

--=========================================================
--  TITLE BAR
--=========================================================
local bar = make("Frame", {
	Name = "Bar",
	Size = UDim2.new(1, 0, 0, 48),
	BackgroundColor3 = C.panel,
	BorderSizePixel = 0,
	ZIndex = 3,
}, win)

make("Frame", {
	Size = UDim2.new(1, 0, 0, 1),
	Position = UDim2.new(0, 0, 1, -1),
	BackgroundColor3 = C.line,
	BorderSizePixel = 0,
	ZIndex = 4,
}, bar)

local strokes = {}
buildPortrait(strokes, 34, UDim2.fromOffset(10, 7), bar)

make("TextLabel", {
	Position = UDim2.fromOffset(52, 8),
	Size = UDim2.new(0, 220, 0, 18),
	BackgroundTransparency = 1,
	Text = CFG.Title,
	Font = Enum.Font.GothamBold,
	TextSize = 15,
	TextColor3 = C.text,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 5,
}, bar)

local tag = make("TextLabel", {
	Position = UDim2.fromOffset(52, 26),
	Size = UDim2.new(0, 300, 0, 13),
	BackgroundTransparency = 1,
	Text = CFG.Version .. "  ·  detecting executor…",
	Font = Enum.Font.Code,
	TextSize = 10,
	TextColor3 = C.dim,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 5,
}, bar)

local function refreshTag()
	local identify = global("identifyexecutor")
	local name, ver = "Unknown", ""
	if identify then
		local ok, a, b = pcall(identify)
		if ok then name, ver = tostring(a), tostring(b or "") end
	end
	tag.Text = string.format("%s  ·  %s %s  ·  fs:%s", CFG.Version, name, ver, FS.ok and "on" or "off")
end
task.spawn(refreshTag)

--=========================================================
--  NOTIFICATIONS
--=========================================================
local toastHolder = make("Frame", {
	Size = UDim2.new(0, 250, 1, -20),
	Position = UDim2.new(1, 12, 0, 10),
	BackgroundTransparency = 1,
	ZIndex = 50,
}, gui)

local function notify(text, good)
	local card = make("Frame", {
		Size = UDim2.new(1, 0, 0, 34),
		BackgroundColor3 = C.raised,
		BorderSizePixel = 0,
		ZIndex = 50,
	}, toastHolder)
	corner(card, 6)
	stroke(card, good and C.good or C.bad)

	make("TextLabel", {
		Size = UDim2.new(1, -14, 1, 0),
		Position = UDim2.fromOffset(8, 0),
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
--  SIDEBAR / PAGES
--=========================================================
local side = make("Frame", {
	Size = UDim2.new(0, 122, 1, -48),
	Position = UDim2.fromOffset(0, 48),
	BackgroundColor3 = C.panel,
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
	Size = UDim2.new(1, -122, 1, -48),
	Position = UDim2.fromOffset(122, 48),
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
			btn.BackgroundColor3 = (key == id) and C.raised or C.panel
			btn.TextLabel.TextColor3 = (key == id) and C.text or C.dim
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
		Size = UDim2.new(1, -16, 0, 30),
		Position = UDim2.fromOffset(8, 8 + (#sideButtons * 34)),
		BackgroundColor3 = C.panel,
		Text = "",
		AutoButtonColor = false,
		BorderSizePixel = 0,
	}, side)
	corner(btn, 6)

	local text = make("TextLabel", {
		Size = UDim2.new(1, -30, 1, 0),
		Position = UDim2.fromOffset(26, 0),
		BackgroundTransparency = 1,
		Text = label,
		Font = Enum.Font.Gotham,
		TextSize = 12,
		TextColor3 = C.dim,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, btn)
	btn.TextLabel = text

	make("TextLabel", {
		Size = UDim2.fromOffset(20, 20),
		Position = UDim2.fromOffset(6, 5),
		BackgroundTransparency = 1,
		Text = glyph,
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextColor3 = C.dim,
	}, btn)

	btn.MouseButton1Click:Connect(function() showPage(id) end)
	return page, btn
end

local function smallButton(parentFrame, x, label, color, w)
	local b = make("TextButton", {
		Size = UDim2.fromOffset(w or 74, 30),
		Position = UDim2.fromOffset(x, 0),
		BackgroundColor3 = color or C.raised,
		Text = label,
		Font = Enum.Font.GothamBold,
		TextSize = 11,
		TextColor3 = C.text,
		AutoButtonColor = false,
		BorderSizePixel = 0,
	}, parentFrame)
	corner(b, 6)
	stroke(b, C.line)
	return b
end

--=========================================================
--  PAGE: EDITOR
--=========================================================
local editorPage = addPage("Editor", "Editor", "›_")

local header = make("Frame", {
	Size = UDim2.new(1, -20, 0, 48),
	Position = UDim2.fromOffset(10, 8),
	BackgroundColor3 = C.panel,
	BorderSizePixel = 0,
}, editorPage)
corner(header, 8)
stroke(header, C.line)

buildPortrait(strokes, 36, UDim2.fromOffset(6, 6), header)

make("TextLabel", {
	Size = UDim2.new(1, -60, 0, 17),
	Position = UDim2.fromOffset(50, 8),
	BackgroundTransparency = 1,
	Text = "Barack Obama  ·  44th President",
	Font = Enum.Font.GothamBold,
	TextSize = 12,
	TextColor3 = C.text,
	TextXAlignment = Enum.TextXAlignment.Left,
}, header)

make("TextLabel", {
	Size = UDim2.new(1, -60, 0, 14),
	Position = UDim2.fromOffset(50, 25),
	BackgroundTransparency = 1,
	Text = "Roux Kit  ·  yes we can execute",
	Font = Enum.Font.Code,
	TextSize = 10,
	TextColor3 = C.dim,
	TextXAlignment = Enum.TextXAlignment.Left,
}, header)

local toolbar = make("Frame", {
	Size = UDim2.new(1, -20, 0, 30),
	Position = UDim2.fromOffset(10, 62),
	BackgroundTransparency = 1,
}, editorPage)

local editorBox = make("ScrollingFrame", {
	Size = UDim2.new(1, -20, 1, -272),
	Position = UDim2.fromOffset(10, 98),
	BackgroundColor3 = C.panel,
	BorderSizePixel = 0,
	CanvasSize = UDim2.new(0, 0, 0, 0),
	ScrollBarThickness = 4,
	ScrollBarImageColor3 = C.line,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, editorPage)
corner(editorBox, 6)
stroke(editorBox, C.line)

local lineNums = make("TextLabel", {
	Size = UDim2.new(0, 30, 0, 0),
	Position = UDim2.fromOffset(0, 6),
	BackgroundTransparency = 1,
	Text = "1",
	Font = Enum.Font.Code,
	TextSize = 12,
	TextColor3 = Color3.fromRGB(92, 92, 112),
	TextXAlignment = Enum.TextXAlignment.Right,
	TextYAlignment = Enum.TextYAlignment.Top,
}, editorBox)

local editor = make("TextBox", {
	Size = UDim2.new(1, -40, 0, 0),
	Position = UDim2.fromOffset(36, 6),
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
	editor.Size = UDim2.new(1, -40, 0, editor.TextBounds.Y + 12)
	lineNums.Size = UDim2.new(0, 30, 0, editor.TextBounds.Y + 12)
end
track(editor:GetPropertyChangedSignal("Text"):Connect(refreshLines))
track(editor:GetPropertyChangedSignal("TextBounds"):Connect(refreshLines))
task.defer(refreshLines)

--=========================================================
--  CONSOLE
--=========================================================
local consoleBox = make("ScrollingFrame", {
	Size = UDim2.new(1, -20, 1, -300),
	Position = UDim2.fromOffset(10, 264),
	BackgroundColor3 = C.bg,
	BorderSizePixel = 0,
	CanvasSize = UDim2.new(0, 0, 0, 0),
	ScrollBarThickness = 4,
	ScrollBarImageColor3 = C.line,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	Visible = false,
}, editorPage)
corner(consoleBox, 6)
stroke(consoleBox, C.line)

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
		Size = UDim2.new(1, -8, 0, 0),
		Position = UDim2.fromOffset(6, 0),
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

local runBtn = smallButton(toolbar, 0, "Execute", C.accent, 82)
local clearBtn = smallButton(toolbar, 88, "Clear")
local saveBtn = smallButton(toolbar, 166, "Save")
local consoleBtn = smallButton(toolbar, 244, "Console")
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
	editorBox.Size = open and UDim2.new(1, -20, 1, -272) or UDim2.new(1, -20, 1, -142)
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

local status = make("TextLabel", {
	Size = UDim2.new(1, -20, 0, 16),
	Position = UDim2.new(0, 10, 1, -20),
	BackgroundTransparency = 1,
	Text = "Ctrl+Enter to execute  ·  RightShift to hide",
	Font = Enum.Font.Code,
	TextSize = 10,
	TextColor3 = C.dim,
	TextXAlignment = Enum.TextXAlignment.Left,
}, editorPage)

--=========================================================
--  PAGE: HUB
--=========================================================
local hubPage = addPage("Hub", "Script Hub", "★")

local hubList = make("ScrollingFrame", {
	Size = UDim2.new(1, -20, 1, -52),
	Position = UDim2.fromOffset(10, 8),
	BackgroundTransparency = 1,
	CanvasSize = UDim2.new(0, 0, 0, 0),
	ScrollBarThickness = 4,
	ScrollBarImageColor3 = C.line,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, hubPage)

local urlBox = make("TextBox", {
	Size = UDim2.new(1, -96, 0, 28),
	Position = UDim2.new(0, 10, 1, -36),
	BackgroundColor3 = C.panel,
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
corner(urlBox, 6)
stroke(urlBox, C.line)

local urlRun = make("TextButton", {
	Size = UDim2.fromOffset(76, 28),
	Position = UDim2.new(1, -86, 1, -36),
	BackgroundColor3 = C.raised,
	Text = "Run URL",
	Font = Enum.Font.GothamBold,
	TextSize = 11,
	TextColor3 = C.text,
	AutoButtonColor = false,
	BorderSizePixel = 0,
}, hubPage)
corner(urlRun, 6)
stroke(urlRun, C.line)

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
		Size = UDim2.new(1, 0, 0, 46),
		Position = UDim2.fromOffset(0, (index - 1) * 52),
		BackgroundColor3 = C.panel,
		BorderSizePixel = 0,
	}, hubList)
	corner(card, 6)
	stroke(card, C.line)

	make("TextLabel", {
		Size = UDim2.new(1, -160, 0, 16),
		Position = UDim2.fromOffset(10, 8),
		BackgroundTransparency = 1,
		Text = entry[1],
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		TextColor3 = C.text,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, card)

	make("TextLabel", {
		Size = UDim2.new(1, -160, 0, 14),
		Position = UDim2.fromOffset(10, 24),
		BackgroundTransparency = 1,
		Text = entry[2],
		Font = Enum.Font.Gotham,
		TextSize = 10,
		TextColor3 = C.dim,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, card)

	local loadBtn = smallButton(card, 0, "Load", nil, 60)
	loadBtn.Position = UDim2.new(1, -134, 0, 8)
	loadBtn.MouseButton1Click:Connect(function()
		task.spawn(function()
			local src = httpGet(entry[3])
			if not src then notify("Download failed", false) return end
			editor.Text = src
			showPage("Editor")
			notify("Loaded into editor", true)
		end)
	end)

	local runScript = smallButton(card, 0, "Run", C.accent, 60)
	runScript.Position = UDim2.new(1, -68, 0, 8)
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
	Size = UDim2.new(1, -20, 1, -58),
	Position = UDim2.fromOffset(10, 8),
	BackgroundTransparency = 1,
	CanvasSize = UDim2.new(0, 0, 0, 0),
	ScrollBarThickness = 4,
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
			Size = UDim2.new(1, 0, 0, 34),
			Position = UDim2.fromOffset(0, (index - 1) * 40),
			BackgroundColor3 = C.panel,
			BorderSizePixel = 0,
		}, toolsList)
		corner(row, 6)
		stroke(row, C.line)

		make("TextLabel", {
			Size = UDim2.new(1, -140, 1, 0),
			Position = UDim2.fromOffset(10, 0),
			BackgroundTransparency = 1,
			Text = name,
			Font = Enum.Font.Code,
			TextSize = 11,
			TextColor3 = C.text,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, row)

		local open = smallButton(row, 0, "Open", nil, 58)
		open.Position = UDim2.new(1, -132, 0, 2)
		open.MouseButton1Click:Connect(function()
			local rok, src = fsCall(FS.readfile, path)
			if rok and type(src) == "string" then
				editor.Text = src
				showPage("Editor")
			else
				notify("Read failed", false)
			end
		end)

		local del = smallButton(row, 0, "Del", C.bad, 58)
		del.Position = UDim2.new(1, -68, 0, 2)
		del.MouseButton1Click:Connect(function()
			fsCall(FS.delfile, path)
			task.defer(refreshFiles)
		end)
	end
end

local toolBar = make("Frame", {
	Size = UDim2.new(1, -20, 0, 30),
	Position = UDim2.new(0, 10, 1, -38),
	BackgroundTransparency = 1,
}, toolsPage)

local refreshBtn = smallButton(toolBar, 0, "Refresh", nil, 74)
refreshBtn.MouseButton1Click:Connect(refreshFiles)

local copyBtn = smallButton(toolBar, 80, "Copy JobId", nil, 88)
copyBtn.MouseButton1Click:Connect(function()
	if not FS.setclipboard then notify("No clipboard api", false) return end
	local ok = fsCall(FS.setclipboard, tostring(game.JobId))
	notify(ok and "JobId copied" or "Copy failed", ok)
end)

local rejoinBtn = smallButton(toolBar, 174, "Rejoin", C.accent, 74)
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
	Size = UDim2.new(1, -20, 0, 34),
	Position = UDim2.fromOffset(10, 8),
	BackgroundColor3 = C.panel,
	Text = "Toggle key:  " .. CFG.Keybind.Name,
	Font = Enum.Font.Gotham,
	TextSize = 12,
	TextColor3 = C.text,
	AutoButtonColor = false,
	BorderSizePixel = 0,
}, settingsPage)
corner(keyBtn, 6)
stroke(keyBtn, C.line)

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
	{ "Violet", Color3.fromRGB(152, 112, 255) },
	{ "Cyan", Color3.fromRGB(96, 210, 224) },
	{ "Lime", Color3.fromRGB(150, 220, 118) },
	{ "Rose", Color3.fromRGB(238, 122, 158) },
}

for index, entry in ipairs(accents) do
	local swatch = make("TextButton", {
		Size = UDim2.fromOffset(74, 28),
		Position = UDim2.fromOffset(10 + (index - 1) * 80, 52),
		BackgroundColor3 = entry[2],
		Text = entry[1],
		Font = Enum.Font.GothamBold,
		TextSize = 10,
		TextColor3 = Color3.new(0, 0, 0),
		AutoButtonColor = false,
		BorderSizePixel = 0,
	}, settingsPage)
	corner(swatch, 6)
	swatch.MouseButton1Click:Connect(function()
		C.accent = entry[2]
		runBtn.BackgroundColor3 = entry[2]
		urlRun.BackgroundColor3 = entry[2]
		rejoinBtn.BackgroundColor3 = entry[2]
		for _, frame in ipairs(strokes) do
			local s = frame:FindFirstChildOfClass("UIStroke")
			if s then s.Color = entry[2] end
		end
		notify("Accent applied", true)
	end)
end

local unloadBtn = smallButton(settingsPage, 10, "Unload", C.bad, 90)
unloadBtn.Position = UDim2.fromOffset(10, 90)

--=========================================================
--  BEHAVIOUR
--=========================================================
local function unload()
	for _, c in ipairs(Conns) do pcall(function() c:Disconnect() end) end
	pcall(function() gui:Destroy() end)
end
unloadBtn.MouseButton1Click:Connect(unload)

local hidden = false
local function toggle()
	hidden = not hidden
	win.Visible = not hidden
end

track(UIS.InputBegan:Connect(function(input, processed)
	if processed then return end
	if UIS:GetFocusedTextBox() then
		if input.KeyCode == Enum.KeyCode.Return and UIS:IsKeyDown(Enum.KeyCode.LeftControl) then
			execute(editor.Text)
		end
		return
	end
	if input.KeyCode == CFG.Keybind then toggle() end
end))

local closeBtn = make("TextButton", {
	Size = UDim2.fromOffset(26, 26),
	Position = UDim2.new(1, -34, 0, 10),
	BackgroundColor3 = C.raised,
	Text = "✕",
	Font = Enum.Font.GothamBold,
	TextSize = 13,
	TextColor3 = C.bad,
	AutoButtonColor = false,
	BorderSizePixel = 0,
	ZIndex = 5,
}, bar)
corner(closeBtn, 6)

local minBtn = make("TextButton", {
	Size = UDim2.fromOffset(26, 26),
	Position = UDim2.new(1, -64, 0, 10),
	BackgroundColor3 = C.raised,
	Text = "—",
	Font = Enum.Font.GothamBold,
	TextSize = 13,
	TextColor3 = C.dim,
	AutoButtonColor = false,
	BorderSizePixel = 0,
	ZIndex = 5,
}, bar)
corner(minBtn, 6)

closeBtn.MouseButton1Click:Connect(unload)
minBtn.MouseButton1Click:Connect(function()
	win.Visible = false
	notify("Hidden — " .. CFG.Keybind.Name .. " to restore", true)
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

-- resize grip
local grip = make("Frame", {
	Size = UDim2.fromOffset(14, 14),
	Position = UDim2.new(1, -14, 1, -14),
	BackgroundColor3 = C.line,
	BorderSizePixel = 0,
	ZIndex = 10,
}, win)
corner(grip, 3)

local resizing, resizeStart, sizeStart
track(grip.InputBegan:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.MouseButton1 then
		resizing, resizeStart, sizeStart = true, i.Position, win.AbsoluteSize
	end
end))
track(UIS.InputChanged:Connect(function(i)
	if resizing and i.UserInputType == Enum.UserInputType.MouseMovement then
		local d = i.Position - resizeStart
		win.Size = UDim2.fromOffset(
			math.max(560, sizeStart.X + d.X),
			math.max(380, sizeStart.Y + d.Y)
		)
	end
end))
track(UIS.InputEnded:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.MouseButton1 then resizing = false end
end))

-- intro
win.Size = UDim2.fromOffset(660, 430)
Tween:Create(win, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
	Size = UDim2.fromOffset(660, 480),
}):Play()

showPage("Editor")
task.spawn(applyPortrait)
log("info", "Roux Kit " .. CFG.Version .. " ready")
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
