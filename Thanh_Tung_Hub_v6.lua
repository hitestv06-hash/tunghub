-- Thanh Tùng Hub v6 (Bay thông minh chống giật về + Bát Quái Trận 3D)
-- Tự động chạy 100% khi execute
-- Giữ nguyên Đồ thị Bounty Realtime + Chế độ Bát Quái Trận + Animation Menu + ESP dây nối & đếm PvP địch

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")
local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")
local VirtualUser = game:GetService("VirtualUser")
local VirtualInputManager = game:GetService("VirtualInputManager")
local HttpService = game:GetService("HttpService")

local LocalPlayer = Players.LocalPlayer

-- Mobile / Executor compatibility wrappers
local function getEnv()
    if type(getgenv) == "function" then
        local ok, env = pcall(getgenv)
        if ok and type(env) == "table" then
            return env
        end
    end
    return _G
end
local env = getEnv()

local function isMobileDevice()
    local uis = game:GetService("UserInputService")
    local ok, touch = pcall(function() return uis.TouchEnabled end)
    return ok and touch == true
end

local function safeDrawingNew(className)
    if type(Drawing) == "table" and type(Drawing.new) == "function" then
        local ok, obj = pcall(Drawing.new, className)
        if ok and obj then
            return obj
        end
    end
    return nil
end

local function safeHttpGet(url)
    if type(game.HttpGet) == "function" then
        local ok, res = pcall(function() return game:HttpGet(url) end)
        if ok and type(res) == "string" and #res > 0 then
            return res
        end
    end
    local req = (type(syn) == "table" and syn.request) or (type(http) == "table" and http.request) or request or http_request
    if type(req) == "function" then
        local ok, resp = pcall(req, { Url = url, Method = "GET" })
        if ok and type(resp) == "table" and type(resp.Body) == "string" and #resp.Body > 0 then
            return resp.Body
        end
    end
    return nil
end

local function safeSendKey(isDown, keyCode)
    if type(VirtualInputManager) == "userdata" or type(VirtualInputManager) == "table" then
        local ok = pcall(function()
            VirtualInputManager:SendKeyEvent(isDown, keyCode, false, game)
        end)
        if ok then return true end
    end
    local vim2 = game:FindFirstChild("VirtualInputManager")
    if vim2 and type(vim2.SendKeyEvent) == "function" then
        local ok = pcall(function()
            vim2:SendKeyEvent(isDown, keyCode, false, game)
        end)
        if ok then return true end
    end
    return false
end

local function safeM1Click()
    local cam = workspace.CurrentCamera
    local vp = cam and cam.ViewportSize or Vector2.new(640, 360)
    local cx, cy = math.floor(vp.X * 0.5), math.floor(vp.Y * 0.5)

    if type(VirtualInputManager) == "userdata" or type(VirtualInputManager) == "table" then
        local ok = pcall(function()
            VirtualInputManager:SendMouseButtonEvent(cx, cy, 0, true, game, 0)
            task.wait(0.02)
            VirtualInputManager:SendMouseButtonEvent(cx, cy, 0, false, game, 0)
        end)
        if ok then return end
    end

    pcall(function()
        VirtualUser:CaptureController()
        VirtualUser:ClickButton1(Vector2.new(cx, cy))
    end)

    local char = LocalPlayer.Character
    if char then
        for _, item in ipairs(char:GetChildren()) do
            if item:IsA("Tool") and type(item.Activate) == "function" then
                pcall(function() item:Activate() end)
            end
        end
    end
end

local function makeDraggable(frame, handle)
    handle = handle or frame
    local UserInputService = game:GetService("UserInputService")
    local dragging = false
    local dragInput = nil
    local dragStart = nil
    local startPos = nil

    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = frame.Position
            dragInput = input

            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                end
            end)
        end
    end)

    handle.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end)

    UserInputService.InputChanged:Connect(function(input)
        if dragging and input == dragInput and dragStart and startPos then
            local delta = input.Position - dragStart
            frame.Position = UDim2.new(
                startPos.X.Scale,
                startPos.X.Offset + delta.X,
                startPos.Y.Scale,
                startPos.Y.Offset + delta.Y
            )
        end
    end)
end

-- Dọn phiên cũ nếu execute lại (học thói quen Cleanup của Meyy)
if env._ThanhTungV4Cleanup then
    pcall(env._ThanhTungV4Cleanup)
end
env._ThanhTungV4Session = (env._ThanhTungV4Session or 0) + 1
local currentSession = env._ThanhTungV4Session

local okRun, runErr = pcall(function()

local Config = {
    Enabled = true,
    Team = "Pirates", -- "Pirates" hoặc "Marines"
    EnablePvP = true,
    AutoBuso = true,
    AutoKen = true,
    EquipAccessory = "Pilot Helmet", -- Ví dụ: "Pilot Helmet", "Pale Scarf", hoặc "" để tắt

    -- Giao diện & Hiển thị
    DisplayMode = "Chart", -- "Chart" (Đồ thị Bounty) hoặc "Bagua" (Bát Quái Trận)
    MenuAnimation = true,
    ShowPvPEnemyESP = true,
    ShowPvPEnemyCount = true,

    -- Logic Target
    TargetMode = "Nearest", -- "Nearest" hoặc "Highest Bounty"
    MinTargetBounty = 0,
    MaxTargetBounty = 0, -- 0 = không giới hạn trên
    StopAtBounty = 0,
    SkipAllies = true,
    SkipSeatedPlayers = true,
    SkipArenaAndSpecialState = true,
    TargetTimeout = 40,
    BlacklistDuration = 75,

    -- Di chuyển thông minh v6 (điều khiển vận tốc vật lý, chống giật về, Anti-Stuck, SkyHop)
    MoveSpeed = 340,           -- Tốc độ bay tối đa (studs/s)
    FlyMinSpeed = 90,          -- Tốc độ sàn khi bị giật về nhiều
    FlyAccel = 1800,           -- Giới hạn gia tốc (studs/s²): vận tốc đổi mượt, không nhảy bậc
    FlyBrakeGain = 6,          -- Hệ số phanh khi vào gần điểm đến (lớn = phanh gắt)
    FlyLeadTime = 0.05,        -- Dự đoán vị trí mục tiêu trước (giây) — chưa hiệu chỉnh, đặt 0 để tắt
    FlyOrbitSpeed = 3.6,       -- Tốc độ quay quanh mục tiêu (rad/s)
    FlyEvasive = true,         -- Tự đảo chiều quỹ đạo ngẫu nhiên để khó bị nhắm
    FlySnapbackDistance = 14,  -- Lệch quá ngần này studs so với dự kiến = coi là bị server kéo giật về
    FlyRecoverRate = 0.25,     -- Tốc độ hồi sau khi ổn định (hệ số mỗi giây)
    Bagua3DQuality = isMobileDevice() and "Low" or "High", -- "High" hoặc "Low" (máy yếu: giảm chi tiết 3D)
    OrbitDistance = 6.5,
    HeightOffset = 2.5,
    SkyHopEnabled = true,
    SkyHopHealthPercent = 35,
    SkyHopHeight = 220, -- Độ cao né máu thấp an toàn không bị bay mất dấu quá xa
    AntiStuckEnabled = true,

    -- Chiến đấu & Kỹ năng
    SkillRange = 55,
    AutoM1 = true,
    M1Weapon = "Melee",
    M1Interval = 0.11,
    AutoV3 = true,
    V3HealthPercent = 65,

    -- Server Hop thông minh
    AutoHop = true,
    HopNoTargetSeconds = 10,
    HopMinPlayers = 7,
    HopMaxPlayers = 11,
    MaxVisitedServers = 20,

    -- Cấu hình Skill theo từng loại vũ khí
    Categories = {
        Melee = {
            Enable = true,
            Skills = {
                Z = { Enable = true, Priority = 2, Count = 2, CountInterval = 0.05, DelayChange = 0.10 },
                X = { Enable = true, Priority = 1, Count = 2, CountInterval = 0.05, DelayChange = 0.10 },
                C = { Enable = true, Priority = 3, Count = 2, CountInterval = 0.05, DelayChange = 0.12 },
            }
        },
        Sword = {
            Enable = true,
            Skills = {
                Z = { Enable = true, Priority = 4, Count = 2, CountInterval = 0.05, DelayChange = 0.10 },
                X = { Enable = true, Priority = 5, Count = 2, CountInterval = 0.05, DelayChange = 0.12 },
            }
        },
        Fruit = {
            Enable = true,
            Skills = {
                Z = { Enable = true, Priority = 7, Count = 2, CountInterval = 0.05, DelayChange = 0.10 },
                X = { Enable = true, Priority = 6, Count = 2, CountInterval = 0.05, DelayChange = 0.10 },
                C = { Enable = true, Priority = 8, Count = 2, CountInterval = 0.05, DelayChange = 0.12 },
                V = { Enable = true, Priority = 9, Count = 2, CountInterval = 0.05, DelayChange = 0.15 },
            }
        },
        Gun = {
            Enable = false,
            Skills = {
                Z = { Enable = true, Priority = 10, Count = 2, CountInterval = 0.05, DelayChange = 0.10 },
                X = { Enable = true, Priority = 11, Count = 2, CountInterval = 0.05, DelayChange = 0.10 },
            }
        }
    }
}

local ToolTipMap = {
    Melee = "Melee",
    Sword = "Sword",
    Gun = "Gun",
    Fruit = "Blox Fruit"
}

local State = {
    CurrentTarget = nil,
    TargetStartTime = 0,
    NoTargetStart = 0,
    Blacklist = {},
    VisitedServers = {},
    OrbitAngle = 0,
    BaguaRotation = 0,
    PvPEnemyCount = 0,
    LastEquipTick = 0,
    LastAccessoryTick = 0,
    LastBusoTick = 0,
    LastKenTick = 0,
    LastM1Tick = 0,
    LastV3Tick = 0,
    LastPvPTick = 0,
    LastMovePos = nil,
    LastMoveTick = os.clock(),
    StatusText = "Đang khởi tạo...",
    IsCasting = false,
    IsHopping = false,
    MenuCollapsed = false,
    StartTime = os.clock(),
    StartBounty = nil,
    BountyHistory = {},
    MaxHistoryPoints = 24,
    AvatarCache = {}
}

-- Lưu/đọc server đã hop để tránh hop trùng
local VisitedFile = "ThanhTungHub_VisitedServers.json"
local function loadVisitedServers()
    if type(isfile) == "function" and type(readfile) == "function" then
        local existsOk, exists = pcall(isfile, VisitedFile)
        if existsOk and exists then
            local readOk, raw = pcall(readfile, VisitedFile)
            if readOk and type(raw) == "string" then
                local ok, data = pcall(function()
                    return HttpService:JSONDecode(raw)
                end)
                if ok and type(data) == "table" then
                    State.VisitedServers = data
                end
            end
        end
    end
end

local function saveVisitedServer(jobId)
    if not jobId or jobId == "" then return end
    for _, id in ipairs(State.VisitedServers) do
        if id == jobId then return end
    end
    table.insert(State.VisitedServers, 1, jobId)
    while #State.VisitedServers > Config.MaxVisitedServers do
        table.remove(State.VisitedServers)
    end
    if type(writefile) == "function" then
        pcall(function()
            writefile(VisitedFile, HttpService:JSONEncode(State.VisitedServers))
        end)
    end
end

loadVisitedServers()
saveVisitedServer(game.JobId)

-- Lấy Bounty / Honor hiện tại
local function getBounty(plr)
    if not plr then return 0 end
    local ls = plr:FindFirstChild("leaderstats")
    if not ls then return 0 end
    local stat = ls:FindFirstChild("Bounty/Honor") or ls:FindFirstChild("Bounty") or ls:FindFirstChild("Honor")
    return (stat and tonumber(stat.Value)) or 0
end

local function formatNumber(n)
    local sign = n < 0 and "-" or ""
    local absVal = math.abs(math.floor(n))
    if absVal >= 1000000 then
        return string.format("%s%.2fM", sign, absVal / 1000000)
    elseif absVal >= 1000 then
        return string.format("%s%.1fK", sign, absVal / 1000)
    end
    return sign .. tostring(absVal)
end

local function formatCommaNumber(n)
    local sign = n < 0 and "-" or ""
    local s = tostring(math.abs(math.floor(n)))
    local result = s
    while true do
        local k
        result, k = string.gsub(result, "^(-?%d+)(%d%d%d)", "%1,%2")
        if k == 0 then break end
    end
    return sign .. result
end

local function getPlayerAvatar(userId)
    if not userId then return "" end
    if State.AvatarCache[userId] then
        return State.AvatarCache[userId]
    end
    local ok, content = pcall(function()
        return Players:GetUserThumbnailAsync(userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
    end)
    if ok and type(content) == "string" then
        State.AvatarCache[userId] = content
        return content
    end
    return ""
end

local function getWaterSafeY()
    local map = workspace:FindFirstChild("Map")
    local water = map and map:FindFirstChild("WaterBase-Plane")
    if water and water:IsA("BasePart") then
        return water.Position.Y + (water.Size.Y * 0.5) + 3
    end
    return 15
end

-- ============================================================================
-- HỆ THỐNG BAY THÔNG MINH v6
--  • Điều khiển bằng VẬN TỐC VẬT LÝ (LinearVelocity + AlignOrientation, dự phòng BodyVelocity + BodyGyro)
--    thay vì ghi CFrame/Tween mỗi frame → server thấy chuyển động liên tục, hợp lý nên ít bị kéo giật về.
--  • Giới hạn GIA TỐC: vận tốc đổi mượt, không có bước nhảy đột ngột.
--  • Bộ điều tốc thích nghi: phát hiện bị kéo giật về → dừng 0.3s, giảm tốc, hồi dần; giật nhiều → chế độ thận trọng.
--  • Dự đoán vị trí mục tiêu (lead) + cộng vận tốc mục tiêu/quỹ đạo → bám sát khi mục tiêu chạy.
--  • Phanh tỉ lệ khoảng cách → không vượt quá điểm đến; quỹ đạo tự đảo chiều để khó bị nhắm.
--  • Chống kẹt thật sự: chỉ kích hoạt khi bản thân không di chuyển được (không phải khi mục tiêu chạy nhanh).
--  • Giữ nguyên chỗ (hover) giữa hai mục tiêu để không rơi/giật.
-- ============================================================================
local FLIGHT_NAMES = {
    Att = "TT_FlyAtt",
    Lin = "TT_FlyVel",
    Align = "TT_FlyAlign",
    Body = "TT_FlyBV",
    Gyro = "TT_FlyBG",
}

local Flight = {
    Hrp = nil, Att = nil, Lin = nil, Align = nil, Body = nil, Gyro = nil,
    Kind = "None",        -- "Constraint" | "Body" | "None"
    Mode = "Idle",        -- "Idle" | "Approach" | "Orbit" | "Hold" | "Hover"
    Vel = Vector3.zero,   -- vận tốc lệnh hiện tại (đã giới hạn gia tốc)
    SpeedScale = 1,       -- hệ số tốc độ thích nghi (giảm khi bị giật về, hồi dần)
    Snapbacks = 0,
    LastSnapback = -math.huge,
    RecentSnaps = {},
    HoldUntil = 0,
    ClimbUntil = 0,
    CautiousUntil = 0,
    LastPos = nil,
    LastCmdSpeed = 0,
    LastActive = -math.huge,
    TargetRef = nil,
    TargetPrev = nil,
    TargetVel = Vector3.zero,
    ProgressPos = nil,
    ProgressTick = 0,
    OrbitDir = 1,
    NextOrbitFlip = 0,
    PreparedHum = nil,
    ErrCount = 0,
}

local FALL_STATES = {
    Enum.HumanoidStateType.FallingDown,
    Enum.HumanoidStateType.Ragdoll,
    Enum.HumanoidStateType.Physics,
    Enum.HumanoidStateType.GettingUp,
    Enum.HumanoidStateType.Freefall,
}

local function destroyFlightInstances()
    for _, key in ipairs({ "Lin", "Align", "Body", "Gyro", "Att" }) do
        local inst = Flight[key]
        if inst then
            pcall(function() inst:Destroy() end)
        end
        Flight[key] = nil
    end
    Flight.Kind = "None"
    Flight.Hrp = nil
end

-- Xóa mảnh còn sót của phiên chạy cũ (tránh vật cản vận tốc "ma" đẩy nhân vật bay mãi)
local function purgeStaleFlight(char)
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    for _, inst in ipairs(hrp:GetChildren()) do
        for _, name in pairs(FLIGHT_NAMES) do
            if inst.Name == name then
                pcall(function() inst:Destroy() end)
                break
            end
        end
    end
end
pcall(purgeStaleFlight, LocalPlayer.Character)

local function ensureFlightRig(hrp)
    if Flight.Hrp == hrp and hrp.Parent then
        local live = (Flight.Kind == "Constraint" and Flight.Lin and Flight.Lin.Parent == hrp)
            or (Flight.Kind == "Body" and Flight.Body and Flight.Body.Parent == hrp)
        if live then return true end
    end

    destroyFlightInstances()
    purgeStaleFlight(hrp.Parent)
    Flight.Hrp = hrp
    Flight.LastPos = nil
    Flight.ProgressPos = nil
    Flight.Vel = hrp.AssemblyLinearVelocity

    local okConstraint = pcall(function()
        local att = Instance.new("Attachment")
        att.Name = FLIGHT_NAMES.Att
        att.Parent = hrp
        Flight.Att = att

        local lin = Instance.new("LinearVelocity")
        lin.Name = FLIGHT_NAMES.Lin
        lin.Attachment0 = att
        lin.RelativeTo = Enum.ActuatorRelativeTo.World
        lin.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
        lin.ForceLimitsEnabled = false
        lin.MaxForce = 1e9
        lin.VectorVelocity = hrp.AssemblyLinearVelocity
        lin.Parent = hrp
        Flight.Lin = lin

        local align = Instance.new("AlignOrientation")
        align.Name = FLIGHT_NAMES.Align
        align.Mode = Enum.OrientationAlignmentMode.OneAttachment
        align.Attachment0 = att
        align.RigidityEnabled = false
        align.MaxTorque = 1e9
        align.MaxAngularVelocity = 1e5
        align.Responsiveness = 60
        align.CFrame = hrp.CFrame.Rotation
        align.Parent = hrp
        Flight.Align = align

        Flight.Kind = "Constraint"
    end)
    if okConstraint then return true end

    -- Dự phòng cho executor/phiên bản không hỗ trợ constraint mới
    destroyFlightInstances()
    Flight.Hrp = hrp
    Flight.LastPos = nil
    Flight.Vel = hrp.AssemblyLinearVelocity
    local okBody = pcall(function()
        local bv = Instance.new("BodyVelocity")
        bv.Name = FLIGHT_NAMES.Body
        bv.MaxForce = Vector3.new(1e9, 1e9, 1e9)
        bv.P = 1e5
        bv.Velocity = hrp.AssemblyLinearVelocity
        bv.Parent = hrp
        Flight.Body = bv

        local bg = Instance.new("BodyGyro")
        bg.Name = FLIGHT_NAMES.Gyro
        bg.MaxTorque = Vector3.new(1e9, 1e9, 1e9)
        bg.P = 1e5
        bg.D = 1e3
        bg.CFrame = hrp.CFrame.Rotation
        bg.Parent = hrp
        Flight.Gyro = bg

        Flight.Kind = "Body"
    end)
    if okBody then return true end

    destroyFlightInstances()
    return false
end

local function applyFlightCommand(vel, faceCF)
    if Flight.Kind == "Constraint" then
        Flight.Lin.VectorVelocity = vel
        if faceCF then Flight.Align.CFrame = faceCF end
    elseif Flight.Kind == "Body" then
        Flight.Body.Velocity = vel
        if faceCF then Flight.Gyro.CFrame = faceCF end
    end
end

local function clearMover()
    local hrp = Flight.Hrp
    destroyFlightInstances()
    Flight.Mode = "Idle"
    Flight.Vel = Vector3.zero
    Flight.LastPos = nil
    Flight.TargetPrev = nil
    Flight.TargetRef = nil
    Flight.TargetVel = Vector3.zero
    Flight.ProgressPos = nil
    if hrp and hrp.Parent then
        pcall(function() hrp.AssemblyLinearVelocity = Vector3.zero end)
    end
end

local function restoreHumanoidStates(char)
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not hum then return end
    if hum.PlatformStand then
        hum.PlatformStand = false
    end
    if Flight.PreparedHum then
        Flight.PreparedHum = nil
        for _, st in ipairs(FALL_STATES) do
            pcall(function() hum:SetStateEnabled(st, true) end)
        end
    end
end

local function prepareHumanoid(hum)
    if Flight.PreparedHum ~= hum then
        Flight.PreparedHum = hum
        for _, st in ipairs(FALL_STATES) do
            pcall(function() hum:SetStateEnabled(st, false) end)
        end
    end
    if not hum.PlatformStand then
        hum.PlatformStand = true
    end
end

-- CFrame nhìn về mục tiêu, an toàn khi hướng nhìn trùng trục Y hoặc quá gần
local function safeLookAt(pos, look, fallbackRotation)
    local d = look - pos
    if d.Magnitude < 0.05 then
        return CFrame.new(pos) * fallbackRotation
    end
    if math.abs(d.Unit.Y) > 0.995 then
        return CFrame.lookAt(pos, look, Vector3.new(0, 0, -1))
    end
    return CFrame.lookAt(pos, look)
end

local function flightStep(hrp, targetHrp, frameDt, radius, yOffset, minY)
    local now = os.clock()
    local dt = math.clamp(frameDt, 1 / 240, 0.1)
    if not ensureFlightRig(hrp) then return false end

    local cur = hrp.Position
    Flight.LastActive = now

    -- 1) Phát hiện bị server kéo giật về: lệch vị trí lớn hơn mức vận tốc lệnh cho phép
    if Flight.LastPos and now >= Flight.HoldUntil then
        local disp = (cur - Flight.LastPos).Magnitude
        local allowed = Flight.LastCmdSpeed * math.min(frameDt, 1) * 1.5 + Config.FlySnapbackDistance
        if disp > allowed then
            Flight.Snapbacks = Flight.Snapbacks + 1
            Flight.LastSnapback = now
            table.insert(Flight.RecentSnaps, now)
            while Flight.RecentSnaps[1] and now - Flight.RecentSnaps[1] > 8 do
                table.remove(Flight.RecentSnaps, 1)
            end
            local minScale = math.clamp(Config.FlyMinSpeed / math.max(Config.MoveSpeed, 1), 0.1, 1)
            Flight.SpeedScale = math.max(minScale, Flight.SpeedScale * 0.7)
            Flight.Vel = Vector3.zero
            Flight.HoldUntil = now + 0.3
            Flight.ProgressPos = nil
            if #Flight.RecentSnaps >= 3 then
                Flight.CautiousUntil = now + 8
            end
        end
    end

    -- 2) Hồi tốc độ dần khi đã ổn định
    if Flight.SpeedScale < 1 and now - Flight.LastSnapback > 2 then
        Flight.SpeedScale = math.min(1, Flight.SpeedScale + Config.FlyRecoverRate * dt)
    end
    local cap = math.max(Config.FlyMinSpeed, Config.MoveSpeed * Flight.SpeedScale)
    if now < Flight.CautiousUntil then
        cap = math.min(cap, Config.FlyMinSpeed * 1.4)
    end

    -- 3) Vận tốc mục tiêu (làm mượt) + dự đoán vị trí
    local tp = targetHrp.Position
    if Flight.TargetRef ~= targetHrp then
        Flight.TargetRef = targetHrp
        Flight.TargetPrev = nil
        Flight.TargetVel = Vector3.zero
    end
    if Flight.TargetPrev then
        local raw = (tp - Flight.TargetPrev) / dt
        if raw.Magnitude > 900 then
            Flight.TargetVel = Vector3.zero -- mục tiêu dịch chuyển tức thời, không ngoại suy
        else
            Flight.TargetVel = Flight.TargetVel:Lerp(raw, 1 - math.exp(-10 * dt))
        end
    end
    Flight.TargetPrev = tp
    local lead = Flight.TargetVel * Config.FlyLeadTime
    if lead.Magnitude > 25 then
        lead = lead.Unit * 25
    end
    local center = tp + lead

    -- 4) Quỹ đạo (tự đảo chiều ngẫu nhiên để khó bị nhắm)
    if Config.FlyEvasive and now >= Flight.NextOrbitFlip then
        if Flight.NextOrbitFlip > 0 and math.random() < 0.6 then
            Flight.OrbitDir = -Flight.OrbitDir
        end
        Flight.NextOrbitFlip = now + 3.5 + math.random() * 3.5
    end
    State.OrbitAngle = (State.OrbitAngle + Flight.OrbitDir * dt * Config.FlyOrbitSpeed) % (math.pi * 2)
    local ca, sa = math.cos(State.OrbitAngle), math.sin(State.OrbitAngle)
    local goal = center + Vector3.new(ca * radius, yOffset, sa * radius)
    if goal.Y < minY then
        goal = Vector3.new(goal.X, minY, goal.Z)
    end
    local orbitVel = Vector3.new(-sa, 0, ca) * (radius * Config.FlyOrbitSpeed * Flight.OrbitDir)

    -- 5) Vận tốc mong muốn: P-control có phanh + feedforward (vận tốc mục tiêu & quỹ đạo khi đã vào gần)
    local err = goal - cur
    local dist = err.Magnitude
    local desired = Vector3.zero
    if dist > 0.01 then
        desired = err.Unit * math.min(cap, dist * Config.FlyBrakeGain)
    end
    local near = math.clamp(1 - (dist - 25) / 60, 0, 1)
    desired = desired + (Flight.TargetVel + orbitVel) * near
    if desired.Magnitude > cap then
        desired = desired.Unit * cap
    end

    local holding = now < Flight.HoldUntil
    if holding then
        desired = Vector3.zero
    end
    if now < Flight.ClimbUntil then
        desired = desired + Vector3.new(0, 140, 0)
    end
    if cur.Y < minY then
        desired = Vector3.new(desired.X, math.max(desired.Y, (minY - cur.Y) * 8 + 10), desired.Z)
    end

    -- 6) Giới hạn gia tốc → vận tốc đổi mượt như chuyển động thật
    local delta = desired - Flight.Vel
    local maxDelta = Config.FlyAccel * dt
    if delta.Magnitude > maxDelta then
        delta = delta.Unit * maxDelta
    end
    Flight.Vel = Flight.Vel + delta

    applyFlightCommand(Flight.Vel, safeLookAt(cur, tp, hrp.CFrame.Rotation))

    -- 7) Chống kẹt thật: sau 1.5s mà mình gần như không nhúc nhích dù còn xa → vọt lên + đảo chiều
    if Config.AntiStuckEnabled and not holding then
        if not Flight.ProgressPos then
            Flight.ProgressPos = cur
            Flight.ProgressTick = now
        elseif now - Flight.ProgressTick >= 1.5 then
            if dist > 25 and cap > 50 and (cur - Flight.ProgressPos).Magnitude < 10 then
                Flight.ClimbUntil = now + 0.6
                Flight.OrbitDir = -Flight.OrbitDir
            end
            Flight.ProgressPos = cur
            Flight.ProgressTick = now
        end
    end

    Flight.LastPos = cur
    Flight.LastCmdSpeed = Flight.Vel.Magnitude
    if holding then
        Flight.Mode = "Hold"
    elseif dist > 45 then
        Flight.Mode = "Approach"
    else
        Flight.Mode = "Orbit"
    end
    return true
end

-- Giữ nguyên chỗ giữa hai mục tiêu: giảm vận tốc về 0 rồi đứng yên (không rơi, không giật)
local function hoverStep(hrp, frameDt)
    local dt = math.clamp(frameDt, 1 / 240, 0.1)
    if not ensureFlightRig(hrp) then return end
    local delta = -Flight.Vel
    local maxDelta = Config.FlyAccel * dt
    if delta.Magnitude > maxDelta then
        delta = delta.Unit * maxDelta
    end
    Flight.Vel = Flight.Vel + delta
    applyFlightCommand(Flight.Vel, nil)
    Flight.LastPos = hrp.Position
    Flight.LastCmdSpeed = Flight.Vel.Magnitude
    Flight.Mode = "Hover"
end

local function getFlightInfoText()
    if Flight.Mode == "Idle" then return "" end
    local txt = string.format("  •  Bay %d%%", math.floor(Flight.SpeedScale * 100 + 0.5))
    if Flight.Snapbacks > 0 then
        txt = txt .. string.format(" (giật %d)", Flight.Snapbacks)
    end
    return txt
end

-- ============================================================================
-- LOGIC LỌC MỤC TIÊU & ĐẾM ĐỊCH BẬT PVP (HỌC TỪ MEYY)
-- ============================================================================
local function isAlly(plr)
    if not Config.SkipAllies then return false end
    local myChar = LocalPlayer.Character
    if myChar and CollectionService:HasTag(myChar, "Ally" .. plr.Name) then
        return true
    end
    if CollectionService:HasTag(LocalPlayer, "Ally" .. plr.Name) and CollectionService:HasTag(plr, "Ally" .. LocalPlayer.Name) then
        return true
    end
    return false
end

local function isPlayerSeated(char, hum)
    if not Config.SkipSeatedPlayers then return false end
    if hum and hum.SeatPart ~= nil then return true end
    for _, part in ipairs(char:GetChildren()) do
        if part:IsA("BasePart") then
            local weld = part:FindFirstChild("SeatWeld")
            if weld and weld:IsA("Weld") then
                return true
            end
        end
    end
    return false
end

local function isInArenaOrSpecial(plr, char)
    if not Config.SkipArenaAndSpecialState then return false end
    if plr:GetAttribute("IslandRaiding") == true or char:GetAttribute("IslandRaiding") == true then
        return true
    end
    if char:GetAttribute("InCutscene") == true or char:GetAttribute("InArena") == true then
        return true
    end
    if plr:FindFirstChild("CurrentArena") or plr:FindFirstChild("SelectingArena") then
        return true
    end
    if CollectionService:HasTag(plr, "PvpSessionComponent") or CollectionService:HasTag(char, "PvpSessionComponent") then
        return true
    end
    local stateAttr = plr:GetAttribute("State") or char:GetAttribute("State")
    if stateAttr == "Playing" or stateAttr == "Waiting" or stateAttr == "Starting" then
        return true
    end
    return false
end

local function isPvPEnemy(plr)
    if not plr or plr == LocalPlayer then return false end
    if isAlly(plr) then return false end

    local char = plr.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not char or not hum or hum.Health <= 0 then return false end

    if plr:GetAttribute("PvpDisabled") == true or char:GetAttribute("PvpDisabled") == true then
        return false
    end
    if plr:GetAttribute("InSafeZone") == true or char:GetAttribute("InSafeZone") == true then
        return false
    end
    if char:FindFirstChild("TempSafeZone") or char:FindFirstChildOfClass("ForceField") then
        return false
    end
    return true
end

local function countPvPEnemies()
    local total = 0
    for _, plr in ipairs(Players:GetPlayers()) do
        if isPvPEnemy(plr) then
            total = total + 1
        end
    end
    State.PvPEnemyCount = total
    return total
end

local function isValidTarget(plr)
    if not plr or plr == LocalPlayer then return false end

    local expire = State.Blacklist[plr.UserId]
    if expire and os.clock() < expire then
        return false
    end

    local char = plr.Character
    if not char then return false end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hrp or not hum or hum.Health <= 0 then return false end

    if not isPvPEnemy(plr) then
        return false
    end
    if isPlayerSeated(char, hum) or isInArenaOrSpecial(plr, char) then
        return false
    end

    local bounty = getBounty(plr)
    if Config.MinTargetBounty > 0 and bounty < Config.MinTargetBounty then
        return false
    end
    if Config.MaxTargetBounty > 0 and bounty > Config.MaxTargetBounty then
        return false
    end

    return true
end

local function pickTarget()
    local myChar = LocalPlayer.Character
    local myHrp = myChar and myChar:FindFirstChild("HumanoidRootPart")
    if not myHrp then return nil end

    local bestTarget = nil
    local bestScore = (Config.TargetMode == "Nearest") and math.huge or -1

    for _, plr in ipairs(Players:GetPlayers()) do
        if isValidTarget(plr) then
            local hrp = plr.Character.HumanoidRootPart
            if Config.TargetMode == "Nearest" then
                local dist = (hrp.Position - myHrp.Position).Magnitude
                if dist < bestScore then
                    bestScore = dist
                    bestTarget = plr
                end
            else
                local b = getBounty(plr)
                if b > bestScore then
                    bestScore = b
                    bestTarget = plr
                end
            end
        end
    end

    return bestTarget
end

-- ============================================================================
-- TÍNH NĂNG BỔ TRỢ: TEAM, PVP, BUSO, KEN, PHỤ KIỆN & V3
-- ============================================================================
local function ensureTeamAndPvP()
    local commF = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("CommF_")
    if not commF then return end

    if not LocalPlayer.Team then
        pcall(function()
            commF:InvokeServer("SetTeam", Config.Team)
        end)
    end

    if Config.EnablePvP and (os.clock() - State.LastPvPTick > 2.5) then
        State.LastPvPTick = os.clock()
        if LocalPlayer:GetAttribute("PvpDisabled") == true then
            pcall(function()
                commF:InvokeServer("EnablePvp")
            end)
        end
    end
end

local function handleAutoBusoAndKen()
    local now = os.clock()
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not char or not hum or hum.Health <= 0 then return end

    if Config.AutoBuso and (now - State.LastBusoTick > 1.2) then
        State.LastBusoTick = now
        local hasBuso = char:FindFirstChild("HasBuso") ~= nil or LocalPlayer:GetAttribute("BusoEnabled") == true
        if not hasBuso then
            local commF = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("CommF_")
            if commF then
                pcall(function() commF:InvokeServer("Buso") end)
            end
        end
    end

    if Config.AutoKen and (now - State.LastKenTick > 2.0) then
        State.LastKenTick = now
        if LocalPlayer:GetAttribute("KenActive") ~= true then
            local commE = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("CommE")
            if commE then
                pcall(function() commE:FireServer("Ken", true) end)
            end
        end
    end

    if Config.EquipAccessory and Config.EquipAccessory ~= "" and (now - State.LastAccessoryTick > 3.5) then
        State.LastAccessoryTick = now
        local alreadyWearing = char:FindFirstChild(Config.EquipAccessory) ~= nil
        if not alreadyWearing then
            local commF = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("CommF_")
            if commF then
                pcall(function() commF:InvokeServer("LoadItem", Config.EquipAccessory) end)
            end
        end
    end
end

local function handleAutoV3(targetHrp)
    if not Config.AutoV3 or not targetHrp then return end
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hum or not hrp then return end

    local hpPercent = (hum.Health / math.max(hum.MaxHealth, 1)) * 100
    local dist = (targetHrp.Position - hrp.Position).Magnitude
    if dist < 55 and hpPercent <= Config.V3HealthPercent and (os.clock() - State.LastV3Tick > 0.65) then
        State.LastV3Tick = os.clock()
        local commE = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("CommE")
        if commE then
            pcall(function() commE:FireServer("ActivateAbility") end)
        end
    end
end

-- ============================================================================
-- COMBAT & XOAY TUA SKILL
-- ============================================================================
local function findToolByCategory(categoryName)
    local targetTip = ToolTipMap[categoryName]
    if not targetTip then return nil end

    local char = LocalPlayer.Character
    if char then
        for _, item in ipairs(char:GetChildren()) do
            if item:IsA("Tool") and item.ToolTip == targetTip then
                return item
            end
        end
    end

    local backpack = LocalPlayer:FindFirstChild("Backpack")
    if backpack then
        for _, item in ipairs(backpack:GetChildren()) do
            if item:IsA("Tool") and item.ToolTip == targetTip then
                return item
            end
        end
    end
    return nil
end

local function safeEquipTool(tool)
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not tool or not hum then return false end
    if tool.Parent == char then return true end

    local now = os.clock()
    if now - State.LastEquipTick < 0.14 then
        return false
    end
    State.LastEquipTick = now
    pcall(function() hum:EquipTool(tool) end)
    return true
end

local function isSkillReady(toolName, keyName)
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    local main = pg and pg:FindFirstChild("Main")
    local skills = main and main:FindFirstChild("Skills")
    local toolFrame = skills and skills:FindFirstChild(toolName)
    if not toolFrame then
        return nil
    end
    local keyFrame = toolFrame:FindFirstChild(keyName)
    local cdFrame = keyFrame and keyFrame:FindFirstChild("Cooldown")
    if not cdFrame then return false end
    return cdFrame.AbsoluteSize.X <= 0
end

local function buildQueue()
    local queue = {}
    for catName, catData in pairs(Config.Categories) do
        if catData.Enable and catData.Skills then
            for keyName, skillData in pairs(catData.Skills) do
                if skillData.Enable then
                    table.insert(queue, {
                        Category = catName,
                        Key = keyName,
                        Data = skillData
                    })
                end
            end
        end
    end
    table.sort(queue, function(a, b)
        return (a.Data.Priority or 99) < (b.Data.Priority or 99)
    end)
    return queue
end

local function pressSkillKey(keyName)
    local keyCode = Enum.KeyCode[keyName]
    if not keyCode then return end
    safeSendKey(true, keyCode)
    task.wait(0.02)
    safeSendKey(false, keyCode)
end

local function runSkillRotation(targetHrp)
    if State.IsCasting then return false end
    local myChar = LocalPlayer.Character
    local myHrp = myChar and myChar:FindFirstChild("HumanoidRootPart")
    if not myHrp or not targetHrp then return false end

    local dist = (targetHrp.Position - myHrp.Position).Magnitude
    if dist > Config.SkillRange then
        return false
    end

    local queue = buildQueue()
    for _, entry in ipairs(queue) do
        local tool = findToolByCategory(entry.Category)
        if tool then
            local ready = isSkillReady(tool.Name, entry.Key)
            if ready == nil then
                safeEquipTool(tool)
                task.wait(0.07)
                ready = isSkillReady(tool.Name, entry.Key)
            end

            if ready == true then
                State.IsCasting = true
                if safeEquipTool(tool) then
                    task.wait(0.04)
                end

                local count = entry.Data.Count or 1
                local interval = entry.Data.CountInterval or 0.05
                for _ = 1, count do
                    if isSkillReady(tool.Name, entry.Key) == false then
                        break
                    end
                    pressSkillKey(entry.Key)
                    task.wait(interval)
                end

                task.wait(entry.Data.DelayChange or 0.10)
                State.IsCasting = false
                return true
            end
        end
    end
    return false
end

-- ============================================================================
-- SERVER HOP THÔNG MINH
-- ============================================================================
local function hopServer()
    if State.IsHopping then return end
    State.IsHopping = true
    State.StatusText = "Đang tìm server mới..."

    local url = string.format("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Desc&limit=100", game.PlaceId)
    local raw = safeHttpGet(url)
    local ok, res = false, nil
    if raw then
        ok, res = pcall(function()
            return HttpService:JSONDecode(raw)
        end)
    end

    if ok and res and type(res.data) == "table" then
        local visitedLookup = {}
        for _, id in ipairs(State.VisitedServers) do
            visitedLookup[id] = true
        end

        for _, srv in ipairs(res.data) do
            local playing = tonumber(srv.playing) or 0
            local maxPlayers = tonumber(srv.maxPlayers) or 12
            if srv.id ~= game.JobId
                and not visitedLookup[srv.id]
                and playing >= Config.HopMinPlayers
                and playing <= Config.HopMaxPlayers
                and playing < maxPlayers then
                saveVisitedServer(srv.id)
                pcall(function()
                    TeleportService:TeleportToPlaceInstance(game.PlaceId, srv.id, LocalPlayer)
                end)
                task.wait(3)
                State.IsHopping = false
                return
            end
        end
    end

    task.wait(2)
    State.IsHopping = false
end

-- ============================================================================
-- ESP DÂY NỐI (TRACER) CHO ĐỊCH ĐANG BẬT PVP
-- ============================================================================
local Camera = workspace.CurrentCamera
local TracerPool = {}
local DrawingSupported = (type(Drawing) == "table" and type(Drawing.new) == "function")

local function createTracerLine()
    local line = safeDrawingNew("Line")
    if not line then
        DrawingSupported = false
        return nil
    end
    line.Visible = false
    line.Thickness = 1.6
    line.Transparency = 0.85
    line.Color = Color3.fromRGB(255, 85, 85)
    return line
end

local function updatePvPTracers()
    if not DrawingSupported then return end
    local cam = workspace.CurrentCamera
    if not cam then return end

    if not Config.ShowPvPEnemyESP then
        for _, line in ipairs(TracerPool) do
            line.Visible = false
        end
        return
    end

    local myHrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    local origin2D = Vector2.new(cam.ViewportSize.X * 0.5, cam.ViewportSize.Y * 0.88)
    if myHrp then
        local rootScreen, onScreenRoot = cam:WorldToViewportPoint(myHrp.Position)
        if onScreenRoot then
            origin2D = Vector2.new(rootScreen.X, rootScreen.Y)
        end
    end

    local enemies = {}
    for _, plr in ipairs(Players:GetPlayers()) do
        if isPvPEnemy(plr) then
            local hrp = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
            if hrp then
                table.insert(enemies, { Player = plr, HRP = hrp })
            end
        end
    end

    while #TracerPool < #enemies do
        local created = createTracerLine()
        if not created then break end
        table.insert(TracerPool, created)
    end

    for i, line in ipairs(TracerPool) do
        local info = enemies[i]
        if info then
            local posScreen, onScreen = cam:WorldToViewportPoint(info.HRP.Position)
            if onScreen and posScreen.Z > 0 then
                local isCurrent = (State.CurrentTarget == info.Player)
                line.From = origin2D
                line.To = Vector2.new(posScreen.X, posScreen.Y)
                line.Color = isCurrent and Color3.fromRGB(255, 210, 65) or Color3.fromRGB(255, 82, 92)
                line.Thickness = isCurrent and 2.4 or 1.5
                line.Visible = true
            else
                line.Visible = false
            end
        else
            line.Visible = false
        end
    end
end

local function clearPvPTracers()
    for _, line in ipairs(TracerPool) do
        pcall(function() line:Remove() end)
    end
    table.clear(TracerPool)
end

-- ============================================================================
-- VÒNG LẶP VẬT LÝ: NOCLIP (CÓ CACHE) & BAY THÔNG MINH THEO HEARTBEAT
-- ============================================================================
-- Noclip có cache danh sách Part (không quét toàn bộ nhân vật mỗi bước vật lý)
local noclipParts, noclipChar, noclipRefresh = {}, nil, 0
local steppedConn = RunService.Stepped:Connect(function()
    if env._ThanhTungV4Session ~= currentSession then return end
    if not Config.Enabled then return end
    local char = LocalPlayer.Character
    if not char then return end
    local now = os.clock()
    if char ~= noclipChar or now - noclipRefresh > 1.5 then
        noclipChar, noclipRefresh = char, now
        noclipParts = {}
        for _, part in ipairs(char:GetDescendants()) do
            if part:IsA("BasePart") then
                noclipParts[#noclipParts + 1] = part
            end
        end
    end
    for i = 1, #noclipParts do
        local part = noclipParts[i]
        if part.CanCollide then
            part.CanCollide = false
        end
    end
end)

local heartbeatConn = RunService.Heartbeat:Connect(function(dt)
    if env._ThanhTungV4Session ~= currentSession then return end

    pcall(updatePvPTracers)

    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local target = State.CurrentTarget
    local targetHrp = target and target.Character and target.Character:FindFirstChild("HumanoidRootPart")

    local alive = Config.Enabled and hum and hrp and hum.Health > 0

    if alive and not targetHrp and Flight.Kind ~= "None" and (os.clock() - Flight.LastActive) < 1.5 then
        -- Đang đổi mục tiêu: đứng yên tại chỗ thay vì thả rơi
        prepareHumanoid(hum)
        local okHover = pcall(hoverStep, hrp, dt)
        if not okHover then clearMover() end
        return
    end

    if not alive or not targetHrp then
        if Flight.Mode ~= "Idle" or Flight.Kind ~= "None" then
            clearMover()
        end
        restoreHumanoidStates(char)
        return
    end

    prepareHumanoid(hum)

    local hpPercent = (hum.Health / math.max(hum.MaxHealth, 1)) * 100
    local isLowHp = Config.SkyHopEnabled and (hpPercent <= Config.SkyHopHealthPercent)
    local radius = isLowHp and (Config.OrbitDistance + 10) or Config.OrbitDistance
    local yOffset = isLowHp and Config.SkyHopHeight or Config.HeightOffset

    local ok, err = pcall(flightStep, hrp, targetHrp, dt, radius, yOffset, getWaterSafeY())
    if not ok then
        Flight.ErrCount = Flight.ErrCount + 1
        if Flight.ErrCount <= 3 then
            warn("[ThanhTung Flight] " .. tostring(err))
        end
        clearMover()
    end
end)

-- ============================================================================
-- VÒNG LẶP ĐIỀU KHIỂN CHÍNH (100% TỰ ĐỘNG)
-- ============================================================================
local mainThread = task.spawn(function()
    while env._ThanhTungV4Session == currentSession and task.wait(0.08) do
        countPvPEnemies()

        if not Config.Enabled then
            State.CurrentTarget = nil
            State.StatusText = "Đã tạm dừng"
        else
            ensureTeamAndPvP()
            handleAutoBusoAndKen()

            if Config.StopAtBounty > 0 and getBounty(LocalPlayer) >= Config.StopAtBounty then
                Config.Enabled = false
                State.CurrentTarget = nil
                State.StatusText = "Đã đạt mốc Bounty"
            else

            if State.CurrentTarget then
                local timedOut = (os.clock() - State.TargetStartTime) > Config.TargetTimeout
                if not isValidTarget(State.CurrentTarget) or timedOut then
                    if timedOut and State.CurrentTarget then
                        State.Blacklist[State.CurrentTarget.UserId] = os.clock() + Config.BlacklistDuration
                    end
                    State.CurrentTarget = nil
                end
            end

            if not State.CurrentTarget then
                State.CurrentTarget = pickTarget()
                if State.CurrentTarget then
                    State.TargetStartTime = os.clock()
                    State.NoTargetStart = 0
                    State.StatusText = "Đang truy đuổi"
                else
                    if State.NoTargetStart == 0 then
                        State.NoTargetStart = os.clock()
                        State.StatusText = "Đang quét mục tiêu..."
                    else
                        local elapsedNoTarget = os.clock() - State.NoTargetStart
                        State.StatusText = string.format("Quét target (%ds/%ds)", math.floor(elapsedNoTarget), Config.HopNoTargetSeconds)
                        if Config.AutoHop and elapsedNoTarget >= Config.HopNoTargetSeconds then
                            hopServer()
                        end
                    end
                end
            end

            local targetHrp = State.CurrentTarget and State.CurrentTarget.Character and State.CurrentTarget.Character:FindFirstChild("HumanoidRootPart")
            if targetHrp then
                handleAutoV3(targetHrp)
                local casted = runSkillRotation(targetHrp)
                if not casted and Config.AutoM1 then
                    local m1Tool = findToolByCategory(Config.M1Weapon)
                    if m1Tool and (os.clock() - State.LastM1Tick) >= Config.M1Interval then
                        State.LastM1Tick = os.clock()
                        safeEquipTool(m1Tool)
                        safeM1Click()
                    end
                end
            end
            end
        end
    end
end)

-- ============================================================================
-- GIAO DIỆN ĐỒ THỊ / BÁT QUÁI TRẬN + ANIMATION MENU + ĐẾM PVP ĐỊCH
-- ============================================================================
local PlayerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:WaitForChild("PlayerGui", 15)

local function getSafeGuiParent()
    if type(gethui) == "function" then
        local ok, hui = pcall(gethui)
        if ok and typeof(hui) == "Instance" then
            return hui
        end
    end
    local cg = game:GetService("CoreGui")
    if cg then
        local ok = pcall(function() return cg.Name end)
        if ok then
            return cg
        end
    end
    return PlayerGui
end

local GuiParent = getSafeGuiParent()

local function cleanupOldGui(container)
    if not container then return end
    local old = container:FindFirstChild("ThanhTungHub_ChartUI")
    if old then pcall(function() old:Destroy() end) end
end

cleanupOldGui(PlayerGui)
if GuiParent ~= PlayerGui then
    cleanupOldGui(GuiParent)
end

local VIEW_BOX_HEIGHT = 152
local FULL_HEIGHT = 372
local COLLAPSED_HEIGHT = 44

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "ThanhTungHub_ChartUI"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
pcall(function() ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling end)
pcall(function() ScreenGui.DisplayOrder = 999999 end)
do
    local okParent = pcall(function()
        ScreenGui.Parent = GuiParent
    end)
    if not okParent or not ScreenGui.Parent then
        ScreenGui.Parent = PlayerGui
    end
end

-- Bộ đếm số địch đang bật PvP trên góc màn hình
local PvPCounterBadge = Instance.new("Frame")
PvPCounterBadge.Name = "PvPEnemyCounter"
PvPCounterBadge.Size = UDim2.new(0, 168, 0, 28)
PvPCounterBadge.Position = UDim2.new(0.5, -84, 0, 14)
PvPCounterBadge.BackgroundColor3 = Color3.fromRGB(24, 16, 22)
PvPCounterBadge.BackgroundTransparency = 0.08
PvPCounterBadge.BorderSizePixel = 0
PvPCounterBadge.Visible = Config.ShowPvPEnemyCount
PvPCounterBadge.Parent = ScreenGui

local PvPCounterCorner = Instance.new("UICorner")
PvPCounterCorner.CornerRadius = UDim.new(0, 8)
PvPCounterCorner.Parent = PvPCounterBadge

local PvPCounterStroke = Instance.new("UIStroke")
PvPCounterStroke.Color = Color3.fromRGB(220, 68, 82)
PvPCounterStroke.Thickness = 1.2
PvPCounterStroke.Parent = PvPCounterBadge

local PvPCounterLabel = Instance.new("TextLabel")
PvPCounterLabel.Size = UDim2.new(1, -12, 1, 0)
PvPCounterLabel.Position = UDim2.new(0, 6, 0, 0)
PvPCounterLabel.BackgroundTransparency = 1
PvPCounterLabel.Text = "⚔ ĐỊCH BẬT PVP: 0"
PvPCounterLabel.TextColor3 = Color3.fromRGB(255, 115, 125)
PvPCounterLabel.Font = Enum.Font.GothamBold
PvPCounterLabel.TextSize = 11
PvPCounterLabel.Parent = PvPCounterBadge

local MainFrame = Instance.new("Frame")
MainFrame.Name = "Dashboard"
MainFrame.Size = UDim2.new(0, 354, 0, FULL_HEIGHT)
MainFrame.Position = UDim2.new(0, 18, 0.5, -math.floor(FULL_HEIGHT / 2))
MainFrame.BackgroundColor3 = Color3.fromRGB(16, 19, 26)
MainFrame.BackgroundTransparency = 0.06
MainFrame.BorderSizePixel = 0
MainFrame.ClipsDescendants = true
MainFrame.Active = true
MainFrame.Parent = ScreenGui

local UIScaleConstraint = Instance.new("UIScale")
local vpNow = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
local minDim = math.min(vpNow.X, vpNow.Y)
local baseScale = (minDim < 500) and math.clamp(minDim / 430, 0.68, 0.92) or 1
UIScaleConstraint.Scale = Config.MenuAnimation and (baseScale * 0.92) or baseScale
UIScaleConstraint.Parent = MainFrame

local MainCorner = Instance.new("UICorner")
MainCorner.CornerRadius = UDim.new(0, 10)
MainCorner.Parent = MainFrame

local MainStroke = Instance.new("UIStroke")
MainStroke.Color = Color3.fromRGB(48, 62, 88)
MainStroke.Thickness = 1.2
MainStroke.Parent = MainFrame

local Header = Instance.new("Frame")
Header.Size = UDim2.new(1, 0, 0, 36)
Header.BackgroundColor3 = Color3.fromRGB(22, 27, 38)
Header.BorderSizePixel = 0
Header.Parent = MainFrame

makeDraggable(MainFrame, Header)

local HeaderCorner = Instance.new("UICorner")
HeaderCorner.CornerRadius = UDim.new(0, 10)
HeaderCorner.Parent = Header

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -148, 1, 0)
Title.Position = UDim2.new(0, 12, 0, 0)
Title.BackgroundTransparency = 1
Title.Text = "THANH TÙNG HUB V5 • FULL AUTO"
Title.TextColor3 = Color3.fromRGB(240, 246, 255)
Title.Font = Enum.Font.GothamBold
Title.TextSize = 11.5
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = Header

local AutoBadge = Instance.new("TextButton")
AutoBadge.Size = UDim2.new(0, 82, 0, 20)
AutoBadge.Position = UDim2.new(1, -138, 0.5, -10)
AutoBadge.BackgroundColor3 = Color3.fromRGB(24, 158, 92)
AutoBadge.Text = "● AUTO ON"
AutoBadge.TextColor3 = Color3.fromRGB(255, 255, 255)
AutoBadge.Font = Enum.Font.GothamBold
AutoBadge.TextSize = 10
AutoBadge.Parent = Header

local BadgeCorner = Instance.new("UICorner")
BadgeCorner.CornerRadius = UDim.new(0, 5)
BadgeCorner.Parent = AutoBadge

AutoBadge.MouseButton1Click:Connect(function()
    Config.Enabled = not Config.Enabled
end)

local CollapseBtn = Instance.new("TextButton")
CollapseBtn.Size = UDim2.new(0, 38, 0, 20)
CollapseBtn.Position = UDim2.new(1, -48, 0.5, -10)
CollapseBtn.BackgroundColor3 = Color3.fromRGB(36, 46, 66)
CollapseBtn.Text = "— / +"
CollapseBtn.TextColor3 = Color3.fromRGB(220, 232, 252)
CollapseBtn.Font = Enum.Font.GothamBold
CollapseBtn.TextSize = 9
CollapseBtn.Parent = Header

local CollapseCorner = Instance.new("UICorner")
CollapseCorner.CornerRadius = UDim.new(0, 5)
CollapseCorner.Parent = CollapseBtn

local BodyHolder = Instance.new("Frame")
BodyHolder.Name = "BodyHolder"
BodyHolder.Size = UDim2.new(1, 0, 1, -36)
BodyHolder.Position = UDim2.new(0, 0, 0, 36)
BodyHolder.BackgroundTransparency = 1
BodyHolder.Parent = MainFrame

local StatsRow = Instance.new("Frame")
StatsRow.Size = UDim2.new(1, -24, 0, 44)
StatsRow.Position = UDim2.new(0, 12, 0, 8)
StatsRow.BackgroundTransparency = 1
StatsRow.Parent = BodyHolder

local function createStatCard(parent, posScale, sizeScale, titleText, defaultVal, valColor)
    local card = Instance.new("Frame")
    card.Size = UDim2.new(sizeScale, -4, 1, 0)
    card.Position = UDim2.new(posScale, 2, 0, 0)
    card.BackgroundColor3 = Color3.fromRGB(24, 29, 40)
    card.BorderSizePixel = 0
    card.Parent = parent

    local cCorner = Instance.new("UICorner")
    cCorner.CornerRadius = UDim.new(0, 6)
    cCorner.Parent = card

    local lblTitle = Instance.new("TextLabel")
    lblTitle.Size = UDim2.new(1, -8, 0, 15)
    lblTitle.Position = UDim2.new(0, 6, 0, 3)
    lblTitle.BackgroundTransparency = 1
    lblTitle.Text = titleText
    lblTitle.TextColor3 = Color3.fromRGB(145, 160, 185)
    lblTitle.Font = Enum.Font.Gotham
    lblTitle.TextSize = 9.5
    lblTitle.TextXAlignment = Enum.TextXAlignment.Left
    lblTitle.Parent = card

    local lblVal = Instance.new("TextLabel")
    lblVal.Size = UDim2.new(1, -8, 0, 20)
    lblVal.Position = UDim2.new(0, 6, 0, 19)
    lblVal.BackgroundTransparency = 1
    lblVal.Text = defaultVal
    lblVal.TextColor3 = valColor
    lblVal.Font = Enum.Font.GothamBold
    lblVal.TextSize = 12.5
    lblVal.TextXAlignment = Enum.TextXAlignment.Left
    lblVal.Parent = card

    return lblVal
end

local CurrentBountyVal = createStatCard(StatsRow, 0, 0.34, "Bounty Hiện Tại", "...", Color3.fromRGB(240, 246, 255))
local EarnedBountyVal = createStatCard(StatsRow, 0.34, 0.34, "Kiếm Được", "+0", Color3.fromRGB(64, 224, 144))
local RateBountyVal = createStatCard(StatsRow, 0.68, 0.32, "Tốc Độ / Giờ", "+0/h", Color3.fromRGB(96, 178, 255))

-- Thanh chuyển chế độ hiển thị: Đồ thị <-> Bát Quái Trận + Toggle ESP Dây Nối
local ModeBar = Instance.new("Frame")
ModeBar.Size = UDim2.new(1, -24, 0, 24)
ModeBar.Position = UDim2.new(0, 12, 0, 56)
ModeBar.BackgroundTransparency = 1
ModeBar.Parent = BodyHolder

local SwitchModeBtn = Instance.new("TextButton")
SwitchModeBtn.Size = UDim2.new(0.56, -3, 1, 0)
SwitchModeBtn.Position = UDim2.new(0, 0, 0, 0)
SwitchModeBtn.BackgroundColor3 = Color3.fromRGB(32, 42, 62)
SwitchModeBtn.Text = "☯ BÁT QUÁI TRẬN"
SwitchModeBtn.TextColor3 = Color3.fromRGB(165, 215, 255)
SwitchModeBtn.Font = Enum.Font.GothamBold
SwitchModeBtn.TextSize = 10
SwitchModeBtn.Parent = ModeBar

local SwitchCorner = Instance.new("UICorner")
SwitchCorner.CornerRadius = UDim.new(0, 6)
SwitchCorner.Parent = SwitchModeBtn

local TracerToggleBtn = Instance.new("TextButton")
TracerToggleBtn.Size = UDim2.new(0.44, -3, 1, 0)
TracerToggleBtn.Position = UDim2.new(0.56, 3, 0, 0)
TracerToggleBtn.BackgroundColor3 = Color3.fromRGB(68, 24, 32)
TracerToggleBtn.Text = "ESP DÂY: BẬT"
TracerToggleBtn.TextColor3 = Color3.fromRGB(255, 130, 140)
TracerToggleBtn.Font = Enum.Font.GothamBold
TracerToggleBtn.TextSize = 10
TracerToggleBtn.Parent = ModeBar

local TracerCorner = Instance.new("UICorner")
TracerCorner.CornerRadius = UDim.new(0, 6)
TracerCorner.Parent = TracerToggleBtn

-- Khung Đồ thị Bounty Realtime
local ChartContainer = Instance.new("Frame")
ChartContainer.Size = UDim2.new(1, -24, 0, VIEW_BOX_HEIGHT)
ChartContainer.Position = UDim2.new(0, 12, 0, 84)
ChartContainer.BackgroundColor3 = Color3.fromRGB(20, 24, 34)
ChartContainer.BorderSizePixel = 0
ChartContainer.ClipsDescendants = true
ChartContainer.Visible = (Config.DisplayMode == "Chart")
ChartContainer.Parent = BodyHolder

local ChartCorner = Instance.new("UICorner")
ChartCorner.CornerRadius = UDim.new(0, 8)
ChartCorner.Parent = ChartContainer

local ChartStroke = Instance.new("UIStroke")
ChartStroke.Color = Color3.fromRGB(38, 48, 70)
ChartStroke.Thickness = 1
ChartStroke.Parent = ChartContainer

for i = 1, 3 do
    local gridLine = Instance.new("Frame")
    gridLine.Size = UDim2.new(1, -12, 0, 1)
    gridLine.Position = UDim2.new(0, 6, i * 0.25, 0)
    gridLine.BackgroundColor3 = Color3.fromRGB(35, 43, 62)
    gridLine.BorderSizePixel = 0
    gridLine.Parent = ChartContainer
end

local ChartCanvas = Instance.new("Frame")
ChartCanvas.Size = UDim2.new(1, -16, 1, -20)
ChartCanvas.Position = UDim2.new(0, 8, 0, 14)
ChartCanvas.BackgroundTransparency = 1
ChartCanvas.Parent = ChartContainer

local ChartTopLabel = Instance.new("TextLabel")
ChartTopLabel.Size = UDim2.new(0.55, 0, 0, 14)
ChartTopLabel.Position = UDim2.new(0, 6, 0, 2)
ChartTopLabel.BackgroundTransparency = 1
ChartTopLabel.Text = "Biểu đồ Bounty kiếm được"
ChartTopLabel.TextColor3 = Color3.fromRGB(130, 145, 170)
ChartTopLabel.Font = Enum.Font.Gotham
ChartTopLabel.TextSize = 9
ChartTopLabel.TextXAlignment = Enum.TextXAlignment.Left
ChartTopLabel.Parent = ChartContainer

local ChartPeakLabel = Instance.new("TextLabel")
ChartPeakLabel.Size = UDim2.new(0.45, -6, 0, 14)
ChartPeakLabel.Position = UDim2.new(0.55, 0, 0, 2)
ChartPeakLabel.BackgroundTransparency = 1
ChartPeakLabel.Text = "Đỉnh: +0"
ChartPeakLabel.TextColor3 = Color3.fromRGB(130, 145, 170)
ChartPeakLabel.Font = Enum.Font.Gotham
ChartPeakLabel.TextSize = 9
ChartPeakLabel.TextXAlignment = Enum.TextXAlignment.Right
ChartPeakLabel.Parent = ChartContainer

-- Khung Bát Quái Trận 3D (ViewportFrame + mô hình Part thật) thay thế đồ thị
local UserInputService = game:GetService("UserInputService")

local BaguaContainer = Instance.new("Frame")
BaguaContainer.Name = "BaguaContainer"
BaguaContainer.Size = UDim2.new(1, -24, 0, VIEW_BOX_HEIGHT)
BaguaContainer.Position = UDim2.new(0, 12, 0, 84)
BaguaContainer.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
BaguaContainer.BorderSizePixel = 0
BaguaContainer.ClipsDescendants = true
BaguaContainer.Visible = (Config.DisplayMode == "Bagua")
BaguaContainer.Parent = BodyHolder

local BaguaCorner = Instance.new("UICorner")
BaguaCorner.CornerRadius = UDim.new(0, 8)
BaguaCorner.Parent = BaguaContainer

local BaguaStroke = Instance.new("UIStroke")
BaguaStroke.Color = Color3.fromRGB(110, 84, 168)
BaguaStroke.Thickness = 1.2
BaguaStroke.Parent = BaguaContainer

local BaguaBackdrop = Instance.new("UIGradient")
BaguaBackdrop.Color = ColorSequence.new({
    ColorSequenceKeypoint.new(0, Color3.fromRGB(34, 24, 66)),
    ColorSequenceKeypoint.new(0.55, Color3.fromRGB(16, 15, 32)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(8, 10, 20)),
})
BaguaBackdrop.Rotation = 90
BaguaBackdrop.Parent = BaguaContainer

-- Sao nền nhấp nháy (2D)
local BaguaStars = {}
do
    local starRng = Random.new(7)
    for i = 1, 18 do
        local star = Instance.new("Frame")
        star.Size = UDim2.new(0, 2, 0, 2)
        star.Position = UDim2.new(starRng:NextNumber(), 0, starRng:NextNumber(), 0)
        star.BackgroundColor3 = Color3.fromRGB(210, 220, 255)
        star.BackgroundTransparency = 0.6
        star.BorderSizePixel = 0
        star.ZIndex = 1
        star.Parent = BaguaContainer
        BaguaStars[i] = star
    end
end

local BaguaViewport = Instance.new("ViewportFrame")
BaguaViewport.Name = "BaguaViewport"
BaguaViewport.Size = UDim2.new(1, 0, 1, 0)
BaguaViewport.BackgroundTransparency = 1
BaguaViewport.Ambient = Color3.fromRGB(165, 160, 200)
BaguaViewport.LightColor = Color3.fromRGB(255, 240, 214)
BaguaViewport.LightDirection = Vector3.new(-0.45, -1, -0.55)
BaguaViewport.ZIndex = 2
BaguaViewport.Parent = BaguaContainer

local BaguaCamera = Instance.new("Camera")
BaguaCamera.FieldOfView = 38
BaguaCamera.Parent = BaguaViewport
BaguaViewport.CurrentCamera = BaguaCamera

local BaguaTitle = Instance.new("TextLabel")
BaguaTitle.Size = UDim2.new(0.6, 0, 0, 14)
BaguaTitle.Position = UDim2.new(0, 8, 0, 4)
BaguaTitle.BackgroundTransparency = 1
BaguaTitle.Text = "☯ BÁT QUÁI TRẬN 3D"
BaguaTitle.TextColor3 = Color3.fromRGB(205, 182, 255)
BaguaTitle.Font = Enum.Font.GothamBold
BaguaTitle.TextSize = 10
BaguaTitle.TextXAlignment = Enum.TextXAlignment.Left
BaguaTitle.ZIndex = 8
BaguaTitle.Parent = BaguaContainer

local BaguaHint = Instance.new("TextLabel")
BaguaHint.Size = UDim2.new(0.6, 0, 0, 11)
BaguaHint.Position = UDim2.new(0, 8, 0, 17)
BaguaHint.BackgroundTransparency = 1
BaguaHint.Text = "kéo để xoay  •  chạm để quét sóng"
BaguaHint.TextColor3 = Color3.fromRGB(128, 134, 168)
BaguaHint.Font = Enum.Font.Gotham
BaguaHint.TextSize = 8
BaguaHint.TextXAlignment = Enum.TextXAlignment.Left
BaguaHint.ZIndex = 8
BaguaHint.Parent = BaguaContainer

local BaguaCountLabel = Instance.new("TextLabel")
BaguaCountLabel.Size = UDim2.new(0.4, -8, 0, 14)
BaguaCountLabel.Position = UDim2.new(0.6, 0, 0, 4)
BaguaCountLabel.BackgroundTransparency = 1
BaguaCountLabel.Text = "PvP Địch: 0"
BaguaCountLabel.TextColor3 = Color3.fromRGB(255, 120, 130)
BaguaCountLabel.Font = Enum.Font.GothamBold
BaguaCountLabel.TextSize = 10
BaguaCountLabel.TextXAlignment = Enum.TextXAlignment.Right
BaguaCountLabel.ZIndex = 8
BaguaCountLabel.Parent = BaguaContainer

local BaguaInfoLabel = Instance.new("TextLabel")
BaguaInfoLabel.AnchorPoint = Vector2.new(0.5, 1)
BaguaInfoLabel.Size = UDim2.new(1, -16, 0, 18)
BaguaInfoLabel.Position = UDim2.new(0.5, 0, 1, -5)
BaguaInfoLabel.BackgroundColor3 = Color3.fromRGB(10, 10, 22)
BaguaInfoLabel.BackgroundTransparency = 0.35
BaguaInfoLabel.Text = "Đang dựng trận..."
BaguaInfoLabel.TextColor3 = Color3.fromRGB(245, 214, 120)
BaguaInfoLabel.Font = Enum.Font.GothamBold
BaguaInfoLabel.TextSize = 10
BaguaInfoLabel.ZIndex = 8
BaguaInfoLabel.Parent = BaguaContainer

local BaguaInfoCorner = Instance.new("UICorner")
BaguaInfoCorner.CornerRadius = UDim.new(0, 9)
BaguaInfoCorner.Parent = BaguaInfoLabel

local Bagua3D = {
    Ready = false,
    Time = 0,
    IntroStart = -math.huge,
    IntroDone = true,
    UserAz = 0,
    UserPitch = 0,
    LastTouch = -math.huge,
    ActiveGate = 0,
    TargetInfo = nil,
    LastTargetUserId = nil,
    LastPing = 0,
    ErrWarned = false,
    Update = function() end,
    Intro = function() end,
    Ping = function() end,
}

-- Kéo để xoay camera (chuột / cảm ứng), chạm nhanh để phát sóng quét
local BaguaTouch = Instance.new("TextButton")
BaguaTouch.Size = UDim2.new(1, 0, 1, 0)
BaguaTouch.BackgroundTransparency = 1
BaguaTouch.Text = ""
BaguaTouch.AutoButtonColor = false
BaguaTouch.ZIndex = 3
BaguaTouch.Parent = BaguaContainer

local baguaDragging, baguaLastPos, baguaDragMoved = false, nil, 0
BaguaTouch.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        baguaDragging = true
        baguaLastPos = input.Position
        baguaDragMoved = 0
        Bagua3D.LastTouch = os.clock()
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                baguaDragging = false
                if baguaDragMoved < 6 and Bagua3D.Ready then
                    Bagua3D.Ping(Color3.fromRGB(80, 226, 242))
                end
            end
        end)
    end
end)

local baguaInputConn = UserInputService.InputChanged:Connect(function(input)
    if not baguaDragging then return end
    if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
        local delta = input.Position - baguaLastPos
        baguaLastPos = input.Position
        baguaDragMoved = baguaDragMoved + math.abs(delta.X) + math.abs(delta.Y)
        Bagua3D.UserAz = math.clamp(Bagua3D.UserAz - delta.X * 0.012, -1.6, 1.6)
        Bagua3D.UserPitch = math.clamp(Bagua3D.UserPitch + delta.Y * 0.008, -0.6, 0.8)
        Bagua3D.LastTouch = os.clock()
    end
end)

local TRIGRAM_LINES = {
    { 1, 1, 1 }, { 1, 1, 0 }, { 1, 0, 1 }, { 1, 0, 0 },
    { 0, 1, 1 }, { 0, 1, 0 }, { 0, 0, 1 }, { 0, 0, 0 },
}
local TRIGRAM_GLYPH = { "☰", "☱", "☲", "☳", "☴", "☵", "☶", "☷" }
local TRIGRAM_NAME = { "Càn", "Đoài", "Ly", "Chấn", "Tốn", "Khảm", "Cấn", "Khôn" }
local DIRECTION_NAME = { "Bắc", "Đông Bắc", "Đông", "Đông Nam", "Nam", "Tây Nam", "Tây", "Tây Bắc" }

local function setupBagua3D()
    local BG = {
        Gold = Color3.fromRGB(236, 192, 82),
        GoldHi = Color3.fromRGB(255, 240, 176),
        Cyan = Color3.fromRGB(80, 226, 242),
        Violet = Color3.fromRGB(150, 112, 255),
        Yin = Color3.fromRGB(86, 54, 178),
        Red = Color3.fromRGB(255, 82, 92),
        Target = Color3.fromRGB(255, 214, 66),
        Ink = Color3.fromRGB(14, 16, 30),
        Base = Color3.fromRGB(26, 28, 52),
    }

    local TAU = math.pi * 2
    local GATE_R = 7.8      -- bán kính vòng 8 quẻ
    local FIELD_R = 9.0     -- bán kính tối đa của radar
    local RANGE = 450       -- tầm radar tính theo studs (giữ như v4)
    local MAX_BLIPS = 14
    local INTRO_DUR = 1.7
    local Q = (Config.Bagua3DQuality == "Low") and 0.5 or 1

    local function easeOutBack(x)
        local c1 = 1.70158
        local c3 = c1 + 1
        return 1 + c3 * (x - 1) ^ 3 + c1 * (x - 1) ^ 2
    end
    local function easeOutCubic(x)
        return 1 - (1 - x) ^ 3
    end

    local fadeParts = {}
    local function reg(p)
        fadeParts[p] = p.Transparency
        return p
    end

    local function mk(parent, size, cf, color, material, transp, shape)
        local p = Instance.new("Part")
        p.Anchored = true
        p.CanCollide = false
        p.CanTouch = false
        p.CanQuery = false
        p.CastShadow = false
        p.TopSurface = Enum.SurfaceType.Smooth
        p.BottomSurface = Enum.SurfaceType.Smooth
        if shape then p.Shape = shape end
        p.Size = size
        p.CFrame = cf
        p.Color = color
        p.Material = material or Enum.Material.SmoothPlastic
        p.Transparency = transp or 0
        p.Parent = parent
        return p
    end

    local function disc(parent, diameter, thickness, y, color, material, transp)
        return mk(
            parent,
            Vector3.new(thickness, diameter, diameter),
            CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.rad(90)),
            color, material, transp, Enum.PartType.Cylinder
        )
    end

    local scene = Instance.new("Model")
    scene.Name = "BaguaScene"
    scene.Parent = BaguaViewport

    local function pivotModel(name, y)
        local m = Instance.new("Model")
        m.Name = name
        local pv = mk(m, Vector3.new(0.2, 0.2, 0.2), CFrame.new(0, y, 0), BG.Ink, Enum.Material.SmoothPlastic, 1)
        m.PrimaryPart = pv
        m.Parent = scene
        return m
    end

    local function ring(parent, radius, segs, width, height, y, color, material, transp)
        local len = (TAU * radius / segs) * 1.08
        for i = 1, segs do
            local a = (i - 1) / segs * TAU
            local pos = Vector3.new(math.sin(a) * radius, y, -math.cos(a) * radius)
            local tangent = Vector3.new(math.cos(a), 0, math.sin(a))
            reg(mk(parent, Vector3.new(width, height, len), CFrame.lookAt(pos, pos + tangent), color, material, transp))
        end
    end

    -- Nền trận
    reg(disc(scene, 23.4, 0.5, -0.4, BG.Ink, Enum.Material.SmoothPlastic, 0))
    reg(disc(scene, 21.4, 0.1, -0.1, BG.Base, Enum.Material.SmoothPlastic, 0.2))
    reg(disc(scene, 23.9, 0.16, -0.52, BG.Gold, Enum.Material.Neon, 0.15))

    -- Vòng tầm radar cố định
    local rangeRings = Instance.new("Model")
    rangeRings.Name = "RangeRings"
    rangeRings.Parent = scene
    ring(rangeRings, 3.4, math.floor(36 * Q), 0.06, 0.04, 0.0, BG.Cyan, Enum.Material.Neon, 0.6)
    ring(rangeRings, 6.2, math.floor(48 * Q), 0.06, 0.04, 0.0, BG.Cyan, Enum.Material.Neon, 0.6)
    ring(rangeRings, 9.4, math.floor(60 * Q), 0.08, 0.05, 0.0, BG.Violet, Enum.Material.Neon, 0.45)

    -- Vòng vạch chia ngoài (xoay)
    local ticks = pivotModel("OuterTicks", 0.25)
    local tickN = math.floor(72 * Q)
    for i = 1, tickN do
        local a = (i - 1) / tickN * TAU
        local long = ((i - 1) % 6) == 0
        local L = long and 1.0 or 0.5
        local rr = 10.55 + L / 2
        local pos = Vector3.new(math.sin(a) * rr, 0.25, -math.cos(a) * rr)
        local radial = Vector3.new(math.sin(a), 0, -math.cos(a))
        reg(mk(ticks, Vector3.new(0.14, 0.22, L), CFrame.lookAt(pos, pos + radial),
            long and BG.GoldHi or BG.Gold, Enum.Material.Neon, long and 0.05 or 0.3))
    end

    -- Vòng nét đứt trong (xoay ngược)
    local dashRing = pivotModel("Dashes", 0.2)
    local dashN = 18
    for i = 1, dashN do
        local a = (i - 1) / dashN * TAU
        local pos = Vector3.new(math.sin(a) * 5.2, 0.2, -math.cos(a) * 5.2)
        local tangent = Vector3.new(math.cos(a), 0, math.sin(a))
        reg(mk(dashRing, Vector3.new(0.12, 0.1, 1.25), CFrame.lookAt(pos, pos + tangent),
            (i % 2 == 0) and BG.Cyan or BG.Violet, Enum.Material.Neon, 0.15))
    end

    -- 8 Quẻ (mỗi quẻ là 3 vạch khối: liền = dương, đứt = âm)
    local gates = {}
    for i = 1, 8 do
        local m = Instance.new("Model")
        m.Name = "Gate" .. i
        local pv = mk(m, Vector3.new(0.2, 0.2, 0.2), CFrame.new(), BG.Ink, Enum.Material.SmoothPlastic, 1)
        m.PrimaryPart = pv
        local bars = {}
        for k = 1, 3 do
            local z = -((k - 2) * 0.95)
            if TRIGRAM_LINES[i][k] == 1 then
                bars[#bars + 1] = reg(mk(m, Vector3.new(3.0, 0.5, 0.5), CFrame.new(0, 0, z), BG.Gold, Enum.Material.Neon, 0))
            else
                for _, sx in ipairs({ -0.95, 0.95 }) do
                    bars[#bars + 1] = reg(mk(m, Vector3.new(1.1, 0.5, 0.5), CFrame.new(sx, 0, z), BG.Gold, Enum.Material.Neon, 0))
                end
            end
        end
        reg(mk(m, Vector3.new(3.6, 0.18, 3.4), CFrame.new(0, -0.42, 0), BG.Base, Enum.Material.SmoothPlastic, 0.1))
        m.Parent = scene
        gates[i] = { Model = m, Bars = bars }
    end

    -- Tâm trận: bệ + lõi + Âm Dương xoay quanh nhau
    reg(disc(scene, 2.6, 0.25, 0.1, BG.Base, Enum.Material.Metal, 0))
    reg(disc(scene, 2.95, 0.08, 0.04, BG.Gold, Enum.Material.Neon, 0.1))
    local core = reg(mk(scene, Vector3.new(1, 1, 1), CFrame.new(0, 1.5, 0), BG.Violet, Enum.Material.Neon, 0.1, Enum.PartType.Ball))
    local halo = reg(mk(scene, Vector3.new(2.3, 2.3, 2.3), CFrame.new(0, 1.5, 0), BG.Violet, Enum.Material.Glass, 0.78, Enum.PartType.Ball))
    local yang = reg(mk(scene, Vector3.new(0.85, 0.85, 0.85), CFrame.new(0, 1.5, 1.25), BG.GoldHi, Enum.Material.Neon, 0, Enum.PartType.Ball))
    local yin = reg(mk(scene, Vector3.new(0.85, 0.85, 0.85), CFrame.new(0, 1.5, -1.25), BG.Yin, Enum.Material.Neon, 0, Enum.PartType.Ball))

    -- Tia quét radar (có đuôi mờ dần)
    local sweep = pivotModel("Sweep", 0.22)
    for k = 0, 9 do
        reg(mk(sweep, Vector3.new(0.11, 0.04, 9.7),
            CFrame.Angles(0, k * 0.07, 0) * CFrame.new(0, 0.22, -4.85),
            BG.Cyan, Enum.Material.Neon, 0.15 + k * 0.085))
    end
    reg(mk(sweep, Vector3.new(0.5, 0.5, 0.5), CFrame.new(0, 0.22, -9.6), BG.GoldHi, Enum.Material.Neon, 0.05, Enum.PartType.Ball))

    -- Tia lửa bay lên
    local sparkRng = Random.new(1337)
    local sparks = {}
    for i = 1, math.floor(16 * Q) do
        sparks[i] = {
            Part = mk(scene, Vector3.new(0.14, 0.14, 0.14), CFrame.new(), (i % 2 == 0) and BG.Cyan or BG.GoldHi,
                Enum.Material.Neon, 0.3, Enum.PartType.Ball),
            R = 2.5 + sparkRng:NextNumber() * 7,
            A = sparkRng:NextNumber() * TAU,
            Speed = 0.12 + sparkRng:NextNumber() * 0.18,
            Phase = sparkRng:NextNumber(),
            Dir = (i % 2 == 0) and 1 or -1,
        }
    end

    -- Sóng lan (ping), đèn hiệu trên quẻ đang chỉ hướng mục tiêu, dây nối tâm → mục tiêu
    local ripple = mk(scene, Vector3.new(0.04, 2, 2),
        CFrame.new(0, 0.12, 0) * CFrame.Angles(0, 0, math.rad(90)),
        BG.Cyan, Enum.Material.Neon, 1, Enum.PartType.Cylinder)
    local rippleStart = -math.huge

    local beacon = mk(scene, Vector3.new(0.9, 0.9, 0.9), CFrame.new(0, 3, 0), BG.Target, Enum.Material.Neon, 1, Enum.PartType.Ball)
    local beaconPos = Vector3.new(0, 3, 0)
    local tether = mk(scene, Vector3.new(0.1, 0.1, 1), CFrame.new(), BG.Target, Enum.Material.Neon, 1)

    -- Điểm địch (cầu phát sáng + cột + vòng đế)
    local blips = {}
    local enemyCache = {}
    local enemyCacheTick = 0

    local function newBlip()
        local b = {}
        b.Orb = mk(scene, Vector3.new(0.7, 0.7, 0.7), CFrame.new(), BG.Red, Enum.Material.Neon, 0, Enum.PartType.Ball)
        b.Stem = mk(scene, Vector3.new(0.07, 1, 0.07), CFrame.new(), BG.Red, Enum.Material.Neon, 0.4)
        b.Base = mk(scene, Vector3.new(0.05, 1, 1), CFrame.new(), BG.Red, Enum.Material.Neon, 0.45, Enum.PartType.Cylinder)
        b.Born = os.clock()
        b.Pos = nil
        return b
    end

    local function destroyBlip(b)
        pcall(function() b.Orb:Destroy() end)
        pcall(function() b.Stem:Destroy() end)
        pcall(function() b.Base:Destroy() end)
    end

    Bagua3D.Ping = function(color)
        rippleStart = os.clock()
        Bagua3D.LastPing = rippleStart
        ripple.Color = color or BG.Cyan
    end

    Bagua3D.Intro = function(animated)
        Bagua3D.IntroStart = animated and os.clock() or -math.huge
        Bagua3D.IntroDone = false
        Bagua3D.Ping(BG.Cyan)
    end

    Bagua3D.Update = function(dt)
        dt = math.min(dt, 0.1)
        local now = os.clock()
        Bagua3D.Time = Bagua3D.Time + dt
        local t = Bagua3D.Time

        local introT = math.clamp((now - Bagua3D.IntroStart) / INTRO_DUR, 0, 1)
        local introE = easeOutCubic(introT)

        -- Hiện dần khi vào trận
        if introT < 1 then
            local alpha = math.clamp(introT * 1.8, 0, 1)
            for p, base in pairs(fadeParts) do
                p.Transparency = 1 - (1 - base) * alpha
            end
            Bagua3D.IntroDone = false
        elseif not Bagua3D.IntroDone then
            for p, base in pairs(fadeParts) do
                p.Transparency = base
            end
            Bagua3D.IntroDone = true
        end

        -- Vòng xoay
        local spinExtra = (1 - introE) * TAU * 1.5
        ticks:PivotTo(CFrame.new(0, 0.25, 0) * CFrame.Angles(0, t * 0.30 + spinExtra, 0))
        dashRing:PivotTo(CFrame.new(0, 0.2, 0) * CFrame.Angles(0, -t * 0.55 - spinExtra * 0.7, 0))
        sweep:PivotTo(CFrame.new(0, 0.22, 0) * CFrame.Angles(0, -(t * 1.7), 0))

        -- Âm Dương + lõi
        local oa = t * 2.3
        local oy = 1.5 + math.sin(t * 1.4) * 0.12
        local off = Vector3.new(math.cos(oa), math.sin(oa * 0.5) * 0.22, math.sin(oa)) * 1.25
        yang.CFrame = CFrame.new(Vector3.new(0, oy, 0) + off)
        yin.CFrame = CFrame.new(Vector3.new(0, oy, 0) - off)
        local pulse = 0.9 + math.sin(t * 3.2) * 0.12
        core.Size = Vector3.new(pulse, pulse, pulse)
        core.CFrame = CFrame.new(0, oy, 0)
        core.Color = BG.Violet:Lerp(BG.Cyan, (math.sin(t * 1.6) + 1) * 0.35)
        halo.CFrame = CFrame.new(0, oy, 0)

        -- Mục tiêu hiện tại → hướng, quẻ, khoảng cách
        local myChar = LocalPlayer.Character
        local myHrp = myChar and myChar:FindFirstChild("HumanoidRootPart")
        local tgt = State.CurrentTarget
        local tHrp = tgt and tgt.Character and tgt.Character:FindFirstChild("HumanoidRootPart")
        if myHrp and tHrp then
            local d = tHrp.Position - myHrp.Position
            local ang = math.atan2(d.X, -d.Z) -- Bắc = trục -Z, quay theo chiều kim đồng hồ
            if ang < 0 then ang = ang + TAU end
            local idx = math.floor((ang + math.pi / 8) / (math.pi / 4)) % 8 + 1
            Bagua3D.ActiveGate = idx
            Bagua3D.TargetInfo = {
                Glyph = TRIGRAM_GLYPH[idx],
                Name = TRIGRAM_NAME[idx],
                Dir = DIRECTION_NAME[idx],
                Dist = math.floor(d.Magnitude),
            }
        else
            Bagua3D.ActiveGate = 0
            Bagua3D.TargetInfo = nil
        end

        local curId = tgt and tgt.UserId or nil
        if curId ~= Bagua3D.LastTargetUserId then
            Bagua3D.LastTargetUserId = curId
            if curId then Bagua3D.Ping(BG.Target) end
        end
        if now - Bagua3D.LastPing > 4 then
            Bagua3D.Ping(BG.Cyan)
        end

        -- 8 Quẻ: bay ra từ tâm lúc intro, nhấp nhô, sóng sáng chạy vòng, quẻ chỉ hướng địch rực lên
        for i, gate in ipairs(gates) do
            local gi = math.clamp((introT * 1.5 - (i - 1) * 0.09) / 0.6, 0, 1)
            local g = easeOutBack(gi)
            local ang = (i - 1) * math.pi / 4
            local dir = Vector3.new(math.sin(ang), 0, -math.cos(ang))
            local bob = math.sin(t * 1.7 + i * 0.9) * 0.14
            local pos = dir * (GATE_R * g) + Vector3.new(0, 0.5 + bob - (1 - math.min(g, 1)) * 3.5, 0)
            gate.Model:PivotTo(CFrame.lookAt(pos, pos + dir))

            local wave = (math.sin(t * 2.4 - i * 0.85) + 1) * 0.5
            local col = BG.Gold:Lerp(BG.GoldHi, wave * 0.8)
            if i == Bagua3D.ActiveGate then
                col = BG.Target:Lerp(Color3.new(1, 1, 1), (math.sin(t * 8) + 1) * 0.25)
            end
            for _, bar in ipairs(gate.Bars) do
                bar.Color = col
            end
        end

        -- Đèn hiệu bay lơ lửng trên quẻ chỉ hướng
        if Bagua3D.ActiveGate > 0 then
            local ang = (Bagua3D.ActiveGate - 1) * math.pi / 4
            local goal = Vector3.new(math.sin(ang) * GATE_R, 2.6 + math.sin(t * 4) * 0.25, -math.cos(ang) * GATE_R)
            beaconPos = beaconPos:Lerp(goal, 1 - math.exp(-9 * dt))
            beacon.CFrame = CFrame.new(beaconPos)
            beacon.Transparency = 0.05
            local bs = 0.75 + math.sin(t * 6) * 0.15
            beacon.Size = Vector3.new(bs, bs, bs)
        else
            beacon.Transparency = 1
        end

        -- Tia lửa
        for _, s in ipairs(sparks) do
            local life = (t * s.Speed + s.Phase) % 1
            local a = s.A + t * 0.4 * s.Dir
            local r = s.R + math.sin(life * math.pi) * 0.5
            s.Part.CFrame = CFrame.new(math.sin(a) * r, 0.4 + life * 6.2, -math.cos(a) * r)
            s.Part.Transparency = 0.1 + (math.abs(life - 0.5) * 2) ^ 3 * 0.9
        end

        -- Sóng ping lan ra
        local age = now - rippleStart
        if age < 1.2 then
            local frac = age / 1.2
            local d = 2 + easeOutCubic(frac) * 21
            ripple.Size = Vector3.new(0.04, d, d)
            ripple.Transparency = 0.45 + 0.55 * frac
        else
            ripple.Transparency = 1
        end

        -- Danh sách địch (làm mới mỗi 0.2s), vị trí vẽ mỗi frame cho mượt
        if now - enemyCacheTick > 0.2 then
            enemyCacheTick = now
            local list = {}
            for _, plr in ipairs(Players:GetPlayers()) do
                if isPvPEnemy(plr) and plr.Character and plr.Character:FindFirstChild("HumanoidRootPart") then
                    list[#list + 1] = plr
                end
            end
            if myHrp and #list > MAX_BLIPS then
                table.sort(list, function(a, b)
                    local ha = a.Character and a.Character:FindFirstChild("HumanoidRootPart")
                    local hb = b.Character and b.Character:FindFirstChild("HumanoidRootPart")
                    local da = ha and (ha.Position - myHrp.Position).Magnitude or math.huge
                    local db = hb and (hb.Position - myHrp.Position).Magnitude or math.huge
                    return da < db
                end)
                for i = #list, MAX_BLIPS + 1, -1 do
                    list[i] = nil
                end
            end
            enemyCache = list
        end

        local seen = {}
        if myHrp then
            for _, plr in ipairs(enemyCache) do
                local hrp = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
                if hrp then
                    local uid = plr.UserId
                    local blip = blips[uid]
                    if not blip then
                        blip = newBlip()
                        blips[uid] = blip
                    end
                    seen[uid] = true

                    local d = hrp.Position - myHrp.Position
                    local flat = math.sqrt(d.X * d.X + d.Z * d.Z)
                    local norm = math.clamp(flat / RANGE, 0, 1)
                    local r = 1.8 + (FIELD_R - 1.8) * (norm ^ 0.65)
                    local dx, dz = 0, -1
                    if flat > 0.01 then
                        dx, dz = d.X / flat, d.Z / flat
                    end
                    local y = 0.9 + math.clamp(d.Y * 0.03, -0.7, 3.2)
                    local goal = Vector3.new(dx * r, y, dz * r)
                    blip.Pos = blip.Pos and blip.Pos:Lerp(goal, 1 - math.exp(-10 * dt)) or goal

                    local isTarget = (tgt == plr)
                    local born = easeOutBack(math.clamp((now - blip.Born) / 0.45, 0, 1))
                    local sz
                    local col
                    if isTarget then
                        sz = 1.15 * (1 + 0.18 * math.sin(t * 7)) * born
                        col = BG.Target
                    else
                        sz = 0.7 * (1 + 0.08 * math.sin(t * 4 + (uid % 7))) * born
                        col = BG.Red:Lerp(Color3.new(1, 1, 1), 0.15 * (math.sin(t * 3 + (uid % 5)) + 1) * 0.5)
                    end
                    sz = math.max(sz, 0.02)

                    local p = blip.Pos
                    blip.Orb.Size = Vector3.new(sz, sz, sz)
                    blip.Orb.CFrame = CFrame.new(p)
                    blip.Orb.Color = col

                    local stemH = math.max(p.Y - 0.15, 0.05)
                    blip.Stem.Size = Vector3.new(0.07, stemH, 0.07)
                    blip.Stem.CFrame = CFrame.new(p.X, 0.15 + stemH / 2, p.Z)
                    blip.Stem.Color = col

                    local bd = math.max((0.9 + 0.2 * math.sin(t * 4)) * born, 0.02)
                    blip.Base.Size = Vector3.new(0.05, bd, bd)
                    blip.Base.CFrame = CFrame.new(p.X, 0.12, p.Z) * CFrame.Angles(0, 0, math.rad(90))
                    blip.Base.Color = col
                end
            end
        end
        for uid, blip in pairs(blips) do
            if not seen[uid] then
                destroyBlip(blip)
                blips[uid] = nil
            end
        end

        -- Dây nối từ tâm tới mục tiêu
        local tb = tgt and blips[tgt.UserId]
        if tb and tb.Pos then
            local from = Vector3.new(0, 1.5, 0)
            local to = tb.Pos
            local len = (to - from).Magnitude
            if len > 0.05 then
                tether.Size = Vector3.new(0.1, 0.1, len)
                tether.CFrame = CFrame.lookAt((from + to) / 2, to)
                tether.Transparency = 0.3 + 0.25 * (math.sin(t * 6) + 1) / 2
            else
                tether.Transparency = 1
            end
        else
            tether.Transparency = 1
        end

        -- Camera: lắc nhẹ tự động; người dùng kéo thì giữ, 3 giây không chạm thì tự về
        if now - Bagua3D.LastTouch > 3 then
            local k = math.exp(-1.8 * dt)
            Bagua3D.UserAz = Bagua3D.UserAz * k
            Bagua3D.UserPitch = Bagua3D.UserPitch * k
        end
        local az = math.sin(t * 0.32) * 0.55 + Bagua3D.UserAz
        local pitch = math.clamp(math.rad(44) + math.sin(t * 0.21) * math.rad(5) + Bagua3D.UserPitch, math.rad(18), math.rad(80))
        local sp = math.sin(pitch)
        local dist = (25 + 9 * sp * sp) + (1 - introE) * 24
        local focus = Vector3.new(0, 0.6, 0)
        local camDir = Vector3.new(math.sin(az) * math.cos(pitch), sp, math.cos(az) * math.cos(pitch))
        BaguaCamera.CFrame = CFrame.lookAt(focus + camDir * dist, focus)

        -- Sao nền
        for i, star in ipairs(BaguaStars) do
            star.BackgroundTransparency = 0.35 + 0.5 * (math.sin(t * 1.3 + i * 1.7) + 1) / 2
        end
    end

    Bagua3D.Ready = true
end

local okBagua, errBagua = pcall(setupBagua3D)
if not okBagua then
    warn("[ThanhTung Bagua3D] Không dựng được mô hình 3D: " .. tostring(errBagua))
    BaguaInfoLabel.Text = "3D không khả dụng trên executor này"
end

local baguaRenderConn = RunService.RenderStepped:Connect(function(dt)
    if env._ThanhTungV4Session ~= currentSession then return end
    if not Bagua3D.Ready then return end
    if not BaguaContainer.Visible or State.MenuCollapsed then return end
    local ok, err = pcall(Bagua3D.Update, dt)
    if not ok and not Bagua3D.ErrWarned then
        Bagua3D.ErrWarned = true
        warn("[ThanhTung Bagua3D] " .. tostring(err))
    end
end)

if Bagua3D.Ready and Config.DisplayMode == "Bagua" then
    Bagua3D.Intro(Config.MenuAnimation)
end

-- Thẻ Target kèm Avatar bên dưới
local TargetCard = Instance.new("Frame")
TargetCard.Name = "TargetCard"
TargetCard.Size = UDim2.new(1, -24, 0, 82)
TargetCard.Position = UDim2.new(0, 12, 0, 84 + VIEW_BOX_HEIGHT + 6)
TargetCard.BackgroundColor3 = Color3.fromRGB(22, 27, 38)
TargetCard.BorderSizePixel = 0
TargetCard.Parent = BodyHolder

local TargetCorner = Instance.new("UICorner")
TargetCorner.CornerRadius = UDim.new(0, 8)
TargetCorner.Parent = TargetCard

local TargetStroke = Instance.new("UIStroke")
TargetStroke.Color = Color3.fromRGB(44, 58, 84)
TargetStroke.Thickness = 1
TargetStroke.Parent = TargetCard

local AvatarBox = Instance.new("ImageLabel")
AvatarBox.Name = "AvatarBox"
AvatarBox.Size = UDim2.new(0, 58, 0, 58)
AvatarBox.Position = UDim2.new(0, 10, 0.5, -29)
AvatarBox.BackgroundColor3 = Color3.fromRGB(32, 39, 54)
AvatarBox.BorderSizePixel = 0
AvatarBox.Image = ""
AvatarBox.Parent = TargetCard

local AvatarCorner = Instance.new("UICorner")
AvatarCorner.CornerRadius = UDim.new(0, 8)
AvatarCorner.Parent = AvatarBox

local AvatarStroke = Instance.new("UIStroke")
AvatarStroke.Color = Color3.fromRGB(72, 148, 255)
AvatarStroke.Thickness = 1.2
AvatarStroke.Parent = AvatarBox

local TargetTitleLabel = Instance.new("TextLabel")
TargetTitleLabel.Size = UDim2.new(1, -80, 0, 18)
TargetTitleLabel.Position = UDim2.new(0, 74, 0, 7)
TargetTitleLabel.BackgroundTransparency = 1
TargetTitleLabel.Text = "Đang quét mục tiêu..."
TargetTitleLabel.TextColor3 = Color3.fromRGB(240, 246, 255)
TargetTitleLabel.Font = Enum.Font.GothamBold
TargetTitleLabel.TextSize = 12
TargetTitleLabel.TextXAlignment = Enum.TextXAlignment.Left
TargetTitleLabel.TextTruncate = Enum.TextTruncate.AtEnd
TargetTitleLabel.Parent = TargetCard

local TargetBountyLabel = Instance.new("TextLabel")
TargetBountyLabel.Size = UDim2.new(1, -80, 0, 16)
TargetBountyLabel.Position = UDim2.new(0, 74, 0, 26)
TargetBountyLabel.BackgroundTransparency = 1
TargetBountyLabel.Text = "Bounty: --"
TargetBountyLabel.TextColor3 = Color3.fromRGB(165, 180, 205)
TargetBountyLabel.Font = Enum.Font.Gotham
TargetBountyLabel.TextSize = 11
TargetBountyLabel.TextXAlignment = Enum.TextXAlignment.Left
TargetBountyLabel.TextTruncate = Enum.TextTruncate.AtEnd
TargetBountyLabel.Parent = TargetCard

local TargetMetaLabel = Instance.new("TextLabel")
TargetMetaLabel.Size = UDim2.new(1, -80, 0, 16)
TargetMetaLabel.Position = UDim2.new(0, 74, 0, 44)
TargetMetaLabel.BackgroundTransparency = 1
TargetMetaLabel.Text = "Khoảng cách: --  •  HP: --"
TargetMetaLabel.TextColor3 = Color3.fromRGB(120, 205, 160)
TargetMetaLabel.Font = Enum.Font.GothamSemibold
TargetMetaLabel.TextSize = 10
TargetMetaLabel.TextXAlignment = Enum.TextXAlignment.Left
TargetMetaLabel.Parent = TargetCard

local StatusSubLabel = Instance.new("TextLabel")
StatusSubLabel.Size = UDim2.new(1, -80, 0, 14)
StatusSubLabel.Position = UDim2.new(0, 74, 0, 61)
StatusSubLabel.BackgroundTransparency = 1
StatusSubLabel.Text = "Trạng thái: Đang khởi tạo..."
StatusSubLabel.TextColor3 = Color3.fromRGB(130, 155, 195)
StatusSubLabel.Font = Enum.Font.Gotham
StatusSubLabel.TextSize = 9
StatusSubLabel.TextXAlignment = Enum.TextXAlignment.Left
StatusSubLabel.TextTruncate = Enum.TextTruncate.AtEnd
StatusSubLabel.Parent = TargetCard

-- Animation mở / thu gọn & chuyển chế độ mượt mà
local function setMenuCollapsed(collapsed)
    State.MenuCollapsed = collapsed
    local targetHeight = collapsed and COLLAPSED_HEIGHT or FULL_HEIGHT
    if Config.MenuAnimation then
        TweenService:Create(MainFrame, TweenInfo.new(0.26, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
            Size = UDim2.new(0, 354, 0, targetHeight)
        }):Play()
        TweenService:Create(BodyHolder, TweenInfo.new(0.20, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            Position = UDim2.new(0, 0, 0, collapsed and 16 or 36)
        }):Play()
    else
        MainFrame.Size = UDim2.new(0, 354, 0, targetHeight)
        BodyHolder.Position = UDim2.new(0, 0, 0, collapsed and 16 or 36)
    end
end

local function applyDisplayMode()
    local isBagua = (Config.DisplayMode == "Bagua")
    SwitchModeBtn.Text = isBagua and "📈 ĐỒ THỊ BOUNTY" or "☯ BÁT QUÁI TRẬN"

    if Config.MenuAnimation then
        if isBagua then
            ChartContainer.Visible = false
            BaguaContainer.Visible = true
            Bagua3D.Intro(true)
        else
            BaguaContainer.Visible = false
            ChartContainer.Visible = true
            ChartCanvas.Position = UDim2.new(0, 8, 0, 22)
            TweenService:Create(ChartCanvas, TweenInfo.new(0.24, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
                Position = UDim2.new(0, 8, 0, 14)
            }):Play()
        end
    else
        ChartContainer.Visible = not isBagua
        BaguaContainer.Visible = isBagua
        if isBagua then Bagua3D.Intro(false) end
    end
end

CollapseBtn.MouseButton1Click:Connect(function()
    setMenuCollapsed(not State.MenuCollapsed)
end)

SwitchModeBtn.MouseButton1Click:Connect(function()
    Config.DisplayMode = (Config.DisplayMode == "Chart") and "Bagua" or "Chart"
    applyDisplayMode()
end)

TracerToggleBtn.MouseButton1Click:Connect(function()
    Config.ShowPvPEnemyESP = not Config.ShowPvPEnemyESP
    TracerToggleBtn.Text = Config.ShowPvPEnemyESP and "ESP DÂY: BẬT" or "ESP DÂY: TẮT"
    TracerToggleBtn.TextColor3 = Config.ShowPvPEnemyESP and Color3.fromRGB(255, 130, 140) or Color3.fromRGB(165, 175, 195)
    TracerToggleBtn.BackgroundColor3 = Config.ShowPvPEnemyESP and Color3.fromRGB(68, 24, 32) or Color3.fromRGB(34, 40, 52)
end)

if Config.MenuAnimation then
    TweenService:Create(UIScaleConstraint, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
        Scale = baseScale
    }):Play()
end

-- Vẽ đồ thị Bounty Realtime
local function drawSegment(p1, p2, color)
    local diff = p2 - p1
    local length = diff.Magnitude
    if length < 0.5 then return end

    local mid = (p1 + p2) * 0.5
    local angle = math.deg(math.atan2(diff.Y, diff.X))

    local line = Instance.new("Frame")
    line.AnchorPoint = Vector2.new(0.5, 0.5)
    line.Size = UDim2.new(0, length, 0, 2.5)
    line.Position = UDim2.new(0, mid.X, 0, mid.Y)
    line.Rotation = angle
    line.BackgroundColor3 = color
    line.BorderSizePixel = 0
    line.Parent = ChartCanvas
end

local function drawPoint(pos, color)
    local dot = Instance.new("Frame")
    dot.AnchorPoint = Vector2.new(0.5, 0.5)
    dot.Size = UDim2.new(0, 5, 0, 5)
    dot.Position = UDim2.new(0, pos.X, 0, pos.Y)
    dot.BackgroundColor3 = color
    dot.BorderSizePixel = 0
    dot.Parent = ChartCanvas

    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(1, 0)
    c.Parent = dot
end

local function renderBountyChart()
    for _, child in ipairs(ChartCanvas:GetChildren()) do
        child:Destroy()
    end

    local history = State.BountyHistory
    if #history < 1 then return end

    local minVal = history[1]
    local maxVal = history[1]
    for _, v in ipairs(history) do
        if v < minVal then minVal = v end
        if v > maxVal then maxVal = v end
    end

    ChartPeakLabel.Text = "Đỉnh: " .. (maxVal >= 0 and "+" or "") .. formatNumber(maxVal)

    local width = ChartCanvas.AbsoluteSize.X
    local height = ChartCanvas.AbsoluteSize.Y
    if width <= 0 or height <= 0 then return end

    local span = math.max(maxVal - minVal, 1)
    local count = #history
    local points = {}

    for i, val in ipairs(history) do
        local xRatio = (count == 1) and 1 or ((i - 1) / (count - 1))
        local yRatio = (val - minVal) / span
        local px = xRatio * width
        local py = height - (yRatio * (height - 14) + 7)
        table.insert(points, Vector2.new(px, py))
    end

    local lastVal = history[#history]
    local lineColor = lastVal >= 0 and Color3.fromRGB(64, 224, 144) or Color3.fromRGB(240, 84, 84)

    for i = 1, #points - 1 do
        drawSegment(points[i], points[i + 1], lineColor)
    end
    for i, pt in ipairs(points) do
        if i == #points or i % 2 == 0 then
            drawPoint(pt, lineColor)
        end
    end
end

-- Cập nhật chữ HUD của Bát Quái Trận 3D (phần 3D tự chạy mỗi frame qua RenderStepped)
local function updateBaguaHud()
    if not BaguaContainer.Visible then return end
    BaguaCountLabel.Text = "PvP Địch: " .. tostring(State.PvPEnemyCount)
    local info = Bagua3D.TargetInfo
    if info then
        BaguaInfoLabel.Text = string.format("%s %s  •  %s  •  %dm", info.Glyph, info.Name, info.Dir, info.Dist)
    elseif Bagua3D.Ready then
        BaguaInfoLabel.Text = "Đang quét địch quanh trận..."
    end
end

local uiThread = task.spawn(function()
    local waitStart = os.clock()
    while env._ThanhTungV4Session == currentSession and not LocalPlayer:FindFirstChild("leaderstats") do
        if os.clock() - waitStart > 8 then
            break
        end
        task.wait(0.2)
    end
    if env._ThanhTungV4Session ~= currentSession then return end

    State.StartBounty = getBounty(LocalPlayer)
    table.insert(State.BountyHistory, 0)
    renderBountyChart()

    local lastSampleTick = os.clock()
    local lastAvatarUserId = nil

    while env._ThanhTungV4Session == currentSession and task.wait(0.25) do
        local pvpCount = countPvPEnemies()
        PvPCounterBadge.Visible = Config.ShowPvPEnemyCount
        PvPCounterLabel.Text = string.format("⚔ ĐỊCH BẬT PVP: %d", pvpCount)

        local curBounty = getBounty(LocalPlayer)
        if not State.StartBounty or State.StartBounty == 0 then
            State.StartBounty = curBounty
        end

        local earned = curBounty - State.StartBounty
        local elapsedHours = math.max((os.clock() - State.StartTime) / 3600, 1 / 3600)
        local perHour = earned / elapsedHours

        CurrentBountyVal.Text = formatNumber(curBounty)
        EarnedBountyVal.Text = (earned >= 0 and "+" or "") .. formatNumber(earned)
        EarnedBountyVal.TextColor3 = earned >= 0 and Color3.fromRGB(64, 224, 144) or Color3.fromRGB(240, 84, 84)
        RateBountyVal.Text = (perHour >= 0 and "+" or "") .. formatNumber(perHour) .. "/h"

        if not Config.Enabled then
            AutoBadge.Text = "● ĐÃ DỪNG"
            AutoBadge.BackgroundColor3 = Color3.fromRGB(215, 145, 35)
        else
            AutoBadge.Text = "● AUTO ON"
            AutoBadge.BackgroundColor3 = Color3.fromRGB(24, 158, 92)
        end

        StatusSubLabel.Text = "Trạng thái: " .. tostring(State.StatusText) .. getFlightInfoText()

        local target = State.CurrentTarget
        local tChar = target and target.Character
        local tHrp = tChar and tChar:FindFirstChild("HumanoidRootPart")
        local tHum = tChar and tChar:FindFirstChildOfClass("Humanoid")
        local myHrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")

        if target and tHrp and tHum then
            TargetTitleLabel.Text = "Đang săn: " .. target.Name
            local tBounty = getBounty(target)
            TargetBountyLabel.Text = "Bounty: " .. formatCommaNumber(tBounty) .. " (" .. formatNumber(tBounty) .. ")"

            local distText = "--"
            if myHrp then
                distText = string.format("%.1fm", (tHrp.Position - myHrp.Position).Magnitude)
            end
            local hpPct = math.clamp(math.floor((tHum.Health / math.max(tHum.MaxHealth, 1)) * 100), 0, 100)
            TargetMetaLabel.Text = "Khoảng cách: " .. distText .. "  •  HP: " .. hpPct .. "%"

            if lastAvatarUserId ~= target.UserId then
                lastAvatarUserId = target.UserId
                task.spawn(function()
                    local img = getPlayerAvatar(target.UserId)
                    if env._ThanhTungV4Session == currentSession and State.CurrentTarget and State.CurrentTarget.UserId == target.UserId then
                        AvatarBox.Image = img
                    end
                end)
            end
        else
            lastAvatarUserId = nil
            AvatarBox.Image = ""
            TargetTitleLabel.Text = Config.Enabled and "Đang quét mục tiêu quanh server..." or "Đã dừng auto"
            TargetBountyLabel.Text = "Bounty: --"
            TargetMetaLabel.Text = "Khoảng cách: --  •  HP: --"
        end

        updateBaguaHud()

        local lastLogged = State.BountyHistory[#State.BountyHistory]
        if earned ~= lastLogged or (os.clock() - lastSampleTick) >= 10 then
            lastSampleTick = os.clock()
            table.insert(State.BountyHistory, earned)
            while #State.BountyHistory > State.MaxHistoryPoints do
                table.remove(State.BountyHistory, 1)
            end
            renderBountyChart()
        end
    end
end)

env._ThanhTungV4Cleanup = function()
    env._ThanhTungV4Session = (env._ThanhTungV4Session or 0) + 1
    if steppedConn then pcall(function() steppedConn:Disconnect() end) end
    if heartbeatConn then pcall(function() heartbeatConn:Disconnect() end) end
    if mainThread then pcall(task.cancel, mainThread) end
    if uiThread then pcall(task.cancel, uiThread) end
    if baguaRenderConn then pcall(function() baguaRenderConn:Disconnect() end) end
    if baguaInputConn then pcall(function() baguaInputConn:Disconnect() end) end
    clearPvPTracers()
    clearMover()
    restoreHumanoidStates(LocalPlayer.Character)
    if ScreenGui then pcall(function() ScreenGui:Destroy() end) end
end

end)
if not okRun then
    warn("[ThanhTung Hub v6 Mobile] Lỗi thực thi: " .. tostring(runErr))
end

