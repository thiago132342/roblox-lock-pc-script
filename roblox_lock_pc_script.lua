-- roblox_lock_pc_script.lua
-- Self-contained, configurable script with Camlock, Fly, Spin, ESP and Intro settings.
-- Use at your own risk. Running exploit scripts may violate the game's Terms of Service.

-- ======= Configuration =======
local Settings = {
    Camlock = {
        Enabled = true,
        Keybind = "C",
        Prediction = 0.14638966,
        Part = "Torso",
        EnableJumpPart = true,
        JumpPart = "Head",
        Smoothness = 0.9,
        Offset = 0.6,
        Resolver = false,
    },
    Fly = {
        Enabled = true,
        Keybind = "F",
        Speed = 50,
    },
    Spin = {
        Enabled = true,
        Keybind = "T",
        Speed = 5,
        InFirstPerson = true,
    },
    Esp = {
        Enabled = true,
        Keybind = "P",
        BoxColor = Color3.fromRGB(156, 114, 255),
        TracerColor = {
            Enabled = false,
            Color = Color3.fromRGB(255,255,255),
            Thickness = 2,
        },
        NameColor = Color3.fromRGB(255,255,255),
        FontSize = 13,
    },
    IntroSettings = {
        IntroID = "rbxassetid://94306191778376",
    },
}

-- ======= Utilities =======
local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Camera = workspace.CurrentCamera
local HttpService = game:GetService("HttpService")

local function safeWait(dt)
    if dt and type(dt) == "number" then
        local t0 = tick()
        repeat RunService.RenderStepped:Wait() until tick()-t0 >= dt
    else
        RunService.RenderStepped:Wait()
    end
end

-- Simple key state map
local keyDown = {}
UserInputService.InputBegan:Connect(function(inp, gameProcessed)
    if gameProcessed then return end
    if inp.KeyCode then
        keyDown[inp.KeyCode.Name] = true
    end
end)
UserInputService.InputEnded:Connect(function(inp, gameProcessed)
    if inp.KeyCode then
        keyDown[inp.KeyCode.Name] = false
    end
end)

local function isKey(name)
    return keyDown[name] == true
end

-- ======= Camlock (basic predictive aim) =======
local camlockTarget = nil
local camlockActive = false

local function getCharacterRoot(plr)
    if not plr or not plr.Character then return nil end
    return plr.Character:FindFirstChild(Settings.Camlock.Part) or plr.Character:FindFirstChild("HumanoidRootPart")
end

local function getClosestTarget(maxDistance)
    local best, bestDist = nil, math.huge
    for _, plr in pairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and plr.Character and plr.Character:FindFirstChild("Humanoid") and plr.Character.Humanoid.Health > 0 then
            local root = getCharacterRoot(plr)
            if root then
                local screenPos, onScreen = Camera:WorldToScreenPoint(root.Position)
                if onScreen then
                    local dist = (Vector2.new(screenPos.X, screenPos.Y) - Vector2.new(Camera.ViewportSize.X/2, Camera.ViewportSize.Y/2)).Magnitude
                    if dist < bestDist then
                        bestDist = dist
                        best = plr
                    end
                end
            end
        end
    end
    if bestDist <= (maxDistance or 2000) then
        return best
    end
    return nil
end

-- Smooth camera movement helper
local function lerp(a,b,t)
    return a + (b-a)*t
end

-- Camlock loop
spawn(function()
    while true do
        safeWait()
        if Settings.Camlock.Enabled then
            if isKey(Settings.Camlock.Keybind) then
                if not camlockActive then
                    camlockTarget = getClosestTarget(2000)
                    camlockActive = true
                end
            else
                camlockActive = false
                camlockTarget = nil
            end

            if camlockActive and camlockTarget and camlockTarget.Character then
                local root = getCharacterRoot(camlockTarget)
                if root then
                    -- Predictive position
                    local velocity = (root.Velocity or Vector3.new())
                    local predicted = root.Position + velocity * Settings.Camlock.Prediction
                    -- Optionally offset to a specified part (head/torso)
                    if Settings.Camlock.EnableJumpPart and camlockTarget.Character:FindFirstChild(Settings.Camlock.JumpPart) then
                        predicted = camlockTarget.Character[Settings.Camlock.JumpPart].Position
                    end
                    -- move camera to look at predicted
                    local camCFrame = Camera.CFrame
                    local targetCFrame = CFrame.new(camCFrame.Position, predicted + Vector3.new(0, Settings.Camlock.Offset, 0))
                    Camera.CFrame = Camera.CFrame:Lerp(targetCFrame, Settings.Camlock.Smoothness)
                end
            end
        end
    end
end)

-- ======= Simple Fly (character velocity override) =======
local flying = false
local flyBody = nil

local function enableFly()
    if flying or not LocalPlayer.Character or not LocalPlayer.Character:FindFirstChild("HumanoidRootPart") then return end
    local root = LocalPlayer.Character.HumanoidRootPart
    local bv = Instance.new("BodyVelocity")
    bv.MaxForce = Vector3.new(1e5,1e5,1e5)
    bv.Velocity = Vector3.new(0,0,0)
    bv.P = 1250
    bv.Name = "_flyBodyVelocity"
    bv.Parent = root
    flyBody = bv
    flying = true
end
local function disableFly()
    if not flying then return end
    if flyBody and flyBody.Parent then flyBody:Destroy() end
    flyBody = nil
    flying = false
end

spawn(function()
    while true do
        safeWait()
        if Settings.Fly.Enabled and isKey(Settings.Fly.Keybind) then
            if not flying then enableFly() else disableFly() end
            -- debounce to avoid toggle spam
            wait(0.4)
        end
        if flying and flyBody and LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart") then
            local moveVec = Vector3.new(0,0,0)
            if UserInputService:IsKeyDown(Enum.KeyCode.W) then moveVec = moveVec + Camera.CFrame.LookVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.S) then moveVec = moveVec - Camera.CFrame.LookVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.A) then moveVec = moveVec - Camera.CFrame.RightVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.D) then moveVec = moveVec + Camera.CFrame.RightVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.Space) then moveVec = moveVec + Vector3.new(0,1,0) end
            if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then moveVec = moveVec - Vector3.new(0,1,0) end
            if moveVec.Magnitude > 0 then
                flyBody.Velocity = moveVec.Unit * Settings.Fly.Speed
            else
                flyBody.Velocity = Vector3.new(0,0,0)
            end
        end
    end
end)

-- ======= Spin (simple local rotation) =======
local spinning = false
spawn(function()
    while true do
        safeWait()
        if Settings.Spin.Enabled and isKey(Settings.Spin.Keybind) then
            spinning = not spinning
            wait(0.3)
        end
        if spinning and LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart") then
            local root = LocalPlayer.Character.HumanoidRootPart
            root.CFrame = root.CFrame * CFrame.Angles(0, math.rad(Settings.Spin.Speed), 0)
        end
    end
end)

-- ======= ESP (basic BillboardGui boxes + tracers) =======
local espFolder = Instance.new("Folder")
espFolder.Name = "_espFolder"
espFolder.Parent = workspace

local function createESPForCharacter(plr)
    if not plr.Character then return end
    local hum = plr.Character:FindFirstChild("Humanoid")
    if not hum then return end

    -- Avoid duplicates
    if espFolder:FindFirstChild(plr.Name) then return end

    local holder = Instance.new("Model")
    holder.Name = plr.Name
    holder.Parent = espFolder

    -- Billboard for name
    local bb = Instance.new("BillboardGui")
    bb.Name = "ESP_Name"
    bb.Size = UDim2.new(0,100,0,20)
    bb.Adornee = plr.Character:FindFirstChild("Head") or plr.Character:FindFirstChild("HumanoidRootPart")
    bb.AlwaysOnTop = true
    bb.StudsOffset = Vector3.new(0, 2.5, 0)
    bb.Parent = holder
    local text = Instance.new("TextLabel")
    text.BackgroundTransparency = 1
    text.Size = UDim2.new(1,0,1,0)
    text.Text = plr.Name
    text.TextStrokeTransparency = 0.8
    text.Font = Enum.Font.SourceSansBold
    text.TextSize = Settings.Esp.FontSize
    text.TextColor3 = Settings.Esp.NameColor
    text.Parent = bb

    -- Box (a simple 2D frame attached to head)
    local box = Instance.new("BillboardGui")
    box.Name = "ESP_Box"
    box.Size = UDim2.new(0,120,0,140)
    box.Adornee = plr.Character:FindFirstChild("HumanoidRootPart") or plr.Character:FindFirstChild("Torso")
    box.AlwaysOnTop = true
    box.StudsOffset = Vector3.new(0, 0.9, 0)
    box.Parent = holder
    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(1,0,1,0)
    frame.BorderSizePixel = 2
    frame.BackgroundTransparency = 1
    frame.Parent = box
    -- border
    local border = Instance.new("Frame")
    border.Size = UDim2.new(1,0,1,0)
    border.BorderSizePixel = 0
    border.BackgroundTransparency = 1
    border.Parent = frame
    -- We'll create four thin frames as border lines
    local function makeLine(name, pos, size)
        local l = Instance.new("Frame")
        l.Name = name
        l.Size = size
        l.Position = pos
        l.BackgroundColor3 = Settings.Esp.BoxColor
        l.BorderSizePixel = 0
        l.Parent = frame
        return l
    end
    makeLine("Top", UDim2.new(0,0,0,0), UDim2.new(1,0,0,2))
    makeLine("Bottom", UDim2.new(0,0,1,-2), UDim2.new(1,0,0,2))
    makeLine("Left", UDim2.new(0,0,0,0), UDim2.new(0,2,1,0))
    makeLine("Right", UDim2.new(1,-2,0,0), UDim2.new(0,2,1,0))

    return holder
end

local function removeESPForCharacter(name)
    local child = espFolder:FindFirstChild(name)
    if child then child:Destroy() end
end

-- Keep ESP synced
Players.PlayerAdded:Connect(function(plr)
    if Settings.Esp.Enabled then
        plr.CharacterAdded:Connect(function() safeWait(0.2) createESPForCharacter(plr) end)
    end
end)
for _, plr in pairs(Players:GetPlayers()) do
    if plr ~= LocalPlayer and Settings.Esp.Enabled then
        if plr.Character then
            createESPForCharacter(plr)
        end
        plr.CharacterAdded:Connect(function() safeWait(0.2) createESPForCharacter(plr) end)
        plr.CharacterRemoving:Connect(function() removeESPForCharacter(plr.Name) end)
    end
end

-- Toggle ESP
spawn(function()
    while true do
        safeWait()
        if isKey(Settings.Esp.Keybind) then
            Settings.Esp.Enabled = not Settings.Esp.Enabled
            if not Settings.Esp.Enabled then
                espFolder:ClearAllChildren()
            else
                for _, plr in pairs(Players:GetPlayers()) do
                    if plr ~= LocalPlayer and plr.Character then createESPForCharacter(plr) end
                end
            end
            wait(0.4)
        end
    end
end)

-- ======= Intro settings (plays a sound once locally) =======
pcall(function()
    if Settings.IntroSettings and Settings.IntroSettings.IntroID and Settings.IntroSettings.IntroID ~= "" then
        local sound = Instance.new("Sound")
        sound.SoundId = Settings.IntroSettings.IntroID
        sound.Volume = 1
        sound.Looped = false
        sound.Parent = workspace
        sound:Play()
        game:GetService("Debris"):AddItem(sound, 10)
    end
end)

-- ======= Clean up on script unload =======
local function cleanup()
    disableFly()
    espFolder:Destroy()
    -- restore camera if script changed it significantly
end

-- Bind cleanup if possible
if typeof(getgenv) == "function" then
    local ok, prev = pcall(function() return getgenv()._onScriptUnload end)
    getgenv()._onScriptUnload = cleanup
end

print("script loaded - Settings adjustable at top of file")
