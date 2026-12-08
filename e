--[[ Support S || BlockSpin Auto Jobs (v1.0)
     Supports all 3 main jobs: Janitor (ถูพื้น), Shelf Stocker (จัดของ), Steakhouse Cook (ย่างสเต็ก Perfect)
]]

local genv = (getgenv and getgenv()) or _G
if type(genv._SupportS_BlockSpin_Cleanup) == "function" then
    pcall(genv._SupportS_BlockSpin_Cleanup)
    task.wait(0.2)
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PathfindingService = game:GetService("PathfindingService")
local RunService = game:GetService("RunService")
local VirtualUser = game:GetService("VirtualUser")
local VIM = game:GetService("VirtualInputManager")

local LocalPlayer = Players.LocalPlayer
local Modules = ReplicatedStorage:WaitForChild("Modules")
local Net = require(Modules:WaitForChild("Core"):WaitForChild("Net"))
local Data = require(Modules:WaitForChild("Core"):WaitForChild("Data"))
local JobsFolder = Modules:WaitForChild("Game"):WaitForChild("Jobs")
local JobApplicationBeacon = require(JobsFolder:WaitForChild("JobApplicationBeacon"))
local JanitorMod = require(JobsFolder:WaitForChild("Janitor"))
local ShelfMod = require(JobsFolder:WaitForChild("ShelfStocking"))
local SteakMod = require(JobsFolder:WaitForChild("SteakhouseCook"))
local ProgressBar = require(Modules:WaitForChild("Game"):WaitForChild("UI"):WaitForChild("ProgressBar"))
local SprintMod = require(Modules:WaitForChild("Game"):WaitForChild("Sprint"))
local FishingRodMod = require(Modules:WaitForChild("Game"):WaitForChild("ItemTypes"):WaitForChild("FishingRod"))
local SliderMinigame = require(Modules:WaitForChild("Game"):WaitForChild("Minigames"):WaitForChild("SliderMinigame"))
local ItemUtils = require(Modules:WaitForChild("Game"):WaitForChild("Inventory"):WaitForChild("ItemUtils"))
local VehicleMod = require(Modules:WaitForChild("Game"):WaitForChild("VehicleSystem"):WaitForChild("Vehicle"))
local SkillsList = require(Modules:WaitForChild("Game"):WaitForChild("Skills"):WaitForChild("SkillsList"))
local XPFormula = require(Modules:WaitForChild("Game"):WaitForChild("Skills"):WaitForChild("XPFormula"))
local KeybindsMod = require(Modules:WaitForChild("Game"):WaitForChild("Keybinds"))

local connections, threads = {}, {}
local cleanedUp = false
local Library

local function trackConn(c) if c then table.insert(connections, c) end return c end
local function trackThread(fn) local t = task.spawn(fn) table.insert(threads, t) return t end

local JobMap = {
    ["ภารโรง / ถูพื้น (Janitor · $9–$18)"] = "janitor",
    ["จัดของขึ้นชั้น (Shelf Stocker · $15–$30)"] = "shelf_stocker",
    ["เชฟย่างสเต็ก (Steakhouse Cook · $15–$30)"] = "steakhouse_cook",
}
local JobList = {
    "ภารโรง / ถูพื้น (Janitor · $9–$18)",
    "จัดของขึ้นชั้น (Shelf Stocker · $15–$30)",
    "เชฟย่างสเต็ก (Steakhouse Cook · $15–$30)",
}

local RodTiers = {
    { minLvl = 1,  name = "FishingRodRegular",  cost = 100  },
    { minLvl = 20, name = "FishingRodPro",      cost = 800  },
    { minLvl = 35, name = "FishingRodAdvanced", cost = 2300 },
    { minLvl = 60, name = "FishingRodUltimate", cost = 5000 },
}

local BaitTiers = {
    { minLvl = 1,  name = "WormtecRegular",   cost = 20  },
    { minLvl = 8,  name = "WormtecPro",       cost = 25  },
    { minLvl = 15, name = "WormtecUltimate",  cost = 30  },
    { minLvl = 25, name = "PrawntecRegular",  cost = 35  },
    { minLvl = 30, name = "PrawntecPro",      cost = 40  },
    { minLvl = 45, name = "PrawntecUltimate", cost = 45  },
    { minLvl = 75, name = "Squidtec",         cost = 100 },
}

local AUTO_BEST_BAIT = "อัตโนมัติตามเลเวล (ดีสุดที่ปลดล็อค)"
local BaitMap = {
    ["WormtecRegular ($20 · Lv.1)"]    = "WormtecRegular",
    ["WormtecPro ($25 · Lv.8)"]        = "WormtecPro",
    ["WormtecUltimate ($30 · Lv.15)"]  = "WormtecUltimate",
    ["PrawntecRegular ($35 · Lv.25)"]  = "PrawntecRegular",
    ["PrawntecPro ($40 · Lv.30)"]      = "PrawntecPro",
    ["PrawntecUltimate ($45 · Lv.45)"] = "PrawntecUltimate",
    ["Squidtec ($100 · Lv.75)"]        = "Squidtec",
}
local BaitList = {
    AUTO_BEST_BAIT,
    "WormtecRegular ($20 · Lv.1)",
    "WormtecPro ($25 · Lv.8)",
    "WormtecUltimate ($30 · Lv.15)",
    "PrawntecRegular ($35 · Lv.25)",
    "PrawntecPro ($40 · Lv.30)",
    "PrawntecUltimate ($45 · Lv.45)",
    "Squidtec ($100 · Lv.75)",
}

local FishZonesByLevel = {
    {
        id = "LilPond",
        minLvl = 1,
        label = "Lil' Pond (บ่อเล็ก · Lv.1+)",
        stand    = Vector3.new(148, 256, -755),
        water    = Vector3.new(203, 249, -836),
        hoverPos = Vector3.new(152, 241, -762), -- Underground safe spot under bank!
        park     = Vector3.new(148, 239, -745),
    },
    {
        id = "LakeOLoot",
        minLvl = 10,
        label = "Lake O' Loot (ทะเลสาบ · Lv.10+)",
        stand    = Vector3.new(578, 256, -760),
        water    = Vector3.new(660, 249, -860),
        hoverPos = Vector3.new(585, 241, -770), -- Underground safe spot under bank!
        park     = Vector3.new(578, 239, -750),
    },
    {
        id = "BigCatchPier",
        minLvl = 40,
        label = "Big Catch Pier (สะพานปลา · Lv.40+)",
        stand    = Vector3.new(-232, 255, 675),
        water    = Vector3.new(-232, 246, 848),
        hoverPos = Vector3.new(-232, 260, 848), -- Exact user spot, floating ~14 studs above water!
        park     = Vector3.new(-232, 239, 848),
    },
    {
        id = "GoFishDocks",
        minLvl = 70,
        label = "Go Fish Docks (ท่าเรือ · Lv.70+)",
        stand    = Vector3.new(182, 253, 704),
        water    = Vector3.new(182, 245, 728),
        hoverPos = Vector3.new(182, 241, 696), -- Underground safe spot under dock!
        park     = Vector3.new(182, 239, 685),
    },
}

local AUTO_LEVEL_SPOT = "อัตโนมัติตามเลเวล (Lv.1 → 10 → 40 → 70)"
local FishSpotList = {
    AUTO_LEVEL_SPOT,
    FishZonesByLevel[1].label,
    FishZonesByLevel[2].label,
    FishZonesByLevel[3].label,
    FishZonesByLevel[4].label,
}
local FishSpots = {}
for _, z in ipairs(FishZonesByLevel) do
    FishSpots[z.label] = z
end

local State = {
    SelectedJob = JobList[2],
    AutoWork = false,
    AutoApply = true,
    MoveMode = "Run (วิ่งหลบเรียลไทม์)",   -- "Run (วิ่งหลบเรียลไทม์)" or "TP (วาร์ป)"
    AutoPerfectSteak = true,
    ShowPathLine = true,
    HighlightDoors = true,
    ShowRays = false,
    AutoRespawn = true,
    AntiAFK = true,

    -- Auto Fishing
    AutoFish = false,
    FishSpot = FishSpotList[1],
    AutoBuyBait = true,
    AutoUpgradeGear = true,
    SelectedBait = BaitList[1],
    BaitBuyAmount = 10,
    AutoSellFish = true,
    SellFishAt = 10,
    UseVehicle = true,
    AutoSpinCar = true,
    DriveMode = "ใต้ดิน (มุดดินตรงๆ · Underground)",
    FloatVehicleFish = true,
    VehicleGlideSpeed = 38,

    -- Auto ATM Deposit
    AutoATM = false,
    ATMThreshold = 500,
    ATMKeepHand = 0,

    -- Player ESP
    ESPEnabled = false,
    ESPHighlight = true,
    ESPInfo = true,
    ESPShowTool = true,
    ESPMaxDist = 600,

    Status = "Idle",
    Completed = 0,
    FishStatus = "Idle",
    FishCaught = 0,
}

local function notify(title, content, duration)
    if Library and type(Library.Notify) == "function" then
        pcall(function() Library:Notify({ Title = tostring(title), Content = tostring(content), Duration = duration or 3 }) end)
    end
end

local function getChar()
    local c = LocalPlayer.Character
    return c, c and c:FindFirstChild("HumanoidRootPart"), c and c:FindFirstChildOfClass("Humanoid")
end

local function distXZ(a, b)
    return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function getPos(inst)
    if not inst then return nil end
    if inst:IsA("BasePart") then return inst.Position end
    if inst:IsA("Attachment") then return inst.WorldPosition end
    if inst:IsA("Model") then return inst:GetPivot().Position end
    return nil
end

local function triggerPrompt(prompt)
    if not (prompt and prompt:IsA("ProximityPrompt")) then return false end
    local hold = 0
    pcall(function()
        prompt.RequiresLineOfSight = false
        prompt.Enabled = true
        hold = tonumber(prompt.HoldDuration) or 0
    end)
    if type(fireproximityprompt) == "function" then
        pcall(fireproximityprompt, prompt)
    end
    -- Hold E long enough to satisfy prompt.HoldDuration (e.g. DrivePrompt is 0.15s)
    pcall(function()
        VIM:SendKeyEvent(true, Enum.KeyCode.E, false, game)
        task.wait(math.max(0.12, hold + 0.18))
        VIM:SendKeyEvent(false, Enum.KeyCode.E, false, game)
    end)
    return true
end

local function setSprint(on)
    pcall(function()
        if on then
            if SprintMod.sprint_bar and SprintMod.sprint_bar.set then
                SprintMod.sprint_bar.set(1)
            end
            if SprintMod.sprinting and SprintMod.sprinting.set then
                SprintMod.sprinting.set(true)
            end
        else
            if SprintMod.sprinting and SprintMod.sprinting.set then
                SprintMod.sprinting.set(false)
            end
        end
    end)
    pcall(function() VIM:SendKeyEvent(on, Enum.KeyCode.LeftShift, false, game) end)
end

local function keepSprinting()
    pcall(function()
        if SprintMod.sprint_bar and SprintMod.sprint_bar.set then
            if (SprintMod.sprint_bar.get() or 1) < 0.9 then
                SprintMod.sprint_bar.set(1)
            end
        end
        if SprintMod.sprinting and SprintMod.sprinting.set and not SprintMod.sprinting.get() then
            SprintMod.sprinting.set(true)
        end
    end)
end

local debugFolder = Instance.new("Folder")
debugFolder.Name = "_SupportS_BS_Rays"
debugFolder.Parent = workspace

local pathLineFolder = Instance.new("Folder")
pathLineFolder.Name = "_SupportS_BS_PathLine"
pathLineFolder.Parent = workspace

local doorHighlights = {}

local function clearDebugRays()
    for _, ch in ipairs(debugFolder:GetChildren()) do ch:Destroy() end
end

local function clearPathLine()
    for _, ch in ipairs(pathLineFolder:GetChildren()) do ch:Destroy() end
end

local function clearDoorHighlights()
    for _, h in ipairs(doorHighlights) do
        pcall(function() h:Destroy() end)
    end
    table.clear(doorHighlights)
end

local function drawBeam(parent, a, b, color, thickness, transp)
    local dist = (b - a).Magnitude
    if dist < 0.25 then return end
    local p = Instance.new("Part")
    p.Anchored = true
    p.CanCollide = false
    p.CanQuery = false
    p.CanTouch = false
    p.Material = Enum.Material.Neon
    p.Color = color
    p.Transparency = transp or 0.15
    p.Size = Vector3.new(thickness or 0.22, thickness or 0.22, dist)
    p.CFrame = CFrame.lookAt(a, b) * CFrame.new(0, 0, -dist * 0.5)
    p.Parent = parent
end

local function drawRayPart(a, b, color)
    drawBeam(debugFolder, a, b, color, 0.14, 0.4)
end

local function updatePathLineVisual(waypoints, curIdx, curPos)
    clearPathLine()
    if not (State.ShowPathLine and waypoints and #waypoints >= 2) then return end
    local yOff = Vector3.new(0, 0.35, 0)
    local blueCol = Color3.fromRGB(35, 115, 255)
    local whiteCol = Color3.fromRGB(245, 250, 255)
    -- Passed segments (Blue)
    for i = 1, math.min(curIdx - 1, #waypoints - 1) do
        drawBeam(pathLineFolder, waypoints[i].Position + yOff, waypoints[i + 1].Position + yOff, blueCol, 0.24, 0.1)
    end
    -- Current position to current waypoint (White)
    if waypoints[curIdx] and curPos then
        local footPos = Vector3.new(curPos.X, waypoints[curIdx].Position.Y, curPos.Z) + yOff
        drawBeam(pathLineFolder, footPos, waypoints[curIdx].Position + yOff, whiteCol, 0.24, 0.08)
    end
    -- Remaining segments (White)
    for i = curIdx, #waypoints - 1 do
        drawBeam(pathLineFolder, waypoints[i].Position + yOff, waypoints[i + 1].Position + yOff, whiteCol, 0.24, 0.08)
    end
end

local function markDoorModelPassable(doorModel)
    if not (doorModel and doorModel:IsA("Model")) then return end
    for _, p in ipairs(doorModel:GetDescendants()) do
        if p:IsA("BasePart") and p.CanCollide and not p:FindFirstChild("_SupportS_PassDoor") then
            local m = Instance.new("PathfindingModifier")
            m.Name = "_SupportS_PassDoor"
            m.PassThrough = true
            m.Parent = p
        end
    end
end

--// Mark ALL collidable parts inside DoorSystem (including BulletBlocker, DoorBase, DoorVeneer) passable for PathfindingService
local function markPassableDoors()
    local map = workspace:FindFirstChild("Map")
    if not map then return end
    for _, d in ipairs(map:GetDescendants()) do
        if d.Name == "DoorSystem" and d:IsA("Model") then
            markDoorModelPassable(d)
        end
    end
end

-- Auto-mark newly streamed-in DoorSystem models (e.g. Dealership / other tiles under StreamingEnabled!)
pcall(function()
    local map = workspace:FindFirstChild("Map")
    if map then
        trackConn(map.DescendantAdded:Connect(function(d)
            if cleanedUp then return end
            if d.Name == "DoorSystem" and d:IsA("Model") then
                task.defer(function()
                    task.wait(0.2)
                    pcall(markDoorModelPassable, d)
                end)
            elseif d:IsA("BasePart") and d.CanCollide and d.Parent and d.Parent.Name == "DoorSystem" then
                if not d:FindFirstChild("_SupportS_PassDoor") then
                    local m = Instance.new("PathfindingModifier")
                    m.Name = "_SupportS_PassDoor"
                    m.PassThrough = true
                    m.Parent = d
                end
            end
        end))
    end
end)

local function refreshDoorHighlights()
    clearDoorHighlights()
    if not State.HighlightDoors then return end
    local map = workspace:FindFirstChild("Map")
    if not map then return end
    for _, d in ipairs(map:GetDescendants()) do
        if d.Name == "DoorSystem" and d:IsA("Model") then
            local full = d:GetFullName()
            if full:find("Quick11") or full:find("BurgerPlace") or full:find("SteakHouse") or full:find("HardwareStore") or full:find("Prestige") or full:find("Dealer") then
                local h = Instance.new("Highlight")
                h.Name = "_SupportS_DoorHL"
                h.Adornee = d
                h.FillColor = Color3.fromRGB(45, 135, 255)
                h.FillTransparency = 0.6
                h.OutlineColor = Color3.fromRGB(140, 210, 255)
                h.OutlineTransparency = 0.05
                h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                h.Parent = d
                table.insert(doorHighlights, h)
            end
        end
    end
end
pcall(markPassableDoors)
pcall(refreshDoorHighlights)

--// Door-Aware Building Zones (exact Interior AABB wall bounds + exact Exterior Door center coordinates)
local ShopZones = {
    janitor = {
        minX = 100.5, maxX = 181.2, minZ = -315.0, maxZ = -246.2,
        outside = Vector3.new(106.2, 255, -238.0),
        door    = Vector3.new(106.2, 255, -245.8),
        inside  = Vector3.new(106.2, 255, -253.5),
    },
    shelf_stocker = {
        minX = 87.8, maxX = 170.8, minZ = 160.2, maxZ = 216.6,
        outside = Vector3.new(129.3, 255, 151.5),
        door    = Vector3.new(129.3, 255, 159.8),
        inside  = Vector3.new(129.3, 255, 167.5),
    },
    steakhouse_cook = {
        minX = -287.8, maxX = -229.8, minZ = 328.4, maxZ = 415.6,
        outside = Vector3.new(-274.9, 255, 424.0),
        door    = Vector3.new(-274.9, 255, 416.0),
        inside  = Vector3.new(-274.9, 255, 407.5),
    },
    hardware_store = {
        minX = -156.5, maxX = -99.2, minZ = 109.5, maxZ = 205.5,
        outside = Vector3.new(-90.5, 255, 181.6),
        door    = Vector3.new(-98.8, 255, 181.6),
        inside  = Vector3.new(-106.5, 255, 181.6),
    },
    bike_shop = {
        minX = 231.5, maxX = 276.4, minZ = -313.2, maxZ = -235.3,
        outside = Vector3.new(255.0, 255, -228.0),
        door    = Vector3.new(255.0, 255, -235.0),
        inside  = Vector3.new(255.0, 255, -242.0),
    },
    dealership = {
        minX = 79.5, maxX = 165.2, minZ = 472.6, maxZ = 568.0,
        outside = Vector3.new(118.5, 255, 462.0),
        door    = Vector3.new(118.5, 255, 472.2),
        inside  = Vector3.new(118.5, 255, 483.0),
    },
}

local function detectShopZone(pos)
    if pos.Y < 245 or pos.Y > 272 then
        return nil, nil
    end
    for id, z in pairs(ShopZones) do
        if pos.X >= z.minX and pos.X <= z.maxX and pos.Z >= z.minZ and pos.Z <= z.maxZ then
            return id, z
        end
    end
    return nil, nil
end

local function buildDoorRoute(curPos, targetPos)
    local startId, startZ = detectShopZone(curPos)
    local endId, endZ = detectShopZone(targetPos)
    if startId == endId then
        return { { pos = targetPos, stop = nil, direct = (startId == "dealership") } }
    end

    local stages = {}
    -- 1. Exit current building cleanly through its front door center
    if startZ then
        if distXZ(curPos, startZ.door) > 6.5 then
            table.insert(stages, { pos = startZ.inside, stop = 3.8, direct = (startId == "dealership") })
        end
        table.insert(stages, { pos = startZ.door, stop = 3.0, direct = true })
        table.insert(stages, { pos = startZ.outside, stop = 4.0, direct = true })
    end

    -- 2. Approach target building's front door along streets, then push cleanly inside
    if endZ then
        if distXZ(curPos, endZ.door) > 6.5 then
            table.insert(stages, { pos = endZ.outside, stop = 4.0 })
        end
        table.insert(stages, { pos = endZ.door, stop = 3.0, direct = true })
        table.insert(stages, { pos = endZ.inside, stop = 4.0, direct = true })
    end

    table.insert(stages, { pos = targetPos, stop = nil, direct = (endId == "dealership") })
    return stages
end

--// Real-Time + Dynamic 9-Ray Context Steering (RespectCanCollide = true so walls/fridges are NEVER missed)
local RAY_ANGLES = { -80, -60, -40, -20, 0, 20, 40, 60, 80 }

local function dynamicFootScan(char, hrp, toTarget, distToTarget)
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = { char, debugFolder }
    params.RespectCanCollide = true
    params.IgnoreWater = true

    local lookDist = math.clamp(distToTarget, 5, 14)
    local originLow = hrp.Position + Vector3.new(0, -1.0, 0)
    local originMid = hrp.Position + Vector3.new(0, 1.0, 0)

    local clearances, dirs, hitPts = {}, {}, {}
    local minFront = lookDist

    for i, deg in ipairs(RAY_ANGLES) do
        local dir = (CFrame.Angles(0, -math.rad(deg), 0) * toTarget).Unit
        dirs[i] = dir

        local r1 = workspace:Raycast(originLow, dir * lookDist, params)
        local r2 = workspace:Raycast(originMid, dir * lookDist, params)
        local d1 = r1 and r1.Distance or lookDist
        local d2 = r2 and r2.Distance or lookDist
        local d = math.min(d1, d2)

        clearances[i] = d / lookDist
        hitPts[i] = originMid + dir * d
        if math.abs(deg) <= 20 and d < minFront then
            minFront = d
        end
    end

    local bestIdx, bestScore = 5, -1e9
    for i, deg in ipairs(RAY_ANGLES) do
        local c = clearances[i]
        local cL = clearances[math.max(1, i - 1)]
        local cR = clearances[math.min(#RAY_ANGLES, i + 1)]
        local safeClear = c * 0.65 + math.min(cL, cR) * 0.35
        local interest = dirs[i]:Dot(toTarget)
        local penalty = (c < 0.35) and -2.8 or ((c < 0.7) and -0.9 * (1 - c) or 0)
        local score = interest * 1.2 + safeClear * 1.45 + penalty
        if score > bestScore then
            bestScore = score
            bestIdx = i
        end
    end

    if State.ShowRays then
        clearDebugRays()
        for i = 1, #RAY_ANGLES do
            local col = (i == bestIdx) and Color3.fromRGB(80, 255, 140)
                or (clearances[i] < 0.55 and Color3.fromRGB(255, 90, 90) or Color3.fromRGB(110, 190, 255))
            drawRayPart(originMid, hitPts[i], col)
        end
    elseif #debugFolder:GetChildren() > 0 then
        clearDebugRays()
    end

    return dirs[bestIdx], minFront, clearances[bestIdx]
end

local CHUNK_ANGLES = { 0, 25, -25, 55, -55, 90, -90, 130, -130, 180 }

local function computeSmartPath(curPos, targetPos)
    local d = distXZ(curPos, targetPos)
    local function tryPath(dst)
        local path = PathfindingService:CreatePath({
            AgentRadius = 1.0,
            AgentHeight = 4.5,
            AgentCanJump = true,
            WaypointSpacing = 6,
        })
        local okP = pcall(function() path:ComputeAsync(curPos, dst) end)
        if okP and path.Status == Enum.PathStatus.Success then
            local wps = path:GetWaypoints()
            if #wps >= 2 then
                -- Reject bogus roof-level paths (e.g. PrestigeCarDealer ceiling Y=278 while player is indoors at Y=254!)
                local allowHeight = math.max(10, math.abs(targetPos.Y - curPos.Y) + 6)
                local validY = true
                for _, wp in ipairs(wps) do
                    if math.abs(wp.Position.Y - curPos.Y) > allowHeight then
                        validY = false
                        break
                    end
                end
                if validY then
                    return wps
                end
            end
        end
        return nil
    end

    -- 1. Direct path first (works up to 500+ studs when streets are streamed!)
    local direct = tryPath(targetPos)
    if direct then return direct end

    -- 2. Chunked pathfinding fallback (if target chunk isn't streamed yet)
    local toTarget = Vector3.new(targetPos.X - curPos.X, 0, targetPos.Z - curPos.Z)
    if toTarget.Magnitude < 0.1 then return nil end
    toTarget = toTarget.Unit

    for _, stepDist in ipairs({ math.min(d, 85), math.min(d, 45) }) do
        if stepDist >= 12 then
            for _, deg in ipairs(CHUNK_ANGLES) do
                local dir = (CFrame.Angles(0, -math.rad(deg), 0) * toTarget).Unit
                local candidate = Vector3.new(curPos.X + dir.X * stepDist, curPos.Y, curPos.Z + dir.Z * stepDist)
                local wps = tryPath(candidate)
                if wps then
                    return wps
                end
            end
        end
    end

    return nil
end

local function moveToStage(targetPos, stopDist, checkCancel, deadline, isDirectDoor)
    local c, hrp, hum = getChar()
    if not (c and hrp and hum) or hum.Health <= 0 then return false end
    local r = stopDist or 4.5

    local stuckT = os.clock()
    local stuckSide = 1
    local lastPos = hrp.Position
    local lastPathT = 0
    local lastDrawT = 0
    local lastHopT = 0
    local waypoints, wpIdx = nil, 1

    while not cleanedUp and os.clock() < deadline do
        if checkCancel and checkCancel() then
            clearDebugRays()
            clearPathLine()
            hum:MoveTo(hrp.Position)
            return false
        end
        c, hrp, hum = getChar()
        if not (c and hrp and hum) or hum.Health <= 0 then
            clearDebugRays()
            clearPathLine()
            return false
        end

        local curPos = hrp.Position
        local d = distXZ(curPos, targetPos)
        if d <= r then
            clearDebugRays()
            clearPathLine()
            return true
        end

        keepSprinting()

        -- Direct push-door / showroom mode: walk straight without PathfindingService routing onto roofs!
        if isDirectDoor then
            local nowD = os.clock()
            if (curPos - lastPos).Magnitude > 1.2 then
                lastPos = curPos
                stuckT = nowD
            end
            if nowD - stuckT > 1.2 then
                local toT = Vector3.new(targetPos.X - curPos.X, 0, targetPos.Z - curPos.Z)
                if toT.Magnitude > 0.1 then toT = toT.Unit else toT = Vector3.new(0, 0, -1) end
                local side = Vector3.new(-toT.Z * stuckSide, 0, toT.X * stuckSide)
                stuckSide = -stuckSide
                hum:MoveTo(curPos + side * 4.5)
                task.wait(0.28)
                stuckT = os.clock()
                lastPos = hrp.Position
            else
                hum:MoveTo(targetPos)
                task.wait(0.06)
            end
            continue
        end

        local now = os.clock()
        -- Recompute path only when we don't have one, finished all waypoints, or every 5s
        if d > 6 and (not waypoints or wpIdx > #waypoints or now - lastPathT > 5.0) then
            lastPathT = now
            local newWps = computeSmartPath(curPos, targetPos)
            if newWps then
                waypoints = newWps
                wpIdx = 2
                updatePathLineVisual(waypoints, wpIdx, curPos)
                lastDrawT = now
            else
                waypoints = nil
                clearPathLine()
            end
        end

        local hasPath = false
        local wantJump = false
        local subGoal = targetPos
        if waypoints and waypoints[wpIdx] then
            local wp = waypoints[wpIdx]
            while wp and distXZ(curPos, wp.Position) < 3.4 and wpIdx < #waypoints do
                wpIdx += 1
                wp = waypoints[wpIdx]
            end
            if wp then
                subGoal = wp.Position
                hasPath = true
                if wp.Action == Enum.PathWaypointAction.Jump then
                    wantJump = true
                end
            end
        end

        if hasPath and now - lastDrawT > 0.18 then
            updatePathLineVisual(waypoints, wpIdx, curPos)
            lastDrawT = now
        end

        local subDist = distXZ(curPos, subGoal)
        local toGoal = Vector3.new(subGoal.X - curPos.X, 0, subGoal.Z - curPos.Z)
        if toGoal.Magnitude > 0.05 then toGoal = toGoal.Unit else toGoal = Vector3.new(0, 0, -1) end

        -- Real-time low fence detector (outdoors only, real low obstacles <= 5.5 studs tall, never walls/ATMs!)
        local isIndoorsNow = detectShopZone(curPos) ~= nil
        local isLowFence = false
        local highHit = nil
        if (not isIndoorsNow) and d > 7 then
            local fenceParams = RaycastParams.new()
            fenceParams.FilterType = Enum.RaycastFilterType.Exclude
            fenceParams.FilterDescendantsInstances = { c, debugFolder, pathLineFolder }
            fenceParams.RespectCanCollide = true
            local lowHit = workspace:Raycast(curPos + Vector3.new(0, -0.8, 0), toGoal * 3.6, fenceParams)
            highHit = workspace:Raycast(curPos + Vector3.new(0, 3.6, 0), toGoal * 4.2, fenceParams)
            if lowHit ~= nil and highHit == nil then
                local inst = lowHit.Instance
                local isATMOrWall = inst:FindFirstAncestor("ATMs") ~= nil or inst:FindFirstAncestor("ATM") ~= nil
                if (not isATMOrWall) and inst.Size.Y <= 5.5 then
                    isLowFence = true
                end
            end
        end

        local function hopOverFence()
            if os.clock() - lastHopT < 0.95 then return end
            lastHopT = os.clock()
            pcall(function()
                hum.Jump = true
                hum:ChangeState(Enum.HumanoidStateType.Jumping)
                hrp.AssemblyLinearVelocity = Vector3.new(toGoal.X * 22, 46, toGoal.Z * 22)
                hum:MoveTo(curPos + toGoal * 8)
            end)
        end

        if (wantJump or isLowFence) and hum.FloorMaterial ~= Enum.Material.Air then
            hopOverFence()
        end

        local bestDir, minFront, bestClear = toGoal, 14, 1
        if not hasPath or State.ShowRays then
            bestDir, minFront, bestClear = dynamicFootScan(c, hrp, toGoal, math.max(subDist, 6))
        end

        if (curPos - lastPos).Magnitude > 1.5 then
            lastPos = curPos
            stuckT = now
        end

        if now - stuckT > 1.1 then
            if (not isIndoorsNow) and isLowFence then
                -- Jump cleanly over an actual low fence
                hopOverFence()
                task.wait(0.32)
            else
                -- Solid wall / pillar / ATM -> recompute path & sidestep calmly (no kangaroo hopping!)
                waypoints = nil
                lastPathT = 0
                local side = Vector3.new(-toGoal.Z * stuckSide, 0, toGoal.X * stuckSide)
                stuckSide = -stuckSide
                hum:MoveTo(curPos + side * 4.5)
                task.wait(0.28)
            end
            stuckT = os.clock()
            lastPos = hrp.Position
        elseif hasPath then
            hum:MoveTo(subGoal)
        else
            if minFront < 1.8 and bestClear < 0.30 then
                if isLowFence then
                    hopOverFence()
                    task.wait(0.30)
                else
                    local side = Vector3.new(-toGoal.Z * stuckSide, 0, toGoal.X * stuckSide)
                    stuckSide = -stuckSide
                    hum:MoveTo(curPos + side * 5.0)
                    task.wait(0.28)
                end
            else
                local step = math.min(math.max(subDist, 4), 10)
                hum:MoveTo(curPos + bestDir * step)
            end
        end

        task.wait(0.06)
    end

    clearDebugRays()
    clearPathLine()
    return false
end

local function moveToPos(targetPos, stopDist, checkCancel, timeout)
    local c, hrp, hum = getChar()
    if not (c and hrp and hum) or hum.Health <= 0 then return false end
    local finalStop = stopDist or 4.5

    if State.MoveMode == "TP (วาร์ป)" then
        hrp.AssemblyLinearVelocity = Vector3.zero
        c:PivotTo(CFrame.new(targetPos + Vector3.new(0, 3, 0)))
        task.wait(0.25)
        return true
    end

    local stages = buildDoorRoute(hrp.Position, targetPos)
    local deadline = os.clock() + (timeout or 95)

    setSprint(true)
    local ok = true
    for i, st in ipairs(stages) do
        local stStop = st.stop or finalStop
        if not moveToStage(st.pos, stStop, checkCancel, deadline, st.direct) then
            ok = false
            break
        end
    end
    setSprint(false)
    clearDebugRays()
    clearPathLine()
    local _, curHrp, curHum = getChar()
    if curHum and curHrp then curHum:MoveTo(curHrp.Position) end
    return ok
end

local function findJobBeacon(jobId)
    for _, obj in pairs(JobApplicationBeacon.class and JobApplicationBeacon.class.objects or {}) do
        local ji = obj.states and obj.states.JobIndex and obj.states.JobIndex.get()
        if ji == jobId and obj.instance then
            return obj.instance, getPos(obj.instance)
        end
    end
    return nil, nil
end

local travelTo

local function ensureJob(jobId)
    if LocalPlayer:GetAttribute("Job") == jobId then return true end
    local beacon, pos = findJobBeacon(jobId)
    -- If the job shop is streamed out (e.g. far away at Prestige Car Dealership), walk back to the shop first so it streams in!
    if not (beacon and pos) then
        local z = ShopZones[jobId]
        if z then
            State.Status = "กำลังเดินกลับร้านงาน " .. tostring(jobId) .. "..."
            pcall(markPassableDoors)
            local okBack = moveToPos(z.inside, 8, function() return not State.AutoWork end, 145)
            if not okBack or not State.AutoWork then return false end
            task.wait(0.6)
            beacon, pos = findJobBeacon(jobId)
        end
    end
    if not (beacon and pos) then
        State.Status = "หาจุดสมัครงานไม่เจอ: " .. tostring(jobId)
        return false
    end

    if LocalPlayer:GetAttribute("Job") ~= nil and LocalPlayer:GetAttribute("Job") ~= "" then
        pcall(function() Net.send("leave_job") end)
        task.wait(0.5)
    end

    State.Status = "กำลังไปสมัครงาน " .. tostring(jobId) .. "..."
    pcall(markPassableDoors)
    -- Auto Work ALWAYS runs on foot (never summons/waits for vehicle; vehicle is for Auto Fishing only!)
    local okMove = moveToPos(pos, 6, function() return not State.AutoWork end, 145)
    if not okMove then return false end
    task.wait(0.3)
    pcall(function() Net.send("apply_for_job", beacon) end)
    local t0 = os.clock()
    while os.clock() - t0 < 4 do
        if LocalPlayer:GetAttribute("Job") == jobId then return true end
        task.wait(0.2)
    end
    return LocalPlayer:GetAttribute("Job") == jobId
end

--// JOB 1: Janitor (ภารโรง / ถูพื้น)
local function findMopTool()
    local c = LocalPlayer.Character
    for _, cont in ipairs({ c, LocalPlayer:FindFirstChild("Backpack") }) do
        if cont then
            for _, t in ipairs(cont:GetChildren()) do
                if t:IsA("Tool") and (t:HasTag("Mop") or t.Name:lower():find("mop")) then
                    return t
                end
            end
        end
    end
    return nil
end

local skippedPuddles = {}

local function canCleanPuddle(obj)
    if not (obj and obj.instance and obj.instance.Parent) then return false end
    if skippedPuddles[obj] and os.clock() < skippedPuddles[obj] then return false end
    -- Check AccessCheck module (e.g. "Reach Janitor Level 5 to clean this spill")
    local ac = obj.instance:FindFirstChild("AccessCheck")
    if ac and ac:IsA("ModuleScript") then
        local okA, canA = pcall(function() return require(ac).can_access(Data) end)
        if okA and canA == false then return false end
    end
    -- Check level attribute if present
    local reqLvl = tonumber(obj.instance:GetAttribute("RequiredLevel") or obj.instance:GetAttribute("Level"))
    if reqLvl and reqLvl > 1 then
        local okL, jLvl = pcall(function() return XPFormula.xp_to_level((Data.xp and Data.xp.janitor) or 0) end)
        if okL and tonumber(jLvl) and tonumber(jLvl) < reqLvl then
            return false
        end
    end
    return true
end

local function doJanitorStep()
    local c, hrp, hum = getChar()
    if not (c and hrp and hum) then return end

    local mop = findMopTool()
    if mop and mop.Parent ~= c then
        hum:EquipTool(mop)
        task.wait(0.25)
    end

    -- Find nearest unmopped & unlocked puddle
    local bestObj, bestPos, bestD = nil, nil, math.huge
    for _, obj in pairs(JanitorMod.class and JanitorMod.class.objects or {}) do
        local mopped = obj.states and obj.states.mopped and obj.states.mopped.get()
        if mopped == false and canCleanPuddle(obj) then
            local p = getPos(obj.instance)
            if p then
                local d = distXZ(hrp.Position, p)
                if d < bestD then
                    bestD = d
                    bestObj = obj
                    bestPos = p
                end
            end
        end
    end

    if not (bestObj and bestPos) then
        if detectShopZone(hrp.Position) ~= "janitor" and ShopZones.janitor then
            State.Status = "กำลังเดินกลับร้าน BurgerPlace..."
            moveToPos(ShopZones.janitor.inside, 8, function() return not State.AutoWork end, 145)
            return
        end
        State.Status = "รอแอ่งน้ำที่ถูได้เกิดใหม่..."
        task.wait(1.5)
        return
    end

    State.Status = string.format("เดินไปถูพื้น (%.0fm)", bestD)
    local arrived = moveToPos(bestPos, 1.0, function() return not State.AutoWork end, 60)
    if not arrived or not State.AutoWork then return end

    -- Stop completely on top of puddle center
    c, hrp, hum = getChar()
    if hrp and hum then
        hum:MoveTo(hrp.Position)
    end

    -- Wait up to 2.2s for mopping progress bar to start (stand still on center)
    State.Status = "เริ่มถูพื้น..."
    local tStart = os.clock()
    local started = false
    while not cleanedUp and State.AutoWork and os.clock() - tStart < 2.2 do
        local curMop = findMopTool()
        if curMop and curMop.Parent ~= LocalPlayer.Character then
            hum:EquipTool(curMop)
        end
        local okEn, isEn = pcall(function() return ProgressBar.bar_enabled.get() end)
        if okEn and isEn then
            started = true
            break
        end
        if hrp and distXZ(hrp.Position, bestPos) > 0.6 then
            hum:MoveTo(bestPos)
        end
        task.wait(0.12)
    end

    if not started then
        -- Likely a level-locked spill (e.g. Janitor Lv.5+) -> blacklist for 35s and move to next puddle!
        skippedPuddles[bestObj] = os.clock() + 35
        return
    end

    -- Stay completely still until server finishes mopping (ProgressBar closes!)
    State.Status = "กำลังถูพื้น (รอจนเสร็จ)..."
    if hrp and hum then hum:MoveTo(hrp.Position) end
    local tFin = os.clock()
    while not cleanedUp and State.AutoWork and os.clock() - tFin < 12 do
        local okEn, isEn = pcall(function() return ProgressBar.bar_enabled.get() end)
        if not (okEn and isEn) then
            State.Completed += 1
            State.Status = string.format("ถูพื้นเสร็จ! (รวม %d ครั้ง)", State.Completed)
            task.wait(0.35)
            return
        end
        task.wait(0.15)
    end
end

--// JOB 2: Shelf Stocker (จัดของขึ้นชั้น · Quick11)
local function findAssignedShelf()
    -- 1. Read exact assigned shelf `u2` from ShelfMod.initiate upvalues (never overwrites Net.hook!)
    if type(debug and debug.getupvalues) == "function" and type(ShelfMod.initiate) == "function" then
        local ok, ups = pcall(debug.getupvalues, ShelfMod.initiate)
        if ok and type(ups) == "table" then
            for _, v in pairs(ups) do
                if typeof(v) == "Instance" and v:IsA("BasePart") and v.Parent then
                    if ShelfMod.shelf_class and ShelfMod.shelf_class.objects and ShelfMod.shelf_class.objects[v] then
                        return v
                    end
                end
            end
        end
    end
    -- 2. Fallback: check shelf_class states
    for _, obj in pairs(ShelfMod.shelf_class and ShelfMod.shelf_class.objects or {}) do
        local assigned = obj.states and obj.states.player_assigned and obj.states.player_assigned.get()
        if (assigned == LocalPlayer or assigned == LocalPlayer.UserId or assigned == LocalPlayer.Name) and obj.instance and obj.instance.Parent then
            return obj.instance
        end
    end
    return nil
end

local function doShelfStockerStep()
    local c, hrp, hum = getChar()
    if not (c and hrp and hum) then return end

    -- 1. If not holding BoxTool, pick up a box from NormalBox (or any accessible box pile)
    local hasBox = c:FindFirstChild("BoxTool") ~= nil
    if not hasBox then
        local bpBox = LocalPlayer:FindFirstChild("Backpack") and LocalPlayer.Backpack:FindFirstChild("BoxTool")
        if bpBox then
            hum:EquipTool(bpBox)
            task.wait(0.25)
            hasBox = c:FindFirstChild("BoxTool") ~= nil
        end
    end

    if not hasBox then
        local bestBox, bestPos, bestD = nil, nil, math.huge
        for _, obj in pairs(ShelfMod.box_pickup_class and ShelfMod.box_pickup_class.objects or {}) do
            local inst = obj.instance
            if inst and inst.Parent and not inst:FindFirstChild("AccessCheck") then
                local p = getPos(inst)
                if p then
                    local d = distXZ(hrp.Position, p)
                    if d < bestD then
                        bestD = d
                        bestBox = inst
                        bestPos = p
                    end
                end
            end
        end
        if not (bestBox and bestPos) then
            if detectShopZone(hrp.Position) ~= "shelf_stocker" and ShopZones.shelf_stocker then
                State.Status = "กำลังเดินกลับร้าน Quick11..."
                moveToPos(ShopZones.shelf_stocker.inside, 8, function() return not State.AutoWork end, 145)
                return
            end
            State.Status = "หากล่องจัดของไม่เจอ..."
            task.wait(1.5)
            return
        end

        State.Status = "วิ่งไปหยิบกล่อง..."
        if not moveToPos(bestPos, 4.0, function() return not State.AutoWork end, 60) then return end

        local prompt = bestBox:FindFirstChildWhichIsA("ProximityPrompt", true)
        if prompt then
            State.Status = "กำลังหยิบกล่อง..."
            for _ = 1, 3 do
                if not State.AutoWork or cleanedUp then return end
                triggerPrompt(prompt)
                local t0 = os.clock()
                while not cleanedUp and State.AutoWork and os.clock() - t0 < 1.2 do
                    local curC = LocalPlayer.Character
                    local bp = LocalPlayer:FindFirstChild("Backpack")
                    if (curC and curC:FindFirstChild("BoxTool")) or (bp and bp:FindFirstChild("BoxTool")) then
                        return
                    end
                    task.wait(0.12)
                end
            end
        end
        task.wait(0.25)
        return
    end

    -- 2. Find assigned shelf
    local shelfPart = findAssignedShelf()
    if not (shelfPart and shelfPart.Parent) then
        State.Status = "รอชั้นวางที่กำหนด..."
        task.wait(0.8)
        return
    end

    local sPos = getPos(shelfPart)
    State.Status = "วิ่งไปจัดของขึ้นชั้น..."
    if not moveToPos(sPos, 1.8, function() return not State.AutoWork end, 35) then return end

    -- Stop on shelf & make sure Touched triggers stocking ProgressBar
    c, hrp, hum = getChar()
    if hrp and hum then hum:MoveTo(hrp.Position) end
    if hrp and type(firetouchinterest) == "function" then
        pcall(firetouchinterest, hrp, shelfPart, 0)
        task.wait(0.1)
    end

    -- Stand completely still in the shelf trigger until BoxTool is stocked (~5-12s)
    State.Status = "กำลังจัดของขึ้นชั้น (รอจนเสร็จ)..."
    local t0 = os.clock()
    while not cleanedUp and State.AutoWork and os.clock() - t0 < 16 do
        local curC = LocalPlayer.Character
        if not (curC and curC:FindFirstChild("BoxTool")) then
            State.Completed += 1
            State.Status = string.format("จัดของเสร็จ! (รวม %d ครั้ง)", State.Completed)
            task.wait(0.35)
            return
        end
        -- If ProgressBar hasn't started after 1.5s, nudge onto shelf center
        local okEn, isEn = pcall(function() return ProgressBar.bar_enabled.get() end)
        if not (okEn and isEn) and os.clock() - t0 > 1.2 then
            local _, curHrp, curHum = getChar()
            if curHrp and curHum then
                curHum:MoveTo(sPos)
                if type(firetouchinterest) == "function" then
                    pcall(firetouchinterest, curHrp, shelfPart, 0)
                end
            end
        end
        task.wait(0.2)
    end
end

--// JOB 3: Steakhouse Cook (เชฟย่างสเต็ก Perfect)
local function findCookableTool()
    local c = LocalPlayer.Character
    for _, cont in ipairs({ c, LocalPlayer:FindFirstChild("Backpack") }) do
        if cont then
            for _, t in ipairs(cont:GetChildren()) do
                if t:IsA("Tool") and t:GetAttribute("IsCookable") then
                    return t
                end
            end
        end
    end
    return nil
end

-- Auto Perfect Steak watcher (stops ProgressBar right inside Perfect zone!)
trackThread(function()
    while not cleanedUp do
        if State.AutoPerfectSteak and LocalPlayer:GetAttribute("Job") == "steakhouse_cook" then
            local okEn, isEn = pcall(function() return ProgressBar.bar_enabled.get() end)
            if okEn and isEn then
                local okSt, st = pcall(function() return ProgressBar.get_status_from_ui() end)
                if okSt and st == "Perfect" then
                    pcall(function() ProgressBar.bar_enabled.set(false) end)
                    State.Completed += 1
                    State.Status = string.format("ย่างสเต็ก Perfect! (รวม %d ชิ้น)", State.Completed)
                    task.wait(0.8)
                end
            end
        end
        task.wait(0.05)
    end
end)

local function doSteakCookStep()
    local c, hrp, hum = getChar()
    if not (c and hrp and hum) then return end

    -- Wait if currently grilling
    local okEn, isEn = pcall(function() return ProgressBar.bar_enabled.get() end)
    if okEn and isEn then
        State.Status = "กำลังย่างสเต็ก (รอโซน Perfect)..."
        task.wait(0.2)
        return
    end

    -- 1. If not holding raw steak, grab from SteakFridge
    local steak = findCookableTool()
    if not steak then
        local fridgeInst, fridgePos = nil, nil
        for _, obj in pairs(SteakMod.fridge_class and SteakMod.fridge_class.objects or {}) do
            if obj.instance and obj.instance.Parent then
                fridgeInst = obj.instance
                fridgePos = getPos(obj.instance)
                break
            end
        end
        if not (fridgeInst and fridgePos) then
            if detectShopZone(hrp.Position) ~= "steakhouse_cook" and ShopZones.steakhouse_cook then
                State.Status = "กำลังเดินกลับร้าน SteakHouse..."
                moveToPos(ShopZones.steakhouse_cook.inside, 8, function() return not State.AutoWork end, 145)
                return
            end
            State.Status = "หาตู้เย็นสเต็กไม่เจอ..."
            task.wait(1.5)
            return
        end

        State.Status = "เดินไปหยิบสเต็กจากตู้เย็น..."
        if not moveToPos(fridgePos, 5.5, function() return not State.AutoWork end, 60) then return end
        local prompt = fridgeInst:FindFirstChildWhichIsA("ProximityPrompt", true)
        if prompt then
            triggerPrompt(prompt)
            task.wait(0.7)
        end
        return
    end

    if steak.Parent ~= c then
        hum:EquipTool(steak)
        task.wait(0.25)
    end

    -- 2. Find a free grill
    local bestGrill, bestPos, bestD = nil, nil, math.huge
    for _, obj in pairs(SteakMod.grill_class and SteakMod.grill_class.objects or {}) do
        local uid = obj.states and obj.states.user_id_assigned and obj.states.user_id_assigned.get()
        if (uid == 0 or uid == LocalPlayer.UserId) and obj.instance and obj.instance.Parent then
            local p = getPos(obj.instance)
            if p then
                local d = distXZ(hrp.Position, p)
                if d < bestD then
                    bestD = d
                    bestGrill = obj.instance
                    bestPos = p
                end
            end
        end
    end

    if not (bestGrill and bestPos) then
        State.Status = "รอเตาย่างว่าง..."
        task.wait(1.0)
        return
    end

    State.Status = "เดินไปวางสเต็กบนเตาย่าง..."
    if not moveToPos(bestPos, 5.5, function() return not State.AutoWork end, 25) then return end
    local prompt = bestGrill:FindFirstChildWhichIsA("ProximityPrompt", true)
    if prompt then
        triggerPrompt(prompt)
        task.wait(0.8)
    end
end

--// Vehicle Auto-Drive (if player owns/sits in a car) + Smart Travel
local function releaseDriveKeys()
    for _, k in ipairs({ Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D }) do
        pcall(function() VIM:SendKeyEvent(false, k, false, game) end)
    end
end

local function setDriveKey(key, down)
    pcall(function() VIM:SendKeyEvent(down, key, false, game) end)
end

local getHandCash
local getBankCash

local function findOwnedVehicleItem()
    local best = nil
    for _, vType in ipairs({ "car", "bike" }) do
        pcall(function()
            ItemUtils.iterate_through_items_of_type(Data, vType, function(it)
                if not best and it and it.guid and it.location ~= "safe" then
                    best = it
                end
            end)
        end)
        if best then break end
    end
    return best
end

local function findMyVehicle(maxDist)
    local _, hrp, hum = getChar()
    if not (hrp and hum) then return nil, nil end
    if hum.SeatPart and hum.SeatPart:IsA("VehicleSeat") then
        return hum.SeatPart:FindFirstAncestorOfClass("Model"), hum.SeatPart
    end
    local limit = maxDist or 10000
    local bestVeh, bestSeat, bestD = nil, nil, limit
    for inst, _ in pairs(VehicleMod.class and VehicleMod.class.objects or {}) do
        if typeof(inst) == "Instance" and inst.Parent then
            local ownerUid = inst:GetAttribute("OwnerUserId")
            if ownerUid == LocalPlayer.UserId then
                local seat = inst:FindFirstChild("DriverSeat", true) or inst:FindFirstChildWhichIsA("VehicleSeat", true)
                if seat and seat:IsA("VehicleSeat") and not seat.Occupant then
                    local d = distXZ(hrp.Position, seat.Position)
                    if d < bestD then
                        bestD = d
                        bestVeh = inst
                        bestSeat = seat
                    end
                end
            end
        end
    end
    return bestVeh, bestSeat
end

local lastVehicleSummonT = 0
local lastVehicleRepairT = 0
local findNearestATM

local function getVehicleRepairCost(carItem)
    -- Never use WaitForChild at runtime (can yield infinitely)! Use safe estimate based on destroyed vs damaged.
    if carItem and carItem.destroyed == true then
        return 1200
    end
    return 600
end

local function autoRepairMyVehicle(checkCancel)
    local carItem = findOwnedVehicleItem()
    if not carItem then return false end
    if os.clock() - lastVehicleRepairT < 10 then return false end

    local hp = tonumber(carItem.health)
    local veh, _ = findMyVehicle(10000)
    if veh then
        local liveHp = tonumber(veh:GetAttribute("Health"))
        if liveHp and (not hp or liveHp < hp) then
            hp = liveHp
        end
    end

    if carItem.destroyed == true or (hp ~= nil and hp < 700) then
        local repairCost = getVehicleRepairCost(carItem)
        -- If hand cash isn't enough for repair, walk to nearest ATM and withdraw from bank first!
        if getHandCash() < repairCost then
            local shortfall = math.ceil(repairCost - getHandCash())
            if getBankCash() >= shortfall and findNearestATM then
                local _, hrp, hum = getChar()
                if hrp and hum then
                    if hum.SeatPart then
                        hum.Jump = true
                        task.wait(0.35)
                    end
                    local atmPos = findNearestATM(hrp.Position)
                    local wAmt = math.min(getBankCash(), shortfall + 200)
                    State.FishStatus = string.format("รถพัง/เงินมือไม่พอ → เดินไปเบิก ATM $%d มาซ่อมรถ...", wAmt)
                    State.Status = State.FishStatus
                    if moveToPos(atmPos, 5.5, checkCancel, 95) then
                        task.wait(0.4)
                        pcall(function() Net.get("transfer_funds", "bank", "hand", wAmt) end)
                        task.wait(0.55)
                    end
                end
            end
        end

        if getHandCash() < repairCost then
            State.FishStatus = string.format("เงินไม่พอซ่อมรถ (ต้องการ $%d)", repairCost)
            return false
        end

        lastVehicleRepairT = os.clock()
        State.FishStatus = string.format("กำลังซ่อมรถ %s ($%d)...", tostring(carItem.name), repairCost)
        pcall(function() Net.get("repair_vehicle", carItem.guid) end)
        task.wait(0.75)
        return true
    end
    return false
end

local function summonMyVehicle(checkCancel, destPos)
    local _, hrp, hum = getChar()
    if not (hrp and hum) then return nil, nil end
    if hum.SeatPart and hum.SeatPart:IsA("VehicleSeat") then
        autoRepairMyVehicle(checkCancel)
        return hum.SeatPart:FindFirstAncestorOfClass("Model"), hum.SeatPart
    end

    autoRepairMyVehicle(checkCancel)
    local carItem = findOwnedVehicleItem()

    -- Check if our vehicle already exists in the world on dry land
    local existingVeh, existingSeat = findMyVehicle(10000)
    if existingVeh and existingSeat then
        local dToCar = distXZ(hrp.Position, existingSeat.Position)
        local onDryLand = existingSeat.Position.Y >= 250.0
        if dToCar <= 85 and onDryLand then
            return existingVeh, existingSeat
        end
    end

    -- 3. Try summoning vehicle (if not on short script cooldown)
    if carItem and os.clock() - lastVehicleSummonT >= 5.0 then
        local _, curZone = detectShopZone(hrp.Position)
        if curZone then
            State.FishStatus = "เดินออกนอกร้านเพื่อเบิกรถ..."
            if not moveToPos(curZone.outside, 4.5, checkCancel, 25) then return nil, nil end
            task.wait(0.25)
        else
            -- Check if there is a roof overhead (e.g. respawned inside Hospital!) -> walk out nearest DoorSystem to open sky!
            local cNow, hrpNow = getChar()
            if cNow and hrpNow then
                local upP = RaycastParams.new()
                upP.FilterType = Enum.RaycastFilterType.Exclude
                upP.FilterDescendantsInstances = { cNow, debugFolder, pathLineFolder }
                upP.RespectCanCollide = true
                local roofHit = workspace:Raycast(hrpNow.Position + Vector3.new(0, 2.5, 0), Vector3.new(0, 45, 0), upP)
                if roofHit then
                    State.FishStatus = "อยู่ในอาคาร (มีหลังคา) → เดินออกประตูไปที่โล่งเพื่อเบิกรถ..."
                    pcall(markPassableDoors)
                    local bestDoorPos, bestD = nil, 75
                    local map = workspace:FindFirstChild("Map")
                    if map then
                        for _, d in ipairs(map:GetDescendants()) do
                            if d.Name == "DoorSystem" and d:IsA("Model") then
                                local dp = d:GetPivot().Position
                                local dist = distXZ(hrpNow.Position, dp)
                                if dist < bestD and math.abs(dp.Y - hrpNow.Position.Y) < 12 then
                                    bestD = dist
                                    bestDoorPos = dp
                                end
                            end
                        end
                    end
                    if bestDoorPos then
                        local outDir = Vector3.new(bestDoorPos.X - hrpNow.Position.X, 0, bestDoorPos.Z - hrpNow.Position.Z)
                        if outDir.Magnitude > 0.1 then
                            local outsidePt = bestDoorPos + outDir.Unit * 14
                            moveToPos(outsidePt, 5.0, checkCancel, 25)
                            task.wait(0.25)
                        end
                    end
                end
            end
        end

        lastVehicleSummonT = os.clock()
        State.FishStatus = "กำลังเบิกรถ (" .. tostring(carItem.name) .. ")..."
        local okSpawn, resSpawn = pcall(function() return Net.get("toggle_equip_item", carItem.guid) end)

        local t0 = os.clock()
        while not cleanedUp and os.clock() - t0 < 2.2 do
            if checkCancel and checkCancel() then return nil, nil end
            local veh, seat = findMyVehicle(85)
            if veh and seat and seat.Position.Y >= 250.0 then
                return veh, seat
            end
            task.wait(0.2)
        end
    end

    -- 4. Fallback if summon is on cooldown (e.g. 2:44): walk to where our vehicle is currently parked and ride it!
    existingVeh, existingSeat = findMyVehicle(10000)
    if existingVeh and existingSeat and existingSeat.Position.Y >= 250.0 then
        local dToCar = distXZ(hrp.Position, existingSeat.Position)
        local dToDest = destPos and distXZ(hrp.Position, destPos) or 9999
        -- Walk to our parked car if it's reasonably closer than running all the way on foot
        if dToCar < dToDest * 0.85 or dToCar <= 260 then
            State.FishStatus = string.format("เบิกรถติดคูลดาวน์ → เดินไปขึ้นรถที่จอดไว้ (%.0fm)...", dToCar)
            return existingVeh, existingSeat
        end
    end

    return nil, nil
end

local function getModelBaseParts(model)
    local parts = {}
    if not model then return parts end
    for _, p in ipairs(model:GetDescendants()) do
        if p:IsA("BasePart") then
            table.insert(parts, p)
        end
    end
    return parts
end

local function setPartsNoclip(parts, noclip, savedMap)
    for _, p in ipairs(parts) do
        if p and p.Parent then
            if noclip then
                if savedMap and savedMap[p] == nil then
                    savedMap[p] = p.CanCollide
                end
                p.CanCollide = false
            elseif savedMap and savedMap[p] ~= nil then
                p.CanCollide = savedMap[p]
            end
        end
    end
end

local function zeroModelVelocity(model)
    if not model then return end
    -- AssemblyLinearVelocity is assembly-wide in Roblox: zeroing PrimaryPart / VehicleSeat is O(1) with ZERO lag!
    local root = model.PrimaryPart or model:FindFirstChildWhichIsA("VehicleSeat", true) or model:FindFirstChildWhichIsA("BasePart", true)
    if root then
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
    end
end

local setUnderSafetyFloor
local hoverVehModel = nil
local hoverVehCF = nil
local getFishingLevel

local function driveVehicleTo(parkPos, checkCancel, timeout)
    -- Always release any previous hover lock so Heartbeat never fights movement!
    hoverVehModel = nil
    hoverVehCF = nil

    local c, hrp, hum = getChar()
    if not (c and hrp and hum) then return false end
    local seat = hum.SeatPart
    if not (seat and seat:IsA("VehicleSeat")) then return false end
    local veh = seat:FindFirstAncestorOfClass("Model")
    if not veh then return false end

    local savedCollide = {}
    local vehParts = getModelBaseParts(veh)
    local charParts = getModelBaseParts(c)
    setPartsNoclip(vehParts, true, savedCollide)
    setPartsNoclip(charParts, true, savedCollide)
    -- Stepped runs right BEFORE Roblox physics -> keeps true noclip through Sewer walls with ZERO lag (uses cached tables!)
    local noclipConn = RunService.Stepped:Connect(function()
        for _, p in ipairs(vehParts) do
            if p and p.Parent then p.CanCollide = false end
        end
        for _, p in ipairs(charParts) do
            if p and p.Parent then p.CanCollide = false end
        end
    end)

    local t0 = os.clock()
    local maxT = timeout or 120
    local groundOffset = 2.8
    local lastT = os.clock()
    local lastDrawT = 0
    local arrived = false

    -- Underground straight-line glide mode (true Stepped noclip -> glides straight through Sewers & walls with ZERO lag!)
    local underY = math.max(224, math.min(veh:GetPivot().Position.Y, parkPos.Y) - 24)
    local finalY = (parkPos.Y < 248) and math.max(224, parkPos.Y) or (parkPos.Y + groundOffset)
    setUnderSafetyFloor(nil)

    while not cleanedUp and os.clock() - t0 < maxT do
        if checkCancel and checkCancel() then break end
        c, hrp, hum = getChar()
        if not (c and hrp and hum) or hum.SeatPart ~= seat or not veh.Parent then break end

        local now = os.clock()
        local dt = math.clamp(now - lastT, 0.005, 0.04)
        lastT = now

        local curPos = veh:GetPivot().Position
        local flatDist = distXZ(curPos, parkPos)
        local spd = State.VehicleGlideSpeed or 38

        if State.ShowPathLine and now - lastDrawT > 0.4 then
            lastDrawT = now
            clearPathLine()
            drawBeam(pathLineFolder, curPos, Vector3.new(parkPos.X, underY, parkPos.Z), Color3.fromRGB(160, 110, 255), 0.24, 0.15)
        end

        if flatDist > 6 and curPos.Y > underY + 2 then
            -- Phase 1: Sink straight down underground
            local nextY = math.max(underY, curPos.Y - spd * dt)
            local nextP = Vector3.new(curPos.X, nextY, curPos.Z)
            local lookPt = Vector3.new(parkPos.X, nextY, parkPos.Z)
            if (lookPt - nextP).Magnitude > 1.5 then
                veh:PivotTo(CFrame.lookAt(nextP, lookPt))
            else
                veh:PivotTo(CFrame.new(nextP))
            end
        elseif flatDist > 6 then
            -- Phase 2: Glide straight underground directly under target
            local target3D = Vector3.new(parkPos.X, underY, parkPos.Z)
            local delta = target3D - curPos
            local step = math.min(delta.Magnitude, spd * dt)
            local nextP = curPos + delta.Unit * step
            local lookPt = Vector3.new(parkPos.X, nextP.Y, parkPos.Z)
            if (lookPt - nextP).Magnitude > 1.5 then
                veh:PivotTo(CFrame.lookAt(nextP, lookPt))
            else
                veh:PivotTo(CFrame.new(nextP))
            end
        else
            -- Phase 3: Rise smoothly up to destination level
            local landPos = Vector3.new(parkPos.X, finalY, parkPos.Z)
            local dy = landPos.Y - curPos.Y
            if math.abs(dy) <= 1.8 then
                veh:PivotTo(CFrame.new(landPos))
                zeroModelVelocity(veh)
                if finalY < 249 then
                    hoverVehModel = veh
                    hoverVehCF = CFrame.new(landPos)
                end
                arrived = true
                break
            else
                local stepY = math.sign(dy) * math.min(math.abs(dy), spd * dt)
                veh:PivotTo(CFrame.new(Vector3.new(parkPos.X, curPos.Y + stepY, parkPos.Z)))
            end
        end
        zeroModelVelocity(veh)
        RunService.Heartbeat:Wait()
    end

    if noclipConn then noclipConn:Disconnect() end
    clearPathLine()
    zeroModelVelocity(veh)
    setPartsNoclip(vehParts, false, savedCollide)
    setPartsNoclip(charParts, false, savedCollide)
    return arrived
end

local function mountVehicle(veh, seat, checkCancel)
    if not (veh and seat and veh.Parent) then return false end
    local _, hrp, hum = getChar()
    if not (hrp and hum) then return false end
    if hum.SeatPart == seat then return true end

    State.FishStatus = "วิ่งไปขึ้นรถ (" .. tostring(veh.Name) .. ")..."
    local reachedCar = moveToPos(seat.Position, 4.5, checkCancel, 65)
    if not reachedCar or (checkCancel and checkCancel()) then return false end

    local pr = veh:FindFirstChild("DrivePrompt", true) or seat:FindFirstChildWhichIsA("ProximityPrompt", true) or veh:FindFirstChildWhichIsA("ProximityPrompt", true)
    for attempt = 1, 5 do
        if checkCancel and checkCancel() then return false end
        local _, curHrp, curHum = getChar()
        if not (curHrp and curHum) then return false end
        if curHum.SeatPart then return true end

        if distXZ(curHrp.Position, seat.Position) > 6.5 then
            curHum:MoveTo(seat.Position)
            task.wait(0.3)
        end
        if pr then
            triggerPrompt(pr)
        end
        task.wait(0.35)
        _, _, curHum = getChar()
        if curHum and curHum.SeatPart then return true end
        if attempt >= 3 and seat and not seat.Occupant and curHum then
            pcall(function() seat:Sit(curHum) end)
            task.wait(0.25)
        end
    end
    local _, _, finalHum = getChar()
    return finalHum and finalHum.SeatPart ~= nil or false
end

travelTo = function(targetPos, parkPos, stopDist, checkCancel, timeout, keepInCar)
    local c, hrp, hum = getChar()
    if not (c and hrp and hum) or hum.Health <= 0 then return false end

    if State.MoveMode == "TP (วาร์ป)" then
        if not keepInCar and hum.SeatPart then
            hum.Jump = true
            task.wait(0.25)
        end
        hrp.AssemblyLinearVelocity = Vector3.zero
        c:PivotTo(CFrame.new(targetPos + Vector3.new(0, 3, 0)))
        task.wait(0.25)
        return true
    end

    -- Always summon & drive owned vehicle whenever UseVehicle is ON and destination > 40 studs (or keepInCar)
    if State.UseVehicle and (keepInCar or distXZ(hrp.Position, targetPos) > 40) then
        local destPark = parkPos or targetPos
        for driveTry = 1, 3 do
            if checkCancel and checkCancel() then return false end
            _, hrp, hum = getChar()
            if not (hrp and hum) or hum.Health <= 0 then return false end
            if not keepInCar and distXZ(hrp.Position, destPark) <= 22 then break end

            local veh, seat = summonMyVehicle(checkCancel, destPark)
            if not (veh and seat) then break end

            if hum.SeatPart ~= seat then
                if not mountVehicle(veh, seat, checkCancel) then break end
            end

            _, hrp, hum = getChar()
            if hum and hum.SeatPart and hum.SeatPart:IsA("VehicleSeat") then
                State.FishStatus = "กำลังขับรถไปจุดหมาย..."
                local okDrive = driveVehicleTo(destPark, checkCancel, timeout or 95)
                if okDrive then
                    if keepInCar then return true end
                    _, hrp, hum = getChar()
                    if hum and hum.SeatPart then
                        hum.Jump = true
                        task.wait(0.45)
                    end
                    break
                end
                -- If ejected mid-road while still far, loop will immediately re-mount & keep driving!
                task.wait(0.3)
            end
        end
        if keepInCar then
            _, _, hum = getChar()
            return hum and hum.SeatPart ~= nil
        end
    else
        if not keepInCar and hum.SeatPart then
            hum.Jump = true
            task.wait(0.4)
        end
    end

    -- If vehicle is owned & UseVehicle is ON, STAND COMPLETELY STILL waiting for vehicle cooldown instead of walking on foot!
    if State.UseVehicle and findOwnedVehicleItem() ~= nil and distXZ(hrp.Position, targetPos) > 40 then
        local destPark = parkPos or targetPos
        while not cleanedUp do
            if checkCancel and checkCancel() then return false end
            _, hrp, hum = getChar()
            if not (hrp and hum) or hum.Health <= 0 then return false end

            -- Stand completely still while waiting for vehicle cooldown to finish
            hum:MoveTo(hrp.Position)
            State.FishStatus = "รถติดคูลดาวน์ → ยืนนิ่งรอเบิกรถ..."

            local veh, seat = summonMyVehicle(checkCancel, destPark)
            if veh and seat and mountVehicle(veh, seat, checkCancel) then
                _, hrp, hum = getChar()
                if hum and hum.SeatPart and hum.SeatPart:IsA("VehicleSeat") then
                    State.FishStatus = "เบิกรถได้แล้ว → กำลังมุดดินไปจุดหมาย..."
                    local okDrive = driveVehicleTo(destPark, checkCancel, timeout or 120)
                    if okDrive then
                        if keepInCar then return true end
                        _, hrp, hum = getChar()
                        if hum and hum.SeatPart then
                            hum.Jump = true
                            task.wait(0.45)
                        end
                        return moveToPos(targetPos, stopDist, checkCancel, 45)
                    end
                end
            end
            task.wait(2.5)
        end
        return false
    end

    return moveToPos(targetPos, stopDist, checkCancel, timeout or 95)
end

--// AUTO FISHING SYSTEM (ตกปลา + ซื้อเหยื่อ + ขายปลา)
local HARDWARE_POS = Vector3.new(-136, 255, 154)
local HARDWARE_PARK = Vector3.new(-82, 255, 165)
local SELL_FISH_POS = Vector3.new(-252, 254, 380)
local SELL_FISH_PARK = Vector3.new(-274, 255, 430)

local function findFishingRodTool()
    local c = LocalPlayer.Character
    for _, cont in ipairs({ c, LocalPlayer:FindFirstChild("Backpack") }) do
        if cont then
            for _, t in ipairs(cont:GetChildren()) do
                if t:IsA("Tool") and (t:HasTag("FishingRod") or t.Name:lower():find("rod")) then
                    return t
                end
            end
        end
    end
    return nil
end

getHandCash = function()
    if type(Data.money) == "table" and tonumber(Data.money.hand) then
        return tonumber(Data.money.hand)
    end
    return tonumber(Data.money) or 0
end

getBankCash = function()
    if type(Data.money) == "table" and tonumber(Data.money.bank) then
        return tonumber(Data.money.bank)
    end
    return 0
end

local function getItemShopCost(itemName)
    for _, t in ipairs(RodTiers) do
        if t.name == itemName then return t.cost end
    end
    for _, t in ipairs(BaitTiers) do
        if t.name == itemName then return t.cost end
    end
    local ci = ReplicatedStorage:FindFirstChild("ConsumableItemsInfo")
    local s7 = ci and ci:FindFirstChild("Shop7")
    local it = s7 and s7:FindFirstChild(itemName)
    return (it and tonumber(it:GetAttribute("cost"))) or 0
end

local function getRodTierRank(rodName)
    for i, t in ipairs(RodTiers) do
        if t.name == rodName then return i end
    end
    return 0
end

local function findBestOwnedRodInData()
    local best, bestRank = nil, -1
    pcall(function()
        ItemUtils.iterate_through_items_of_type(Data, "rod", function(it)
            if it and it.guid and it.location ~= "safe" then
                local r = getRodTierRank(it.name)
                if r > bestRank then
                    bestRank = r
                    best = it
                end
            end
        end)
    end)
    return best, bestRank
end

local function findRodInData()
    local best = findBestOwnedRodInData()
    return best
end

local function getBaitTierRank(baitName)
    for i, t in ipairs(BaitTiers) do
        if t.name == baitName then return i end
    end
    return 0
end

local function findBaitInData()
    local best, bestRank = nil, -1
    pcall(function()
        ItemUtils.iterate_through_items_of_type(Data, "ammo", function(it)
            if it and it.guid and (tonumber(it.amount) or 0) > 0 and it.class and it.class.name and string.find(tostring(it.class.name), "fish_bait") then
                local r = getBaitTierRank(it.name)
                if r > bestRank then
                    bestRank = r
                    best = it
                end
            end
        end)
    end)
    return best
end

local function getBestUnlockedRodTier(myLvl)
    local best = RodTiers[1]
    for _, t in ipairs(RodTiers) do
        local unlocked = myLvl >= t.minLvl
        local okS, hasS = pcall(SkillsList.has_skill, Data, "fishing", t.name)
        if okS and hasS then unlocked = true end
        if unlocked then best = t end
    end
    return best
end

local function getBestUnlockedBaitTier(myLvl, qty)
    local totalCash = getHandCash() + getBankCash()
    local best = BaitTiers[1]
    for _, t in ipairs(BaitTiers) do
        local unlocked = myLvl >= t.minLvl
        local okS, hasS = pcall(SkillsList.has_skill, Data, "fishing", t.name)
        if okS and hasS then unlocked = true end
        if unlocked and (totalCash >= t.cost * (qty or 1) or t.minLvl == 1) then
            best = t
        end
    end
    return best
end

local function resolveBaitToBuy(qty)
    if State.SelectedBait ~= AUTO_BEST_BAIT and BaitMap[State.SelectedBait] then
        return BaitMap[State.SelectedBait]
    end
    local tier = getBestUnlockedBaitTier(getFishingLevel(), qty)
    return tier.name
end

local function getTotalBaitCount()
    local total = 0
    local rod = findFishingRodTool()
    if rod then
        local guid = rod:GetAttribute("ItemGUID")
        if guid then
            local ok, info = pcall(ItemUtils.get_item_info, Data, guid)
            if ok and info and tonumber(info.ammo_amount) then
                total += tonumber(info.ammo_amount)
            end
        end
    else
        local rd = findRodInData()
        if rd and tonumber(rd.ammo_amount) then
            total += tonumber(rd.ammo_amount)
        end
    end
    pcall(function()
        ItemUtils.iterate_through_items_of_type(Data, "ammo", function(item)
            if item and item.class and item.class.name and string.find(tostring(item.class.name), "fish_bait") then
                total += tonumber(item.amount) or 0
            end
        end)
    end)
    return total
end

local function getFishBagCount()
    local count = 0
    pcall(function()
        ItemUtils.iterate_through_items_of_type(Data, "fish", function(item)
            count += tonumber(item.amount) or 1
        end)
    end)
    return count
end

local function getRodObj(rodTool)
    if not rodTool then return nil end
    return FishingRodMod.class and FishingRodMod.class.objects and FishingRodMod.class.objects[rodTool] or nil
end

local UIS = game:GetService("UserInputService")
local function setMinigameKeyMode(on)
    -- Always keep native MouseButton1 so SliderMinigame responds 100% reliably on both PC & Mobile (Delta)
    pcall(function() KeybindsMod.set_action_keybind("minigame_click", Enum.UserInputType.MouseButton1) end)
end

local function fireMinigameKey()
    -- Click/tap empty bottom-left corner (12, vp.Y - 12): 100% reliable on PC & Delta, never hits center UI or F8!
    local cam = workspace.CurrentCamera
    local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
    local tx, ty = 12, math.max(12, math.floor(vp.Y) - 12)
    local isTouchOnly = UIS.TouchEnabled and not UIS.KeyboardEnabled
    if isTouchOnly then
        pcall(function()
            VIM:SendTouchEvent(1, 0, tx, ty)
            task.wait(0.03)
            VIM:SendTouchEvent(1, 2, tx, ty)
        end)
    end
    pcall(function()
        VIM:SendMouseButtonEvent(tx, ty, 0, true, game, 1)
        task.wait(0.03)
        VIM:SendMouseButtonEvent(tx, ty, 0, false, game, 1)
    end)
end

local glideVehicleToPoint

local withdrawFromNearestATM

local function buyAtHardware(itemName, qty)
    qty = math.max(1, math.floor(tonumber(qty) or 1))
    local unitCost = getItemShopCost(itemName)
    local needed = unitCost * qty
    if needed > 0 and getHandCash() < needed then
        local shortfall = math.ceil(needed - getHandCash())
        if getBankCash() >= shortfall then
            local withdrawAmt = math.min(getBankCash(), shortfall + 100)
            withdrawFromNearestATM(withdrawAmt, function() return not State.AutoFish end)
        end
    end

    -- Safety: NEVER call purchase_consumable if hand cash < cost (prevents Robux "Buy Money" popup!)
    if unitCost > 0 and getHandCash() < unitCost * qty then
        local affordable = math.floor(getHandCash() / unitCost)
        if affordable <= 0 then
            State.FishStatus = string.format("เงินไม่พอซื้อ %s (มี $%d / ต้องการ $%d)", tostring(itemName), math.floor(getHandCash()), unitCost)
            return false
        end
        qty = affordable
    end

    State.FishStatus = string.format("กำลังไปซื้อ %s x%d...", tostring(itemName), qty)
    pcall(markPassableDoors)
    local z = ShopZones.hardware_store
    local _, hrp, hum = getChar()
    if not (hrp and hum) then return false end

    local isUnderground = (State.DriveMode == "ใต้ดิน (มุดดินตรงๆ · Underground)")
    local useCar = State.UseVehicle and (findOwnedVehicleItem() ~= nil or (hum and hum.SeatPart ~= nil))

    -- UNDERGROUND BUY: Stay 100% UNDER the floor (Y-10.5, head stays below floor!), buy, glide away!
    if isUnderground and useCar then
        local underTarget = Vector3.new(HARDWARE_POS.X, HARDWARE_POS.Y - 16, HARDWARE_POS.Z)
        local buyTarget   = Vector3.new(HARDWARE_POS.X, HARDWARE_POS.Y - 10.5, HARDWARE_POS.Z)
        local okDrive = travelTo(underTarget, underTarget, 8.0, function() return not State.AutoFish end, 110, true)
        _, hrp, hum = getChar()
        if okDrive and hum and hum.SeatPart and hum.SeatPart:IsA("VehicleSeat") then
            local seat = hum.SeatPart
            local veh = seat:FindFirstAncestorOfClass("Model")
            local spd = math.min(State.VehicleGlideSpeed or 48, 42)
            hoverVehModel = nil
            hoverVehCF = nil
            setUnderSafetyFloor(buyTarget)
            glideVehicleToPoint(veh, seat, buyTarget, spd, function() return not State.AutoFish end)
            hoverVehModel = veh
            hoverVehCF = CFrame.new(buyTarget)
            task.wait(0.45)

            local shopZone = workspace:FindFirstChild("ShopZone_Hardware")
            local okBuy = false
            local function tryPurchase(name)
                if not shopZone then return false end
                local ok, res = pcall(function()
                    return Net.get("purchase_consumable", shopZone, name, qty)
                end)
                return ok and (res == true or (type(res) ~= "boolean" and res ~= nil))
            end

            okBuy = tryPurchase(itemName)
            if not okBuy and itemName ~= "WormtecRegular" and not itemName:find("Rod") then
                task.wait(0.3)
                okBuy = tryPurchase("WormtecRegular")
            end
            task.wait(0.45)

            -- Sink back to cruise depth underground & hold steadily until next travelTo clears it
            hoverVehModel = nil
            hoverVehCF = nil
            _, _, hum = getChar()
            if hum and hum.SeatPart == seat and veh and veh.Parent then
                setUnderSafetyFloor(underTarget)
                glideVehicleToPoint(veh, seat, underTarget, spd, function() return cleanedUp end)
                hoverVehModel = veh
                hoverVehCF = CFrame.new(underTarget)
            end
            return okBuy
        end
    end

    -- SURFACE MODE: Drive to front door, walk into ShopZone_Hardware, buy, walk back out to ATV
    if distXZ(hrp.Position, HARDWARE_POS) > 55 then
        travelTo(z.outside, z.outside, 8.0, function() return not State.AutoFish end, 110, false)
    end

    _, hrp, hum = getChar()
    if hum and hum.SeatPart then
        hum.Jump = true
        task.wait(0.4)
    end

    local okWalk = moveToPos(HARDWARE_POS, 5.5, function() return not State.AutoFish end, 45)
    if not okWalk then return false end
    task.wait(0.35)

    local shopZone = workspace:FindFirstChild("ShopZone_Hardware")
    local okBuy = false
    if shopZone then
        local ok, res = pcall(function()
            return Net.get("purchase_consumable", shopZone, itemName, qty)
        end)
        okBuy = ok and (res == true or (type(res) ~= "boolean" and res ~= nil))
        if not okBuy and itemName ~= "WormtecRegular" and not itemName:find("Rod") then
            task.wait(0.35)
            local ok2, res2 = pcall(function()
                return Net.get("purchase_consumable", shopZone, "WormtecRegular", qty)
            end)
            okBuy = ok2 and (res2 == true or (type(res2) ~= "boolean" and res2 ~= nil))
        end
        task.wait(0.45)
    end

    if not cleanedUp and State.AutoFish then
        moveToPos(z.outside, 5.0, function() return not State.AutoFish end, 25)
    end
    return okBuy
end

--// AUTO ATM DEPOSIT SYSTEM (exact ATM Area.Position standing zones in front of each ATM screen!)
local KNOWN_ATMS = {
    Vector3.new(-132.2, 255, 103.2),  -- near Hardware Store
    Vector3.new(179.3, 255, -239.3),  -- Burger Place front sidewalk
    Vector3.new(113.5, 255, 463.5),   -- Prestige Dealership front
    Vector3.new(-156.8, 255, 439.2),  -- near SteakHouse
    Vector3.new(-225.4, 255, 487.4),  -- south of SteakHouse
    Vector3.new(99.9, 255, -573.5),   -- north near Lil' Pond
    Vector3.new(-200.1, 255, -569.8), -- northwest
    Vector3.new(-198.5, 255, -249.7), -- near Gun Shop
    Vector3.new(452.5, 255, 35.6),    -- east
    Vector3.new(-506.6, 255, 179.2),  -- west
    Vector3.new(835.5, 255, -163.1),  -- far east
}
local QUICK11_INDOOR_ATM = Vector3.new(94.5, 255, 166.4)

findNearestATM = function(fromPos)
    -- If already inside Quick11 (e.g. doing Shelf Stocker), use the ATM right inside Quick11!
    if detectShopZone(fromPos) == "shelf_stocker" then
        return QUICK11_INDOOR_ATM
    end
    local bestPos, bestD = KNOWN_ATMS[1], math.huge
    -- Check live outdoor ATMs in workspace.Map.Props.ATMs using Area.Position (front standing zone, NOT wall pivot!)
    local props = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("Props")
    local atmFolder = props and props:FindFirstChild("ATMs")
    if atmFolder then
        for _, m in ipairs(atmFolder:GetChildren()) do
            local area = m:FindFirstChild("Area", true)
            local rawPos = (area and area:IsA("BasePart")) and area.Position or getPos(m)
            if rawPos then
                local p = Vector3.new(rawPos.X, 255, rawPos.Z)
                local d = distXZ(fromPos, p)
                if d < bestD then
                    bestD = d
                    bestPos = p
                end
            end
        end
    end
    for _, p in ipairs(KNOWN_ATMS) do
        local d = distXZ(fromPos, p)
        if d < bestD then
            bestD = d
            bestPos = p
        end
    end
    return bestPos
end

local lastATMDepositT = 0

withdrawFromNearestATM = function(amount, checkCancel)
    local amt = math.floor(tonumber(amount) or 0)
    if amt <= 0 or getBankCash() < amt then return false end

    local _, hrp, hum = getChar()
    if not (hrp and hum) then return false end
    local atmPos = findNearestATM(hrp.Position)

    State.FishStatus = string.format("เงินมือไม่พอ → ไปเบิก $%d จากตู้ ATM...", amt)
    State.Status = State.FishStatus

    local isUnderground = (State.DriveMode == "ใต้ดิน (มุดดินตรงๆ · Underground)")
    local useCar = State.UseVehicle and (findOwnedVehicleItem() ~= nil or (hum and hum.SeatPart ~= nil))

    if isUnderground and useCar then
        local underTarget = Vector3.new(atmPos.X, atmPos.Y - 16, atmPos.Z)
        local peekTarget  = Vector3.new(atmPos.X, atmPos.Y - 10.5, atmPos.Z)
        local okDrive = travelTo(underTarget, underTarget, 8.0, checkCancel, 110, true)
        _, hrp, hum = getChar()
        if okDrive and hum and hum.SeatPart and hum.SeatPart:IsA("VehicleSeat") then
            local seat = hum.SeatPart
            local veh = seat:FindFirstAncestorOfClass("Model")
            local spd = math.min(State.VehicleGlideSpeed or 48, 42)
            hoverVehModel = nil
            hoverVehCF = nil
            glideVehicleToPoint(veh, seat, peekTarget, spd, checkCancel)
            hoverVehModel = veh
            hoverVehCF = CFrame.new(peekTarget)
            task.wait(0.45)

            pcall(function() Net.get("transfer_funds", "bank", "hand", amt) end)
            task.wait(0.55)

            hoverVehModel = nil
            hoverVehCF = nil
            _, _, hum = getChar()
            if hum and hum.SeatPart == seat and veh and veh.Parent then
                glideVehicleToPoint(veh, seat, underTarget, spd, function() return cleanedUp end)
                hoverVehModel = veh
                hoverVehCF = CFrame.new(underTarget)
            end
            return true
        end
    end

    local okMove = travelTo(atmPos, atmPos, 5.5, checkCancel, 110, false)
    if not okMove then return false end
    task.wait(0.45)
    pcall(function() Net.get("transfer_funds", "bank", "hand", amt) end)
    task.wait(0.55)
    return true
end

local function getEffectiveATMDepositAmt()
    local hand = getHandCash()
    local keep = State.ATMKeepHand or 0
    -- If user set ATMThreshold <= ATMKeepHand (e.g. threshold=300, keep=500), don't silently block deposit!
    if keep >= (State.ATMThreshold or 100) then
        keep = 0
    end
    return math.floor(hand - keep)
end

local function depositAtNearestATM(checkCancel, preferFoot)
    local depositAmt = getEffectiveATMDepositAmt()
    if depositAmt <= 0 then return false end
    if os.clock() - lastATMDepositT < 8 then return false end
    lastATMDepositT = os.clock()

    local _, hrp, hum = getChar()
    if not (hrp and hum) then return false end
    local atmPos = findNearestATM(hrp.Position)

    State.FishStatus = string.format("กำลังไปฝากเงิน $%d เข้า ATM...", depositAmt)
    State.Status = State.FishStatus

    local isUnderground = (State.DriveMode == "ใต้ดิน (มุดดินตรงๆ · Underground)")
    local useCar = (not preferFoot) and State.UseVehicle and distXZ(hrp.Position, atmPos) > 100 and (findOwnedVehicleItem() ~= nil or (hum and hum.SeatPart ~= nil))

    if isUnderground and useCar then
        local underTarget = Vector3.new(atmPos.X, atmPos.Y - 16, atmPos.Z)
        local peekTarget  = Vector3.new(atmPos.X, atmPos.Y - 10.5, atmPos.Z)
        local okDrive = travelTo(underTarget, underTarget, 8.0, checkCancel, 110, true)
        _, hrp, hum = getChar()
        if okDrive and hum and hum.SeatPart and hum.SeatPart:IsA("VehicleSeat") then
            local seat = hum.SeatPart
            local veh = seat:FindFirstAncestorOfClass("Model")
            local spd = math.min(State.VehicleGlideSpeed or 48, 42)
            hoverVehModel = nil
            hoverVehCF = nil
            setUnderSafetyFloor(peekTarget)
            glideVehicleToPoint(veh, seat, peekTarget, spd, checkCancel)
            hoverVehModel = veh
            hoverVehCF = CFrame.new(peekTarget)
            task.wait(0.45)

            pcall(function() Net.get("transfer_funds", "hand", "bank", depositAmt) end)
            task.wait(0.55)

            hoverVehModel = nil
            hoverVehCF = nil
            _, _, hum = getChar()
            if hum and hum.SeatPart == seat and veh and veh.Parent then
                setUnderSafetyFloor(underTarget)
                glideVehicleToPoint(veh, seat, underTarget, spd, function() return cleanedUp end)
                hoverVehModel = veh
                hoverVehCF = CFrame.new(underTarget)
            end
            return true
        end
    end

    -- Walk/sprint directly to the nearest ATM (exact front Area center!)
    pcall(markPassableDoors)
    local okMove = moveToPos(atmPos, 4.0, checkCancel, 90)
    if not okMove then return false end
    task.wait(0.45)
    pcall(function() Net.get("transfer_funds", "hand", "bank", depositAmt) end)
    task.wait(0.55)
    return true
end

--// AUTO SPIN STARTER CAR CRATE ONCE (if player owns NO car/bike yet & has >= $500 at Dealership Car Cases!)
local CollectionService = game:GetService("CollectionService")
local DEALERSHIP_POS = Vector3.new(121, 254, 529) -- Exact Car Crate red circle (TouchPart) inside PrestigeCarDealer!
local CAR_CRATE_COST = 500
local lastCarSpinT = 0

local function findCarCrateBasicOption()
    for _, inst in ipairs(CollectionService:GetTagged("Crate")) do
        local full = inst:GetFullName()
        if inst:GetAttribute("CrateSettings") == "Cars" and not full:find("HighEndHouse") then
            local opts = inst:FindFirstChild("CrateOptions")
            local basic = opts and opts:FindFirstChild("Basic")
            if basic then
                -- Stand directly in the glowing red circle (TouchPart / Beacon), NOT on top of the podium!
                local touchPart = inst:FindFirstChild("TouchPart", true)
                    or inst:FindFirstChild("Beacon", true)
                    or inst:FindFirstChild("Trigger", true)
                local pos = (touchPart and getPos(touchPart)) or getPos(inst)
                return basic, pos, inst
            end
        end
    end
    return nil, nil, nil
end

local function tryAutoSpinStarterVehicle(checkCancel)
    if not State.AutoSpinCar then return false end
    -- If player ALREADY owns any car/bike in inventory -> NEVER spin again!
    if findOwnedVehicleItem() ~= nil then return false end
    if os.clock() - lastCarSpinT < 25 then return false end

    local totalCash = getHandCash() + getBankCash()
    if totalCash < CAR_CRATE_COST then return false end

    -- Withdraw shortfall from ATM if hand cash < $500
    if getHandCash() < CAR_CRATE_COST then
        local shortfall = math.ceil(CAR_CRATE_COST - getHandCash())
        withdrawFromNearestATM(shortfall, checkCancel)
        if checkCancel and checkCancel() then return false end
    end
    if getHandCash() < CAR_CRATE_COST then return false end

    lastCarSpinT = os.clock()
    State.FishStatus = "ยังไม่มีรถ & เงินพอ → กำลังไปสุ่มกล่องรถ 1 รอบ ($500)..."
    State.Status = State.FishStatus
    pcall(markPassableDoors)

    -- Route cleanly through ShopZones.dealership WELCOME door straight into the red circle (121, 254, 529)!
    local okMove = moveToPos(DEALERSHIP_POS, 2.2, checkCancel, 120)
    if not okMove or (checkCancel and checkCancel()) then return false end
    pcall(markPassableDoors)
    task.wait(0.4)

    local opt, cratePos, crateModel = findCarCrateBasicOption()
    if cratePos then
        local _, curHrp = getChar()
        if curHrp and distXZ(curHrp.Position, cratePos) > 3.0 then
            moveToPos(cratePos, 1.8, checkCancel, 25)
            task.wait(0.35)
        end
    end

    local tp = crateModel and (crateModel:FindFirstChild("TouchPart", true) or crateModel:FindFirstChild("Beacon", true))
    local _, curHrp = getChar()
    if tp and tp:IsA("BasePart") and curHrp and type(firetouchinterest) == "function" then
        pcall(firetouchinterest, curHrp, tp, 0)
        task.wait(0.25)
    end

    if opt then
        State.FishStatus = "กำลังสุ่มกล่องรถ Basic ($500) 1 รอบ..."
        local method = "money"
        pcall(function()
            local CrateUI = require(Modules:WaitForChild("Game"):WaitForChild("CrateSystem"):WaitForChild("CrateUI"))
            local m = CrateUI.purchase_method and CrateUI.purchase_method.get()
            if type(m) == "string" and m ~= "" and m ~= "token" then
                method = m
            end
        end)
        local okRes, res = pcall(function() return Net.get("open_crate", opt, method) end)
        if not (okRes and res) then
            local fallback = (method == "money") and "cash" or "money"
            okRes, res = pcall(function() return Net.get("open_crate", opt, fallback) end)
        end
        if okRes and res then
            local t0 = os.clock()
            while not cleanedUp and os.clock() - t0 < 10.0 do
                if findOwnedVehicleItem() ~= nil then
                    pcall(function()
                        local CrateUI = require(Modules.Game.CrateSystem.CrateUI)
                        if CrateUI.close then CrateUI.close() end
                    end)
                    State.FishStatus = "สุ่มได้รถแล้ว! กำลังออกจากโชว์รูม..."
                    State.Status = State.FishStatus
                    notify("Auto Spin Car", "สุ่มได้รถแล้ว! กำลังกลับไปทำงาน/ตกปลาต่อ", 3.5)
                    task.wait(0.6)
                    -- Step cleanly out of PrestigeCarDealer through GOODBYE door so work/fishing resumes immediately!
                    if ShopZones.dealership and not (checkCancel and checkCancel()) then
                        moveToPos(ShopZones.dealership.outside, 4.5, checkCancel, 35)
                    end
                    return true
                end
                task.wait(0.35)
            end
        end
    end
    return findOwnedVehicleItem() ~= nil
end

local function sellAllFishTrip()
    State.FishStatus = "กำลังไปขายปลา (SellFishBeacon)..."
    pcall(markPassableDoors)
    local z = ShopZones.steakhouse_cook
    local _, hrp, hum = getChar()
    local isUnderground = (State.DriveMode == "ใต้ดิน (มุดดินตรงๆ · Underground)")
    local useCar = State.UseVehicle and (findOwnedVehicleItem() ~= nil or (hum and hum.SeatPart ~= nil))

    -- UNDERGROUND SELL: Stay 100% UNDER the floor (Y-10.5), sell all fish, glide away!
    if isUnderground and useCar then
        local underTarget = Vector3.new(SELL_FISH_POS.X, SELL_FISH_POS.Y - 16, SELL_FISH_POS.Z)
        local peekTarget  = Vector3.new(SELL_FISH_POS.X, SELL_FISH_POS.Y - 10.5, SELL_FISH_POS.Z)
        local okDrive = travelTo(underTarget, underTarget, 8.0, function() return not State.AutoFish end, 110, true)
        _, hrp, hum = getChar()
        if okDrive and hum and hum.SeatPart and hum.SeatPart:IsA("VehicleSeat") then
            local seat = hum.SeatPart
            local veh = seat:FindFirstAncestorOfClass("Model")
            local spd = math.min(State.VehicleGlideSpeed or 48, 42)
            hoverVehModel = nil
            hoverVehCF = nil
            setUnderSafetyFloor(peekTarget)
            glideVehicleToPoint(veh, seat, peekTarget, spd, function() return not State.AutoFish end)
            hoverVehModel = veh
            hoverVehCF = CFrame.new(peekTarget)
            task.wait(0.45)
            pcall(function() Net.get("sell_all_fish") end)
            task.wait(0.55)
            hoverVehModel = nil
            hoverVehCF = nil
            _, _, hum = getChar()
            if hum and hum.SeatPart == seat and veh and veh.Parent then
                setUnderSafetyFloor(underTarget)
                glideVehicleToPoint(veh, seat, underTarget, spd, function() return cleanedUp end)
                hoverVehModel = veh
                hoverVehCF = CFrame.new(underTarget)
            end
            return true
        end
    end

    if useCar then
        local okDrive = travelTo(z.outside, z.outside, 8.0, function() return not State.AutoFish end, 110, true)
        _, hrp, hum = getChar()
        if okDrive and hum and hum.SeatPart and hum.SeatPart:IsA("VehicleSeat") then
            local seat = hum.SeatPart
            local veh = seat:FindFirstAncestorOfClass("Model")
            local spd = math.min(State.VehicleGlideSpeed or 48, 42)
            -- Drive smoothly straight through front door right onto SellFishBeacon!
            glideVehicleToPoint(veh, seat, z.door + Vector3.new(0, 2.5, 0), spd, function() return not State.AutoFish end)
            glideVehicleToPoint(veh, seat, SELL_FISH_POS + Vector3.new(0, 2.5, 0), spd, function() return not State.AutoFish end)
            task.wait(0.45)

            -- Try selling while seated first
            pcall(function() Net.get("sell_all_fish") end)
            task.wait(0.55)

            -- If server required standing on beacon to sell, briefly hop off -> sell -> hop right back on ATV!
            if getFishBagCount() > 0 then
                _, _, hum = getChar()
                if hum and hum.SeatPart then
                    hum.Jump = true
                    task.wait(0.45)
                end
                pcall(function() Net.get("sell_all_fish") end)
                task.wait(0.55)
                if veh and seat and veh.Parent then
                    mountVehicle(veh, seat, function() return not State.AutoFish end)
                end
            end

            -- Drive smoothly back out the front door onto the street!
            _, _, hum = getChar()
            if hum and hum.SeatPart == seat and veh and veh.Parent then
                glideVehicleToPoint(veh, seat, z.door + Vector3.new(0, 2.5, 0), spd, function() return cleanedUp end)
                glideVehicleToPoint(veh, seat, z.outside + Vector3.new(0, 2.5, 0), spd, function() return cleanedUp end)
            end
            return true
        end
    end

    local okMove = travelTo(SELL_FISH_POS, SELL_FISH_PARK, 4.5, function() return not State.AutoFish end, 110, false)
    if not okMove then return false end
    task.wait(0.8)
    pcall(function() Net.get("sell_all_fish") end)
    task.wait(0.6)
    return true
end

-- Real-Time Perfect SliderMinigame Auto-Catch (60Hz RenderStepped, NO screen mouse click!)
local lastSliderClick = 0
trackConn(RunService.RenderStepped:Connect(function()
    if cleanedUp or not State.AutoFish then return end
    local okEn, isEn = pcall(function() return SliderMinigame.enabled.get() end)
    if not (okEn and isEn) then return end
    setMinigameKeyMode(true)
    local now = os.clock()
    if now - lastSliderClick < 0.16 then return end
    local okN, needle = pcall(function() return SliderMinigame.needle_pos.get() end)
    local okT, target = pcall(function() return SliderMinigame.target_pos.get() end)
    local okS, tSize = pcall(function() return SliderMinigame.target_size.get() end)
    if okN and okT and okS and type(needle) == "number" and type(target) == "number" and type(tSize) == "number" then
        local half = math.max(tSize * 0.30, 0.022)
        if math.abs(needle - target) <= half then
            lastSliderClick = now
            State.FishStatus = "กำลังวัดปลา (Auto Perfect · ไม่คลิกจอ)..."
            task.spawn(fireMinigameKey)
        end
    end
end))

pcall(function()
    if SliderMinigame.win and SliderMinigame.win.Connect then
        trackConn(SliderMinigame.win:Connect(function(won)
            if State.AutoFish and won then
                State.FishCaught += 1
                State.FishStatus = string.format("ตกปลาได้แล้ว! (รวม %d ตัว)", State.FishCaught)
            end
        end))
    end
end)

getFishingLevel = function()
    local ok, lvl = pcall(function()
        local fxp = (Data.xp and Data.xp.fishing) or 0
        return XPFormula.xp_to_level(fxp)
    end)
    return (ok and tonumber(lvl)) or 1
end

local function resolveFishingSpot()
    if State.FishSpot ~= AUTO_LEVEL_SPOT and FishSpots[State.FishSpot] then
        return FishSpots[State.FishSpot]
    end
    local myLvl = getFishingLevel()
    local best = FishZonesByLevel[1]
    for _, z in ipairs(FishZonesByLevel) do
        local unlocked = (myLvl >= z.minLvl)
        local okSkill, hasS = pcall(SkillsList.has_skill, Data, "fishing", z.id)
        if okSkill and hasS then unlocked = true end
        if unlocked then
            best = z
        end
    end
    return best
end

local function findWaterPointNear(hrpPos, aimPos, char)
    local rp = RaycastParams.new()
    rp.FilterType = Enum.RaycastFilterType.Exclude
    local excl = { char, debugFolder, pathLineFolder }
    if hoverVehModel then table.insert(excl, hoverVehModel) end
    rp.FilterDescendantsInstances = excl
    rp.IgnoreWater = false

    -- Server rejects casts at dist=0 right under feet! Always cast 14–28 studs away onto verified Water surface.
    local baseDir = Vector3.new(aimPos.X - hrpPos.X, 0, aimPos.Z - hrpPos.Z)
    if baseDir.Magnitude < 1.0 then
        baseDir = Vector3.new(1, 0, -1).Unit
    else
        baseDir = baseDir.Unit
    end

    -- Start raycast from above surface (Y>=270) so even when fishing UNDERGROUND, it hits the exact Water surface!
    local rayStartY = math.max(hrpPos.Y, 258) + 15
    for _, deg in ipairs({ 0, 25, -25, 55, -55, 90, -90, 180 }) do
        local dir = (CFrame.Angles(0, math.rad(deg), 0) * baseDir).Unit
        for _, dist in ipairs({ 18, 26, 36, 48, 56, 12 }) do
            local probe = Vector3.new(hrpPos.X + dir.X * dist, rayStartY, hrpPos.Z + dir.Z * dist)
            local res = workspace:Raycast(probe, Vector3.new(0, -120, 0), rp)
            if res and res.Material == Enum.Material.Water then
                return res.Position
            end
        end
    end
    return Vector3.new(aimPos.X, 249.5, aimPos.Z)
end

local function findEmptyHoverPos(basePos)
    -- Check if any other player or other player's vehicle is within 20 studs -> slide sideways along X/Z to an empty spot!
    local function isOccupied(pt)
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= LocalPlayer and plr.Character then
                local phrp = plr.Character:FindFirstChild("HumanoidRootPart")
                if phrp and (phrp.Position - pt).Magnitude < 20 then
                    return true
                end
            end
        end
        for inst in pairs(VehicleMod.class and VehicleMod.class.objects or {}) do
            if typeof(inst) == "Instance" and inst.Parent and inst:GetAttribute("OwnerUserId") ~= LocalPlayer.UserId then
                local okP, vp = pcall(function() return inst:GetPivot().Position end)
                if okP and vp and (vp - pt).Magnitude < 20 then
                    return true
                end
            end
        end
        return false
    end

    if not isOccupied(basePos) then return basePos end
    local offsets = {
        Vector3.new(26, 0, 0), Vector3.new(-26, 0, 0),
        Vector3.new(52, 0, 0), Vector3.new(-52, 0, 0),
        Vector3.new(0, 0, 22), Vector3.new(0, 0, -22),
        Vector3.new(78, 0, 0), Vector3.new(-78, 0, 0),
    }
    for _, off in ipairs(offsets) do
        local cand = basePos + off
        if not isOccupied(cand) then
            return cand
        end
    end
    return basePos + Vector3.new(math.random(-40, 40), 0, 0)
end

local lastRodBuyT = 0
local lastBaitBuyT = 0
local lastCastT = 0
local underSafetyFloor = nil

setUnderSafetyFloor = function(pos)
    if not pos then
        if underSafetyFloor then
            pcall(function() underSafetyFloor:Destroy() end)
            underSafetyFloor = nil
        end
        return
    end
    if not (underSafetyFloor and underSafetyFloor.Parent) then
        local p = Instance.new("Part")
        p.Name = "_SupportS_UnderFloor"
        p.Anchored = true
        p.CanCollide = true
        p.CanQuery = false
        p.CanTouch = false
        p.Transparency = 1
        p.Size = Vector3.new(28, 2, 28)
        p.Parent = workspace
        underSafetyFloor = p
    end
    underSafetyFloor.CFrame = CFrame.new(pos.X, pos.Y - 4.2, pos.Z)
end

glideVehicleToPoint = function(veh, seat, targetPos, speed, checkCancel)
    hoverVehModel = nil
    hoverVehCF = nil
    if not (veh and seat and veh.Parent) then return false end
    local c, hrp, hum = getChar()
    if not (c and hrp and hum) then return false end
    local savedCollide = {}
    local vehParts = getModelBaseParts(veh)
    local charParts = getModelBaseParts(c)
    setPartsNoclip(vehParts, true, savedCollide)
    setPartsNoclip(charParts, true, savedCollide)
    local noclipConn = RunService.Stepped:Connect(function()
        for _, p in ipairs(vehParts) do
            if p and p.Parent then p.CanCollide = false end
        end
        for _, p in ipairs(charParts) do
            if p and p.Parent then p.CanCollide = false end
        end
    end)

    local t0 = os.clock()
    local lastT = os.clock()
    local spd = speed or 38
    local ok = false

    while not cleanedUp and os.clock() - t0 < 25 do
        if checkCancel and checkCancel() then break end
        c, hrp, hum = getChar()
        if not (c and hrp and hum) or hum.SeatPart ~= seat or not veh.Parent then break end

        local now = os.clock()
        local dt = math.clamp(now - lastT, 0.005, 0.04)
        lastT = now

        local curPos = veh:GetPivot().Position
        local delta = targetPos - curPos
        local dist = delta.Magnitude
        if dist <= 2.2 then
            veh:PivotTo(CFrame.new(targetPos))
            zeroModelVelocity(veh)
            ok = true
            break
        else
            local step = math.min(dist, spd * dt)
            local nextP = curPos + delta.Unit * step
            local lookPt = Vector3.new(targetPos.X, nextP.Y, targetPos.Z)
            if (lookPt - nextP).Magnitude > 1.5 then
                veh:PivotTo(CFrame.lookAt(nextP, lookPt))
            else
                veh:PivotTo(CFrame.new(nextP))
            end
            zeroModelVelocity(veh)
        end
        RunService.Heartbeat:Wait()
    end

    if noclipConn then noclipConn:Disconnect() end
    zeroModelVelocity(veh)
    setPartsNoclip(vehParts, false, savedCollide)
    setPartsNoclip(charParts, false, savedCollide)
    return ok
end

local function rescueToSurface(optionalSafePos)
    hoverVehModel = nil
    hoverVehCF = nil
    local c, hrp, hum = getChar()
    if c and hrp then
        local isUnder = hrp.Position.Y < 252.5
        local rp = RaycastParams.new()
        rp.FilterType = Enum.RaycastFilterType.Exclude
        rp.FilterDescendantsInstances = { c, debugFolder, pathLineFolder }
        rp.IgnoreWater = false
        local rDown = workspace:Raycast(hrp.Position + Vector3.new(0, 5, 0), Vector3.new(0, -45, 0), rp)
        local isOverWater = rDown and rDown.Material == Enum.Material.Water

        if isUnder or isOverWater then
            local safePos = (isOverWater and optionalSafePos)
                and Vector3.new(optionalSafePos.X, math.max(optionalSafePos.Y, 255) + 3.5, optionalSafePos.Z)
                or Vector3.new(hrp.Position.X, 258, hrp.Position.Z)

            pcall(function()
                if hum and hum.SeatPart and hum.SeatPart:IsA("VehicleSeat") then
                    local v = hum.SeatPart:FindFirstAncestorOfClass("Model")
                    if v then
                        zeroModelVelocity(v)
                        v:PivotTo(CFrame.new(safePos))
                        zeroModelVelocity(v)
                    else
                        hrp.AssemblyLinearVelocity = Vector3.zero
                        c:PivotTo(CFrame.new(safePos))
                    end
                else
                    hrp.AssemblyLinearVelocity = Vector3.zero
                    c:PivotTo(CFrame.new(safePos))
                end
            end)
            task.wait(0.15)
        end
    end
    setUnderSafetyFloor(nil)
end

local function stopVehicleHover(landPos)
    local veh = hoverVehModel
    hoverVehModel = nil
    hoverVehCF = nil
    if veh and veh.Parent and landPos then
        local _, _, hum = getChar()
        local seat = hum and hum.SeatPart
        if seat and seat:IsA("VehicleSeat") then
            glideVehicleToPoint(veh, seat, landPos + Vector3.new(0, 3.2, 0), math.min(State.VehicleGlideSpeed or 48, 45), function() return cleanedUp end)
        else
            pcall(function()
                zeroModelVelocity(veh)
                veh:PivotTo(CFrame.new(landPos + Vector3.new(0, 3.5, 0)))
            end)
        end
        task.wait(0.2)
    end
    setUnderSafetyFloor(nil)
end

-- Keep vehicle smoothly hovering + Void-Fall Safety Rescue (never fall through map!)
trackConn(RunService.Heartbeat:Connect(function()
    if cleanedUp or not State.AutoFish then return end
    -- Void-fall safety rescue: if unseated underground (<248) OR drops below Y=200, lift safely back to ground level
    local c, hrp, hum = getChar()
    if c and hrp and (hrp.Position.Y < 200 or (hrp.Position.Y < 248 and hum and not hum.SeatPart)) then
        pcall(function()
            local safePos = Vector3.new(hrp.Position.X, 257, hrp.Position.Z)
            if hum and hum.SeatPart and hum.SeatPart:IsA("VehicleSeat") then
                local v = hum.SeatPart:FindFirstAncestorOfClass("Model")
                if v then
                    zeroModelVelocity(v)
                    v:PivotTo(CFrame.new(safePos))
                    return
                end
            end
            hrp.AssemblyLinearVelocity = Vector3.zero
            c:PivotTo(CFrame.new(safePos))
        end)
        return
    end
    if not hoverVehModel or not hoverVehCF then return end
    if not hoverVehModel.Parent then
        hoverVehModel = nil
        hoverVehCF = nil
        return
    end
    pcall(function()
        hoverVehModel:PivotTo(hoverVehCF)
        zeroModelVelocity(hoverVehModel)
    end)
end))

local function doAutoFishStep()
    local c, hrp, hum = getChar()
    if not (c and hrp and hum) or hum.Health <= 0 then return end

    -- 1. If currently in SliderMinigame, wait cleanly for RenderStepped watcher to finish it
    local okMg, isMg = pcall(function() return SliderMinigame.enabled.get() end)
    if okMg and isMg then
        State.FishStatus = "กำลังวัดปลา (Slider Minigame)..."
        task.wait(0.15)
        return
    end

    local spot = resolveFishingSpot()

    -- 1b. If player owns NO vehicle yet & has >= $500 -> spin Dealership Car Crate Basic ONCE, never spin again!
    if State.AutoSpinCar and findOwnedVehicleItem() == nil and (getHandCash() + getBankCash()) >= CAR_CRATE_COST then
        tryAutoSpinStarterVehicle(function() return not State.AutoFish end)
        return
    end

    -- 2. Check Auto Sell Fish when bag hits threshold (do NOT interrupt fishing for ATM; ATM runs right after buying bait!)
    if State.AutoSellFish and getFishBagCount() >= State.SellFishAt then
        stopVehicleHover(spot.park)
        sellAllFishTrip()
        return
    end

    -- 3. Ensure player owns & equips the BEST unlocked Fishing Rod (Auto-Upgrade when level & cash allow!)
    local myLvl = getFishingLevel()
    local targetRodTier = getBestUnlockedRodTier(myLvl)
    local bestOwnedRod, bestOwnedRank = findBestOwnedRodInData()
    local targetRank = getRodTierRank(targetRodTier.name)

    -- 3A. Auto-upgrade to a better unlocked rod if we don't own it yet & have enough total cash (hand + bank)!
    if State.AutoUpgradeGear and State.AutoBuyBait and bestOwnedRank < targetRank and (getHandCash() + getBankCash()) >= targetRodTier.cost then
        if os.clock() - lastRodBuyT > 15 then
            lastRodBuyT = os.clock()
            stopVehicleHover(spot.park)
            State.FishStatus = string.format("ปลดล็อคเบ็ดใหม่! ไปซื้อ %s ($%d)...", targetRodTier.name, targetRodTier.cost)
            buyAtHardware(targetRodTier.name, 1)
            local t0 = os.clock()
            while not cleanedUp and State.AutoFish and os.clock() - t0 < 3.5 do
                local newBest, newRank = findBestOwnedRodInData()
                if newBest and newRank >= targetRank then
                    bestOwnedRod, bestOwnedRank = newBest, newRank
                    break
                end
                task.wait(0.2)
            end
        end
    end

    -- 3B. Ensure our best owned rod is in Backpack/Character (swap out weaker rod if needed!)
    local rod = findFishingRodTool()
    if bestOwnedRod and (not rod or rod:GetAttribute("ItemGUID") ~= bestOwnedRod.guid) then
        if rod and rod:GetAttribute("ItemGUID") and rod:GetAttribute("ItemGUID") ~= bestOwnedRod.guid then
            -- Unequip weaker rod from hotbar first
            pcall(function() Net.get("toggle_equip_item", rod:GetAttribute("ItemGUID")) end)
            task.wait(0.45)
        end
        State.FishStatus = "กำลังหยิบเบ็ด " .. tostring(bestOwnedRod.name) .. " เข้าช่องมือ..."
        pcall(function() Net.get("toggle_equip_item", bestOwnedRod.guid) end)
        local t0 = os.clock()
        while not cleanedUp and State.AutoFish and os.clock() - t0 < 2.5 do
            rod = findFishingRodTool()
            if rod and rod:GetAttribute("ItemGUID") == bestOwnedRod.guid then break end
            task.wait(0.15)
        end
        if not rod then return end
    elseif not rod and not bestOwnedRod then
        if State.AutoBuyBait then
            if os.clock() - lastRodBuyT > 15 then
                lastRodBuyT = os.clock()
                stopVehicleHover(spot.park)
                local buyName = (getHandCash() >= targetRodTier.cost) and targetRodTier.name or "FishingRodRegular"
                buyAtHardware(buyName, 1)
                local t0 = os.clock()
                while not cleanedUp and State.AutoFish and os.clock() - t0 < 3.5 do
                    local rd = findRodInData()
                    if rd then
                        pcall(function() Net.get("toggle_equip_item", rd.guid) end)
                        task.wait(0.6)
                        break
                    end
                    task.wait(0.2)
                end
            else
                State.FishStatus = "รอเบ็ดเข้ากระเป๋า..."
                task.wait(0.8)
            end
        else
            State.FishStatus = "ไม่มีเบ็ดตกปลา (เปิดซื้ออัตโนมัติหรือซื้อที่ Hardware)"
            task.wait(2)
        end
        return
    end

    -- 4. Ensure player has Bait: when bait runs out -> SELL FISH FIRST, THEN BUY BEST UNLOCKED BAIT!
    if getTotalBaitCount() <= 0 then
        task.wait(0.6)
        if getTotalBaitCount() > 0 then return end

        stopVehicleHover(spot.park)

        -- Step 4A: Sell all fish first if we have any fish in bag
        if State.AutoSellFish and getFishBagCount() > 0 then
            State.FishStatus = "เหยื่อหมด → กลับไปขายปลาก่อน..."
            sellAllFishTrip()
            if not State.AutoFish or cleanedUp then return end
        end

        -- Step 4A2: Auto-repair vehicle right after selling fish (works even while sitting on ATV, triggers < 700 HP!)
        autoRepairMyVehicle()

        -- Step 4B: Then go buy best unlocked bait at Jack's Hardware Store
        if State.AutoBuyBait then
            if os.clock() - lastBaitBuyT > 6 then
                lastBaitBuyT = os.clock()
                local baitId = resolveBaitToBuy(State.BaitBuyAmount)
                buyAtHardware(baitId, State.BaitBuyAmount)
                local t0 = os.clock()
                while not cleanedUp and State.AutoFish and os.clock() - t0 < 3.0 do
                    if getTotalBaitCount() > 0 then break end
                    task.wait(0.2)
                end
            else
                State.FishStatus = "รอเหยื่อเข้ากระเป๋า..."
                task.wait(0.6)
            end
        else
            State.FishStatus = "เหยื่อหมด! (เปิดซื้อเหยื่ออัตโนมัติ)"
            task.wait(2)
        end

        -- Step 4C: RIGHT AFTER buying bait (ATM is right next to Hardware Store!), deposit cash if AutoATM is ON!
        if not cleanedUp and State.AutoFish and State.AutoATM and getHandCash() >= State.ATMThreshold and getEffectiveATMDepositAmt() > 0 then
            depositAtNearestATM(function() return not State.AutoFish end)
        end
        return
    end

    -- 4b. Auto-load bait onto Fishing Rod if rod has 0 loaded ammo
    local rodGuid = rod:GetAttribute("ItemGUID")
    if rodGuid then
        local okInfo, info = pcall(ItemUtils.get_item_info, Data, rodGuid)
        if okInfo and info and (tonumber(info.ammo_amount) or 0) <= 0 then
            local baitItem = findBaitInData()
            if baitItem then
                pcall(function() Net.get("equip_ammo_on_item", rodGuid, baitItem.guid) end)
                task.wait(0.35)
            end
        end
    end

    -- 5. Travel to Fishing Spot & Smoothly Glide Vehicle to an EMPTY underground spot (never overlaps other players' cars!)
    if State.FloatVehicleFish and (findOwnedVehicleItem() ~= nil or (hum.SeatPart and hum.SeatPart:IsA("VehicleSeat"))) then
        local baseHover = spot.hoverPos or Vector3.new(spot.water.X, spot.water.Y + 9, spot.water.Z)
        local hoverTarget = findEmptyHoverPos(baseHover)
        if not (hoverVehModel and hoverVehModel.Parent and hum.SeatPart and distXZ(hrp.Position, baseHover) < 95) then
            -- First drive close to the fishing spot STAYING ON THE VEHICLE (keepInCar = true!)
            if distXZ(hrp.Position, spot.stand) > 85 then
                stopVehicleHover(nil)
                State.FishStatus = string.format("ขับรถไปจุดตกปลา %s (Lv.%d)...", spot.id, getFishingLevel())
                if not travelTo(spot.park, spot.park, 14.0, function() return not State.AutoFish end, 120, true) then
                    return
                end
                task.wait(0.2)
            end
            -- Summon & mount our vehicle if not currently seated
            c, hrp, hum = getChar()
            if not (c and hrp and hum) then return end
            local seat = hum.SeatPart and hum.SeatPart:IsA("VehicleSeat") and hum.SeatPart or nil
            local veh = seat and seat:FindFirstAncestorOfClass("Model") or nil
            if not (veh and seat) then
                local sVeh, sSeat = summonMyVehicle(function() return not State.AutoFish end)
                if sVeh and sSeat and mountVehicle(sVeh, sSeat, function() return not State.AutoFish end) then
                    local _, _, curHum = getChar()
                    if curHum and curHum.SeatPart and curHum.SeatPart:IsA("VehicleSeat") then
                        seat = curHum.SeatPart
                        veh = seat:FindFirstAncestorOfClass("Model")
                    end
                end
            end
            if veh and seat and veh.Parent then
                State.FishStatus = string.format("กำลังลอยรถไปกลางน้ำ @ %s (Lv.%d)...", spot.id, getFishingLevel())
                local okGlide = glideVehicleToPoint(veh, seat, hoverTarget, math.min(State.VehicleGlideSpeed or 48, 45), function() return not State.AutoFish end)
                local _, _, curHum = getChar()
                if okGlide and curHum and curHum.SeatPart == seat then
                    hoverVehModel = veh
                    hoverVehCF = CFrame.new(hoverTarget)
                    task.wait(0.25)
                end
            end
        end
    else
        stopVehicleHover(nil)
        if distXZ(hrp.Position, spot.stand) > 10 then
            State.FishStatus = string.format("ไปจุดตกปลา %s (Lv.%d)...", spot.id, getFishingLevel())
            if not travelTo(spot.stand, spot.park, 5.0, function() return not State.AutoFish end, 120) then
                return
            end
            task.wait(0.35)
        end
    end

    -- 6. Equip Rod
    c, hrp, hum = getChar()
    if not (c and hrp and hum) then return end
    if rod.Parent ~= c then
        hum:EquipTool(rod)
        task.wait(0.35)
    end

    -- 7. Check if bobber is already thrown
    local rodObj = getRodObj(rod)
    local thrown = rodObj and rodObj.states and rodObj.states.has_thrown and rodObj.states.has_thrown.get()
    if thrown then
        State.FishStatus = string.format("รอปลากินเหยื่อ @ %s (Lv.%d)...", spot.id, getFishingLevel())
        task.wait(0.25)
        return
    end

    -- Prevent "Too many requests.." spam
    if os.clock() - lastCastT < 2.2 then
        task.wait(0.2)
        return
    end
    lastCastT = os.clock()

    -- 8. Direct No-Screen-Click Cast via Net.get("throw_rod", rod, waterPt) on exact raycasted Water surface!
    setMinigameKeyMode(true)
    local waterPt = findWaterPointNear(hrp.Position, spot.water, c)
    State.FishStatus = string.format("เหวี่ยงเบ็ด @ %s (Lv.%d · ไม่คลิกจอ)...", spot.id, getFishingLevel())
    pcall(function()
        if rodObj and rodObj.states then
            rodObj.states.bobber_position.set(waterPt)
            rodObj.states.has_thrown.set(true)
        end
        local okCast, errMsg, errCode = Net.get("throw_rod", rod, waterPt)
        if not okCast then
            if rodObj and rodObj.states then
                rodObj.states.has_thrown.set(false)
            end
            if errCode == "bait_not_allowed" and rodGuid then
                -- Auto-switch to another allowed bait in inventory
                pcall(function()
                    ItemUtils.iterate_through_items_of_type(Data, "ammo", function(it)
                        if it and it.guid and (tonumber(it.amount) or 0) > 0 and it.class and it.class.name and string.find(tostring(it.class.name), "fish_bait") then
                            Net.get("equip_ammo_on_item", rodGuid, it.guid)
                        end
                    end)
                end)
            elseif errMsg then
                State.FishStatus = "เหวี่ยงไม่ได้: " .. tostring(errMsg)
            end
        end
    end)
    task.wait(1.0)
end

--// PLAYER ESP SYSTEM (Highlight + Name / Distance / HP / Tool)
local espObjects = {} -- [Player] = { hl = Highlight, bb = BillboardGui, lblName = TextLabel, lblSub = TextLabel }

local function destroyPlayerESP(plr)
    local rec = espObjects[plr]
    if not rec then return end
    pcall(function() if rec.hl then rec.hl:Destroy() end end)
    pcall(function() if rec.bb then rec.bb:Destroy() end end)
    espObjects[plr] = nil
end

local function clearAllESP()
    for plr in pairs(espObjects) do
        destroyPlayerESP(plr)
    end
end

local function ensurePlayerESP(plr, char, head)
    local rec = espObjects[plr]
    if rec and rec.char == char and rec.hl and rec.hl.Parent and rec.bb and rec.bb.Parent then
        return rec
    end
    destroyPlayerESP(plr)

    local hl = Instance.new("Highlight")
    hl.Name = "_SupportS_ESP_HL"
    hl.Adornee = char
    hl.FillColor = Color3.fromRGB(130, 110, 255)
    hl.FillTransparency = 0.65
    hl.OutlineColor = Color3.fromRGB(220, 200, 255)
    hl.OutlineTransparency = 0.05
    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    hl.Parent = char

    local bb = Instance.new("BillboardGui")
    bb.Name = "_SupportS_ESP_BB"
    bb.Adornee = head
    bb.AlwaysOnTop = true
    bb.Size = UDim2.fromOffset(180, 44)
    bb.StudsOffset = Vector3.new(0, 2.6, 0)
    bb.Parent = head

    local lblName = Instance.new("TextLabel")
    lblName.BackgroundTransparency = 1
    lblName.Size = UDim2.new(1, 0, 0.52, 0)
    lblName.Font = Enum.Font.GothamBold
    lblName.TextSize = 13
    lblName.TextColor3 = Color3.fromRGB(245, 245, 255)
    lblName.TextStrokeTransparency = 0.25
    lblName.Text = plr.DisplayName
    lblName.Parent = bb

    local lblSub = Instance.new("TextLabel")
    lblSub.BackgroundTransparency = 1
    lblSub.Position = UDim2.new(0, 0, 0.50, 0)
    lblSub.Size = UDim2.new(1, 0, 0.50, 0)
    lblSub.Font = Enum.Font.GothamMedium
    lblSub.TextSize = 11
    lblSub.TextColor3 = Color3.fromRGB(170, 235, 255)
    lblSub.TextStrokeTransparency = 0.3
    lblSub.Text = ""
    lblSub.Parent = bb

    rec = { char = char, hl = hl, bb = bb, lblName = lblName, lblSub = lblSub }
    espObjects[plr] = rec
    return rec
end

trackConn(Players.PlayerRemoving:Connect(function(plr)
    destroyPlayerESP(plr)
end))

trackThread(function()
    while not cleanedUp do
        if State.ESPEnabled then
            local _, myHrp = getChar()
            local myPos = myHrp and myHrp.Position
            for _, plr in ipairs(Players:GetPlayers()) do
                if plr ~= LocalPlayer then
                    local char = plr.Character
                    local hrp = char and char:FindFirstChild("HumanoidRootPart")
                    local head = char and (char:FindFirstChild("Head") or hrp)
                    local hum = char and char:FindFirstChildOfClass("Humanoid")
                    if char and hrp and head and hum and hum.Health > 0 then
                        local dist = myPos and (myPos - hrp.Position).Magnitude or 0
                        if dist <= State.ESPMaxDist then
                            local rec = ensurePlayerESP(plr, char, head)
                            local heldTool = char:FindFirstChildOfClass("Tool")
                            local toolName = heldTool and heldTool.Name or nil
                            local isArmed = toolName ~= nil and toolName ~= "Fists" and toolName ~= "BoxTool" and not toolName:lower():find("mop") and not toolName:lower():find("rod")

                            rec.hl.Enabled = State.ESPHighlight
                            if isArmed then
                                rec.hl.FillColor = Color3.fromRGB(255, 65, 85)
                                rec.hl.OutlineColor = Color3.fromRGB(255, 175, 185)
                            else
                                rec.hl.FillColor = Color3.fromRGB(130, 110, 255)
                                rec.hl.OutlineColor = Color3.fromRGB(220, 200, 255)
                            end

                            rec.bb.Enabled = State.ESPInfo
                            if State.ESPInfo then
                                rec.lblName.Text = string.format("%s [%.0fm]", plr.DisplayName, dist)
                                rec.lblName.TextColor3 = isArmed and Color3.fromRGB(255, 115, 125) or Color3.fromRGB(245, 245, 255)
                                local hpTxt = string.format("HP %d/%d", math.floor(hum.Health), math.floor(hum.MaxHealth))
                                if State.ESPShowTool and toolName then
                                    rec.lblSub.Text = hpTxt .. "  |  " .. toolName
                                else
                                    rec.lblSub.Text = hpTxt
                                end
                            end
                        else
                            destroyPlayerESP(plr)
                        end
                    else
                        destroyPlayerESP(plr)
                    end
                end
            end
        elseif next(espObjects) ~= nil then
            clearAllESP()
        end
        task.wait(0.25)
    end
end)

--// Main Auto Work Loop
trackThread(function()
    while not cleanedUp do
        if State.AutoWork then
            local jobId = JobMap[State.SelectedJob]
            if jobId then
                if State.AutoSpinCar and findOwnedVehicleItem() == nil and (getHandCash() + getBankCash()) >= CAR_CRATE_COST then
                    pcall(tryAutoSpinStarterVehicle, function() return not State.AutoWork end)
                elseif State.AutoATM and getHandCash() >= State.ATMThreshold and getEffectiveATMDepositAmt() > 0 then
                    pcall(depositAtNearestATM, function() return not State.AutoWork end, true)
                elseif LocalPlayer:GetAttribute("Job") ~= jobId then
                    if State.AutoApply then
                        pcall(ensureJob, jobId)
                        task.wait(0.5)
                    else
                        State.Status = "ยังไม่ได้สมัครงาน " .. tostring(jobId)
                        task.wait(1.2)
                    end
                else
                    if jobId == "janitor" then
                        pcall(doJanitorStep)
                    elseif jobId == "shelf_stocker" then
                        pcall(doShelfStockerStep)
                    elseif jobId == "steakhouse_cook" then
                        pcall(doSteakCookStep)
                    end
                end
            end
            task.wait(0.15)
        else
            State.Status = "Idle"
            task.wait(0.35)
        end
    end
end)

trackThread(function()
    while not cleanedUp do
        if State.AutoFish then
            local okF, errF = pcall(doAutoFishStep)
            if not okF then
                State.FishStatus = "Err: " .. tostring(errF):sub(1, 55)
            end
            task.wait(0.15)
        else
            State.FishStatus = "Idle"
            task.wait(0.4)
        end
    end
end)

--// AUTO RESPAWN WATCHER (auto-clicks Respawn when dead & resumes Auto Fish / Auto Work!)
trackThread(function()
    local lastReqT = 0
    while not cleanedUp do
        if State.AutoRespawn then
            local c, _, hum = getChar()
            local isDead = (not c) or (not hum) or hum.Health <= 0 or hum:GetAttribute("IsDead") == true
            local pg = LocalPlayer:FindFirstChild("PlayerGui")
            local ds = pg and pg:FindFirstChild("DeathScreen")
            local dsOpen = ds and ds.Enabled == true
            if isDead then
                hoverVehModel = nil
                hoverVehCF = nil
                setUnderSafetyFloor(nil)
                local btn = ds and ds:FindFirstChild("RespawnButton", true)
                local lbl = btn and btn:FindFirstChildWhichIsA("TextLabel", true)
                local txt = lbl and tostring(lbl.Text) or ""
                if (txt == "Respawn" or (dsOpen and txt ~= "" and not txt:find("%("))) and os.clock() - lastReqT > 1.5 then
                    lastReqT = os.clock()
                    State.FishStatus = "ตาย → กำลังกดเกิดใหม่อัตโนมัติ..."
                    State.Status = State.FishStatus
                    pcall(function() Net.send("death_screen_request_respawn") end)
                    if btn and type(firesignal) == "function" then
                        pcall(firesignal, btn.MouseButton1Click)
                        pcall(firesignal, btn.Activated)
                    end
                    task.wait(1.5)
                end
            end
        end
        task.wait(0.5)
    end
end)

trackConn(LocalPlayer.Idled:Connect(function()
    if cleanedUp or not State.AntiAFK then return end
    pcall(function() VirtualUser:CaptureController() VirtualUser:ClickButton2(Vector2.new()) end)
end))

--// Support S UI
Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/shoppp-eng/keyT/refs/heads/main/raw"))()
Library:SetDefaultTheme("Nebula")

local Window = Library:CreateWindow({
    Name = "Support S",
    Icon = "rbxassetid://100350749665453",
    LoadingTitle = "Support S",
    LoadingSubtitle = "BlockSpin Auto Jobs v1.0",
    ToggleUIKeybind = "RightControl",
    ConfigurationSaving = { Enabled = true, FolderName = "Support S", FileName = "BlockSpinConfig" },
    ToggleButton = { Platform = "Mobile" },
    Home = {
        Title = "Support S  ||  BlockSpin",
        Tier = "Auto Jobs",
        Discord = "https://discord.gg/Hhq5BVkSQ",
        Website = "https://discord.gg/Hhq5BVkSQ",
        Features = false,
        Stats = { "Players", "Session", "FPS", "Ping" },
    },
})

local JobTab = Window:CreateTab({ Name = "ทำงานออโต้", Icon = "rbxassetid://10709769841" })
local WorkBox = JobTab:AddLeftGroupbox({ Name = "Auto Jobs (3 งานหลัก)", Icon = "rbxassetid://10709769841" })
local StatBox = JobTab:AddRightGroupbox({ Name = "สถานะ & วาร์ปไปจุดสมัครงาน", Icon = "rbxassetid://10723375250" })

WorkBox:CreateDropdown({
    Name = "เลือกงานที่ต้องการทำ",
    Options = JobList,
    CurrentOption = { JobList[2] },
    MultipleOptions = false,
    AllowNone = false,
    Flag = "SelectedJob",
    Callback = function(opt)
        State.SelectedJob = type(opt) == "table" and opt[1] or opt
    end,
})

WorkBox:CreateToggle({ Name = "เริ่มทำงานอัตโนมัติ (Auto Work)", CurrentValue = false, Flag = "AutoWork", Callback = function(v) State.AutoWork = v end })
WorkBox:CreateToggle({ Name = "สมัครงานให้อัตโนมัติ (Auto Apply)", CurrentValue = true, Flag = "AutoApply", Callback = function(v) State.AutoApply = v end })
WorkBox:CreateToggle({ Name = "ย่างสเต็ก Perfect อัตโนมัติ (Auto Perfect)", CurrentValue = true, Flag = "AutoPerfectSteak", Callback = function(v) State.AutoPerfectSteak = v end })

WorkBox:CreateDropdown({
    Name = "วิธีเดินทางไปจุดทำงาน",
    Options = { "Run (วิ่งหลบเรียลไทม์)", "TP (วาร์ป)" },
    CurrentOption = { "Run (วิ่งหลบเรียลไทม์)" },
    MultipleOptions = false,
    AllowNone = false,
    Flag = "MoveMode",
    Callback = function(opt)
        State.MoveMode = type(opt) == "table" and opt[1] or opt
    end,
})

WorkBox:CreateToggle({ Name = "แสดงเส้นนำทาง (Path Line น้ำเงิน/ขาว)", CurrentValue = true, Flag = "ShowPathLine", Callback = function(v) State.ShowPathLine = v if not v then clearPathLine() end end })
WorkBox:CreateToggle({ Name = "ไฮไลท์ประตูร้าน (Door ESP สีฟ้า)", CurrentValue = true, Flag = "HighlightDoors", Callback = function(v) State.HighlightDoors = v refreshDoorHighlights() end })
WorkBox:CreateToggle({ Name = "แสดงเส้นเรย์ตรวจจับเรียลไทม์ (9 เส้น)", CurrentValue = false, Flag = "ShowRays", Callback = function(v) State.ShowRays = v if not v then clearDebugRays() end end })

local lblStatus = StatBox:CreateLabel("สถานะ: Idle")
local lblCurJob = StatBox:CreateLabel("งานปัจจุบัน: ไม่มี")
local lblDone = StatBox:CreateLabel("ทำสำเร็จแล้ว: 0 ครั้ง")

for _, jName in ipairs(JobList) do
    local jId = JobMap[jName]
    StatBox:CreateButton({
        Name = "ไปจุดสมัคร -> " .. jName:match("^[^%(]+"),
        Callback = function()
            task.spawn(function()
                local _, pos = findJobBeacon(jId)
                if pos then
                    local c, hrp = getChar()
                    if c and hrp then
                        hrp.AssemblyLinearVelocity = Vector3.zero
                        c:PivotTo(CFrame.new(pos + Vector3.new(0, 3, 0)))
                        notify("Teleport", "วาร์ปมาจุดสมัครงานแล้ว", 2)
                    end
                end
            end)
        end,
    })
end

StatBox:CreateButton({
    Name = "ลาออกจากงานปัจจุบัน (Leave Job)",
    Callback = function()
        State.AutoWork = false
        pcall(function() Net.send("leave_job") end)
        notify("BlockSpin", "ลาออกจากงานแล้ว", 2)
    end,
})

local FishTab = Window:CreateTab({ Name = "ตกปลาออโต้", Icon = "rbxassetid://10723346959" })
local FishBox = FishTab:AddLeftGroupbox({ Name = "Auto Fishing (ตกปลา + ซื้อเหยื่อ)", Icon = "rbxassetid://10723346959" })
local FishStatBox = FishTab:AddRightGroupbox({ Name = "สถานะตกปลา & ปุ่มลัด", Icon = "rbxassetid://10723375250" })

FishBox:CreateDropdown({
    Name = "เลือกจุดตกปลา",
    Options = FishSpotList,
    CurrentOption = { FishSpotList[1] },
    MultipleOptions = false,
    AllowNone = false,
    Flag = "FishSpot",
    Callback = function(opt)
        State.FishSpot = type(opt) == "table" and opt[1] or opt
    end,
})

FishBox:CreateToggle({
    Name = "เริ่มตกปลาอัตโนมัติ (Auto Fish)",
    CurrentValue = false,
    Flag = "AutoFish",
    Callback = function(v)
        State.AutoFish = v
        if v then
            State.AutoWork = false
            setMinigameKeyMode(true)
        else
            setMinigameKeyMode(false)
            task.spawn(function()
                rescueToSurface(resolveFishingSpot().park)
            end)
        end
    end,
})

FishBox:CreateToggle({ Name = "อัปเกรดเบ็ด & เหยื่อดีสุดตามเลเวล (Auto Upgrade)", CurrentValue = true, Flag = "AutoUpgradeGear", Callback = function(v) State.AutoUpgradeGear = v end })

FishBox:CreateToggle({ Name = "ใช้รถมุดใต้ดินอัตโนมัติ (Auto Underground Drive)", CurrentValue = true, Flag = "UseVehicle", Callback = function(v) State.UseVehicle = v end })
FishBox:CreateToggle({ Name = "สุ่มรถ 1 รอบถ้ายังไม่มีรถ ($500)", CurrentValue = true, Flag = "AutoSpinCar", Callback = function(v) State.AutoSpinCar = v end })
FishBox:CreateToggle({ Name = "ตกปลาใต้ดินบนรถ (Underground Fish)", CurrentValue = true, Flag = "FloatVehicleFish", Callback = function(v) State.FloatVehicleFish = v if not v then task.spawn(function() rescueToSurface(resolveFishingSpot().stand) end) end end })
FishBox:CreateSlider({
    Name = "ความเร็วลอยรถ (ช้าลง = ไม่ตกรถ)",
    Range = { 20, 75 },
    Increment = 1,
    CurrentValue = 38,
    Suffix = " studs/s",
    Flag = "VehicleGlideSpeed",
    Callback = function(v) State.VehicleGlideSpeed = v end,
})
FishBox:CreateToggle({ Name = "ซื้อเบ็ด & เหยื่ออัตโนมัติ (Jack's Hardware)", CurrentValue = true, Flag = "AutoBuyBait", Callback = function(v) State.AutoBuyBait = v end })

FishBox:CreateDropdown({
    Name = "ชนิดเหยื่อที่จะซื้ออัตโนมัติ",
    Options = BaitList,
    CurrentOption = { BaitList[1] },
    MultipleOptions = false,
    AllowNone = false,
    Flag = "SelectedBait",
    Callback = function(opt)
        State.SelectedBait = type(opt) == "table" and opt[1] or opt
    end,
})

FishBox:CreateSlider({
    Name = "จำนวนเหยื่อที่ซื้อต่อครั้ง",
    Range = { 1, 50 },
    Increment = 1,
    CurrentValue = 10,
    Suffix = " ชิ้น",
    Flag = "BaitBuyAmount",
    Callback = function(v) State.BaitBuyAmount = v end,
})

FishBox:CreateToggle({ Name = "ขายปลาอัตโนมัติ (Sell Fish)", CurrentValue = true, Flag = "AutoSellFish", Callback = function(v) State.AutoSellFish = v end })
FishBox:CreateSlider({
    Name = "ขายปลาเมื่อครบ (ตัว)",
    Range = { 3, 40 },
    Increment = 1,
    CurrentValue = 10,
    Suffix = " ตัว",
    Flag = "SellFishAt",
    Callback = function(v) State.SellFishAt = v end,
})

local lblFishStatus = FishStatBox:CreateLabel("สถานะตกปลา: Idle")
local lblFishLvl    = FishStatBox:CreateLabel("เลเวลตกปลา: Lv.1 (LilPond)")
local lblFishCaught = FishStatBox:CreateLabel("ตกปลาได้แล้ว: 0 ตัว")
local lblBaitLeft   = FishStatBox:CreateLabel("เหยื่อคงเหลือ: 0 ชิ้น")
local lblFishBag    = FishStatBox:CreateLabel("ปลาในกระเป๋า: 0 ตัว")
local lblCashBank   = FishStatBox:CreateLabel("เงินมือ: $0 | ธนาคาร: $0")

FishStatBox:CreateToggle({
    Name = "ฝากเงินเข้า ATM อัตโนมัติ (Auto ATM)",
    CurrentValue = false,
    Flag = "AutoATM",
    Callback = function(v) State.AutoATM = v end,
})
FishStatBox:CreateSlider({
    Name = "ฝากเมื่อเงินมือถึง ($)",
    Range = { 100, 50000 },
    Increment = 100,
    CurrentValue = 500,
    Suffix = " $",
    Flag = "ATMThreshold",
    Callback = function(v) State.ATMThreshold = v end,
})
FishStatBox:CreateSlider({
    Name = "เหลือเงินติดมือไว้ซื้อเหยื่อ ($)",
    Range = { 0, 5000 },
    Increment = 100,
    CurrentValue = 0,
    Suffix = " $",
    Flag = "ATMKeepHand",
    Callback = function(v) State.ATMKeepHand = v end,
})
FishStatBox:CreateButton({
    Name = "ไปฝากเงินเข้า ATM ทันที",
    Callback = function()
        task.spawn(function()
            local ok = depositAtNearestATM(function() return cleanedUp end)
            notify("Auto ATM", ok and "ฝากเงินเข้าธนาคารเรียบร้อย!" or "เงินมือยังไม่เกินที่ตั้งเหลือไว้", 2.5)
        end)
    end,
})

FishStatBox:CreateButton({
    Name = "ไปจุดตกปลาที่เลือกตอนนี้",
    Callback = function()
        task.spawn(function()
            local spot = resolveFishingSpot()
            travelTo(spot.stand, spot.park, 5.0, function() return cleanedUp end, 120)
        end)
    end,
})

FishStatBox:CreateButton({
    Name = "ไปซื้อเหยื่อทันที (Jack's Hardware)",
    Callback = function()
        task.spawn(function()
            local baitId = resolveBaitToBuy(State.BaitBuyAmount)
            local ok = buyAtHardware(baitId, State.BaitBuyAmount)
            notify("Auto Fish", ok and ("ซื้อ " .. baitId .. " เรียบร้อย!") or "เดินไปร้าน Hardware แล้ว", 2.5)
        end)
    end,
})

FishStatBox:CreateButton({
    Name = "ไปขายปลาทั้งหมดทันที",
    Callback = function()
        task.spawn(function()
            sellAllFishTrip()
            notify("Auto Fish", "ขายปลาเรียบร้อย!", 2.5)
        end)
    end,
})

trackThread(function()
    while not cleanedUp do
        pcall(function()
            if lblStatus.Set then
                local cur = tostring(LocalPlayer:GetAttribute("Job") or "ไม่มี")
                lblStatus:Set("สถานะ: " .. State.Status)
                lblCurJob:Set("งานปัจจุบัน: " .. cur)
                lblDone:Set("ทำสำเร็จแล้ว: " .. tostring(State.Completed) .. " ครั้ง")
            end
            if lblFishStatus.Set then
                local curSpot = resolveFishingSpot()
                lblFishStatus:Set("สถานะตกปลา: " .. State.FishStatus)
                lblFishLvl:Set(string.format("เลเวลตกปลา: Lv.%d (%s)", getFishingLevel(), curSpot.id))
                lblFishCaught:Set("ตกปลาได้แล้ว: " .. tostring(State.FishCaught) .. " ตัว")
                lblBaitLeft:Set("เหยื่อคงเหลือ: " .. tostring(getTotalBaitCount()) .. " ชิ้น")
                lblFishBag:Set("ปลาในกระเป๋า: " .. tostring(getFishBagCount()) .. " ตัว")
                local bankCash = (type(Data.money) == "table" and tonumber(Data.money.bank)) or 0
                lblCashBank:Set(string.format("เงินมือ: $%d | ธนาคาร: $%d", math.floor(getHandCash()), math.floor(bankCash)))
            end
        end)
        task.wait(0.6)
    end
end)

local ESPTab = Window:CreateTab({ Name = "ESP", Icon = "rbxassetid://10723346959" })
local ESPBox = ESPTab:AddLeftGroupbox({ Name = "Player ESP (มองผู้เล่น)", Icon = "rbxassetid://10723346959" })

ESPBox:CreateToggle({
    Name = "เปิด ESP ผู้เล่น (Player ESP)",
    CurrentValue = false,
    Flag = "ESPEnabled",
    Callback = function(v)
        State.ESPEnabled = v
        if not v then clearAllESP() end
    end,
})
ESPBox:CreateToggle({ Name = "ไฮไลท์ตัวละคร (สีแดงเมื่อถืออาวุธ)", CurrentValue = true, Flag = "ESPHighlight", Callback = function(v) State.ESPHighlight = v end })
ESPBox:CreateToggle({ Name = "แสดงชื่อ + ระยะห่าง + เลือด (HP)", CurrentValue = true, Flag = "ESPInfo", Callback = function(v) State.ESPInfo = v end })
ESPBox:CreateToggle({ Name = "แสดงของ/อาวุธที่ถือในมือ", CurrentValue = true, Flag = "ESPShowTool", Callback = function(v) State.ESPShowTool = v end })
ESPBox:CreateSlider({
    Name = "ระยะการมองเห็น ESP",
    Range = { 100, 1500 },
    Increment = 50,
    CurrentValue = 600,
    Suffix = " m",
    Flag = "ESPMaxDist",
    Callback = function(v) State.ESPMaxDist = v end,
})

local SettingsTab = Window:CreateTab({ Name = "Settings", Icon = "rbxassetid://10734950309" })
SettingsTab:CreateConfigManager({ Name = "Configs", Side = "Left" })
SettingsTab:CreateThemeManager({ Name = "Themes", Side = "Right" })
local SysBox = SettingsTab:AddRightGroupbox({ Name = "System", Icon = "rbxassetid://10734923549" })
SysBox:CreateToggle({ Name = "เกิดใหม่อัตโนมัติเมื่อตาย (Auto Respawn)", CurrentValue = true, Flag = "AutoRespawn", Callback = function(v) State.AutoRespawn = v end })
SysBox:CreateToggle({ Name = "Anti-AFK", CurrentValue = true, Flag = "AntiAFK", Callback = function(v) State.AntiAFK = v end })
SysBox:CreateButton({
    Name = "Unload Support S",
    Callback = function() if type(genv._SupportS_BlockSpin_Cleanup) == "function" then genv._SupportS_BlockSpin_Cleanup() end end,
})

genv._SupportS_BlockSpin_Cleanup = function()
    if cleanedUp then return end
    cleanedUp = true
    State.AutoWork = false
    State.AutoFish = false
    setMinigameKeyMode(false)
    pcall(function() rescueToSurface(resolveFishingSpot().park) end)
    setSprint(false)
    releaseDriveKeys()
    pcall(function() debugFolder:Destroy() end)
    pcall(function() pathLineFolder:Destroy() end)
    clearDoorHighlights()
    clearAllESP()
    for _, c in ipairs(connections) do pcall(function() c:Disconnect() end) end
    for _, t in ipairs(threads) do pcall(task.cancel, t) end
    if Library and type(Library.Destroy) == "function" then pcall(function() Library:Destroy() end) end
    genv._SupportS_BlockSpin_Cleanup = nil
end

notify("Support S || BlockSpin", "โหลดระบบทำงานออโต้ (3 งานหลัก) เรียบร้อย!", 3.5)
