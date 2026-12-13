local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Clean up any existing popup
if playerGui:FindFirstChild("SkylineNetworkPopup") then
	playerGui.SkylineNetworkPopup:Destroy()
end

local INVITE_LINK = "https://discord.gg/ZkPbACFDQF"
local WAIT_SECONDS = 10
local DOT_STEP_DELAY = 0.4

-- ScreenGui
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "SkylineNetworkPopup"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = playerGui

-- Dimmed backdrop
local backdrop = Instance.new("Frame")
backdrop.Name = "Backdrop"
backdrop.Size = UDim2.fromScale(1, 1)
backdrop.BackgroundColor3 = Color3.fromRGB(4, 12, 26)
backdrop.BackgroundTransparency = 0.45
backdrop.BorderSizePixel = 0
backdrop.Parent = screenGui

-- Main card
local card = Instance.new("Frame")
card.Name = "Card"
card.AnchorPoint = Vector2.new(0.5, 0.5)
card.Position = UDim2.fromScale(0.5, 0.5)
card.Size = UDim2.fromOffset(420, 225)
card.BackgroundColor3 = Color3.fromRGB(11, 24, 48)
card.BorderSizePixel = 0
card.Parent = backdrop

local cardCorner = Instance.new("UICorner")
cardCorner.CornerRadius = UDim.new(0, 16)
cardCorner.Parent = card

local cardStroke = Instance.new("UIStroke")
cardStroke.Color = Color3.fromRGB(56, 152, 255)
cardStroke.Thickness = 1.5
cardStroke.Transparency = 0.25
cardStroke.Parent = card

local cardGradient = Instance.new("UIGradient")
cardGradient.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(16, 36, 72)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(9, 19, 38)),
})
cardGradient.Rotation = 135
cardGradient.Parent = card

-- Top blue accent bar
local topAccent = Instance.new("Frame")
topAccent.Name = "TopAccent"
topAccent.Size = UDim2.new(1, 0, 0, 4)
topAccent.BackgroundColor3 = Color3.fromRGB(59, 130, 246)
topAccent.BorderSizePixel = 0
topAccent.Parent = card

local accentCorner = Instance.new("UICorner")
accentCorner.CornerRadius = UDim.new(0, 16)
accentCorner.Parent = topAccent

local accentGradient = Instance.new("UIGradient")
accentGradient.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(37, 99, 235)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(96, 165, 250)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(29, 78, 216)),
})
accentGradient.Parent = topAccent

-- Title
local titleLabel = Instance.new("TextLabel")
titleLabel.Name = "Title"
titleLabel.Position = UDim2.fromOffset(24, 24)
titleLabel.Size = UDim2.new(1, -48, 0, 34)
titleLabel.BackgroundTransparency = 1
titleLabel.Font = Enum.Font.GothamBold
titleLabel.Text = "Skyline Network"
titleLabel.TextColor3 = Color3.fromRGB(224, 242, 254)
titleLabel.TextSize = 24
titleLabel.TextXAlignment = Enum.TextXAlignment.Left
titleLabel.TextWrapped = true
titleLabel.Parent = card

-- Description
local descLabel = Instance.new("TextLabel")
descLabel.Name = "Description"
descLabel.Position = UDim2.fromOffset(24, 66)
descLabel.Size = UDim2.new(1, -48, 0, 52)
descLabel.BackgroundTransparency = 1
descLabel.Font = Enum.Font.Gotham
descLabel.TextWrapped = true
descLabel.Text = "Please join our discord to get access to the script"
descLabel.TextColor3 = Color3.fromRGB(147, 197, 253)
descLabel.TextSize = 15
descLabel.TextXAlignment = Enum.TextXAlignment.Left
descLabel.TextYAlignment = Enum.TextYAlignment.Top
descLabel.Parent = card

-- Copy / Status Button
local actionButton = Instance.new("TextButton")
actionButton.Name = "ActionButton"
actionButton.AnchorPoint = Vector2.new(0.5, 1)
actionButton.Position = UDim2.new(0.5, 0, 1, -24)
actionButton.Size = UDim2.new(1, -48, 0, 46)
actionButton.BackgroundColor3 = Color3.fromRGB(37, 99, 235)
actionButton.BorderSizePixel = 0
actionButton.AutoButtonColor = false
actionButton.Font = Enum.Font.GothamBold
actionButton.Text = "Copy invitation"
actionButton.TextColor3 = Color3.fromRGB(255, 255, 255)
actionButton.TextSize = 15
actionButton.Parent = card

local buttonCorner = Instance.new("UICorner")
buttonCorner.CornerRadius = UDim.new(0, 10)
buttonCorner.Parent = actionButton

local buttonStroke = Instance.new("UIStroke")
buttonStroke.Color = Color3.fromRGB(147, 197, 253)
buttonStroke.Thickness = 1
buttonStroke.Transparency = 0.65
buttonStroke.Parent = actionButton

local buttonGradient = Instance.new("UIGradient")
buttonGradient.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(59, 130, 246)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(29, 78, 216)),
})
buttonGradient.Rotation = 90
buttonGradient.Parent = actionButton

-- Entrance pop animation
card.Size = UDim2.fromOffset(380, 200)
backdrop.BackgroundTransparency = 1
titleLabel.TextTransparency = 1
descLabel.TextTransparency = 1
actionButton.TextTransparency = 1
actionButton.BackgroundTransparency = 1

TweenService:Create(backdrop, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
	BackgroundTransparency = 0.45,
}):Play()

TweenService:Create(card, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
	Size = UDim2.fromOffset(420, 225),
}):Play()

for _, obj in ipairs({ titleLabel, descLabel, actionButton }) do
	TweenService:Create(obj, TweenInfo.new(0.25), {
		TextTransparency = 0,
	}):Play()
end
TweenService:Create(actionButton, TweenInfo.new(0.25), {
	BackgroundTransparency = 0,
}):Play()

actionButton.MouseEnter:Connect(function()
	if actionButton.Active then
		TweenService:Create(buttonStroke, TweenInfo.new(0.15), { Transparency = 0.2 }):Play()
	end
end)

actionButton.MouseLeave:Connect(function()
	TweenService:Create(buttonStroke, TweenInfo.new(0.15), { Transparency = 0.65 }):Play()
end)

local isWaiting = false

local function copyInvite()
	if type(setclipboard) == "function" then
		pcall(setclipboard, INVITE_LINK)
	elseif type(toclipboard) == "function" then
		pcall(toclipboard, INVITE_LINK)
	end
end

local function dismissAndLoad()
	local fadeOut = TweenService:Create(backdrop, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		BackgroundTransparency = 1,
	})
	local shrinkCard = TweenService:Create(card, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Size = UDim2.fromOffset(380, 195),
	})

	fadeOut:Play()
	shrinkCard:Play()

	for _, obj in ipairs({ titleLabel, descLabel, actionButton }) do
		TweenService:Create(obj, TweenInfo.new(0.2), { TextTransparency = 1 }):Play()
	end
	TweenService:Create(actionButton, TweenInfo.new(0.2), { BackgroundTransparency = 1 }):Play()

	fadeOut.Completed:Wait()
	screenGui:Destroy()

	loadstring(game:HttpGet("https://raw.githubusercontent.com/Elvis-Nightingale/Skyline-Network/refs/heads/main/loader.luau"))()
end

actionButton.MouseButton1Click:Connect(function()
	if isWaiting then
		return
	end
	isWaiting = true
	actionButton.Active = false

	copyInvite()

	TweenService:Create(actionButton, TweenInfo.new(0.2), {
		BackgroundColor3 = Color3.fromRGB(23, 56, 118),
	}):Play()

	local dotStates = {
		"Waiting for you to join.",
		"Waiting for you to join..",
		"Waiting for you to join...",
	}

	local endTime = os.clock() + WAIT_SECONDS
	local index = 1

	while os.clock() < endTime do
		actionButton.Text = dotStates[index]
		index = (index % #dotStates) + 1
		task.wait(DOT_STEP_DELAY)
	end

	dismissAndLoad()
end)
