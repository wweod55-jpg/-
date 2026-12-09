--[[ Support S || Universal ESP & Aim Lock (v1.2)
     ใช้ได้กับทุกเกม Roblox (ทั้ง PC และ Mobile/Delta)
     รองรับทั้งผู้เล่นจริง (Players) และบอท/NPC (เช่น Combatants, Bots, Enemies, NPCs)
     รองรับกล้อง FPS แบบ Custom (mousemoverel) และกล้องมาตรฐาน (Camera CFrame) อัตโนมัติ!
]]

local genv = (getgenv and getgenv()) or _G
if type(genv._SupportS_UniversalESP_Cleanup) == "function" then
    pcall(genv._SupportS_UniversalESP_Cleanup)
    task.wait(0.15)
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")
local VirtualUser = game:GetService("VirtualUser")

local LocalPlayer = Players.LocalPlayer
local RENDER_BIND_NAME = "_SupportS_UniversalAimLock"
local isMobile = UserInputService.TouchEnabled and not UserInputService.MouseEnabled

local connections, threads = {}, {}
local cleanedUp = false
local Library

local function trackConn(c)
    if c then table.insert(connections, c) end
    return c
end
local function trackThread(fn)
    local t = task.spawn(fn)
    table.insert(threads, t)
    return t
end

local function notify(title, content, dur)
    if Library and type(Library.Notify) == "function" then
        pcall(function()
            Library:Notify({ Title = title, Content = content, Duration = dur or 3 })
        end)
    end
end

--// Safe UI container (gethui -> CoreGui -> PlayerGui) so games cannot strip ESP/FOV UI
local function getESPContainerParent()
    if type(gethui) == "function" then
        local ok, ui = pcall(gethui)
        if ok and typeof(ui) == "Instance" then
            return ui
        end
    end
    local okCG = pcall(function() return CoreGui.Name end)
    if okCG then
        return CoreGui
    end
    return LocalPlayer:WaitForChild("PlayerGui")
end

local espContainer = Instance.new("Folder")
espContainer.Name = "_SupportS_UniversalESP"
espContainer.Parent = getESPContainerParent()

--// State
local State = {
    -- Player / Bot ESP
    ESPEnabled      = true,
    IncludeBots     = true,
    ESPHighlight    = true,
    ESPInfo         = true,
    ESPShowHPBar    = true,
    ESPShowTool     = true,
    ESPTeamColor    = false,
    ESPIgnoreTeam   = false,
    ESPRedWhenArmed = true,
    ESPMaxDist      = 1000,
    ESPFillAlpha    = 0.65,

    -- Aim Lock + FOV
    AimEnabled      = false,
    AimPart         = "หัว (Head)",
    AimMethod       = "อัตโนมัติ (Auto · Mouse + Camera)",
    AimMode         = isMobile and "ล็อคอัตโนมัติตลอด (Always On · มือถือ/PC)" or "กดค้างคลิกซ้าย / กดยิง (Hold LMB)",
    AimFOVOrigin    = "กลางจอ (Center)",
    AimShowFOV      = true,
    AimFOVRadius    = 140,
    AimSmooth       = 0.45,
    AimPrediction   = 0.00,
    AimMaxDist      = 500,
    AimWallCheck    = false,
    AimIgnoreTeam   = true,
    AimSticky       = true,

    -- System
    AntiAFK         = true,
}

--// Helpers (works on R15, R6, custom rigs, and Bot/NPC models)
local function getCharacterParts(char)
    if not char or not char.Parent then return nil, nil, nil, nil end
    local root = char:FindFirstChild("HumanoidRootPart")
        or char.PrimaryPart
        or char:FindFirstChild("UpperTorso")
        or char:FindFirstChild("Torso")
        or char:FindFirstChildWhichIsA("BasePart")
    local head = char:FindFirstChild("Head") or root
    local body = char:FindFirstChild("UpperTorso")
        or char:FindFirstChild("Torso")
        or char:FindFirstChild("HumanoidRootPart")
        or root
    local hum = char:FindFirstChildOfClass("Humanoid")
    return root, head, body, hum
end

local function isSameTeam(plr, char)
    if plr then
        if plr == LocalPlayer then return true end
        if not LocalPlayer.Neutral and not plr.Neutral then
            if LocalPlayer.Team ~= nil and plr.Team ~= nil then
                return LocalPlayer.Team == plr.Team
            end
            if LocalPlayer.TeamColor ~= nil and plr.TeamColor ~= nil then
                return LocalPlayer.TeamColor == plr.TeamColor
            end
        end
    end
    -- Attribute-based team check for custom games / team bots
    local myChar = LocalPlayer.Character
    if myChar and char then
        for _, attr in ipairs({ "Team", "TeamId", "TeamName" }) do
            local myT = myChar:GetAttribute(attr)
            local otT = char:GetAttribute(attr)
            if myT ~= nil and otT ~= nil and myT ~= "" and myT ~= 0 then
                return myT == otT
            end
        end
    end
    return false
end

local function isModelAlive(char, hum)
    if not char or not char.Parent then return false end
    local aliveAttr = char:GetAttribute("Alive")
    if aliveAttr == false then return false end
    if hum and hum.Health <= 0 then return false end
    return true
end

local function getHPColor(ratio)
    ratio = math.clamp(ratio or 1, 0, 1)
    if ratio > 0.5 then
        local t = (ratio - 0.5) * 2
        return Color3.fromRGB(math.floor(255 - 175 * t), 235, math.floor(80 + 40 * t))
    else
        local t = ratio * 2
        return Color3.fromRGB(255, math.floor(65 + 170 * t), 75)
    end
end

--// =========================================================================
--// UNIFIED TARGET CACHE (Players + Bots/NPCs in Combatants/Bots/Enemies/NPCs)
--// =========================================================================
local BOT_FOLDERS = {
    "Combatants", "Bots", "Enemies", "NPCs", "Entities",
    "Characters", "Mobs", "Zombies", "Living", "Dummies", "TargetDummies", "Players",
}

local cachedTargets = {} -- array of { char = Model, plr = Player?, name = string, isBot = boolean }

local function refreshTargetCache()
    local list = {}
    local seen = {}
    local myChar = LocalPlayer.Character
    if myChar then seen[myChar] = true end

    -- 1. All real players
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer then
            local char = plr.Character
            if char and char.Parent and not seen[char] then
                seen[char] = true
                table.insert(list, {
                    char = char,
                    plr = plr,
                    name = plr.DisplayName,
                    isBot = false,
                })
            end
        end
    end

    -- 2. Bots / NPCs (e.g. Revolver Arena Workspace.Combatants, Rivals bots, Zombie/PvE mobs)
    if State.IncludeBots then
        local function tryAddModel(m)
            if not m or not m:IsA("Model") or seen[m] then return end
            if m.Name == LocalPlayer.Name then return end
            local hum = m:FindFirstChildOfClass("Humanoid")
            if not hum then return end
            local root = m:FindFirstChild("HumanoidRootPart") or m:FindFirstChild("Head") or m.PrimaryPart
            if not root then return end
            seen[m] = true
            local dName = m:GetAttribute("DisplayName")
            if type(dName) ~= "string" or dName == "" then
                dName = (hum.DisplayName ~= "" and hum.DisplayName) or m.Name
            end
            local matchingPlr = Players:GetPlayerFromCharacter(m) or Players:FindFirstChild(m.Name)
            if matchingPlr == LocalPlayer then return end
            table.insert(list, {
                char = m,
                plr = matchingPlr,
                name = dName,
                isBot = (matchingPlr == nil) or (m:GetAttribute("IsBot") == true),
            })
        end

        for _, folderName in ipairs(BOT_FOLDERS) do
            local folder = workspace:FindFirstChild(folderName)
            if folder then
                for _, child in ipairs(folder:GetChildren()) do
                    tryAddModel(child)
                end
            end
        end

        -- Also check direct workspace children for NPC/Bot rigs
        for _, child in ipairs(workspace:GetChildren()) do
            if child:IsA("Model") and not seen[child] then
                if child:FindFirstChildOfClass("Humanoid") then
                    tryAddModel(child)
                end
            end
        end
    end

    cachedTargets = list
end

trackThread(function()
    while not cleanedUp do
        pcall(refreshTargetCache)
        task.wait(0.35)
    end
end)

--// =========================================================================
--// FOV CIRCLE OVERLAY (ScreenGui + UIStroke: 100% compatible on PC & Mobile Delta)
--// =========================================================================
local fovGui = Instance.new("ScreenGui")
fovGui.Name = "_SupportS_FOVGui"
fovGui.IgnoreGuiInset = true
fovGui.ResetOnSpawn = false
fovGui.DisplayOrder = 999999
fovGui.Parent = espContainer

local fovCircle = Instance.new("Frame")
fovCircle.Name = "FOVCircle"
fovCircle.AnchorPoint = Vector2.new(0.5, 0.5)
fovCircle.BackgroundTransparency = 1
fovCircle.BorderSizePixel = 0
fovCircle.Visible = false
fovCircle.Parent = fovGui

local fovCorner = Instance.new("UICorner")
fovCorner.CornerRadius = UDim.new(1, 0)
fovCorner.Parent = fovCircle

local fovStroke = Instance.new("UIStroke")
fovStroke.Thickness = 1.6
fovStroke.Color = Color3.fromRGB(165, 130, 255)
fovStroke.Transparency = 0.15
fovStroke.Parent = fovCircle

local fovTargetLbl = Instance.new("TextLabel")
fovTargetLbl.Name = "TargetBadge"
fovTargetLbl.AnchorPoint = Vector2.new(0.5, 0)
fovTargetLbl.Position = UDim2.new(0.5, 0, 1, 6)
fovTargetLbl.Size = UDim2.fromOffset(240, 18)
fovTargetLbl.BackgroundTransparency = 1
fovTargetLbl.Font = Enum.Font.GothamBold
fovTargetLbl.TextSize = 12
fovTargetLbl.TextColor3 = Color3.fromRGB(255, 110, 130)
fovTargetLbl.TextStrokeTransparency = 0.25
fovTargetLbl.Text = ""
fovTargetLbl.Visible = false
fovTargetLbl.Parent = fovCircle

--// =========================================================================
--// AIM LOCK ENGINE (Auto Mouse mousemoverel + Camera CFrame at Last Priority)
--// =========================================================================
local lockedChar = nil
local hasMouseMoveRel = (type(mousemoverel) == "function")
local lmbActive = false
local lastLmbTapT = 0
local lastToolActT = 0
local hookedTools = setmetatable({}, { __mode = "k" })

local function hookToolActivation(tool)
    if not (tool and tool:IsA("Tool")) or hookedTools[tool] then return end
    hookedTools[tool] = true
    trackConn(tool.Activated:Connect(function()
        if cleanedUp then return end
        lastToolActT = os.clock()
    end))
end

local function watchCharacterTools(char)
    if not char then return end
    for _, ch in ipairs(char:GetChildren()) do
        if ch:IsA("Tool") then hookToolActivation(ch) end
    end
    trackConn(char.ChildAdded:Connect(function(ch)
        if not cleanedUp and ch:IsA("Tool") then hookToolActivation(ch) end
    end))
end

if LocalPlayer.Character then watchCharacterTools(LocalPlayer.Character) end
trackConn(LocalPlayer.CharacterAdded:Connect(function(char)
    if not cleanedUp then watchCharacterTools(char) end
end))

trackConn(UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if cleanedUp then return end
    if input.UserInputType == Enum.UserInputType.MouseButton1 then
        -- Ignore clicks on menus/UI when cursor is unlocked; always allow in LockCenter FPS mode
        if gameProcessed and UserInputService.MouseBehavior == Enum.MouseBehavior.Default then
            return
        end
        lmbActive = true
        lastLmbTapT = os.clock()
    end
end))

trackConn(UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 then
        lmbActive = false
    end
end))

local function getFOVCenter(cam)
    local vp = cam.ViewportSize
    local screenCenter = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
    if (not isMobile)
        and State.AimFOVOrigin == "ตามเมาส์ (Mouse)"
        and UserInputService.MouseEnabled
        and UserInputService.MouseBehavior == Enum.MouseBehavior.Default
    then
        return UserInputService:GetMouseLocation()
    end
    return screenCenter
end

local function isLmbShooting()
    if lmbActive then return true end
    if (os.clock() - lastLmbTapT) <= 0.14 then return true end
    if (os.clock() - lastToolActT) <= 0.25 then return true end
    if (not isMobile) and UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
        return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
    end
    return false
end

local function isAimInputActive()
    if not State.AimEnabled then return false end
    if State.AimMode == "กดค้างคลิกซ้าย / กดยิง (Hold LMB)" then
        return isLmbShooting()
    elseif State.AimMode == "กดคลิกซ้ายหรือขวา (LMB / RMB)" then
        return isLmbShooting() or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
    elseif State.AimMode == "ล็อคอัตโนมัติตลอด (Always On · มือถือ/PC)" then
        return true
    elseif State.AimMode == "กดค้างคลิกขวา (Hold RMB)" then
        return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
    elseif State.AimMode == "กดค้างปุ่ม E (Hold E)" then
        if UserInputService:GetFocusedTextBox() then return false end
        return UserInputService:IsKeyDown(Enum.KeyCode.E)
    elseif State.AimMode == "กดค้างปุ่ม Q (Hold Q)" then
        if UserInputService:GetFocusedTextBox() then return false end
        return UserInputService:IsKeyDown(Enum.KeyCode.Q)
    end
    return false
end

local function isPartVisible(camPos, targetPart, targetChar)
    if not State.AimWallCheck then return true end
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    local ignoreList = { targetChar }
    if LocalPlayer.Character then
        table.insert(ignoreList, LocalPlayer.Character)
    end
    params.FilterDescendantsInstances = ignoreList
    params.RespectCanCollide = true
    params.IgnoreWater = true
    local delta = targetPart.Position - camPos
    local hit = workspace:Raycast(camPos, delta, params)
    if not hit then return true end
    if hit.Instance and hit.Instance.Transparency >= 0.8 then
        return true
    end
    return false
end

local function pickAimPartForChar(char, cam, fovCenter)
    local root, head, body, hum = getCharacterParts(char)
    if not (root and head and body) then return nil, nil, hum end
    if not isModelAlive(char, hum) then return nil, nil, hum end

    if State.AimPart == "หัว (Head)" then
        return head, "Head", hum
    elseif State.AimPart == "ตัว (Body)" then
        return body, "Body", hum
    else
        local hPos, hOn = cam:WorldToViewportPoint(head.Position)
        local bPos, bOn = cam:WorldToViewportPoint(body.Position)
        local hDist = hOn and (Vector2.new(hPos.X, hPos.Y) - fovCenter).Magnitude or math.huge
        local bDist = bOn and (Vector2.new(bPos.X, bPos.Y) - fovCenter).Magnitude or math.huge
        if hDist <= bDist then
            return head, "Head", hum
        else
            return body, "Body", hum
        end
    end
end

local function evaluateEntryForLock(entry, cam, fovCenter)
    local char = entry.char
    if not char or not char.Parent then return nil end
    if State.AimIgnoreTeam and isSameTeam(entry.plr, char) then return nil end

    local part, partTag, hum = pickAimPartForChar(char, cam, fovCenter)
    if not part then return nil end

    local camPos = cam.CFrame.Position
    local worldDist = (part.Position - camPos).Magnitude
    if worldDist > State.AimMaxDist then return nil end

    local aimPos = part.Position
    if State.AimPrediction > 0 then
        local vel = part.AssemblyLinearVelocity
        if vel then
            aimPos = aimPos + vel * State.AimPrediction
        end
    end

    local screenPt, onScreen = cam:WorldToViewportPoint(aimPos)
    if not onScreen or screenPt.Z <= 0 then return nil end

    local screenDist = (Vector2.new(screenPt.X, screenPt.Y) - fovCenter).Magnitude
    if screenDist > State.AimFOVRadius then return nil end

    if not isPartVisible(camPos, part, char) then return nil end

    return {
        char = char,
        plr = entry.plr,
        name = entry.name,
        part = part,
        partTag = partTag,
        aimPos = aimPos,
        screenPt = Vector2.new(screenPt.X, screenPt.Y),
        worldDist = worldDist,
        screenDist = screenDist,
    }
end

local function findBestAimTarget(cam, fovCenter)
    if State.AimSticky and lockedChar and lockedChar.Parent then
        for _, entry in ipairs(cachedTargets) do
            if entry.char == lockedChar then
                local cur = evaluateEntryForLock(entry, cam, fovCenter)
                if cur then return cur end
                break
            end
        end
    end

    local best = nil
    local bestScreenD = math.huge
    for _, entry in ipairs(cachedTargets) do
        local info = evaluateEntryForLock(entry, cam, fovCenter)
        if info and info.screenDist < bestScreenD then
            bestScreenD = info.screenDist
            best = info
        end
    end
    return best
end

local function shouldUseMouseMove()
    if isMobile then return false end
    if State.AimMethod == "Mouse (mousemoverel · FPS PC)" then
        return hasMouseMoveRel
    elseif State.AimMethod == "Camera (CFrame · มือถือ/ทั่วไป)" then
        return false
    end
    -- Auto: use mousemoverel on PC whenever mouse is locked to center (FPS / ShiftLock)
    return hasMouseMoveRel and UserInputService.MouseEnabled and (UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter)
end

pcall(function() RunService:UnbindFromRenderStep(RENDER_BIND_NAME) end)
RunService:BindToRenderStep(RENDER_BIND_NAME, Enum.RenderPriority.Last.Value, function(dt)
    if cleanedUp then return end
    local cam = workspace.CurrentCamera
    if not cam then
        fovCircle.Visible = false
        return
    end

    local fovCenter = getFOVCenter(cam)
    local showFOV = State.AimShowFOV and State.AimEnabled
    fovCircle.Visible = showFOV
    if showFOV then
        local diam = math.floor(State.AimFOVRadius * 2)
        fovCircle.Size = UDim2.fromOffset(diam, diam)
        fovCircle.Position = UDim2.fromOffset(fovCenter.X, fovCenter.Y)
    end

    if not isAimInputActive() then
        lockedChar = nil
        if showFOV then
            fovStroke.Color = Color3.fromRGB(165, 130, 255)
            fovTargetLbl.Visible = false
        end
        return
    end

    local target = findBestAimTarget(cam, fovCenter)
    if target then
        lockedChar = target.char
        if showFOV then
            fovStroke.Color = Color3.fromRGB(255, 75, 95)
            fovTargetLbl.Visible = true
            fovTargetLbl.Text = string.format("LOCK: %s [%.0fm · %s]", target.name, target.worldDist, target.partTag)
        end

        if shouldUseMouseMove() then
            -- Hardware/mouse delta aiming (works 100% on custom FPS camera controllers like Revolver Arena / Rivals!)
            local dx = target.screenPt.X - fovCenter.X
            local dy = target.screenPt.Y - fovCenter.Y
            local gain = math.clamp(State.AimSmooth * 0.72, 0.04, 0.75)
            local mx = (math.abs(dx) >= 1.2) and math.clamp(dx * gain, -180, 180) or 0
            local my = (math.abs(dy) >= 1.2) and math.clamp(dy * gain, -180, 180) or 0
            if math.abs(dx) >= 1.5 and math.abs(mx) < 1 then mx = (dx > 0) and 1 or -1 end
            if math.abs(dy) >= 1.5 and math.abs(my) < 1 then my = (dy > 0) and 1 or -1 end
            if mx ~= 0 or my ~= 0 then
                pcall(mousemoverel, mx, my)
            end
        else
            -- Direct Camera CFrame aiming (works on Mobile Delta & standard Roblox cameras)
            local camPos = cam.CFrame.Position
            if (target.aimPos - camPos).Magnitude > 0.5 then
                local goalCF = CFrame.lookAt(camPos, target.aimPos)
                if State.AimSmooth >= 0.98 then
                    cam.CFrame = goalCF
                else
                    local alpha = math.clamp(1 - math.pow(1 - State.AimSmooth, dt * 60), 0.01, 1)
                    cam.CFrame = cam.CFrame:Lerp(goalCF, alpha)
                end
            end
        end
    else
        lockedChar = nil
        if showFOV then
            fovStroke.Color = Color3.fromRGB(165, 130, 255)
            fovTargetLbl.Visible = false
        end
    end
end)

--// =========================================================================
--// ESP OBJECTS MANAGER (keyed by Character Model so Players & Bots both work!)
--// =========================================================================
local espObjects = {} -- [Model] = { hl, bb, lblName, lblSub, hpBg, hpFill }

local function destroyCharESP(char)
    local rec = espObjects[char]
    if not rec then return end
    pcall(function() if rec.hl then rec.hl:Destroy() end end)
    pcall(function() if rec.bb then rec.bb:Destroy() end end)
    espObjects[char] = nil
end

local function clearAllESP()
    for char in pairs(espObjects) do
        destroyCharESP(char)
    end
end

local function ensureCharESP(char, head, displayName)
    local rec = espObjects[char]
    if rec and rec.bb and rec.bb.Parent then
        return rec
    end
    destroyCharESP(char)

    local hl = Instance.new("Highlight")
    hl.Name = "HL_" .. char.Name
    hl.Adornee = char
    hl.FillColor = Color3.fromRGB(130, 110, 255)
    hl.FillTransparency = State.ESPFillAlpha
    hl.OutlineColor = Color3.fromRGB(220, 200, 255)
    hl.OutlineTransparency = 0.05
    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    hl.Enabled = false
    hl.Parent = espContainer

    local bb = Instance.new("BillboardGui")
    bb.Name = "BB_" .. char.Name
    bb.Adornee = head
    bb.AlwaysOnTop = true
    bb.Size = UDim2.fromOffset(200, 52)
    bb.StudsOffset = Vector3.new(0, 2.8, 0)
    bb.ResetOnSpawn = false
    bb.Parent = espContainer

    local lblName = Instance.new("TextLabel")
    lblName.BackgroundTransparency = 1
    lblName.Size = UDim2.new(1, 0, 0, 18)
    lblName.Position = UDim2.new(0, 0, 0, 0)
    lblName.Font = Enum.Font.GothamBold
    lblName.TextSize = 13
    lblName.TextColor3 = Color3.fromRGB(245, 245, 255)
    lblName.TextStrokeTransparency = 0.25
    lblName.Text = displayName
    lblName.Parent = bb

    local lblSub = Instance.new("TextLabel")
    lblSub.BackgroundTransparency = 1
    lblSub.Size = UDim2.new(1, 0, 0, 16)
    lblSub.Position = UDim2.new(0, 0, 0, 18)
    lblSub.Font = Enum.Font.GothamMedium
    lblSub.TextSize = 11
    lblSub.TextColor3 = Color3.fromRGB(170, 235, 255)
    lblSub.TextStrokeTransparency = 0.3
    lblSub.Text = ""
    lblSub.Parent = bb

    local hpBg = Instance.new("Frame")
    hpBg.Name = "HPBg"
    hpBg.AnchorPoint = Vector2.new(0.5, 0)
    hpBg.Position = UDim2.new(0.5, 0, 0, 36)
    hpBg.Size = UDim2.fromOffset(74, 5)
    hpBg.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
    hpBg.BackgroundTransparency = 0.2
    hpBg.BorderSizePixel = 0
    hpBg.Parent = bb

    local bgCorner = Instance.new("UICorner")
    bgCorner.CornerRadius = UDim.new(1, 0)
    bgCorner.Parent = hpBg

    local hpFill = Instance.new("Frame")
    hpFill.Name = "HPFill"
    hpFill.Size = UDim2.new(1, 0, 1, 0)
    hpFill.BackgroundColor3 = Color3.fromRGB(80, 235, 120)
    hpFill.BorderSizePixel = 0
    hpFill.Parent = hpBg

    local fillCorner = Instance.new("UICorner")
    fillCorner.CornerRadius = UDim.new(1, 0)
    fillCorner.Parent = hpFill

    rec = {
        hl = hl,
        bb = bb,
        lblName = lblName,
        lblSub = lblSub,
        hpBg = hpBg,
        hpFill = hpFill,
    }
    espObjects[char] = rec
    return rec
end

--// Main ESP Update Loop (supports Players + Bots/NPCs, respects 31-Highlight limit!)
local MAX_ROBLOX_HIGHLIGHTS = 30

trackThread(function()
    while not cleanedUp do
        if State.ESPEnabled then
            local myRoot = getCharacterParts(LocalPlayer.Character)
            local myPos = myRoot and myRoot.Position
            local activeChars = {}
            local candidates = {}

            for _, entry in ipairs(cachedTargets) do
                local char = entry.char
                if char and char.Parent then
                    if not (State.ESPIgnoreTeam and isSameTeam(entry.plr, char)) then
                        local root, head, _, hum = getCharacterParts(char)
                        if root and head and isModelAlive(char, hum) then
                            local dist = myPos and (myPos - root.Position).Magnitude or 0
                            if dist <= State.ESPMaxDist then
                                activeChars[char] = true
                                table.insert(candidates, {
                                    char = char,
                                    plr = entry.plr,
                                    name = entry.name,
                                    isBot = entry.isBot,
                                    head = head,
                                    hum = hum,
                                    dist = dist,
                                })
                            end
                        end
                    end
                end
            end

            -- Cleanup stale/dead/out-of-range ESP records
            for char in pairs(espObjects) do
                if not activeChars[char] then
                    destroyCharESP(char)
                end
            end

            table.sort(candidates, function(a, b) return a.dist < b.dist end)

            for idx, info in ipairs(candidates) do
                local char = info.char
                local plr = info.plr
                local head = info.head
                local hum = info.hum
                local dist = info.dist

                local rec = ensureCharESP(char, head, info.name)
                if rec.bb.Adornee ~= head then rec.bb.Adornee = head end
                if rec.hl.Adornee ~= char then rec.hl.Adornee = char end

                local heldTool = char:FindFirstChildOfClass("Tool")
                local toolName = (heldTool and heldTool.Name) or char:GetAttribute("Equipped")
                if type(toolName) ~= "string" or toolName == "" then toolName = nil end
                local lowerTool = toolName and toolName:lower() or ""
                local isArmed = State.ESPRedWhenArmed
                    and toolName ~= nil
                    and toolName ~= "Fists"
                    and toolName ~= "BoxTool"
                    and not lowerTool:find("mop")
                    and not lowerTool:find("rod")

                local fillCol = Color3.fromRGB(130, 110, 255)
                local outCol = Color3.fromRGB(220, 200, 255)
                local nameCol = Color3.fromRGB(245, 245, 255)

                if lockedChar == char then
                    fillCol = Color3.fromRGB(255, 45, 80)
                    outCol = Color3.fromRGB(255, 235, 110)
                    nameCol = Color3.fromRGB(255, 220, 95)
                elseif State.ESPTeamColor and plr and not plr.Neutral and plr.TeamColor then
                    fillCol = plr.TeamColor.Color
                    outCol = fillCol:Lerp(Color3.new(1, 1, 1), 0.45)
                    nameCol = fillCol:Lerp(Color3.new(1, 1, 1), 0.3)
                elseif isArmed then
                    fillCol = Color3.fromRGB(255, 65, 85)
                    outCol = Color3.fromRGB(255, 175, 185)
                    nameCol = Color3.fromRGB(255, 115, 125)
                end

                rec.hl.Enabled = State.ESPHighlight and (idx <= MAX_ROBLOX_HIGHLIGHTS)
                rec.hl.FillColor = fillCol
                rec.hl.OutlineColor = outCol
                rec.hl.FillTransparency = State.ESPFillAlpha

                rec.bb.Enabled = State.ESPInfo
                if State.ESPInfo then
                    local tag = info.isBot and " [BOT]" or ""
                    rec.lblName.Text = string.format("%s%s [%.0fm]", info.name, tag, dist)
                    rec.lblName.TextColor3 = nameCol

                    local hp = hum and math.floor(hum.Health) or 100
                    local maxHp = hum and math.max(1, math.floor(hum.MaxHealth)) or 100
                    local hpRatio = math.clamp(hp / maxHp, 0, 1)
                    local hpTxt = hum and string.format("HP %d/%d", hp, maxHp) or "Target"

                    if State.ESPShowTool and toolName then
                        rec.lblSub.Text = hpTxt .. "  |  " .. toolName
                    else
                        rec.lblSub.Text = hpTxt
                    end

                    rec.hpBg.Visible = State.ESPShowHPBar and (hum ~= nil)
                    if rec.hpBg.Visible then
                        rec.hpFill.Size = UDim2.new(hpRatio, 0, 1, 0)
                        rec.hpFill.BackgroundColor3 = getHPColor(hpRatio)
                    end
                end
            end
        elseif next(espObjects) ~= nil then
            clearAllESP()
        end
        task.wait(0.2)
    end
end)

--// Anti-AFK
trackConn(LocalPlayer.Idled:Connect(function()
    if cleanedUp or not State.AntiAFK then return end
    pcall(function()
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new())
    end)
end))

--// =========================================================================
--// SUPPORT S UI
--// =========================================================================
Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/shoppp-eng/keyT/refs/heads/main/raw"))()
Library:SetDefaultTheme("Nebula")

local Window = Library:CreateWindow({
    Name = "Support S",
    Icon = "rbxassetid://100350749665453",
    LoadingTitle = "Support S",
    LoadingSubtitle = "Universal ESP & Aim Lock v1.2",
    ToggleUIKeybind = "RightControl",
    ConfigurationSaving = { Enabled = true, FolderName = "Support S", FileName = "UniversalESPConfig" },
    ToggleButton = { Platform = "Mobile" },
    Home = {
        Title = "Support S  ||  Universal ESP & Aim",
        Tier = "Universal",
        Discord = "https://discord.gg/Hhq5BVkSQ",
        Website = "https://discord.gg/Hhq5BVkSQ",
        Features = false,
        Stats = { "Players", "Session", "FPS", "Ping" },
    },
})

-- Tab 1: ESP
local ESPTab = Window:CreateTab({ Name = "ESP", Icon = "rbxassetid://10723346959" })
local MainESPBox = ESPTab:AddLeftGroupbox({ Name = "Player & Bot ESP (ใช้ได้ทุกเกม)", Icon = "rbxassetid://10723346959" })
local OptESPBox = ESPTab:AddRightGroupbox({ Name = "ตัวเลือกการแสดงผล", Icon = "rbxassetid://10723375250" })

MainESPBox:CreateToggle({
    Name = "เปิด ESP ผู้เล่น (Player ESP)",
    CurrentValue = true,
    Flag = "ESPEnabled",
    Callback = function(v)
        State.ESPEnabled = v
        if not v then clearAllESP() end
    end,
})
MainESPBox:CreateToggle({
    Name = "รวมบอท / NPC ด้วย (Include Bots / NPCs)",
    CurrentValue = true,
    Flag = "IncludeBots",
    Callback = function(v)
        State.IncludeBots = v
        pcall(refreshTargetCache)
    end,
})
MainESPBox:CreateToggle({
    Name = "ไฮไลท์ตัวละคร (Highlight Chams)",
    CurrentValue = true,
    Flag = "ESPHighlight",
    Callback = function(v) State.ESPHighlight = v end,
})
MainESPBox:CreateToggle({
    Name = "แสดงชื่อ + ระยะห่าง + เลือด (HP)",
    CurrentValue = true,
    Flag = "ESPInfo",
    Callback = function(v) State.ESPInfo = v end,
})
MainESPBox:CreateToggle({
    Name = "แสดงแถบเลือดใต้ชื่อ (Health Bar)",
    CurrentValue = true,
    Flag = "ESPShowHPBar",
    Callback = function(v) State.ESPShowHPBar = v end,
})
MainESPBox:CreateToggle({
    Name = "แสดงของ/อาวุธที่ถือในมือ",
    CurrentValue = true,
    Flag = "ESPShowTool",
    Callback = function(v) State.ESPShowTool = v end,
})

OptESPBox:CreateToggle({
    Name = "เปลี่ยนเป็นสีแดงเมื่อถืออาวุธ/ของ",
    CurrentValue = true,
    Flag = "ESPRedWhenArmed",
    Callback = function(v) State.ESPRedWhenArmed = v end,
})
OptESPBox:CreateToggle({
    Name = "ใช้สีตามทีม (Team Color)",
    CurrentValue = false,
    Flag = "ESPTeamColor",
    Callback = function(v) State.ESPTeamColor = v end,
})
OptESPBox:CreateToggle({
    Name = "ซ่อนคนทีมเดียวกัน (Ignore Teammates)",
    CurrentValue = false,
    Flag = "ESPIgnoreTeam",
    Callback = function(v) State.ESPIgnoreTeam = v end,
})
OptESPBox:CreateSlider({
    Name = "ระยะการมองเห็น ESP",
    Range = { 100, 3000 },
    Increment = 50,
    CurrentValue = 1000,
    Suffix = " m",
    Flag = "ESPMaxDist",
    Callback = function(v) State.ESPMaxDist = v end,
})
OptESPBox:CreateSlider({
    Name = "ความโปร่งแสง Highlight",
    Range = { 0.1, 0.95 },
    Increment = 0.05,
    CurrentValue = 0.65,
    Suffix = "",
    Flag = "ESPFillAlpha",
    Callback = function(v) State.ESPFillAlpha = v end,
})

-- Tab 2: Aim Lock + FOV
local AimTab = Window:CreateTab({ Name = "Aim Lock", Icon = "rbxassetid://10709769841" })
local AimMainBox = AimTab:AddLeftGroupbox({ Name = "ล็อคหัว / ล็อคตัว (Aim Lock)", Icon = "rbxassetid://10709769841" })
local AimFOVBox = AimTab:AddRightGroupbox({ Name = "วง FOV & ตั้งค่าการล็อค", Icon = "rbxassetid://10723375250" })

AimMainBox:CreateToggle({
    Name = "เปิดระบบล็อคเป้า (Aim Lock)",
    CurrentValue = false,
    Flag = "AimEnabled",
    Callback = function(v)
        State.AimEnabled = v
        if not v then
            lockedChar = nil
            fovCircle.Visible = false
        end
    end,
})
AimMainBox:CreateDropdown({
    Name = "ส่วนที่ล็อค (Target Part)",
    Options = { "หัว (Head)", "ตัว (Body)", "ใกล้เป้าสุด (Head / Body)" },
    CurrentOption = { "หัว (Head)" },
    MultipleOptions = false,
    AllowNone = false,
    Flag = "AimPart",
    Callback = function(opt)
        State.AimPart = type(opt) == "table" and opt[1] or opt
    end,
})
AimMainBox:CreateDropdown({
    Name = "วิธีเปิดล็อค (Lock Mode)",
    Options = {
        "กดค้างคลิกซ้าย / กดยิง (Hold LMB)",
        "กดคลิกซ้ายหรือขวา (LMB / RMB)",
        "กดค้างคลิกขวา (Hold RMB)",
        "ล็อคอัตโนมัติตลอด (Always On · มือถือ/PC)",
        "กดค้างปุ่ม E (Hold E)",
        "กดค้างปุ่ม Q (Hold Q)",
    },
    CurrentOption = { State.AimMode },
    MultipleOptions = false,
    AllowNone = false,
    Flag = "AimMode",
    Callback = function(opt)
        State.AimMode = type(opt) == "table" and opt[1] or opt
    end,
})
AimMainBox:CreateDropdown({
    Name = "โหมดหันกล้อง (Aim Method)",
    Options = {
        "อัตโนมัติ (Auto · Mouse + Camera)",
        "Mouse (mousemoverel · FPS PC)",
        "Camera (CFrame · มือถือ/ทั่วไป)",
    },
    CurrentOption = { "อัตโนมัติ (Auto · Mouse + Camera)" },
    MultipleOptions = false,
    AllowNone = false,
    Flag = "AimMethod",
    Callback = function(opt)
        State.AimMethod = type(opt) == "table" and opt[1] or opt
    end,
})
AimMainBox:CreateToggle({
    Name = "ไม่ล็อคคนทีมเดียวกัน (Team Check)",
    CurrentValue = true,
    Flag = "AimIgnoreTeam",
    Callback = function(v) State.AimIgnoreTeam = v end,
})
AimMainBox:CreateToggle({
    Name = "เช็กกำแพงไม่ให้ล็อคทะลุ (Wall Check)",
    CurrentValue = false,
    Flag = "AimWallCheck",
    Callback = function(v) State.AimWallCheck = v end,
})
AimMainBox:CreateToggle({
    Name = "ล็อคติดเป้าเดิมจนกว่าจะหลุด (Sticky Lock)",
    CurrentValue = true,
    Flag = "AimSticky",
    Callback = function(v) State.AimSticky = v end,
})

AimFOVBox:CreateToggle({
    Name = "แสดงวง FOV (Show FOV Circle)",
    CurrentValue = true,
    Flag = "AimShowFOV",
    Callback = function(v) State.AimShowFOV = v end,
})
AimFOVBox:CreateDropdown({
    Name = "ตำแหน่งวง FOV",
    Options = { "กลางจอ (Center)", "ตามเมาส์ (Mouse)" },
    CurrentOption = { "กลางจอ (Center)" },
    MultipleOptions = false,
    AllowNone = false,
    Flag = "AimFOVOrigin",
    Callback = function(opt)
        State.AimFOVOrigin = type(opt) == "table" and opt[1] or opt
    end,
})
AimFOVBox:CreateSlider({
    Name = "ขนาดวง FOV (Radius)",
    Range = { 30, 400 },
    Increment = 5,
    CurrentValue = 140,
    Suffix = " px",
    Flag = "AimFOVRadius",
    Callback = function(v) State.AimFOVRadius = v end,
})
AimFOVBox:CreateSlider({
    Name = "ความเร็ว/นุ่มนวลการล็อค (1.0 = เร็วสุด)",
    Range = { 0.05, 1.0 },
    Increment = 0.05,
    CurrentValue = 0.45,
    Suffix = "",
    Flag = "AimSmooth",
    Callback = function(v) State.AimSmooth = v end,
})
AimFOVBox:CreateSlider({
    Name = "เผื่อระยะวิ่ง (Prediction)",
    Range = { 0.00, 0.25 },
    Increment = 0.01,
    CurrentValue = 0.00,
    Suffix = " s",
    Flag = "AimPrediction",
    Callback = function(v) State.AimPrediction = v end,
})
AimFOVBox:CreateSlider({
    Name = "ระยะล็อคสูงสุด",
    Range = { 50, 1500 },
    Increment = 25,
    CurrentValue = 500,
    Suffix = " m",
    Flag = "AimMaxDist",
    Callback = function(v) State.AimMaxDist = v end,
})

-- Tab 3: Settings
local SettingsTab = Window:CreateTab({ Name = "Settings", Icon = "rbxassetid://10734950309" })
SettingsTab:CreateConfigManager({ Name = "Configs", Side = "Left" })
SettingsTab:CreateThemeManager({ Name = "Themes", Side = "Right" })
local SysBox = SettingsTab:AddRightGroupbox({ Name = "System", Icon = "rbxassetid://10734923549" })
SysBox:CreateToggle({
    Name = "Anti-AFK",
    CurrentValue = true,
    Flag = "AntiAFK",
    Callback = function(v) State.AntiAFK = v end,
})
SysBox:CreateButton({
    Name = "Unload Universal ESP & Aim",
    Callback = function()
        if type(genv._SupportS_UniversalESP_Cleanup) == "function" then
            genv._SupportS_UniversalESP_Cleanup()
        end
    end,
})

genv._SupportS_UniversalESP_Cleanup = function()
    if cleanedUp then return end
    cleanedUp = true
    State.ESPEnabled = false
    State.AimEnabled = false
    lockedChar = nil
    pcall(function() RunService:UnbindFromRenderStep(RENDER_BIND_NAME) end)
    clearAllESP()
    pcall(function() if espContainer then espContainer:Destroy() end end)
    for _, c in ipairs(connections) do pcall(function() c:Disconnect() end) end
    for _, t in ipairs(threads) do pcall(task.cancel, t) end
    if Library and type(Library.Destroy) == "function" then pcall(function() Library:Destroy() end) end
    genv._SupportS_UniversalESP_Cleanup = nil
end

notify("Support S || Universal v1.2", "โหลด Universal ESP + Aim Lock (รองรับบอท & FPS Camera) เรียบร้อย!", 3.5)
