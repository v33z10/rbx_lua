local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LocalPlayer = Players.LocalPlayer

local Config = {
	EspEnabled = false,
	NickEspEnabled = false,
	HitboxEnabled = false,
	HitboxScale = 2.0,
	HitboxTransparency = 0.90,
	SpinEnabled = false,
	SpinSpeed = 35,
	GroundCrushEnabled = false,
	NoclipEnabled = false,
	FlyEnabled = false,
	FlySpeed = 60,
	WalkSpeedEnabled = false,
	WalkSpeed = 28,
	JumpPowerEnabled = false,
	JumpPower = 65,
	KillAllRemotesEnabled = false,
	GuiScale = 1.0,
	ToggleKey = Enum.KeyCode.RightShift
}

local Keybinds = {} -- [string featureId] = Enum.KeyCode
local listeningFeatureId = nil
local listeningButton = nil

local Connections = {}
local isUnloaded = false
local killLoopRunning = false

local RedColor = Color3.fromRGB(220, 40, 50)
local OutlineColor = Color3.fromRGB(245, 245, 250)
local NickWhiteColor = Color3.fromRGB(255, 255, 255)
local NickBlackStroke = Color3.fromRGB(0, 0, 0)

-- Сохранение исходных характеристик локального игрока для корректного Unload
local SavedLocalStats = {
	WalkSpeed = nil,
	JumpPower = nil,
	JumpHeight = nil,
	UseJumpPower = nil,
	HipHeight = nil
}

local function captureLocalStats()
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum and SavedLocalStats.WalkSpeed == nil then
		SavedLocalStats.WalkSpeed = hum.WalkSpeed
		SavedLocalStats.JumpPower = hum.JumpPower
		SavedLocalStats.UseJumpPower = hum.UseJumpPower
		SavedLocalStats.HipHeight = hum.HipHeight
		pcall(function()
			SavedLocalStats.JumpHeight = hum.JumpHeight
		end)
	end
end

local function restoreLocalStats()
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then return end

	pcall(function()
		hum.PlatformStand = false
		if SavedLocalStats.WalkSpeed ~= nil then
			hum.WalkSpeed = SavedLocalStats.WalkSpeed
		end
		if SavedLocalStats.UseJumpPower ~= nil then
			hum.UseJumpPower = SavedLocalStats.UseJumpPower
		end
		if SavedLocalStats.JumpPower ~= nil then
			hum.JumpPower = SavedLocalStats.JumpPower
		end
		if SavedLocalStats.JumpHeight ~= nil then
			hum.JumpHeight = SavedLocalStats.JumpHeight
		end
		if SavedLocalStats.HipHeight ~= nil then
			hum.HipHeight = SavedLocalStats.HipHeight
		end
	end)
end

local function trackConn(conn)
	table.insert(Connections, conn)
	return conn
end

-- Очистка предыдущего GUI
local playerGui = LocalPlayer:WaitForChild("PlayerGui")
local oldGui = playerGui:FindFirstChild("ArtemGuiUniversal")
if oldGui then
	oldGui:Destroy()
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "ArtemGuiUniversal"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = playerGui

-- Плавающая иконка при сворачивании (левее середины экрана)
local MiniButton = Instance.new("TextButton")
MiniButton.Name = "MiniIcon"
MiniButton.Size = UDim2.new(0, 48, 0, 48)
MiniButton.Position = UDim2.new(0.25, -24, 0.5, -24)
MiniButton.BackgroundColor3 = Color3.fromRGB(26, 27, 32)
MiniButton.Text = "AG"
MiniButton.TextColor3 = RedColor
MiniButton.Font = Enum.Font.GothamBlack
MiniButton.TextSize = 16
MiniButton.Visible = false
MiniButton.Active = true
MiniButton.AutoButtonColor = false
MiniButton.Parent = ScreenGui

Instance.new("UICorner", MiniButton).CornerRadius = UDim.new(1, 0)
local MiniStroke = Instance.new("UIStroke")
MiniStroke.Color = RedColor
MiniStroke.Thickness = 1.6
MiniStroke.Parent = MiniButton

local MiniScale = Instance.new("UIScale")
MiniScale.Scale = 1
MiniScale.Parent = MiniButton

-- Главное окно (адаптируется под экран телефона и ПК + масштабируется через UIScale)
local BASE_WIDTH = 375
local BASE_HEIGHT = 520

local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.Size = UDim2.new(0, BASE_WIDTH, 0, BASE_HEIGHT)
MainFrame.Position = UDim2.new(0.5, -math.floor(BASE_WIDTH / 2), 0.5, -math.floor(BASE_HEIGHT / 2))
MainFrame.BackgroundColor3 = Color3.fromRGB(20, 21, 25)
MainFrame.BorderSizePixel = 0
MainFrame.Active = true
MainFrame.Draggable = true
MainFrame.Parent = ScreenGui

Instance.new("UICorner", MainFrame).CornerRadius = UDim.new(0, 10)
local MainStroke = Instance.new("UIStroke")
MainStroke.Color = Color3.fromRGB(58, 60, 68)
MainStroke.Thickness = 1.2
MainStroke.Parent = MainFrame

local MainScale = Instance.new("UIScale")
MainScale.Scale = 1
MainScale.Parent = MainFrame

local function applyGuiLayoutAndScale()
	if isUnloaded then return end
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)

	local baseW = math.clamp(vp.X - 24, 240, BASE_WIDTH)
	local baseH = math.clamp(vp.Y - 48, 220, BASE_HEIGHT)
	MainFrame.Size = UDim2.new(0, baseW, 0, baseH)

	local maxFitScaleX = math.max((vp.X - 16) / math.max(baseW, 1), 0.35)
	local maxFitScaleY = math.max((vp.Y - 24) / math.max(baseH, 1), 0.35)
	local maxAllowedScale = math.min(maxFitScaleX, maxFitScaleY)

	local finalScale = math.clamp(Config.GuiScale, 0.35, math.max(maxAllowedScale, 0.35))
	MainScale.Scale = finalScale
	MiniScale.Scale = math.clamp(Config.GuiScale, 0.5, 1.5)

	local scaledW = baseW * finalScale
	local scaledH = baseH * finalScale
	local posX = math.clamp(math.floor((vp.X - scaledW) / 2), 8, math.max(8, vp.X - scaledW - 8))
	local posY = math.clamp(math.floor((vp.Y - scaledH) / 2), 8, math.max(8, vp.Y - scaledH - 8))
	MainFrame.Position = UDim2.new(0, posX, 0, posY)
end

applyGuiLayoutAndScale()
trackConn(workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
	applyGuiLayoutAndScale()
	if workspace.CurrentCamera then
		trackConn(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(applyGuiLayoutAndScale))
	end
end))
if workspace.CurrentCamera then
	trackConn(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(applyGuiLayoutAndScale))
end

-- Шапка
local TopBar = Instance.new("Frame")
TopBar.Name = "TopBar"
TopBar.Size = UDim2.new(1, 0, 0, 44)
TopBar.BackgroundColor3 = Color3.fromRGB(27, 28, 33)
TopBar.BorderSizePixel = 0
TopBar.Parent = MainFrame

Instance.new("UICorner", TopBar).CornerRadius = UDim.new(0, 10)

local TopCover = Instance.new("Frame")
TopCover.Size = UDim2.new(1, 0, 0, 12)
TopCover.Position = UDim2.new(0, 0, 1, -12)
TopCover.BackgroundColor3 = Color3.fromRGB(27, 28, 33)
TopCover.BorderSizePixel = 0
TopCover.Parent = TopBar

local AccentLine = Instance.new("Frame")
AccentLine.Size = UDim2.new(1, 0, 0, 2)
AccentLine.Position = UDim2.new(0, 0, 1, -2)
AccentLine.BackgroundColor3 = RedColor
AccentLine.BorderSizePixel = 0
AccentLine.Parent = TopBar

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -100, 1, 0)
Title.Position = UDim2.new(0, 14, 0, 0)
Title.BackgroundTransparency = 1
Title.RichText = true
Title.Text = '<font color="#DC2832">ArtemGUI</font> <font color="#8E93A0">•</font> <font color="#F0F2F6">Universal v1.05</font>'
Title.Font = Enum.Font.GothamBold
Title.TextSize = 15
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = TopBar

-- Кнопки "-" и "×"
local MinimizeBtn = Instance.new("TextButton")
MinimizeBtn.Name = "MinimizeBtn"
MinimizeBtn.Size = UDim2.new(0, 28, 0, 28)
MinimizeBtn.Position = UDim2.new(1, -68, 0.5, -14)
MinimizeBtn.BackgroundColor3 = Color3.fromRGB(40, 43, 52)
MinimizeBtn.Text = "-"
MinimizeBtn.TextColor3 = Color3.fromRGB(235, 238, 245)
MinimizeBtn.Font = Enum.Font.GothamBold
MinimizeBtn.TextSize = 16
MinimizeBtn.Parent = TopBar
Instance.new("UICorner", MinimizeBtn).CornerRadius = UDim.new(0, 6)

local CloseBtn = Instance.new("TextButton")
CloseBtn.Name = "CloseBtn"
CloseBtn.Size = UDim2.new(0, 28, 0, 28)
CloseBtn.Position = UDim2.new(1, -34, 0.5, -14)
CloseBtn.BackgroundColor3 = Color3.fromRGB(145, 32, 40)
CloseBtn.Text = "×"
CloseBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.TextSize = 16
CloseBtn.Parent = TopBar
Instance.new("UICorner", CloseBtn).CornerRadius = UDim.new(0, 6)

-- Прокрутка элементов
local Scroll = Instance.new("ScrollingFrame")
Scroll.Name = "Scroll"
Scroll.Size = UDim2.new(1, -16, 1, -56)
Scroll.Position = UDim2.new(0, 8, 0, 50)
Scroll.BackgroundTransparency = 1
Scroll.BorderSizePixel = 0
Scroll.ScrollBarThickness = 4
Scroll.ScrollBarImageColor3 = RedColor
Scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
Scroll.Parent = MainFrame

local Layout = Instance.new("UIListLayout")
Layout.Padding = UDim.new(0, 8)
Layout.SortOrder = Enum.SortOrder.LayoutOrder
Layout.Parent = Scroll

local Pad = Instance.new("UIPadding")
Pad.PaddingTop = UDim.new(0, 2)
Pad.PaddingBottom = UDim.new(0, 16)
Pad.Parent = Scroll

local function refreshCanvas()
	if not isUnloaded then
		Scroll.CanvasSize = UDim2.new(0, 0, 0, Layout.AbsoluteContentSize.Y + 20)
	end
end
trackConn(Layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(refreshCanvas))

local orderCounter = 0
local function nextOrder()
	orderCounter += 1
	return orderCounter
end

local FeatureSetters = {} -- [string featureId] = function(boolState)

local function createSection(name)
	local Sec = Instance.new("Frame")
	Sec.LayoutOrder = nextOrder()
	Sec.Size = UDim2.new(1, -8, 0, 24)
	Sec.BackgroundTransparency = 1
	Sec.Parent = Scroll

	local Dot = Instance.new("Frame")
	Dot.Size = UDim2.new(0, 6, 0, 6)
	Dot.Position = UDim2.new(0, 4, 0.5, -3)
	Dot.BackgroundColor3 = RedColor
	Dot.BorderSizePixel = 0
	Dot.Parent = Sec
	Instance.new("UICorner", Dot).CornerRadius = UDim.new(1, 0)

	local Lbl = Instance.new("TextLabel")
	Lbl.Size = UDim2.new(1, -18, 1, 0)
	Lbl.Position = UDim2.new(0, 16, 0, 0)
	Lbl.BackgroundTransparency = 1
	Lbl.Text = string.upper(name)
	Lbl.TextColor3 = Color3.fromRGB(165, 170, 182)
	Lbl.Font = Enum.Font.GothamBold
	Lbl.TextSize = 11
	Lbl.TextXAlignment = Enum.TextXAlignment.Left
	Lbl.Parent = Sec
end

local function createToggle(text, defaultState, callback, featureId, canEnableCheck)
	local Row = Instance.new("Frame")
	Row.LayoutOrder = nextOrder()
	Row.Size = UDim2.new(1, -8, 0, 38)
	Row.BackgroundColor3 = defaultState and Color3.fromRGB(37, 29, 32) or Color3.fromRGB(30, 32, 38)
	Row.BorderSizePixel = 0
	Row.Parent = Scroll
	Instance.new("UICorner", Row).CornerRadius = UDim.new(0, 7)

	local Stroke = Instance.new("UIStroke")
	Stroke.Color = defaultState and RedColor or Color3.fromRGB(48, 51, 59)
	Stroke.Thickness = 1
	Stroke.Parent = Row

	local hasBind = featureId ~= nil
	local bindBtnWidth = hasBind and 54 or 0
	local pillRightOffset = hasBind and -108 or -50

	local ToggleArea = Instance.new("TextButton")
	ToggleArea.Size = UDim2.new(1, -(bindBtnWidth + 12), 1, 0)
	ToggleArea.Position = UDim2.new(0, 0, 0, 0)
	ToggleArea.BackgroundTransparency = 1
	ToggleArea.Text = ""
	ToggleArea.AutoButtonColor = false
	ToggleArea.Parent = Row

	local Label = Instance.new("TextLabel")
	Label.Size = UDim2.new(1, -58, 1, 0)
	Label.Position = UDim2.new(0, 12, 0, 0)
	Label.BackgroundTransparency = 1
	Label.Text = text
	Label.TextColor3 = Color3.fromRGB(238, 240, 245)
	Label.Font = Enum.Font.GothamMedium
	Label.TextSize = 13
	Label.TextXAlignment = Enum.TextXAlignment.Left
	Label.Parent = ToggleArea

	local Pill = Instance.new("Frame")
	Pill.Size = UDim2.new(0, 40, 0, 20)
	Pill.Position = UDim2.new(1, pillRightOffset, 0.5, -10)
	Pill.BackgroundColor3 = defaultState and RedColor or Color3.fromRGB(54, 58, 68)
	Pill.BorderSizePixel = 0
	Pill.Parent = Row
	Instance.new("UICorner", Pill).CornerRadius = UDim.new(1, 0)

	local Knob = Instance.new("Frame")
	Knob.Size = UDim2.new(0, 14, 0, 14)
	Knob.Position = defaultState and UDim2.new(1, -17, 0.5, -7) or UDim2.new(0, 3, 0.5, -7)
	Knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	Knob.BorderSizePixel = 0
	Knob.Parent = Pill
	Instance.new("UICorner", Knob).CornerRadius = UDim.new(1, 0)

	local state = defaultState

	local function applyVisual(s)
		Pill.BackgroundColor3 = s and RedColor or Color3.fromRGB(54, 58, 68)
		Knob.Position = s and UDim2.new(1, -17, 0.5, -7) or UDim2.new(0, 3, 0.5, -7)
		Stroke.Color = s and RedColor or Color3.fromRGB(48, 51, 59)
		Row.BackgroundColor3 = s and Color3.fromRGB(37, 29, 32) or Color3.fromRGB(30, 32, 38)
	end

	local function setState(newState, fireCallback)
		local desired = not not newState
		if desired and canEnableCheck and not canEnableCheck() then
			desired = false
		end
		state = desired
		applyVisual(state)
		if fireCallback and callback then
			callback(state)
		end
	end

	if hasBind then
		local BindBtn = Instance.new("TextButton")
		BindBtn.Size = UDim2.new(0, 50, 0, 24)
		BindBtn.Position = UDim2.new(1, -56, 0.5, -12)
		BindBtn.BackgroundColor3 = Color3.fromRGB(20, 22, 27)
		BindBtn.Text = "[Key]"
		BindBtn.TextColor3 = Color3.fromRGB(165, 172, 188)
		BindBtn.Font = Enum.Font.GothamBold
		BindBtn.TextSize = 10
		BindBtn.AutoButtonColor = false
		BindBtn.Parent = Row
		Instance.new("UICorner", BindBtn).CornerRadius = UDim.new(0, 5)

		local BindStroke = Instance.new("UIStroke")
		BindStroke.Color = Color3.fromRGB(62, 66, 78)
		BindStroke.Thickness = 1
		BindStroke.Parent = BindBtn

		trackConn(BindBtn.MouseButton1Click:Connect(function()
			if listeningButton and listeningButton ~= BindBtn then
				local prevKey = listeningFeatureId and Keybinds[listeningFeatureId]
				listeningButton.Text = prevKey and prevKey.Name or "[Key]"
				listeningButton.TextColor3 = prevKey and RedColor or Color3.fromRGB(165, 172, 188)
			end
			listeningFeatureId = featureId
			listeningButton = BindBtn
			BindBtn.Text = "..."
			BindBtn.TextColor3 = Color3.fromRGB(255, 220, 90)
		end))

		FeatureSetters[featureId] = function(targetState)
			if targetState == nil then
				setState(not state, true)
			else
				setState(targetState, true)
			end
		end
	end

	trackConn(ToggleArea.MouseButton1Click:Connect(function()
		setState(not state, true)
	end))

	return setState
end

local activeSliderUpdater = nil
trackConn(UserInputService.InputChanged:Connect(function(input)
	if activeSliderUpdater and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		activeSliderUpdater(input.Position.X)
	end
end))
trackConn(UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		activeSliderUpdater = nil
	end
end))

local function createSliderWithInput(labelText, sliderMin, sliderMax, defaultVal, decimals, onChanged)
	local Card = Instance.new("Frame")
	Card.LayoutOrder = nextOrder()
	Card.Size = UDim2.new(1, -8, 0, 62)
	Card.BackgroundColor3 = Color3.fromRGB(30, 32, 38)
	Card.BorderSizePixel = 0
	Card.Parent = Scroll
	Instance.new("UICorner", Card).CornerRadius = UDim.new(0, 7)

	local Stroke = Instance.new("UIStroke")
	Stroke.Color = Color3.fromRGB(48, 51, 59)
	Stroke.Thickness = 1
	Stroke.Parent = Card

	local Label = Instance.new("TextLabel")
	Label.Size = UDim2.new(0.6, -12, 0, 22)
	Label.Position = UDim2.new(0, 12, 0, 6)
	Label.BackgroundTransparency = 1
	Label.Text = labelText
	Label.TextColor3 = Color3.fromRGB(220, 224, 232)
	Label.Font = Enum.Font.GothamMedium
	Label.TextSize = 12
	Label.TextXAlignment = Enum.TextXAlignment.Left
	Label.Parent = Card

	local Input = Instance.new("TextBox")
	Input.Size = UDim2.new(0.36, -8, 0, 24)
	Input.Position = UDim2.new(0.64, 0, 0, 5)
	Input.BackgroundColor3 = Color3.fromRGB(18, 19, 23)
	Input.TextColor3 = RedColor
	Input.Font = Enum.Font.GothamBold
	Input.TextSize = 12
	Input.ClearTextOnFocus = false
	Input.Parent = Card
	Instance.new("UICorner", Input).CornerRadius = UDim.new(0, 5)

	local InputStroke = Instance.new("UIStroke")
	InputStroke.Color = Color3.fromRGB(65, 68, 78)
	InputStroke.Thickness = 1
	InputStroke.Parent = Input

	local Track = Instance.new("TextButton")
	Track.Text = ""
	Track.AutoButtonColor = false
	Track.Size = UDim2.new(1, -24, 0, 10)
	Track.Position = UDim2.new(0, 12, 0, 39)
	Track.BackgroundColor3 = Color3.fromRGB(50, 53, 62)
	Track.BorderSizePixel = 0
	Track.Parent = Card
	Instance.new("UICorner", Track).CornerRadius = UDim.new(1, 0)

	local Fill = Instance.new("Frame")
	Fill.Size = UDim2.new(0, 0, 1, 0)
	Fill.BackgroundColor3 = RedColor
	Fill.BorderSizePixel = 0
	Fill.Parent = Track
	Instance.new("UICorner", Fill).CornerRadius = UDim.new(1, 0)

	local currentVal = defaultVal

	local function roundVal(v)
		local mult = 10 ^ decimals
		return math.floor(v * mult + 0.5) / mult
	end

	local function setValue(v, fromSlider, updateText)
		local rounded = roundVal(v)
		if fromSlider then
			rounded = math.clamp(rounded, sliderMin, sliderMax)
		end
		currentVal = rounded

		local alpha = 0
		if sliderMax ~= sliderMin then
			alpha = math.clamp((currentVal - sliderMin) / (sliderMax - sliderMin), 0, 1)
		end
		Fill.Size = UDim2.new(alpha, 0, 1, 0)

		if updateText then
			Input.Text = tostring(currentVal)
		end
		onChanged(currentVal)
	end

	local function updateFromX(posX)
		local rel = math.clamp((posX - Track.AbsolutePosition.X) / math.max(Track.AbsoluteSize.X, 1), 0, 1)
		setValue(sliderMin + rel * (sliderMax - sliderMin), true, true)
	end

	trackConn(Track.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			updateFromX(input.Position.X)
			activeSliderUpdater = updateFromX
		end
	end))

	trackConn(Input.FocusLost:Connect(function()
		local cleaned = Input.Text:gsub(",", ".")
		local num = tonumber(cleaned)
		if num then
			setValue(num, false, true)
		else
			Input.Text = tostring(currentVal)
		end
	end))

	setValue(defaultVal, false, true)
end

-- ESP (Highlight + Nickname: белый текст с маленькой чёрной обводкой)
local EspCache = {}

local function getOrCreateEntry(plr)
	if EspCache[plr] then
		return EspCache[plr]
	end

	local hl = Instance.new("Highlight")
	hl.Name = "ArtemEspHighlight"
	hl.FillColor = RedColor
	hl.OutlineColor = OutlineColor
	hl.FillTransparency = 0.55
	hl.OutlineTransparency = 0
	hl.Enabled = false

	local bb = Instance.new("BillboardGui")
	bb.Name = "ArtemEspName"
	bb.Size = UDim2.new(0, 175, 0, 26)
	bb.StudsOffset = Vector3.new(0, 3.2, 0)
	bb.AlwaysOnTop = true
	bb.Enabled = false

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Size = UDim2.new(1, 0, 1, 0)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Text = plr.DisplayName .. " (@" .. plr.Name .. ")"
	nameLabel.TextColor3 = NickWhiteColor
	nameLabel.TextStrokeColor3 = NickBlackStroke
	nameLabel.TextStrokeTransparency = 0.15
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.TextSize = 12
	nameLabel.Parent = bb

	local nickStroke = Instance.new("UIStroke")
	nickStroke.Color = NickBlackStroke
	nickStroke.Thickness = 1
	nickStroke.Parent = nameLabel

	local entry = {
		Highlight = hl,
		Billboard = bb,
		NameLabel = nameLabel
	}
	EspCache[plr] = entry
	return entry
end

local function hideEntry(entry)
	if not entry then return end
	entry.Highlight.Enabled = false
	entry.Highlight.Adornee = nil
	entry.Billboard.Enabled = false
	entry.Billboard.Adornee = nil
end

local function removeEntry(plr)
	local entry = EspCache[plr]
	if not entry then return end
	if entry.Highlight then entry.Highlight:Destroy() end
	if entry.Billboard then entry.Billboard:Destroy() end
	EspCache[plr] = nil
end

trackConn(Players.PlayerRemoving:Connect(removeEntry))

-- Квадратный прозрачный Hitbox Expander с чётким контуром SelectionBox
local OriginalHitboxes = {}

local function restorePartHitbox(part)
	local data = OriginalHitboxes[part]
	if data then
		if data.OutlineBox then
			data.OutlineBox:Destroy()
		end
		if part and part.Parent then
			part.Size = data.Size
			part.Transparency = data.Transparency
			part.CanCollide = data.CanCollide
			part.Color = data.Color
			part.Material = data.Material
		end
	end
	OriginalHitboxes[part] = nil
end

local function restoreAllHitboxes()
	for part in pairs(OriginalHitboxes) do
		restorePartHitbox(part)
	end
end

local function getCharacterCenter(char)
	local ok, cf = pcall(function()
		return char:GetPivot()
	end)
	if ok and cf then
		return cf.Position
	end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	return hrp and hrp.Position or Vector3.zero
end

local function updateHitboxes()
	if not Config.HitboxEnabled or isUnloaded then
		restoreAllHitboxes()
		return
	end

	local trans = math.clamp(Config.HitboxTransparency, 0, 1)

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer and plr.Character then
			local char = plr.Character
			local hrp = char:FindFirstChild("HumanoidRootPart")
			local humanoid = char:FindFirstChildOfClass("Humanoid")

			if hrp and hrp:IsA("BasePart") and humanoid and humanoid.Health > 0 then
				if not OriginalHitboxes[hrp] then
					local sel = Instance.new("SelectionBox")
					sel.Name = "ArtemHitboxOutline"
					sel.Adornee = hrp
					sel.Color3 = RedColor
					sel.LineThickness = 0.03
					sel.SurfaceTransparency = 1
					sel.Parent = hrp

					OriginalHitboxes[hrp] = {
						Size = hrp.Size,
						Transparency = hrp.Transparency,
						CanCollide = hrp.CanCollide,
						Color = hrp.Color,
						Material = hrp.Material,
						OutlineBox = sel
					}
				end

				local orig = OriginalHitboxes[hrp].Size
				local baseSide = math.max(orig.X, orig.Y, orig.Z, 2.0)
				local cubeSide = math.max(baseSide * Config.HitboxScale, 0.5)
				local center = getCharacterCenter(char)
				local rot = hrp.CFrame.Rotation

				hrp.Size = Vector3.one * cubeSide
				hrp.Transparency = trans
				hrp.CanCollide = false
				hrp.Color = RedColor
				hrp.Material = Enum.Material.SmoothPlastic
				hrp.CFrame = CFrame.new(center) * rot
			else
				if hrp and OriginalHitboxes[hrp] then
					restorePartHitbox(hrp)
				end
			end
		end
	end
end

-- Noclip: отключение коллизии всех частей персонажа и восстановление при выключении
local SavedCollisions = {} -- [BasePart] = bool originalCanCollide

local function restoreNoclip()
	for part, origCollide in pairs(SavedCollisions) do
		if part and part.Parent then
			pcall(function()
				part.CanCollide = origCollide
			end)
		end
	end
	table.clear(SavedCollisions)
end

local function updateNoclip()
	if not Config.NoclipEnabled or isUnloaded then
		if next(SavedCollisions) ~= nil then
			restoreNoclip()
		end
		return
	end

	local char = LocalPlayer.Character
	if not char then return end

	for _, desc in ipairs(char:GetDescendants()) do
		if desc:IsA("BasePart") then
			if SavedCollisions[desc] == nil then
				SavedCollisions[desc] = desc.CanCollide
			end
			if desc.CanCollide then
				desc.CanCollide = false
			end
		end
	end
end

-- Spin + Ground Crush («нога заболела»: вдавливание в землю и лютая тряска без провала под карту)
local crushForce = nil
local crushAttachment = nil
local savedRootJointC0 = nil
local trackedRootJoint = nil
local crushTime = 0

local function stopGroundCrush()
	if crushForce then
		crushForce:Destroy()
		crushForce = nil
	end
	if crushAttachment then
		crushAttachment:Destroy()
		crushAttachment = nil
	end
	if trackedRootJoint and trackedRootJoint.Parent and savedRootJointC0 then
		pcall(function()
			trackedRootJoint.C0 = savedRootJointC0
		end)
	end
	trackedRootJoint = nil
	savedRootJointC0 = nil

	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum and SavedLocalStats.HipHeight ~= nil then
		pcall(function()
			hum.HipHeight = SavedLocalStats.HipHeight
		end)
	end
end

local function hasSolidGroundBelow(char, hrp)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { char }
	local hit = workspace:Raycast(hrp.Position, Vector3.new(0, -14, 0), params)
	return hit ~= nil
end

local function updateSpinAndCrush(dt)
	if not Config.SpinEnabled or isUnloaded then
		stopGroundCrush()
		return
	end

	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum or hum.Health <= 0 then
		stopGroundCrush()
		return
	end

	local angleDelta = math.rad(Config.SpinSpeed * 24) * dt
	pcall(function()
		hrp.CFrame = hrp.CFrame * CFrame.Angles(0, angleDelta, 0)
	end)

	if not Config.GroundCrushEnabled then
		stopGroundCrush()
		return
	end

	crushTime += dt
	local onGround = hasSolidGroundBelow(char, hrp)

	local baseHip = SavedLocalStats.HipHeight or 0
	local pulse = math.sin(crushTime * 48) * 0.45 + math.cos(crushTime * 73) * 0.35
	pcall(function()
		if onGround then
			hum.HipHeight = math.max(baseHip - 1.75 + pulse, -2.35)
		else
			hum.HipHeight = baseHip
		end
	end)

	if not crushAttachment or not crushAttachment.Parent then
		pcall(function()
			crushAttachment = Instance.new("Attachment")
			crushAttachment.Name = "ArtemCrushAttachment"
			crushAttachment.Parent = hrp
		end)
	end
	if not crushForce or not crushForce.Parent then
		pcall(function()
			crushForce = Instance.new("VectorForce")
			crushForce.Name = "ArtemCrushForce"
			crushForce.Attachment0 = crushAttachment
			crushForce.RelativeTo = Enum.ActuatorRelativeTo.World
			crushForce.ApplyAtCenterOfMass = true
			crushForce.Parent = hrp
		end)
	end
	if crushForce and crushForce.Parent then
		pcall(function()
			if onGround then
				local downPush = 1800 + math.abs(math.sin(crushTime * 60)) * 2200
				crushForce.Force = Vector3.new(0, -downPush, 0)
			else
				crushForce.Force = Vector3.zero
			end
		end)
	end

	local lowerTorso = char:FindFirstChild("LowerTorso")
	local torso = char:FindFirstChild("Torso")
	local joint = (lowerTorso and lowerTorso:FindFirstChild("Root")) or (hrp:FindFirstChild("RootJoint")) or (torso and torso:FindFirstChild("Neck"))

	if joint and joint:IsA("Motor6D") then
		if trackedRootJoint ~= joint then
			if trackedRootJoint and trackedRootJoint.Parent and savedRootJointC0 then
				trackedRootJoint.C0 = savedRootJointC0
			end
			trackedRootJoint = joint
			savedRootJointC0 = joint.C0
		end

		local jx = math.sin(crushTime * 67) * 0.42
		local jy = math.cos(crushTime * 53) * 0.35
		local jz = math.sin(crushTime * 81) * 0.55
		local tiltX = math.sin(crushTime * 59) * 0.65
		local tiltZ = math.cos(crushTime * 71) * 0.65

		pcall(function()
			joint.C0 = savedRootJointC0 * CFrame.new(jx, -0.55 + jy * 0.3, jz) * CFrame.Angles(tiltX, 0, tiltZ)
		end)
	end

	pcall(function()
		local rotJolt = Vector3.new(
			math.sin(crushTime * 90) * 18,
			hrp.AssemblyAngularVelocity.Y,
			math.cos(crushTime * 95) * 18
		)
		hrp.AssemblyAngularVelocity = rotJolt
	end)
end

-- Fly (совместим с ПК-клавишами и мобильным стиком MoveDirection / Delta)
local flyBodyVelocity = nil
local flyBodyGyro = nil

local function stopFly()
	if flyBodyVelocity then
		pcall(function() flyBodyVelocity:Destroy() end)
		flyBodyVelocity = nil
	end
	if flyBodyGyro then
		pcall(function() flyBodyGyro:Destroy() end)
		flyBodyGyro = nil
	end
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		pcall(function()
			hum.PlatformStand = false
		end)
	end
end

local function updateFly(dt)
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")

	if not Config.FlyEnabled or isUnloaded or not char or not hrp or not hum or hum.Health <= 0 then
		stopFly()
		return
	end

	pcall(function()
		hum.PlatformStand = false
	end)

	local cam = workspace.CurrentCamera
	local camCf = cam and cam.CFrame or CFrame.identity
	local moveDir = Vector3.zero
	local usedKeyboard = false

	if not UserInputService:GetFocusedTextBox() then
		if UserInputService:IsKeyDown(Enum.KeyCode.W) then
			moveDir += camCf.LookVector
			usedKeyboard = true
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.S) then
			moveDir -= camCf.LookVector
			usedKeyboard = true
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.D) then
			moveDir += camCf.RightVector
			usedKeyboard = true
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.A) then
			moveDir -= camCf.RightVector
			usedKeyboard = true
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.Space) or UserInputService:IsKeyDown(Enum.KeyCode.E) then
			moveDir += Vector3.new(0, 1, 0)
			usedKeyboard = true
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.Q) then
			moveDir -= Vector3.new(0, 1, 0)
			usedKeyboard = true
		end
	end

	if not usedKeyboard then
		local stickDir = hum.MoveDirection
		if stickDir.Magnitude > 0.05 then
			local flatLook = Vector3.new(camCf.LookVector.X, 0, camCf.LookVector.Z)
			if flatLook.Magnitude > 0.01 then
				flatLook = flatLook.Unit
				local forwardAmt = stickDir:Dot(flatLook)
				if math.abs(forwardAmt) > 0.15 then
					moveDir = Vector3.new(stickDir.X, camCf.LookVector.Y * forwardAmt, stickDir.Z)
				else
					moveDir = stickDir
				end
			else
				moveDir = stickDir
			end
		end
	end

	if moveDir.Magnitude > 0.001 then
		moveDir = moveDir.Unit
	else
		moveDir = Vector3.zero
	end

	local targetVel = moveDir * Config.FlySpeed

	pcall(function()
		if not flyBodyVelocity or not flyBodyVelocity.Parent then
			flyBodyVelocity = Instance.new("BodyVelocity")
			flyBodyVelocity.MaxForce = Vector3.new(1e6, 1e6, 1e6)
			flyBodyVelocity.P = 1250
			flyBodyVelocity.Parent = hrp
		end
		flyBodyVelocity.Velocity = targetVel
	end)

	pcall(function()
		if not flyBodyGyro or not flyBodyGyro.Parent then
			flyBodyGyro = Instance.new("BodyGyro")
			flyBodyGyro.MaxTorque = Vector3.new(1e6, 1e6, 1e6)
			flyBodyGyro.P = 1e4
			flyBodyGyro.Parent = hrp
		end
		flyBodyGyro.CFrame = camCf.Rotation
	end)

	pcall(function()
		hrp.AssemblyLinearVelocity = targetVel
		if targetVel.Magnitude > 0.01 and dt then
			hrp.CFrame = hrp.CFrame + targetVel * dt
		end
	end)
end

-- Экспериментальный Kill All через поиск RemoteEvent урона/попаданий (сервер может отклонять)
local function tryFireDamageRemotes()
	if not Config.KillAllRemotesEnabled or isUnloaded then return end

	local targets = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer and plr.Character then
			local hum = plr.Character:FindFirstChildOfClass("Humanoid")
			local hrp = plr.Character:FindFirstChild("HumanoidRootPart")
			if hum and hum.Health > 0 and hrp then
				table.insert(targets, {Player = plr, Character = plr.Character, Humanoid = hum, Root = hrp})
			end
		end
	end
	if #targets == 0 then return end

	for _, desc in ipairs(ReplicatedStorage:GetDescendants()) do
		if desc:IsA("RemoteEvent") then
			local lowName = string.lower(desc.Name)
			if lowName:find("damage") or lowName:find("hit") or lowName:find("bullet") or lowName:find("shot") or lowName:find("weapon") or lowName:find("kill") then
				for _, t in ipairs(targets) do
					pcall(function()
						desc:FireServer(t.Humanoid, 999999)
					end)
					pcall(function()
						desc:FireServer(t.Character, 999999)
					end)
					pcall(function()
						desc:FireServer(t.Player, 999999)
					end)
					pcall(function()
						desc:FireServer(t.Root.Position, t.Root.Position, 999999)
					end)
				end
			end
		end
	end
end

local function startKillLoop()
	if killLoopRunning then return end
	killLoopRunning = true

	task.spawn(function()
		while Config.KillAllRemotesEnabled and not isUnloaded do
			tryFireDamageRemotes()
			task.wait(0.25)
		end
		killLoopRunning = false
	end)
end

trackConn(LocalPlayer.CharacterAdded:Connect(function()
	stopFly()
	stopGroundCrush()
	table.clear(SavedCollisions)
	SavedLocalStats.WalkSpeed = nil
	SavedLocalStats.JumpPower = nil
	SavedLocalStats.JumpHeight = nil
	SavedLocalStats.UseJumpPower = nil
	SavedLocalStats.HipHeight = nil
	task.wait(0.2)
	if not isUnloaded then
		captureLocalStats()
	end
end))

-- Полная выгрузка чита и гарантированный возврат коллизий/прыжка/скорости/положения
local function unloadScript()
	if isUnloaded then return end
	isUnloaded = true
	listeningFeatureId = nil
	listeningButton = nil

	Config.EspEnabled = false
	Config.NickEspEnabled = false
	Config.HitboxEnabled = false
	Config.SpinEnabled = false
	Config.GroundCrushEnabled = false
	Config.NoclipEnabled = false
	Config.FlyEnabled = false
	Config.WalkSpeedEnabled = false
	Config.JumpPowerEnabled = false
	Config.KillAllRemotesEnabled = false
	killLoopRunning = false

	stopFly()
	stopGroundCrush()
	restoreNoclip()
	restoreLocalStats()
	restoreAllHitboxes()

	for plr in pairs(EspCache) do
		removeEntry(plr)
	end

	for _, conn in ipairs(Connections) do
		pcall(function()
			conn:Disconnect()
		end)
	end
	table.clear(Connections)

	if ScreenGui and ScreenGui.Parent then
		ScreenGui:Destroy()
	end

	task.delay(0.05, function()
		local char = LocalPlayer.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum then
			pcall(function()
				hum.PlatformStand = false
				if SavedLocalStats.UseJumpPower ~= nil then
					hum.UseJumpPower = SavedLocalStats.UseJumpPower
				end
				if SavedLocalStats.JumpPower ~= nil then
					hum.JumpPower = SavedLocalStats.JumpPower
				end
				if SavedLocalStats.JumpHeight ~= nil then
					hum.JumpHeight = SavedLocalStats.JumpHeight
				end
				if SavedLocalStats.WalkSpeed ~= nil then
					hum.WalkSpeed = SavedLocalStats.WalkSpeed
				end
				if SavedLocalStats.HipHeight ~= nil then
					hum.HipHeight = SavedLocalStats.HipHeight
				end
			end)
		end
	end)
end

-- Сворачивание и разворачивание окна
local function minimizeGui()
	if isUnloaded then return end
	MainFrame.Visible = false
	MiniButton.Visible = true
end

local function restoreGui()
	if isUnloaded then return end
	applyGuiLayoutAndScale()
	MiniButton.Visible = false
	MainFrame.Visible = true
end

-- Умный drag для иконки AG
local miniDragging = false
local miniMoved = false
local miniDragStart = Vector2.zero
local miniStartPos = UDim2.new()

trackConn(MiniButton.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		miniDragging = true
		miniMoved = false
		miniDragStart = Vector2.new(input.Position.X, input.Position.Y)
		miniStartPos = MiniButton.Position
	end
end))

trackConn(UserInputService.InputChanged:Connect(function(input)
	if not miniDragging then return end
	if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
		local delta = Vector2.new(input.Position.X, input.Position.Y) - miniDragStart
		if delta.Magnitude > 6 then
			miniMoved = true
		end
		if miniMoved then
			MiniButton.Position = UDim2.new(
				miniStartPos.X.Scale,
				miniStartPos.X.Offset + delta.X,
				miniStartPos.Y.Scale,
				miniStartPos.Y.Offset + delta.Y
			)
		end
	end
end))

trackConn(UserInputService.InputEnded:Connect(function(input)
	if not miniDragging then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		miniDragging = false
		if not miniMoved then
			restoreGui()
		end
	end
end))

trackConn(MinimizeBtn.MouseButton1Click:Connect(minimizeGui))
trackConn(CloseBtn.MouseButton1Click:Connect(unloadScript))

-- Сборка интерфейса ArtemGUI • Universal v1.05
createSection("GUI Settings")

createSliderWithInput("GUI Size Scale (0.5 - 1.5)", 0.5, 1.5, Config.GuiScale, 2, function(val)
	Config.GuiScale = val
	applyGuiLayoutAndScale()
end)

createSection("Visuals")

createToggle("Player ESP", false, function(state)
	Config.EspEnabled = state
end, "esp")

createToggle("Nicknames ESP", false, function(state)
	Config.NickEspEnabled = state
end, "nick")

createSection("Combat")

createToggle("Square Hitbox Expander", false, function(state)
	Config.HitboxEnabled = state
	if not state then
		restoreAllHitboxes()
	end
end, "hitbox")

createSliderWithInput("Hitbox Scale (Slider 1-10)", 1, 10, Config.HitboxScale, 1, function(val)
	Config.HitboxScale = val
end)

createSliderWithInput("Hitbox Transparency (0 - 1)", 0, 1, Config.HitboxTransparency, 2, function(val)
	Config.HitboxTransparency = val
end)

createToggle("Kill All (Remotes Test)", false, function(state)
	Config.KillAllRemotesEnabled = state
	if state then
		startKillLoop()
		tryFireDamageRemotes()
	end
end)

createSection("Movement")

local setGroundCrushState = nil

createToggle("Spin", false, function(state)
	Config.SpinEnabled = state
	if not state then
		Config.GroundCrushEnabled = false
		stopGroundCrush()
		if setGroundCrushState then
			setGroundCrushState(false, false)
		end
	end
end, "spin")

setGroundCrushState = createToggle("Leg Cramps (Requires Spin)", false, function(state)
	if state and not Config.SpinEnabled then
		Config.GroundCrushEnabled = false
		if setGroundCrushState then
			setGroundCrushState(false, false)
		end
		return
	end
	Config.GroundCrushEnabled = state
	if not state then
		stopGroundCrush()
	end
end, "groundcrush", function()
	return Config.SpinEnabled
end)

createSliderWithInput("Spin Speed (Slider 5-100)", 5, 100, Config.SpinSpeed, 0, function(val)
	Config.SpinSpeed = val
end)

createToggle("Noclip", false, function(state)
	Config.NoclipEnabled = state
	if not state then
		restoreNoclip()
	end
end, "noclip")

createToggle("Fly", false, function(state)
	Config.FlyEnabled = state
	if not state then
		stopFly()
	end
end, "fly")

createSliderWithInput("Fly Speed (Slider 10-200)", 10, 200, Config.FlySpeed, 0, function(val)
	Config.FlySpeed = val
end)

createToggle("Speed Boost", false, function(state)
	Config.WalkSpeedEnabled = state
	if not state and SavedLocalStats.WalkSpeed ~= nil then
		local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.WalkSpeed = SavedLocalStats.WalkSpeed
		end
	end
end, "speed")

createSliderWithInput("Walk Speed (Slider 16-120)", 16, 120, Config.WalkSpeed, 0, function(val)
	Config.WalkSpeed = val
end)

createToggle("Jump Boost", false, function(state)
	Config.JumpPowerEnabled = state
	if not state then
		local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			pcall(function()
				if SavedLocalStats.UseJumpPower ~= nil then
					hum.UseJumpPower = SavedLocalStats.UseJumpPower
				end
				if SavedLocalStats.JumpPower ~= nil then
					hum.JumpPower = SavedLocalStats.JumpPower
				end
				if SavedLocalStats.JumpHeight ~= nil then
					hum.JumpHeight = SavedLocalStats.JumpHeight
				end
			end)
		end
	end
end, "jump")

createSliderWithInput("Jump Power (Slider 30-200)", 30, 200, Config.JumpPower, 0, function(val)
	Config.JumpPower = val
end)

refreshCanvas()
captureLocalStats()

-- Главные циклы
trackConn(RunService.RenderStepped:Connect(function(dt)
	if isUnloaded then return end

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr == LocalPlayer then
			removeEntry(plr)
			continue
		end

		local char = plr.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local head = char and char:FindFirstChild("Head")
		local humanoid = char and char:FindFirstChildOfClass("Humanoid")

		if not char or not hrp or not humanoid or humanoid.Health <= 0 then
			hideEntry(EspCache[plr])
			continue
		end

		local entry = getOrCreateEntry(plr)

		if Config.EspEnabled then
			entry.Highlight.Adornee = char
			entry.Highlight.Parent = char
			entry.Highlight.FillColor = RedColor
			entry.Highlight.OutlineColor = OutlineColor
			entry.Highlight.Enabled = true
		else
			entry.Highlight.Enabled = false
			entry.Highlight.Adornee = nil
		end

		if Config.NickEspEnabled and (head or hrp) then
			entry.Billboard.Adornee = head or hrp
			entry.Billboard.Parent = char
			entry.NameLabel.TextColor3 = NickWhiteColor
			entry.NameLabel.TextStrokeColor3 = NickBlackStroke
			entry.NameLabel.TextStrokeTransparency = 0.15
			entry.Billboard.Enabled = true
		else
			entry.Billboard.Enabled = false
			entry.Billboard.Adornee = nil
		end
	end

	updateHitboxes()
	updateSpinAndCrush(dt)
	updateFly(dt)
end))

trackConn(RunService.Stepped:Connect(function()
	if isUnloaded then return end
	updateNoclip()
end))

trackConn(RunService.Heartbeat:Connect(function()
	if isUnloaded then return end
	local char = LocalPlayer.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if not humanoid then return end

	if Config.WalkSpeedEnabled then
		humanoid.WalkSpeed = Config.WalkSpeed
	end

	if Config.JumpPowerEnabled then
		humanoid.UseJumpPower = true
		humanoid.JumpPower = Config.JumpPower
	end
end))

trackConn(UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if isUnloaded then return end

	if listeningFeatureId and input.UserInputType == Enum.UserInputType.Keyboard then
		if input.KeyCode == Enum.KeyCode.Escape then
			Keybinds[listeningFeatureId] = nil
			if listeningButton then
				listeningButton.Text = "[Key]"
				listeningButton.TextColor3 = Color3.fromRGB(165, 172, 188)
			end
		elseif input.KeyCode ~= Config.ToggleKey then
			Keybinds[listeningFeatureId] = input.KeyCode
			if listeningButton then
				listeningButton.Text = input.KeyCode.Name
				listeningButton.TextColor3 = RedColor
			end
		end
		listeningFeatureId = nil
		listeningButton = nil
		return
	end

	if input.KeyCode == Config.ToggleKey then
		if MainFrame.Visible then
			minimizeGui()
		else
			restoreGui()
		end
		return
	end

	if not gameProcessed and input.UserInputType == Enum.UserInputType.Keyboard then
		for featureId, boundKey in pairs(Keybinds) do
			if boundKey == input.KeyCode and FeatureSetters[featureId] then
				FeatureSetters[featureId](nil)
			end
		end
	end
end))
