local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local SoundService = game:GetService("SoundService")
local VirtualInputManager = game:GetService("VirtualInputManager")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

--========================================================
-- CLEANUP PREVIOUS EXECUTION
--========================================================

if _G.AdminControlPanelCleanup then
    _G.AdminControlPanelCleanup()
end

local destroyed = false
local connections = {}
local function connect(signal, callback)
    local c = signal:Connect(callback)
    table.insert(connections, c)
    return c
end

--========================================================
-- KEYBINDS
--========================================================

local keybinds = _G.AdminPanelKeys or {
    UI = Enum.KeyCode.RightShift,
    Fly = Enum.KeyCode.Z,
    Dash = Enum.KeyCode.Q,
    Respawn = Enum.KeyCode.R
}

_G.AdminPanelKeys = keybinds

local function saveKeys()
    _G.AdminPanelKeys = keybinds
end

--========================================================
-- FEATURE STATES
--========================================================

local flyEnabled = false
local dashEnabled = false
local autoRespawnEnabled = false
local keySequenceEnabled = false
local keySequenceRunId = 0

local flySpeed = 100
local SPEED_CHANGE = 20

local DASH_POWER = 110
local DASH_DURATION = 0.25
local DASH_COOLDOWN = 1

local RESPAWN_INTERVAL = 30
local respawnRemaining = RESPAWN_INTERVAL

local isBinding = nil
local dashReady = true
local flying = false

local flyConnection
local flyVelocity
local flyGyro
local flyHumanoid
local flyRoot

--========================================================
-- REMOVE OLD GUI
--========================================================

local oldGui = playerGui:FindFirstChild("AdminControlPanel")
if oldGui then
    oldGui:Destroy()
end

--========================================================
-- GUI
--========================================================

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "AdminControlPanel"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.Parent = playerGui

local mainFrame = Instance.new("Frame")
mainFrame.Name = "MainFrame"
mainFrame.Size = UDim2.fromOffset(350, 540)
mainFrame.Position = UDim2.new(0.5, -175, 0.5, -270)
mainFrame.BackgroundColor3 = Color3.fromRGB(25, 27, 35)
mainFrame.BorderSizePixel = 0
mainFrame.Parent = screenGui

local mainCorner = Instance.new("UICorner")
mainCorner.CornerRadius = UDim.new(0, 10)
mainCorner.Parent = mainFrame

local function makeLabel(parent, text, size, position, textSize)
    local label = Instance.new("TextLabel")
    label.BackgroundTransparency = 1
    label.Text = text
    label.Size = size
    label.Position = position
    label.Font = Enum.Font.Gotham
    label.TextSize = textSize or 13
    label.TextColor3 = Color3.fromRGB(235, 235, 240)
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Parent = parent
    return label
end

local function makeButton(parent, text, size, position)
    local button = Instance.new("TextButton")
    button.Size = size
    button.Position = position
    button.BackgroundColor3 = Color3.fromRGB(48, 52, 65)
    button.TextColor3 = Color3.fromRGB(255, 255, 255)
    button.Font = Enum.Font.GothamSemibold
    button.TextSize = 12
    button.Text = text
    button.AutoButtonColor = true
    button.Parent = parent

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 6)
    corner.Parent = button

    return button
end

local function setButtonState(button, name, enabled)
    button.Text = name .. ": " .. (enabled and "ON" or "OFF")
    button.BackgroundColor3 = enabled
        and Color3.fromRGB(42, 125, 83)
        or Color3.fromRGB(65, 68, 80)
end

--========================================================
-- TITLE BAR
--========================================================

local titleBar = Instance.new("Frame")
titleBar.Size = UDim2.new(1, 0, 0, 40)
titleBar.BackgroundColor3 = Color3.fromRGB(37, 42, 55)
titleBar.BorderSizePixel = 0
titleBar.Parent = mainFrame

local title = makeLabel(
    titleBar,
    "CONTROL PANEL",
    UDim2.new(1, -100, 1, 0),
    UDim2.fromOffset(12, 0),
    14
)
title.Font = Enum.Font.GothamBold

local minimizeButton = makeButton(
    titleBar, "—",
    UDim2.fromOffset(30, 26),
    UDim2.new(1, -70, 0, 7)
)

local closeButton = makeButton(
    titleBar, "X",
    UDim2.fromOffset(30, 26),
    UDim2.new(1, -35, 0, 7)
)
closeButton.BackgroundColor3 = Color3.fromRGB(150, 55, 60)

--========================================================
-- TAB BAR
--========================================================

local tabBar = Instance.new("Frame")
tabBar.Position = UDim2.fromOffset(0, 40)
tabBar.Size = UDim2.new(1, 0, 0, 38)
tabBar.BackgroundColor3 = Color3.fromRGB(30, 33, 43)
tabBar.BorderSizePixel = 0
tabBar.Parent = mainFrame

local homeTab = makeButton(
    tabBar, "HOME",
    UDim2.new(0.5, -6, 1, -8),
    UDim2.fromOffset(5, 4)
)

local settingsTab = makeButton(
    tabBar, "SETTINGS",
    UDim2.new(0.5, -6, 1, -8),
    UDim2.new(0.5, 1, 0, 4)
)

--========================================================
-- PAGES
--========================================================

local homePage = Instance.new("Frame")
homePage.Position = UDim2.fromOffset(10, 85)
homePage.Size = UDim2.new(1, -20, 1, -95)
homePage.BackgroundTransparency = 1
homePage.Parent = mainFrame

local settingsPage = Instance.new("Frame")
settingsPage.Position = homePage.Position
settingsPage.Size = homePage.Size
settingsPage.BackgroundTransparency = 1
settingsPage.Visible = false
settingsPage.Parent = mainFrame

--========================================================
-- HOME PAGE
--========================================================

makeLabel(
    homePage, "FEATURES",
    UDim2.new(1, 0, 0, 25),
    UDim2.fromOffset(0, 0), 14
).Font = Enum.Font.GothamBold

local respawnButton = makeButton(
    homePage, "AUTO RESPAWN: OFF",
    UDim2.new(1, 0, 0, 38),
    UDim2.fromOffset(0, 32)
)

local respawnTimerLabel = makeLabel(
    homePage, "Auto respawn is OFF",
    UDim2.new(1, 0, 0, 22),
    UDim2.fromOffset(0, 73), 11
)
respawnTimerLabel.TextColor3 = Color3.fromRGB(165, 170, 185)

local flyButton = makeButton(
    homePage, "FLY: OFF",
    UDim2.new(1, 0, 0, 38),
    UDim2.fromOffset(0, 105)
)

local speedLabel = makeLabel(
    homePage, "Fly Speed: 100",
    UDim2.new(1, -110, 0, 30),
    UDim2.fromOffset(0, 148), 12
)

local speedDown = makeButton(
    homePage, "-",
    UDim2.fromOffset(40, 28),
    UDim2.new(1, -90, 0, 148)
)

local speedUp = makeButton(
    homePage, "+",
    UDim2.fromOffset(40, 28),
    UDim2.new(1, -45, 0, 148)
)

local dashButton = makeButton(
    homePage, "ENHANCED DASH: OFF",
    UDim2.new(1, 0, 0, 38),
    UDim2.fromOffset(0, 188)
)

local instructions = makeLabel(
    homePage,
    "FLY: WASD + Space / Ctrl\nDASH: Q while moving",
    UDim2.new(1, 0, 0, 50),
    UDim2.fromOffset(0, 238), 11
)
instructions.TextColor3 = Color3.fromRGB(165, 170, 185)
instructions.TextYAlignment = Enum.TextYAlignment.Top

local wispButton = makeButton(
    homePage, "WISP FINDER: OFF",
    UDim2.new(1, 0, 0, 38),
    UDim2.fromOffset(0, 290)
)

local portalNotificationButton = makeButton(
    homePage, "PORTAL NOTIFICATION: OFF",
    UDim2.new(1, 0, 0, 38),
    UDim2.fromOffset(0, 336)
)

local keySequenceButton = makeButton(
    homePage, "KEY SEQUENCE: OFF",
    UDim2.new(1, 0, 0, 38),
    UDim2.fromOffset(0, 382)
)

--========================================================
-- SETTINGS PAGE
--========================================================

makeLabel(
    settingsPage, "KEYBIND SETTINGS",
    UDim2.new(1, 0, 0, 28),
    UDim2.fromOffset(0, 0), 14
).Font = Enum.Font.GothamBold

makeLabel(
    settingsPage,
    "Click Change Key, then press a keyboard key.",
    UDim2.new(1, 0, 0, 28),
    UDim2.fromOffset(0, 28), 10
).TextColor3 = Color3.fromRGB(165, 170, 185)

local keyRows = {}

local keyDefinitions = {
    {id = "UI", label = "Show / Hide UI"},
    {id = "Fly", label = "Toggle Fly"},
    {id = "Dash", label = "Enhanced Dash"},
    {id = "Respawn", label = "Auto Respawn"}
}

local function updateKeyButtons()
    for _, row in pairs(keyRows) do
        local key = keybinds[row.id]
        row.keyButton.Text = key.Name
    end
end

for index, definition in ipairs(keyDefinitions) do
    local y = 65 + (index - 1) * 65

    local rowLabel = makeLabel(
        settingsPage,
        definition.label,
        UDim2.new(1, -110, 0, 30),
        UDim2.fromOffset(0, y), 12
    )

    local keyButton = makeButton(
        settingsPage,
        keybinds[definition.id].Name,
        UDim2.fromOffset(85, 30),
        UDim2.new(1, -90, 0, y)
    )

    local changeButton = makeButton(
        settingsPage,
        "Change Key",
        UDim2.fromOffset(100, 26),
        UDim2.fromOffset(0, y + 31)
    )

    keyRows[definition.id] = {
        keyButton = keyButton,
        changeButton = changeButton,
        label = rowLabel,
        id = definition.id
    }

    changeButton.MouseButton1Click:Connect(function()
        isBinding = definition.id
        changeButton.Text = "Press a key..."
        changeButton.BackgroundColor3 = Color3.fromRGB(160, 115, 45)
    end)
end

updateKeyButtons()

--========================================================
-- TAB SWITCHING
--========================================================

local function showHome()
    homePage.Visible = true
    settingsPage.Visible = false
    homeTab.BackgroundColor3 = Color3.fromRGB(65, 95, 145)
    settingsTab.BackgroundColor3 = Color3.fromRGB(48, 52, 65)
end

local function showSettings()
    homePage.Visible = false
    settingsPage.Visible = true
    settingsTab.BackgroundColor3 = Color3.fromRGB(65, 95, 145)
    homeTab.BackgroundColor3 = Color3.fromRGB(48, 52, 65)
end

homeTab.MouseButton1Click:Connect(showHome)
settingsTab.MouseButton1Click:Connect(showSettings)

showHome()

--========================================================
-- DRAGGABLE WINDOW
--========================================================

local dragging = false
local dragInput
local dragStart
local startPosition

connect(titleBar.InputBegan, function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then

        dragging = true
        dragStart = input.Position
        startPosition = mainFrame.Position
        dragInput = input

        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                dragging = false
            end
        end)
    end
end)

connect(UserInputService.InputChanged, function(input)
    if dragging and (
        input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch
    ) then
        local delta = input.Position - dragStart

        mainFrame.Position = UDim2.new(
            startPosition.X.Scale,
            startPosition.X.Offset + delta.X,
            startPosition.Y.Scale,
            startPosition.Y.Offset + delta.Y
        )
    end
end)

--========================================================
-- MINIMIZE / HIDE
--========================================================

local minimized = false

minimizeButton.MouseButton1Click:Connect(function()
    minimized = not minimized

    tabBar.Visible = not minimized
    homePage.Visible = not minimized and homePage.Visible
    settingsPage.Visible = not minimized and settingsPage.Visible

    mainFrame.Size = minimized
        and UDim2.fromOffset(350, 40)
        or UDim2.fromOffset(350, 490)

    minimizeButton.Text = minimized and "+" or "—"
end)

closeButton.MouseButton1Click:Connect(function()
    screenGui.Enabled = false
end)

--========================================================
-- CHARACTER HELPERS
--========================================================

local function getCharacter()
    local character = player.Character
    if not character then return nil end

    local humanoid = character:FindFirstChildOfClass("Humanoid")
    local root = character:FindFirstChild("HumanoidRootPart")

    if not humanoid or not root then
        return nil
    end

    return character, humanoid, root
end

--========================================================
-- FLY SYSTEM
--========================================================

local function stopFlying()
    flying = false

    if flyConnection then
        flyConnection:Disconnect()
        flyConnection = nil
    end

    if flyVelocity then
        flyVelocity:Destroy()
        flyVelocity = nil
    end

    if flyGyro then
        flyGyro:Destroy()
        flyGyro = nil
    end

    if flyHumanoid and flyHumanoid.Parent then
        flyHumanoid.PlatformStand = false
        flyHumanoid.AutoRotate = true
    end

    flyHumanoid = nil
    flyRoot = nil
end

local function startFlying()
    if not flyEnabled or destroyed then return end
    if flying then return end

    local character, humanoid, root = getCharacter()
    if not character then return end

    flying = true
    flyHumanoid = humanoid
    flyRoot = root

    humanoid.PlatformStand = true
    humanoid.AutoRotate = false

    flyVelocity = Instance.new("BodyVelocity")
    flyVelocity.Name = "AdminFlyVelocity"
    flyVelocity.MaxForce = Vector3.new(1e9, 1e9, 1e9)
    flyVelocity.Velocity = Vector3.zero
    flyVelocity.Parent = root

    flyGyro = Instance.new("BodyGyro")
    flyGyro.Name = "AdminFlyGyro"
    flyGyro.MaxTorque = Vector3.new(1e9, 1e9, 1e9)
    flyGyro.P = 9000
    flyGyro.CFrame = root.CFrame
    flyGyro.Parent = root

    flyConnection = RunService.RenderStepped:Connect(function()
        if destroyed or not flying or not flyEnabled then
            stopFlying()
            return
        end

        if not root.Parent or humanoid.Health <= 0 then
            stopFlying()
            return
        end

        local camera = workspace.CurrentCamera
        if not camera then return end

        local direction = Vector3.zero

        if UserInputService:IsKeyDown(Enum.KeyCode.W) then
            direction += camera.CFrame.LookVector
        end

        if UserInputService:IsKeyDown(Enum.KeyCode.S) then
            direction -= camera.CFrame.LookVector
        end

        if UserInputService:IsKeyDown(Enum.KeyCode.D) then
            direction += camera.CFrame.RightVector
        end

        if UserInputService:IsKeyDown(Enum.KeyCode.A) then
            direction -= camera.CFrame.RightVector
        end

        if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
            direction += Vector3.yAxis
        end

        if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
            direction -= Vector3.yAxis
        end

        if direction.Magnitude > 0 then
            direction = direction.Unit
        end

        flyVelocity.Velocity = direction * flySpeed

        local look = camera.CFrame.LookVector
        flyGyro.CFrame = CFrame.lookAt(root.Position, root.Position + look)
    end)
end

local function toggleFly()
    if not flyEnabled then return end

    if flying then
        stopFlying()
    else
        startFlying()
    end
end

local function setFlyEnabled(value)
    flyEnabled = value

    if flyEnabled then
        startFlying()
    else
        stopFlying()
    end

    setButtonState(flyButton, "FLY", flyEnabled)
end

--========================================================
-- ENHANCED DASH
--========================================================

local function dash()
    if not dashEnabled or not dashReady or destroyed then
        return
    end

    local character, humanoid, root = getCharacter()
    if not character or humanoid.Health <= 0 then return end

    dashReady = false

    local camera = workspace.CurrentCamera
    if not camera then
        dashReady = true
        return
    end

    local direction = Vector3.zero

    if UserInputService:IsKeyDown(Enum.KeyCode.W) then
        direction += camera.CFrame.LookVector
    end

    if UserInputService:IsKeyDown(Enum.KeyCode.S) then
        direction -= camera.CFrame.LookVector
    end

    if UserInputService:IsKeyDown(Enum.KeyCode.D) then
        direction += camera.CFrame.RightVector
    end

    if UserInputService:IsKeyDown(Enum.KeyCode.A) then
        direction -= camera.CFrame.RightVector
    end

    direction = Vector3.new(direction.X, 0, direction.Z)

    if direction.Magnitude == 0 then
        direction = Vector3.new(
            camera.CFrame.LookVector.X,
            0,
            camera.CFrame.LookVector.Z
        )
    end

    if direction.Magnitude > 0 then
        direction = direction.Unit

        local attachment = Instance.new("Attachment")
        attachment.Name = "AdminDashAttachment"
        attachment.Parent = root

        local velocity = Instance.new("LinearVelocity")
        velocity.Name = "AdminDashVelocity"
        velocity.Attachment0 = attachment
        velocity.RelativeTo = Enum.ActuatorRelativeTo.World
        velocity.MaxForce = math.huge
        velocity.VectorVelocity = direction * DASH_POWER
        velocity.Parent = root

        task.delay(DASH_DURATION, function()
            if velocity.Parent then
                velocity:Destroy()
            end

            if attachment.Parent then
                attachment:Destroy()
            end
        end)
    end

    task.delay(DASH_COOLDOWN, function()
        dashReady = true
    end)
end

--========================================================
-- AUTO RESPAWN
--========================================================

local function manualRespawn()
    if not autoRespawnEnabled then return end

    local character, humanoid = getCharacter()

    if humanoid and humanoid.Health > 0 then
        humanoid.Health = 0
    end
end

local function setAutoRespawnEnabled(value)
    autoRespawnEnabled = value
    respawnRemaining = RESPAWN_INTERVAL

    setButtonState(respawnButton, "AUTO RESPAWN", autoRespawnEnabled)

    respawnTimerLabel.Text = autoRespawnEnabled
        and "Next automatic respawn: 30s"
        or "Auto respawn is OFF"
end

--========================================================
-- HOME BUTTONS
--========================================================

respawnButton.MouseButton1Click:Connect(function()
    setAutoRespawnEnabled(not autoRespawnEnabled)
end)

flyButton.MouseButton1Click:Connect(function()
    setFlyEnabled(not flyEnabled)
end)

dashButton.MouseButton1Click:Connect(function()
    dashEnabled = not dashEnabled
    setButtonState(dashButton, "ENHANCED DASH", dashEnabled)
end)

speedDown.MouseButton1Click:Connect(function()
    flySpeed = math.max(20, flySpeed - SPEED_CHANGE)
    speedLabel.Text = "Fly Speed: " .. flySpeed
end)

speedUp.MouseButton1Click:Connect(function()
    flySpeed = math.min(500, flySpeed + SPEED_CHANGE)
    speedLabel.Text = "Fly Speed: " .. flySpeed
end)

--========================================================
-- WISP FINDER
--========================================================

local wispEnabled = false
local wispEffects = {}
local wispChildAddedConnection

local highlightSoundId = "rbxassetid://1837635111"
local beamSoundId = "rbxassetid://12222030"

local function removeWispEffect(wisp)
    local effect = wispEffects[wisp]
    if not effect then return end

    for _, instance in ipairs(effect.instances) do
        if instance and instance.Parent then
            instance:Destroy()
        end
    end

    wispEffects[wisp] = nil
end

local function clearWispEffects()
    for wisp in pairs(wispEffects) do
        removeWispEffect(wisp)
    end
end

local function addWispEffect(wisp)
    if not wispEnabled or destroyed then return end
    if not wisp:IsA("BasePart") or wisp.Name ~= "ManaWisp" then return end
    if wispEffects[wisp] then return end

    local character, humanoid, root = getCharacter()
    if not character or not root then return end

    local effect = {instances = {}}
    wispEffects[wisp] = effect

    local highlight = Instance.new("Highlight")
    highlight.Name = "WispFinderHighlight"
    highlight.FillColor = Color3.new(1, 0, 0)
    highlight.OutlineColor = Color3.new(1, 1, 1)
    highlight.Adornee = wisp
    highlight.Parent = wisp
    table.insert(effect.instances, highlight)

    local attachment0 = Instance.new("Attachment")
    attachment0.Name = "WispFinderPlayerAttachment"
    attachment0.Parent = root
    table.insert(effect.instances, attachment0)

    local attachment1 = Instance.new("Attachment")
    attachment1.Name = "WispFinderWispAttachment"
    attachment1.Parent = wisp
    table.insert(effect.instances, attachment1)

    local beam = Instance.new("Beam")
    beam.Name = "WispFinderBeam"
    beam.Attachment0 = attachment0
    beam.Attachment1 = attachment1
    beam.Color = ColorSequence.new(Color3.new(0, 1, 0))
    beam.Width0 = 0.2
    beam.Width1 = 0.2
    beam.FaceCamera = true
    beam.Parent = root
    table.insert(effect.instances, beam)

    local highlightSound = Instance.new("Sound")
    highlightSound.SoundId = highlightSoundId
    highlightSound.Volume = 1
    highlightSound.Parent = root
    highlightSound:Play()
    table.insert(effect.instances, highlightSound)
    game:GetService("Debris"):AddItem(highlightSound, 2)

    local beamSound = Instance.new("Sound")
    beamSound.SoundId = beamSoundId
    beamSound.Volume = 1
    beamSound.Parent = root
    beamSound:Play()
    table.insert(effect.instances, beamSound)
    game:GetService("Debris"):AddItem(beamSound, 2)

    connect(wisp.Destroying, function()
        removeWispEffect(wisp)
    end)
end

local function setWispFinderEnabled(value)
    wispEnabled = value

    if wispEnabled then
        for _, obj in ipairs(workspace:GetDescendants()) do
            if obj:IsA("BasePart") and obj.Name == "ManaWisp" then
                addWispEffect(obj)
            end
        end

        if not wispChildAddedConnection then
            wispChildAddedConnection = connect(workspace.DescendantAdded, function(obj)
                if wispEnabled and obj:IsA("BasePart") and obj.Name == "ManaWisp" then
                    addWispEffect(obj)
                end
            end)
        end
    else
        if wispChildAddedConnection then
            wispChildAddedConnection:Disconnect()
            wispChildAddedConnection = nil
        end

        clearWispEffects()
    end

    setButtonState(wispButton, "WISP FINDER", wispEnabled)
end

wispButton.MouseButton1Click:Connect(function()
    setWispFinderEnabled(not wispEnabled)
end)

--========================================================
-- PORTAL NOTIFICATION
--========================================================

local portalNotificationEnabled = false
local portalCooldown = false
local PORTAL_COOLDOWN_DURATION = 30
local portalTriggerWords = {"Something feels off..."}

local portalSound = Instance.new("Sound")
portalSound.Name = "PortalNotificationSiren"
portalSound.SoundId = "rbxassetid://8584754036"
portalSound.Volume = 10
portalSound.Looped = true
portalSound.Parent = SoundService

local function containsPortalTriggerWord(messageText)
    local lowerMessage = string.lower(messageText or "")

    for _, word in ipairs(portalTriggerWords) do
        if string.find(lowerMessage, string.lower(word), 1, true) then
            return true
        end
    end

    return false
end

local function setPortalNotificationEnabled(value)
    portalNotificationEnabled = value

    if not portalNotificationEnabled then
        if portalSound.IsPlaying then
            portalSound:Stop()
        end
        portalCooldown = false
    end

    setButtonState(
        portalNotificationButton,
        "PORTAL NOTIFICATION",
        portalNotificationEnabled
    )
end

connect(TextChatService.MessageReceived, function(message)
    if destroyed or not portalNotificationEnabled then return end

    -- Ignore messages sent by the local player.
    if message.TextSource and message.TextSource.UserId == player.UserId then
        return
    end

    if portalCooldown then return end

    if containsPortalTriggerWord(message.Text) then
        portalCooldown = true
        portalSound:Play()

        task.delay(PORTAL_COOLDOWN_DURATION, function()
            if portalSound and portalSound.Parent then
                portalSound:Stop()
            end
            portalCooldown = false
        end)
    end
end)

portalNotificationButton.MouseButton1Click:Connect(function()
    setPortalNotificationEnabled(not portalNotificationEnabled)
end)

--========================================================
-- REPEATING KEY SEQUENCE
--========================================================

local sequenceKeys = {
    Enum.KeyCode.One,
    Enum.KeyCode.Three,
    Enum.KeyCode.Four,
    Enum.KeyCode.Five,
    Enum.KeyCode.Six,
    Enum.KeyCode.Seven,
    Enum.KeyCode.Two
}

local SEQUENCE_KEY_GAP = 2
local SEQUENCE_REPEAT_INTERVAL = 15

local function waitForSequence(seconds, runId)
    local elapsed = 0

    while elapsed < seconds do
        if destroyed or not keySequenceEnabled or keySequenceRunId ~= runId then
            return false
        end

        local step = math.min(0.1, seconds - elapsed)
        task.wait(step)
        elapsed += step
    end

    return not destroyed and keySequenceEnabled and keySequenceRunId == runId
end

local function setKeySequenceEnabled(value)
    keySequenceEnabled = value
    keySequenceRunId += 1
    local thisRunId = keySequenceRunId

    setButtonState(keySequenceButton, "KEY SEQUENCE", keySequenceEnabled)

    if not keySequenceEnabled then
        return
    end

    task.spawn(function()
        while not destroyed and keySequenceEnabled and keySequenceRunId == thisRunId do
            local cycleStarted = os.clock()

            for index, keyCode in ipairs(sequenceKeys) do
                if destroyed or not keySequenceEnabled or keySequenceRunId ~= thisRunId then
                    return
                end

                -- Tap the selected number key.
                local ok, err = pcall(function()
                    VirtualInputManager:SendKeyEvent(true, keyCode, false, game)
                    task.wait(0.05)
                    VirtualInputManager:SendKeyEvent(false, keyCode, false, game)
                end)

                if not ok then
                    warn("Key Sequence could not send input: " .. tostring(err))
                    setKeySequenceEnabled(false)
                    return
                end

                -- Wait two seconds between keys, but not after the final key.
                if index < #sequenceKeys then
                    if not waitForSequence(SEQUENCE_KEY_GAP, thisRunId) then
                        return
                    end
                end
            end

            -- Start each new sequence 15 seconds after the previous one began.
            local remaining = SEQUENCE_REPEAT_INTERVAL - (os.clock() - cycleStarted)
            if remaining > 0 and not waitForSequence(remaining, thisRunId) then
                return
            end
        end
    end)
end

keySequenceButton.MouseButton1Click:Connect(function()
    setKeySequenceEnabled(not keySequenceEnabled)
end)

--========================================================
-- KEY INPUT
--========================================================

local function resetBindingButton(id)
    local row = keyRows[id]
    if not row then return end

    row.changeButton.Text = "Change Key"
    row.changeButton.BackgroundColor3 = Color3.fromRGB(48, 52, 65)
end

local function keyAlreadyUsed(key, exceptId)
    for id, existingKey in pairs(keybinds) do
        if id ~= exceptId and existingKey == key then
            return true
        end
    end

    return false
end

connect(UserInputService.InputBegan, function(input, gameProcessed)
    if destroyed or input.UserInputType ~= Enum.UserInputType.Keyboard then
        return
    end

    local key = input.KeyCode
    if key == Enum.KeyCode.Unknown then return end

    -- Capture a new keybind first.
    if isBinding then
        local bindingId = isBinding
        isBinding = nil

        local row = keyRows[bindingId]

        if key == Enum.KeyCode.Escape then
            if row then
                resetBindingButton(bindingId)
            end
            return
        end

        if keyAlreadyUsed(key, bindingId) then
            if row then
                row.changeButton.Text = "Key in use!"
                row.changeButton.BackgroundColor3 = Color3.fromRGB(150, 55, 60)

                task.delay(1, function()
                    if row and row.changeButton.Parent then
                        resetBindingButton(bindingId)
                    end
                end)
            end
            return
        end

        keybinds[bindingId] = key
        saveKeys()
        updateKeyButtons()
        resetBindingButton(bindingId)

        return
    end

    -- UI toggle works even when the panel is hidden.
    if key == keybinds.UI then
        screenGui.Enabled = not screenGui.Enabled
        return
    end

    if gameProcessed then return end

    if key == keybinds.Fly then
        toggleFly()

    elseif key == keybinds.Dash then
        dash()

    elseif key == keybinds.Respawn then
        manualRespawn()
    end
end)

--========================================================
-- RESPAWN SUPPORT
--========================================================

connect(player.CharacterAdded, function()
    stopFlying()

    if destroyed then return end

    task.wait(1)

    if flyEnabled and not destroyed then
        startFlying()
    end
end)

--========================================================
-- AUTO RESPAWN COUNTDOWN
--========================================================

task.spawn(function()
    while not destroyed do
        task.wait(1)

        if autoRespawnEnabled then
            respawnRemaining -= 1

            if respawnRemaining <= 0 then
                local character, humanoid = getCharacter()

                if humanoid and humanoid.Health > 0 then
                    humanoid.Health = 0
                end

                respawnRemaining = RESPAWN_INTERVAL
            end

            respawnTimerLabel.Text =
                "Next automatic respawn: "
                .. respawnRemaining .. "s"
        end
    end
end)

--========================================================
-- INITIAL BUTTON STATES
--========================================================

setButtonState(respawnButton, "AUTO RESPAWN", false)
setButtonState(flyButton, "FLY", false)
setButtonState(dashButton, "ENHANCED DASH", false)
setButtonState(wispButton, "WISP FINDER", false)
setButtonState(portalNotificationButton, "PORTAL NOTIFICATION", false)
setButtonState(keySequenceButton, "KEY SEQUENCE", false)

--========================================================
-- CLEANUP FUNCTION
--========================================================

local function cleanup()
    if destroyed then return end
    destroyed = true

    stopFlying()
    setWispFinderEnabled(false)
    setPortalNotificationEnabled(false)
    setKeySequenceEnabled(false)

    for _, connection in ipairs(connections) do
        if connection.Connected then
            connection:Disconnect()
        end
    end

    if portalSound and portalSound.Parent then
        portalSound:Destroy()
    end

    if screenGui and screenGui.Parent then
        screenGui:Destroy()
    end
end

_G.AdminControlPanelCleanup = cleanup
