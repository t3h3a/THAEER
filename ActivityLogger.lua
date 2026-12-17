-- ActivityLogger.lua
-- Client-side diagnostics for authorized Roblox experiences.
-- Records local movement, tool equips, and visible interaction objects.
-- Does not access server scripts, intercept remotes, or bypass game checks.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer
if not player then return end

local existing = player:WaitForChild("PlayerGui"):FindFirstChild("ActivityLoggerUI")
if existing then existing:Destroy() end

local recording = false
local logs = {}
local maxLogs = 350
local lastPosition
local connections = {}

local gui = Instance.new("ScreenGui")
gui.Name = "ActivityLoggerUI"
gui.ResetOnSpawn = false
gui.Parent = player.PlayerGui

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.Size = UDim2.fromOffset(350, 370)
panel.Position = UDim2.new(0.5, -175, 0.5, -185)
panel.BackgroundColor3 = Color3.fromRGB(22, 24, 32)
panel.BorderSizePixel = 0
panel.Active = true
panel.Draggable = true
panel.Parent = gui

local corner = Instance.new("UICorner", panel)
corner.CornerRadius = UDim.new(0, 12)

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -20, 0, 32)
title.Position = UDim2.fromOffset(10, 6)
title.BackgroundTransparency = 1
title.Text = "Activity Logger  |  Local Diagnostics"
title.Font = Enum.Font.GothamBold
title.TextSize = 14
title.TextColor3 = Color3.new(1, 1, 1)
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = panel

local status = Instance.new("TextLabel")
status.Position = UDim2.fromOffset(10, 37)
status.Size = UDim2.new(1, -20, 0, 20)
status.BackgroundTransparency = 1
status.Text = "Status: stopped"
status.Font = Enum.Font.Gotham
status.TextSize = 12
status.TextColor3 = Color3.fromRGB(205, 205, 215)
status.TextXAlignment = Enum.TextXAlignment.Left
status.Parent = panel

local output = Instance.new("TextBox")
output.Position = UDim2.fromOffset(10, 109)
output.Size = UDim2.new(1, -20, 1, -120)
output.Text = "Press START to begin local diagnostics."
output.TextEditable = true
output.ClearTextOnFocus = false
output.MultiLine = true
output.TextWrapped = false
output.TextXAlignment = Enum.TextXAlignment.Left
output.TextYAlignment = Enum.TextYAlignment.Top
output.Font = Enum.Font.Code
output.TextSize = 12
output.TextColor3 = Color3.new(1, 1, 1)
output.BackgroundColor3 = Color3.fromRGB(32, 35, 44)
output.Parent = panel
Instance.new("UICorner", output).CornerRadius = UDim.new(0, 6)

local function log(message)
    if not recording then return end
    local line = string.format("[%.2f] %s", os.clock(), tostring(message))
    table.insert(logs, line)
    if #logs > maxLogs then table.remove(logs, 1) end
    output.Text = table.concat(logs, "\n")
end

local function button(textValue, x, callback)
    local b = Instance.new("TextButton")
    b.Size = UDim2.fromOffset(78, 34)
    b.Position = UDim2.fromOffset(x, 68)
    b.Text = textValue
    b.Font = Enum.Font.GothamBold
    b.TextSize = 12
    b.TextColor3 = Color3.new(1, 1, 1)
    b.BackgroundColor3 = Color3.fromRGB(50, 92, 160)
    b.Parent = panel
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
    b.Activated:Connect(callback)
    return b
end

button("START", 10, function()
    recording = true
    lastPosition = nil
    status.Text = "Status: recording"
    log("Recording started")
    local character = player.Character
    if character then
        for _, child in ipairs(character:GetChildren()) do
            if child:IsA("Tool") then
                log("Equipped: " .. child:GetFullName() .. " [" .. child.ClassName .. "]")
            end
        end
    end
end)

button("STOP", 94, function()
    log("Recording stopped")
    recording = false
    status.Text = "Status: stopped"
end)

button("CLEAR", 178, function()
    table.clear(logs)
    output.Text = ""
end)

button("SELECT", 262, function()
    output:CaptureFocus()
    output.CursorPosition = #output.Text + 1
    output.SelectionStart = 1
end)

local function monitor(character)
    table.insert(connections, character.ChildAdded:Connect(function(child)
        if child:IsA("Tool") then
            log("Equipped: " .. child:GetFullName() .. " [" .. child.ClassName .. "]")
        end
    end))
    table.insert(connections, character.ChildRemoved:Connect(function(child)
        if child:IsA("Tool") then
            log("Unequipped: " .. child.Name)
        end
    end))
    local humanoid = character:FindFirstChildOfClass("Humanoid") or character:WaitForChild("Humanoid", 10)
    if humanoid then
        table.insert(connections, humanoid.StateChanged:Connect(function(_, newState)
            log("Humanoid state: " .. newState.Name)
        end))
    end
end

player.CharacterAdded:Connect(monitor)
if player.Character then monitor(player.Character) end

local accumulator = 0
RunService.Heartbeat:Connect(function(dt)
    accumulator = accumulator + dt
    if accumulator < 0.75 then return end
    accumulator = 0
    if not recording then return end
    local character = player.Character
    local root = character and character:FindFirstChild("HumanoidRootPart")
    if not root then return end
    local pos = root.Position
    if not lastPosition or (pos - lastPosition).Magnitude >= 2 then
        log(string.format("Position: (%.1f, %.1f, %.1f)", pos.X, pos.Y, pos.Z))
        lastPosition = pos
    end
end)
