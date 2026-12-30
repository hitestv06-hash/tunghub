-- KAITUN SECRET LV 3000 (Sea 1)
-- Đặt file này (kaitun_sc.lua) và TungHub_TeddyDrive.lua vào thư mục workspace của executor.
local CONFIG = {
	Source = "TungHub_TeddyDrive.lua",
	Team = "Pirates",
	AutoHop = true, -- tự hop server tìm quest hint
}

if not game:IsLoaded() then game.Loaded:Wait() end
local env = getgenv()
if env.__kaitunJob == game.JobId then return end
env.__kaitunJob = game.JobId

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local RS = game:GetService("ReplicatedStorage")
local plr = Players.LocalPlayer

-------------------------------------------------- UI
local function make(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
local function round(o, r) make("UICorner", { CornerRadius = UDim.new(0, r) }, o) end
local function tween(o, props, t)
	TweenService:Create(o, TweenInfo.new(t or 0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), props):Play()
end
local function glass(o, r)
	o.BackgroundColor3 = Color3.fromRGB(190, 215, 255)
	o.BackgroundTransparency = 0.72
	round(o, r)
	local s = make("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 1.2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, o)
	make("UIGradient", { Rotation = 55, Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.5, 0.9), NumberSequenceKeypoint.new(1, 0.35) }) }, s)
end
local function text(parent, str, x, y, w, h, size, bold)
	return make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
		Text = str, TextSize = size, TextColor3 = Color3.new(1, 1, 1), TextStrokeTransparency = 0.7,
		Font = bold and Enum.Font.GothamBold or Enum.Font.GothamMedium,
		TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true }, parent)
end

local gui = make("ScreenGui", { Name = "KaitunGlass", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 2000 })
if not pcall(function() gui.Parent = gethui and gethui() or game:GetService("CoreGui") end) then
	gui.Parent = plr:WaitForChild("PlayerGui")
end

-- Dynamic Island
local island = make("TextButton", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10),
	Size = UDim2.fromOffset(190, 36), BackgroundColor3 = Color3.new(0, 0, 0), Text = "", AutoButtonColor = false, ClipsDescendants = true }, gui)
round(island, 22)
local head = make("ImageLabel", { Position = UDim2.fromOffset(6, 5), Size = UDim2.fromOffset(26, 26), BackgroundColor3 = Color3.fromRGB(44, 44, 46) }, island)
round(head, 13)
local dot = make("Frame", { Position = UDim2.fromOffset(24, 22), Size = UDim2.fromOffset(9, 9), ZIndex = 3, BackgroundColor3 = Color3.fromRGB(48, 209, 88) }, island)
round(dot, 5)
local iTitle = text(island, "Secret 3000", 42, 8, 94, 20, 13, true)
local iPct = text(island, "0%", 138, 8, 44, 20, 13, true)
iPct.TextXAlignment = Enum.TextXAlignment.Right
iPct.TextColor3 = Color3.fromRGB(100, 210, 255)
local iStatus = text(island, "Đang khởi động...", 18, 40, 264, 34, 11)

-- Bảng Liquid Glass
local panel = make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 98), Size = UDim2.fromOffset(456, 224) }, gui)
glass(panel, 30)
panel.BackgroundColor3 = Color3.new(1, 1, 1)
panel.BackgroundTransparency = 0.28
make("UIGradient", { Rotation = 35, Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(52, 108, 176)),
	ColorSequenceKeypoint.new(0.55, Color3.fromRGB(46, 52, 104)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(104, 62, 140)) }) }, panel)
local scale = make("UIScale", {}, panel)

-- Thẻ nhân vật: model 3D + avatar
local card = make("Frame", { Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(136, 200), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.88 }, panel)
round(card, 22)
make("UIStroke", { Color = Color3.new(1, 1, 1), Transparency = 0.7 }, card)
local view = make("ViewportFrame", { Size = UDim2.fromOffset(136, 156), BackgroundTransparency = 1,
	Ambient = Color3.fromRGB(190, 190, 200), LightColor = Color3.new(1, 1, 1), LightDirection = Vector3.new(-1, -1, -1) }, card)
local world = make("WorldModel", {}, view)
local cam = make("Camera", { FieldOfView = 35 }, view)
view.CurrentCamera = cam
local face = make("ImageLabel", { Position = UDim2.fromOffset(8, 160), Size = UDim2.fromOffset(32, 32), BackgroundColor3 = Color3.fromRGB(44, 44, 46) }, card)
round(face, 16)
make("UIStroke", { Color = Color3.fromRGB(100, 210, 255), Thickness = 2 }, face)
local name1 = text(card, plr.DisplayName, 46, 159, 84, 18, 12, true)
local name2 = text(card, "@" .. plr.Name, 46, 176, 84, 16, 10)
name1.TextWrapped, name2.TextWrapped = false, false
name1.TextTruncate, name2.TextTruncate = Enum.TextTruncate.AtEnd, Enum.TextTruncate.AtEnd

task.spawn(function()
	local ok, img = pcall(Players.GetUserThumbnailAsync, Players, plr.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
	if ok then head.Image, face.Image = img, img end
end)

local model, center, dist
local function buildModel()
	local char = plr.Character
	if not (char and char:FindFirstChild("HumanoidRootPart")) then return end
	local old = char.Archivable
	char.Archivable = true
	local copy = char:Clone()
	char.Archivable = old
	if not copy then return end
	for _, o in ipairs(copy:GetDescendants()) do
		if o:IsA("LuaSourceContainer") or o:IsA("Sound") then o:Destroy()
		elseif o:IsA("BasePart") then o.Anchored = true end
	end
	if model then model:Destroy() end
	copy.Parent = world
	model = copy
	local cf, size = copy:GetBoundingBox()
	center, dist = cf.Position, math.clamp(size.Y * 1.85, 8, 22)
end
-- chụp lại mỗi 15s để cập nhật trang bị / hồi sinh
task.spawn(function()
	while gui.Parent do
		pcall(buildModel)
		task.wait(model and 15 or 2)
	end
end)
local angle = 0
local spin
spin = game:GetService("RunService").RenderStepped:Connect(function(dt)
	if not gui.Parent then return spin:Disconnect() end
	if not (panel.Visible and model) then return end
	angle = angle + dt * 0.8
	local front = model:FindFirstChild("HumanoidRootPart")
	local dir = CFrame.Angles(0, angle, 0):VectorToWorldSpace(front and front.CFrame.LookVector or Vector3.new(0, 0, -1))
	cam.CFrame = CFrame.lookAt(center + dir * dist + Vector3.new(0, 1, 0), center)
end)

local info = make("Frame", { Position = UDim2.fromOffset(152, 0), Size = UDim2.fromOffset(300, 224), BackgroundTransparency = 1 }, panel)
local function fit()
	local v = workspace.CurrentCamera.ViewportSize
	return math.max(0.5, math.min(1, (v.X - 16) / 456, (v.Y - 106) / 224))
end
local pct = text(info, "0%", 18, 40, 150, 40, 34, true)
local count = text(info, "0/40 quest", 170, 52, 112, 20, 13)
count.TextXAlignment = Enum.TextXAlignment.Right
local track = make("Frame", { Position = UDim2.fromOffset(18, 86), Size = UDim2.fromOffset(264, 14), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.6 }, info)
round(track, 7)
local fill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.new(1, 1, 1) }, track)
round(fill, 7)
make("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(10, 132, 255), Color3.fromRGB(100, 230, 255)) }, fill)
local level = text(info, "Level: ...", 18, 108, 264, 18, 12)
local status = text(info, "Đang tải script lõi...", 18, 128, 264, 34, 12)
local btn = make("TextButton", { Position = UDim2.fromOffset(18, 168), Size = UDim2.fromOffset(264, 34), Text = "Đang chạy • bấm để dừng",
	Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = Color3.new(1, 1, 1), AutoButtonColor = false }, info)
round(btn, 17)
btn.BackgroundColor3 = Color3.fromRGB(10, 132, 255)

local open = true
local function setOpen(v)
	open = v
	tween(island, { Size = v and UDim2.fromOffset(300, 80) or UDim2.fromOffset(190, 36) })
	iPct.Position = UDim2.fromOffset(v and 238 or 138, 8)
	if v then panel.Visible = true end
	tween(scale, { Scale = v and fit() or 0 }, 0.3)
	if not v then task.delay(0.3, function() if not open then panel.Visible = false end end) end
end
island.Activated:Connect(function() setOpen(not open) end)
setOpen(true)

local function say(s) status.Text = s; iStatus.Text = s end

local running = true
btn.Activated:Connect(function()
	local lib = env.__kaitunLib
	local ctl = lib and lib.Controls and lib.Controls.AutoHiddenQuest
	if not ctl then return say("Script lõi chưa tải xong") end
	running = not running
	ctl:Set(running)
	btn.Text = running and "Đang chạy • bấm để dừng" or "Đã dừng • bấm để chạy"
	btn.BackgroundColor3 = running and Color3.fromRGB(10, 132, 255) or Color3.fromRGB(255, 69, 58)
	dot.BackgroundColor3 = running and Color3.fromRGB(48, 209, 88) or btn.BackgroundColor3
end)

-------------------------------------------------- Chạy lõi
if not (isfile and isfile(CONFIG.Source)) then
	return say("Thiếu file " .. CONFIG.Source .. " trong workspace")
end
local src = readfile(CONFIG.Source)
local function patch(old, new)
	local i = 1
	local out, last = {}, 1
	while true do
		local a, b = string.find(src, old, i, true)
		if not a then break end
		out[#out + 1] = string.sub(src, last, a - 1)
		out[#out + 1] = new
		i, last = b + 1, b + 1
	end
	out[#out + 1] = string.sub(src, last)
	src = table.concat(out)
end
patch("TungHub/save2", "TungHub/kaitun") -- config riêng, không đụng config cũ
patch('"tung_hub.lua"', '"kaitun_sc.lua"') -- hop xong tự chạy lại kaitun
patch("Window = lua:CreateWindow({", "getgenv().__kaitunLib = lua\nWindow = lua:CreateWindow({")
if makefolder and isfolder and not isfolder("TungHub") then makefolder("TungHub") end

env.Team = CONFIG.Team
env.TungConfig = { AutoHiddenQuest = true, AutoHopSecretHint = CONFIG.AutoHop, auto_load_script = true }
local fn, err = loadstring(src)
if not fn then return say("Lỗi tải: " .. tostring(err)) end
task.spawn(function()
	local ok, e = pcall(fn)
	if not ok then say("Lỗi lõi: " .. tostring(e)) end
end)

-------------------------------------------------- Ẩn menu cũ + cập nhật tiến độ
local questLabel
local function findStatus(root)
	for _, o in ipairs(root:GetDescendants()) do
		if o:IsA("TextLabel") and o.Text == "Current Quest" then
			local body = o.Parent:FindFirstChild("ParagraphBody", true)
			if body then return body end
		end
	end
end

task.spawn(function()
	while gui.Parent do
		pcall(function()
			if env.__tungIsland then env.__tungIsland.Enabled = false end
			local win = env.__tungHub
			if win and win.Gui then
				win.Gui.Enabled = false
				questLabel = questLabel or findStatus(win.Gui)
				if questLabel then say(questLabel.Text) end
			end
		end)
		task.wait(1)
	end
end)

task.spawn(function()
	local remote = RS:WaitForChild("Modules"):WaitForChild("Net"):WaitForChild("RF/RequestBonusMomentReplication")
	while gui.Parent do
		pcall(function()
			local data = remote:InvokeServer({ Type = "GetMomentProgress" }).Data
			local n = 0
			for key, v in pairs(data) do
				local done = v == true or (type(v) == "table" and v.Completed == true)
				if done and key:sub(1, 5) == "Sea1/" then n = n + 1 end
			end
			if plr:GetAttribute("CompletedMap") == true then n = n + 1 end
			local p = math.clamp(n / 40, 0, 1)
			pct.Text = math.floor(p * 100) .. "%"
			iPct.Text = pct.Text
			count.Text = n .. "/40 quest"
			TweenService:Create(fill, TweenInfo.new(0.5), { Size = UDim2.fromScale(p, 1) }):Play()
			local d = plr:FindFirstChild("Data")
			level.Text = "Level: " .. tostring(d and d.Level.Value or "?") .. "  •  Cap: " .. tostring(plr:GetAttribute("LevelCap") or "?")
		end)
		task.wait(3)
	end
end)
