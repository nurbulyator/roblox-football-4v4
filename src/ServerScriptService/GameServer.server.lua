-- Script: ServerScriptService.GameServer
-- Футбол 4x4: поле, мяч, команды, роли, матч, голы/ассисты/сейвы/подкаты.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Teams = game:GetService("Teams")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local SSS = game:GetService("ServerScriptService")

local Config = require(RS:WaitForChild("Config"))
local Stats = require(SSS:WaitForChild("StatsService"))

Players.CharacterAutoLoads = false

----------------------------------------------------------------------
-- Remotes
----------------------------------------------------------------------
local Remotes = Instance.new("Folder")
Remotes.Name = "Remotes"
Remotes.Parent = RS
local function remote(class, name)
	local r = Instance.new(class)
	r.Name = name
	r.Parent = Remotes
	return r
end
local JoinRF = remote("RemoteFunction", "Join")   -- клиент -> сервер: (clubIndex, role)
local LeaveRE = remote("RemoteEvent", "Leave")    -- клиент -> сервер
local KickRE = remote("RemoteEvent", "Kick")      -- клиент -> сервер: (power, direction)
local ActionRE = remote("RemoteEvent", "Action")  -- клиент -> сервер: подкат / прыжок вратаря
local FeedRE = remote("RemoteEvent", "Feed")      -- сервер -> клиенты: (kind, text, userId)
local MoveRE = remote("RemoteEvent", "DoMove")    -- сервер -> клиент: (kind, direction)
local PassRE = remote("RemoteEvent", "Pass")
local SprintRE = remote("RemoteEvent", "Sprint")

----------------------------------------------------------------------
-- Поле
----------------------------------------------------------------------
local HL, HW = Config.HalfLength, Config.HalfWidth
local GHW, GH = Config.GoalHalfWidth, Config.GoalHeight

local map = Instance.new("Folder")
map.Name = "Pitch"
map.Parent = workspace

local function mk(name, size, cf, color, transparency, collide, material)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Transparency = transparency or 0
	p.CanCollide = collide ~= false
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = map
	return p
end

local GRASS1, GRASS2 = Color3.fromRGB(58, 140, 62), Color3.fromRGB(70, 156, 74)
mk("Ground", Vector3.new(HL * 2 + 60, 2, HW * 2 + 60), CFrame.new(0, -1, 0), Color3.fromRGB(40, 100, 45), 0, true, Enum.Material.Grass)
local stripes = 12
local stripeW = (HL * 2) / stripes
for i = 1, stripes do
	mk("Stripe", Vector3.new(stripeW, 0.1, HW * 2), CFrame.new(-HL + stripeW * (i - 0.5), 0.05, 0),
		i % 2 == 0 and GRASS1 or GRASS2, 0, false, Enum.Material.Grass)
end
local WHITE = Color3.new(1, 1, 1)
mk("HalfLine", Vector3.new(0.6, 0.12, HW * 2), CFrame.new(0, 0.1, 0), WHITE, 0, false)
mk("LineL", Vector3.new(0.6, 0.12, HW * 2), CFrame.new(-HL, 0.1, 0), WHITE, 0, false)
mk("LineR", Vector3.new(0.6, 0.12, HW * 2), CFrame.new(HL, 0.1, 0), WHITE, 0, false)
mk("LineN", Vector3.new(HL * 2, 0.12, 0.6), CFrame.new(0, 0.1, -HW), WHITE, 0, false)
mk("LineS", Vector3.new(HL * 2, 0.12, 0.6), CFrame.new(0, 0.1, HW), WHITE, 0, false)
local dot = mk("CenterDot", Vector3.new(0.14, 3, 3), CFrame.new(0, 0.12, 0) * CFrame.Angles(0, 0, math.rad(90)), WHITE, 0, false)
dot.Shape = Enum.PartType.Cylinder

-- Невидимые стенки и потолок
local INV = Color3.new(1, 1, 1)
mk("WallN", Vector3.new(HL * 2 + 4, 60, 1), CFrame.new(0, 30, -HW - 0.5), INV, 1)
mk("WallS", Vector3.new(HL * 2 + 4, 60, 1), CFrame.new(0, 30, HW + 0.5), INV, 1)
mk("WallW", Vector3.new(1, 60, HW * 2 + 4), CFrame.new(-HL - 0.5, 30, 0), INV, 1)
mk("WallE", Vector3.new(1, 60, HW * 2 + 4), CFrame.new(HL + 0.5, 30, 0), INV, 1)
mk("Ceiling", Vector3.new(HL * 2 + 4, 1, HW * 2 + 4), CFrame.new(0, 60, 0), INV, 1)

-- Ворота
local function buildGoal(sign)
	local px = sign * (Config.GoalLine + 0.5)
	local postColor = WHITE
	mk("PostA", Vector3.new(1, GH + 1, 1), CFrame.new(px, (GH + 1) / 2, -GHW - 0.5), postColor)
	mk("PostB", Vector3.new(1, GH + 1, 1), CFrame.new(px, (GH + 1) / 2, GHW + 0.5), postColor)
	mk("Crossbar", Vector3.new(1, 1, GHW * 2 + 2), CFrame.new(px, GH + 0.5, 0), postColor)
	local netColor = Color3.fromRGB(235, 235, 235)
	mk("NetBack", Vector3.new(0.2, GH, GHW * 2), CFrame.new(sign * (HL - 0.1), GH / 2, 0), netColor, 0.6, false)
	mk("NetTop", Vector3.new(HL - Config.GoalLine, 0.2, GHW * 2), CFrame.new(sign * (Config.GoalLine + (HL - Config.GoalLine) / 2), GH, 0), netColor, 0.6, false)
	for _, z in ipairs({ -GHW, GHW }) do
		mk("NetSide", Vector3.new(HL - Config.GoalLine, GH, 0.2),
			CFrame.new(sign * (Config.GoalLine + (HL - Config.GoalLine) / 2), GH / 2, z), netColor, 0.6, false)
	end
end
buildGoal(1)
buildGoal(-1)

-- Мяч
local ball = Instance.new("Part")
ball.Name = "Ball"
ball.Shape = Enum.PartType.Ball
ball.Size = Vector3.new(4, 4, 4)
ball.Color = Color3.fromRGB(250, 250, 250)
ball.Material = Enum.Material.SmoothPlastic
ball.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.6, 0.55, 1, 1)
ball.Position = Vector3.new(0, 2.5, 0)
ball.Anchored = true
ball.TopSurface = Enum.SurfaceType.Smooth
ball.BottomSurface = Enum.SurfaceType.Smooth
ball.Parent = workspace

----------------------------------------------------------------------
-- Состояние
----------------------------------------------------------------------
local sides = {}
for i = 1, 2 do
	local team = Instance.new("Team")
	team.Name = i == 1 and "Home" or "Away"
	team.AutoAssignable = false
	team.TeamColor = i == 1 and BrickColor.new("Bright blue") or BrickColor.new("Bright red")
	team.Parent = Teams
	sides[i] = {
		id = i,
		dir = i == 1 and 1 or -1, -- направление атаки по X
		club = 0,
		gk = nil,
		fw = {},
		score = 0,
		team = team,
	}
end

local sideOf = {}      -- [player] = side
local slotOf = {}      -- [player] = номер слота нападающего
local frozen = false
local phase = "Waiting"
local goalLock = false
local lastTouch, prevTouch, shot = nil, nil, nil
local cooldowns = {}
local holder = nil
local overtimeDone = false
local blockUntil = {}
local sprinting = {}
local stam = {}
local COIN = { Goals = 20, Assists = 10, Saves = 10, Tackles = 5 }

local function sideCount(side)
	local n = side.gk and 1 or 0
	for k = 1, Config.ForwardSlots do
		if side.fw[k] then n += 1 end
	end
	return n
end

local function bothSidesHavePlayers()
	return sideCount(sides[1]) > 0 and sideCount(sides[2]) > 0
end

local function setMessage(text)
	RS:SetAttribute("Msg", text)
end

local function publish()
	local data = {}
	for i, s in ipairs(sides) do
		local fwn = 0
		for k = 1, Config.ForwardSlots do
			if s.fw[k] then fwn += 1 end
		end
		data[i] = { club = s.club, gk = s.gk ~= nil, fw = fwn }
	end
	RS:SetAttribute("Lobby", HttpService:JSONEncode(data))
	RS:SetAttribute("HomeClub", sides[1].club)
	RS:SetAttribute("AwayClub", sides[2].club)
end

local function feed(kind, text, plr)
	FeedRE:FireAllClients(kind, text, plr and plr.UserId or 0)
end

local function award(plr, field)
	Stats.add(plr, field, 1)
	if COIN[field] then Stats.add(plr, "Coins", COIN[field]) end
	plr:SetAttribute("M" .. field, (plr:GetAttribute("M" .. field) or 0) + 1)
end

local function resetMatchStats()
	for _, p in ipairs(Players:GetPlayers()) do
		for _, f in ipairs({ "Goals", "Assists", "Saves", "Tackles" }) do
			p:SetAttribute("M" .. f, 0)
		end
	end
end

----------------------------------------------------------------------
-- Персонажи: спавн, форма, позиции
----------------------------------------------------------------------
local function spawnCFrame(plr)
	local side = sideOf[plr]
	local back = -side.dir
	local pos
	if plr:GetAttribute("Role") == "GK" then
		pos = Vector3.new(back * 68, 4, 0)
	else
		local slot = slotOf[plr] or 2
		local layouts = { Vector3.new(back * 20, 4, -18), Vector3.new(back * 10, 4, 0), Vector3.new(back * 20, 4, 18) }
		pos = layouts[slot]
	end
	return CFrame.lookAt(pos, pos + Vector3.new(side.dir, 0, 0))
end

local function applySpeed(plr)
	local char = plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then return end
	hum.UseJumpPower = true
	hum.JumpPower = 50
	if frozen then
		hum.WalkSpeed = 0
		hum.JumpPower = 0
	else
		hum.WalkSpeed = plr:GetAttribute("Role") == "GK" and Config.KeeperSpeed or Config.ForwardSpeed
	end
end

local function positionPlayer(plr)
	local char = plr.Character
	if char and sideOf[plr] and char.PrimaryPart then
		char:PivotTo(spawnCFrame(plr))
		char.PrimaryPart.AssemblyLinearVelocity = Vector3.zero
	end
end

local R15_PARTS = { "UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm" }
local R15_LEGS = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" }

local function applyKit(plr)
	local char, side = plr.Character, sideOf[plr]
	if not (char and side) then return end
	local club = Config.Clubs[side.club]
	if not club then return end
	local color = plr:GetAttribute("Role") == "GK" and Config.GKColors[side.id] or club.Color
	local shorts = color:Lerp(Color3.new(0, 0, 0), 0.35)
	for _, d in ipairs(char:GetChildren()) do
		if d:IsA("Shirt") or d:IsA("Pants") or d:IsA("ShirtGraphic") then d:Destroy() end
	end
	local bc = char:FindFirstChildOfClass("BodyColors")
	if bc then
		bc.TorsoColor3, bc.LeftArmColor3, bc.RightArmColor3 = color, color, color
		bc.LeftLegColor3, bc.RightLegColor3 = shorts, shorts
	end
	for _, n in ipairs(R15_PARTS) do
		local p = char:FindFirstChild(n)
		if p then p.Color = color end
	end
	for _, n in ipairs(R15_LEGS) do
		local p = char:FindFirstChild(n)
		if p then p.Color = shorts end
	end
	for _, n in ipairs({ "Torso", "Left Arm", "Right Arm" }) do
		local p = char:FindFirstChild(n)
		if p then p.Color = color end
	end
	for _, n in ipairs({ "Left Leg", "Right Leg" }) do
		local p = char:FindFirstChild(n)
		if p then p.Color = shorts end
	end
end

local spawning = {}
local function spawnPlayer(plr)
	if spawning[plr] or not sideOf[plr] then return end
	spawning[plr] = true
	plr:LoadCharacter()
	spawning[plr] = nil
	local char = plr.Character
	if not char or not sideOf[plr] then return end
	char:WaitForChild("HumanoidRootPart", 5)
	positionPlayer(plr)
	applySpeed(plr)
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.Died:Connect(function()
			task.delay(2, function()
				if sideOf[plr] then spawnPlayer(plr) end
			end)
		end)
	end
	task.delay(0.6, function() applyKit(plr) end)
	task.delay(2.5, function() applyKit(plr) end)
end

----------------------------------------------------------------------
-- Вход / выход из команды
----------------------------------------------------------------------
local function leave(plr)
	local side = sideOf[plr]
	if not side then return end
	sideOf[plr] = nil
	slotOf[plr] = nil
	if side.gk == plr then side.gk = nil end
	for k = 1, Config.ForwardSlots do
		if side.fw[k] == plr then side.fw[k] = nil end
	end
	plr:SetAttribute("Role", nil)
	plr.Team = nil
	if sideCount(side) == 0 then
		side.club = 0
		side.team.Name = side.id == 1 and "Home" or "Away"
	end
	publish()
end

local function join(plr, clubIndex, role)
	if type(clubIndex) ~= "number" or not Config.Clubs[clubIndex] then return false, "Неизвестный клуб" end
	if role ~= "GK" and role ~= "FW" then return false, "Неизвестная роль" end

	leave(plr)

	local target
	for _, s in ipairs(sides) do
		if s.club == clubIndex then target = s end
	end
	if not target then
		for _, s in ipairs(sides) do
			if s.club == 0 and not target then target = s end
		end
	end
	if not target then return false, "Этот клуб сейчас недоступен: оба места в матче заняты другими клубами" end

	local slot = 0
	if role == "GK" then
		if target.gk then return false, "Вратарь уже занят" end
	else
		for k = 1, Config.ForwardSlots do
			if not target.fw[k] and slot == 0 then slot = k end
		end
		if slot == 0 then return false, "Все места нападающих заняты" end
	end

	target.club = clubIndex
	if role == "GK" then target.gk = plr else target.fw[slot] = plr end
	sideOf[plr] = target
	slotOf[plr] = slot
	plr:SetAttribute("Role", role)
	local club = Config.Clubs[clubIndex]
	target.team.Name = club.Name
	target.team.TeamColor = BrickColor.new(club.Color)
	plr.Team = target.team
	publish()
	task.spawn(spawnPlayer, plr)
	return true
end

JoinRF.OnServerInvoke = function(plr, clubIndex, role)
	local now = os.clock()
	if cooldowns[plr] and cooldowns[plr].join and now - cooldowns[plr].join < 1 then
		return false, "Подождите секунду"
	end
	cooldowns[plr] = cooldowns[plr] or {}
	cooldowns[plr].join = now
	return join(plr, clubIndex, role)
end

LeaveRE.OnServerEvent:Connect(function(plr)
	leave(plr)
	if plr.Character then plr.Character:Destroy() end
end)

----------------------------------------------------------------------
-- Касания мяча, ассисты, сейвы
----------------------------------------------------------------------
local function registerTouch(plr)
	local side = sideOf[plr]
	if not side then return end
	local now = os.clock()

	-- сейв: удар в створ, касается игрок обороняющейся команды
	if shot and now - shot.t < 5 and side ~= shot.side then
		if plr:GetAttribute("Role") == "GK" then
			award(plr, "Saves")
			feed("SAVE", "🧤 " .. plr.DisplayName .. " — СЕЙВ!", plr)
		end
		shot = nil
	end

	if lastTouch and lastTouch.player == plr then
		lastTouch.t = now
	else
		prevTouch = lastTouch
		lastTouch = { player = plr, side = side, t = now }
	end
end

ball.Touched:Connect(function(hit)
	local char = hit:FindFirstAncestorWhichIsA("Model")
	if not char then return end
	local plr = Players:GetPlayerFromCharacter(char)
	if plr then registerTouch(plr) end
end)

local function setBallVelocity(v)
	ball.AssemblyLinearVelocity = v
end

local function resetBall()
	ball.Anchored = true
	ball.AssemblyLinearVelocity = Vector3.zero
	ball.AssemblyAngularVelocity = Vector3.zero
	ball.CFrame = CFrame.new(0, 2.5, 0)
	lastTouch, prevTouch, shot = nil, nil, nil
	holder = nil
	task.wait()
	ball.Anchored = false
	pcall(function() ball:SetNetworkOwner(nil) end)
end

----------------------------------------------------------------------
-- Удар
----------------------------------------------------------------------
local function predictShot(plr, v)
	local side = sideOf[plr]
	if not side then return end
	if v.X * side.dir < 8 then return end
	local goalX = side.dir * Config.GoalLine
	local p = ball.Position
	local t = (goalX - p.X) / v.X
	if t <= 0 or t > 4 then return end
	local z = p.Z + v.Z * t
	local y = p.Y + v.Y * t - 0.5 * workspace.Gravity * t * t
	if math.abs(z) < GHW + 3 and y < GH + 2 then
		shot = { side = side, player = plr, t = os.clock() }
	end
end

KickRE.OnServerEvent:Connect(function(plr, power, dir)
	if typeof(power) ~= "number" or typeof(dir) ~= "Vector3" then return end
	if not sideOf[plr] or frozen or ball.Anchored then return end
	local char = plr.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum or hum.Health <= 0 or hum.PlatformStand then return end
	if (ball.Position - hrp.Position).Magnitude > 9 then return end
	cooldowns[plr] = cooldowns[plr] or {}
	local now = os.clock()
	if cooldowns[plr].kick and now - cooldowns[plr].kick < Config.KickCooldown then return end
	cooldowns[plr].kick = now

	power = math.clamp(power, 0, 1)
	local flat = Vector3.new(dir.X, 0, dir.Z)
	if flat.Magnitude < 0.1 then flat = hrp.CFrame.LookVector end
	flat = flat.Unit
	local vel = flat * (35 + 75 * power) + Vector3.new(0, 4 + 22 * power, 0)
	holder = nil
	blockUntil[plr] = now + 0.4
	registerTouch(plr)
	setBallVelocity(vel)
	predictShot(plr, vel)
end)

-- Пас (ПКМ): ищем союзника в направлении взгляда
PassRE.OnServerEvent:Connect(function(plr, dir)
	if typeof(dir) ~= "Vector3" then return end
	local side = sideOf[plr]
	if not side or frozen or ball.Anchored then return end
	local char = plr.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum or hum.Health <= 0 or hum.PlatformStand then return end
	if (ball.Position - hrp.Position).Magnitude > 9 then return end
	cooldowns[plr] = cooldowns[plr] or {}
	local now = os.clock()
	if cooldowns[plr].kick and now - cooldowns[plr].kick < Config.KickCooldown then return end
	cooldowns[plr].kick = now

	local flat = Vector3.new(dir.X, 0, dir.Z)
	if flat.Magnitude < 0.1 then flat = hrp.CFrame.LookVector end
	flat = flat.Unit
	local best, bestScore, bestPos
	for mate, mSide in pairs(sideOf) do
		local mhrp = mate ~= plr and mSide == side and mate.Character and mate.Character:FindFirstChild("HumanoidRootPart")
		if mhrp then
			local v = Vector3.new(mhrp.Position.X - hrp.Position.X, 0, mhrp.Position.Z - hrp.Position.Z)
			local d = v.Magnitude
			if d > 6 and d < 100 then
				local dot = v.Unit:Dot(flat)
				local score = dot * 100 - d * 0.2
				if dot > 0.85 and (not bestScore or score > bestScore) then
					best, bestScore = mate, score
					bestPos = mhrp.Position + mhrp.AssemblyLinearVelocity * 0.4
				end
			end
		end
	end
	local vel
	if bestPos then
		local v = Vector3.new(bestPos.X - ball.Position.X, 0, bestPos.Z - ball.Position.Z)
		vel = v.Unit * math.clamp(v.Magnitude * 1.6, 40, 95) + Vector3.new(0, 3, 0)
	else
		vel = flat * 55 + Vector3.new(0, 3, 0)
	end
	holder = nil
	blockUntil[plr] = now + 0.4
	registerTouch(plr)
	setBallVelocity(vel)
end)

-- Спринт и выносливость
SprintRE.OnServerEvent:Connect(function(plr, on)
	sprinting[plr] = on == true
end)

local locked = {}
task.spawn(function()
	while true do
		task.wait(0.1)
		for plr in pairs(sideOf) do
			local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
			if hum and not frozen and not hum.PlatformStand then
				local s = stam[plr] or 100
				local base = plr:GetAttribute("Role") == "GK" and Config.KeeperSpeed or Config.ForwardSpeed
				if sprinting[plr] and not locked[plr] and s > 0 and hum.MoveDirection.Magnitude > 0.1 then
					s = math.max(0, s - 2.5)
					if s <= 0 then locked[plr] = true end
					hum.WalkSpeed = base * 1.4
				else
					s = math.min(100, s + 1.5)
					if s >= 20 then locked[plr] = nil end
					hum.WalkSpeed = base
				end
				stam[plr] = s
				plr:SetAttribute("Stamina", s)
			end
		end
	end
end)

----------------------------------------------------------------------
-- Подкат (нападающий) / прыжок (вратарь)
----------------------------------------------------------------------
local function tilt(char, on)
	pcall(function()
		local root = char.LowerTorso.Root
		if on then
			root:SetAttribute("OrigC0", root.C0)
			root.C0 = root.C0 * CFrame.Angles(math.rad(-75), 0, 0)
		else
			local orig = root:GetAttribute("OrigC0")
			if orig then root.C0 = orig end
		end
	end)
end

ActionRE.OnServerEvent:Connect(function(plr, dir)
	if typeof(dir) ~= "Vector3" then return end
	local side = sideOf[plr]
	if not side or frozen then return end
	local char = plr.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum or hum.Health <= 0 or hum.PlatformStand then return end
	cooldowns[plr] = cooldowns[plr] or {}
	local now = os.clock()
	if cooldowns[plr].action and now - cooldowns[plr].action < Config.ActionCooldown then return end
	cooldowns[plr].action = now

	local flat = Vector3.new(dir.X, 0, dir.Z)
	if flat.Magnitude < 0.1 then flat = hrp.CFrame.LookVector end
	flat = flat.Unit

	local isKeeper = plr:GetAttribute("Role") == "GK"
	local duration = isKeeper and 0.9 or 0.7
	hum.PlatformStand = true
	tilt(char, true)
	MoveRE:FireClient(plr, isKeeper and "dive" or "slide", flat)

	task.spawn(function()
		local hit = {}
		local t0 = os.clock()
		while os.clock() - t0 < duration do
			if not isKeeper and hrp.Parent then
				for other, oSide in pairs(sideOf) do
					if oSide ~= side and not hit[other] and other.Character then
						local oHrp = other.Character:FindFirstChild("HumanoidRootPart")
						if oHrp and (oHrp.Position - hrp.Position).Magnitude < 5.5 then
							-- подкат засчитывается, только если у соперника мяч
							local hasBall = (ball.Position - oHrp.Position).Magnitude < 9
								or (lastTouch and lastTouch.player == other and os.clock() - lastTouch.t < 1.5)
							if hasBall then
								hit[other] = true
								local oHum = other.Character:FindFirstChildOfClass("Humanoid")
								if oHum then
									oHum.PlatformStand = true
									task.delay(1.1, function()
										if oHum.Parent then oHum.PlatformStand = false end
									end)
								end
								holder = nil
								blockUntil[other] = os.clock() + 1.2
								registerTouch(plr)
								setBallVelocity(flat * 35 + Vector3.new(0, 12, 0))
								shot = nil
								award(plr, "Tackles")
								feed("TACKLE", "🦵 " .. plr.DisplayName .. " — ПОДКАТ!", plr)
							end
						end
					end
				end
			end
			task.wait(0.05)
		end
		tilt(char, false)
		if hum.Parent then hum.PlatformStand = false end
	end)
end)

----------------------------------------------------------------------
-- Гол
----------------------------------------------------------------------
local function kickoff(freezeTime)
	frozen = true
	for plr in pairs(sideOf) do applySpeed(plr) end
	ball.Anchored = true
	ball.AssemblyLinearVelocity = Vector3.zero
	ball.AssemblyAngularVelocity = Vector3.zero
	ball.CFrame = CFrame.new(0, 2.5, 0)
	lastTouch, prevTouch, shot = nil, nil, nil
	holder = nil
	for plr in pairs(sideOf) do positionPlayer(plr) end
	task.wait(freezeTime)
	frozen = false
	for plr in pairs(sideOf) do applySpeed(plr) end
	ball.Anchored = false
	pcall(function() ball:SetNetworkOwner(nil) end)
end

local function onGoal(scoringSide)
	if phase ~= "Playing" and phase ~= "Overtime" then
		-- тренировка: просто возвращаем мяч в центр
		task.wait(1.5)
		resetBall()
		goalLock = false
		return
	end

	local side = sides[scoringSide]
	local scorer = lastTouch
	local text
	if scorer and scorer.player.Parent then
		if scorer.side == side then
			award(scorer.player, "Goals")
			text = "⚽ ГОЛ! " .. scorer.player.DisplayName
			local ast = prevTouch
			local assister
			if ast and ast.side == side and ast.player ~= scorer.player and ast.player.Parent
				and os.clock() - ast.t < 8 then
				assister = ast.player
				award(assister, "Assists")
				text ..= " (ассист: " .. assister.DisplayName .. ")"
			end
			feed("GOAL", text, scorer.player)
			if assister then
				feed("ASSIST", "🎯 " .. assister.DisplayName .. " — АССИСТ!", assister)
			end
		else
			text = "⚽ АВТОГОЛ! " .. scorer.player.DisplayName
			feed("INFO", text, nil)
		end
	else
		text = "⚽ ГОЛ!"
		feed("INFO", text, nil)
	end

	side.score += 1
	RS:SetAttribute(scoringSide == 1 and "ScoreHome" or "ScoreAway", side.score)
	setMessage(text)
	if phase == "Overtime" then
		overtimeDone = true
		goalLock = false
		return
	end
	task.wait(Config.GoalCelebration)
	if phase == "Playing" then
		setMessage("")
		kickoff(1.5)
	end
	goalLock = false
end

RunService.Heartbeat:Connect(function(dt)
	if ball.Anchored then return end
	local p = ball.Position
	if p.Y < -30 or p.Y > 80 or math.abs(p.X) > 95 or math.abs(p.Z) > 60 then
		resetBall()
		return
	end
	if p.Y < 2.8 then
		local k = math.max(0, 1 - 0.6 * dt)
		local v = ball.AssemblyLinearVelocity
		ball.AssemblyLinearVelocity = Vector3.new(v.X * k, v.Y, v.Z * k)
		ball.AssemblyAngularVelocity = ball.AssemblyAngularVelocity * math.max(0, 1 - 0.5 * dt)
	end
	if not goalLock and math.abs(p.X) >= Config.GoalLine and math.abs(p.Z) < GHW and p.Y < GH then
		goalLock = true
		task.spawn(onGoal, p.X > 0 and 1 or 2)
	end
end)

----------------------------------------------------------------------
-- Ведение мяча (мяч "прилипает" к ногам)
----------------------------------------------------------------------
local function planar(v) return Vector3.new(v.X, 0, v.Z) end

RunService.Heartbeat:Connect(function()
	if ball.Anchored or frozen then
		holder = nil
		return
	end
	local now = os.clock()
	if holder then
		local char = holder.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not hrp or not hum or hum.Health <= 0 or hum.PlatformStand or not sideOf[holder]
			or ball.Position.Y > 6 or (planar(ball.Position) - planar(hrp.Position)).Magnitude > 8 then
			holder = nil
		else
			local target = hrp.Position + hrp.CFrame.LookVector * 3.6
			target = Vector3.new(target.X, 2, target.Z)
			local vel = (target - ball.Position) * 18 + planar(hrp.AssemblyLinearVelocity)
			ball.AssemblyLinearVelocity = vel
			ball.AssemblyAngularVelocity = Vector3.new(vel.Z, 0, -vel.X) / 2
		end
	else
		if ball.Position.Y < 5 and ball.AssemblyLinearVelocity.Magnitude < 45 then
			local best, bd = nil, 5
			for plr in pairs(sideOf) do
				local char = plr.Character
				local hrp = char and char:FindFirstChild("HumanoidRootPart")
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				if hrp and hum and hum.Health > 0 and not hum.PlatformStand and (blockUntil[plr] or 0) < now then
					local d = (planar(ball.Position) - planar(hrp.Position)).Magnitude
					if d < bd then best, bd = plr, d end
				end
			end
			if best then
				holder = best
				registerTouch(best)
			end
		end
	end
end)

----------------------------------------------------------------------
-- ИИ-вратарь (если в команде нет вратаря-игрока)
----------------------------------------------------------------------
local aiK = {}
for _, side in ipairs(sides) do
	local m = Instance.new("Model")
	m.Name = "AIKeeper" .. side.id
	local color = Config.GKColors[side.id]
	local function part(n, size, pos, shape)
		local p = Instance.new("Part")
		p.Name = n
		p.Size = size
		p.Color = n == "Head" and Color3.fromRGB(255, 204, 153) or color
		p.Anchored = true
		p.CanCollide = false
		if shape then p.Shape = shape end
		p.CFrame = CFrame.new(pos)
		p.Parent = m
		return p
	end
	m.PrimaryPart = part("Body", Vector3.new(3, 4, 1.6), Vector3.new(0, 3.5, 0))
	part("Head", Vector3.new(1.6, 1.6, 1.6), Vector3.new(0, 6.3, 0), Enum.PartType.Ball)
	part("ArmL", Vector3.new(1, 3.5, 1), Vector3.new(-2, 3.8, 0))
	part("ArmR", Vector3.new(1, 3.5, 1), Vector3.new(2, 3.8, 0))
	part("Legs", Vector3.new(2.6, 2.5, 1.4), Vector3.new(0, 1.25, 0))
	aiK[side.id] = { model = m, z = 0, cd = 0 }
end

RunService.Heartbeat:Connect(function(dt)
	for _, side in ipairs(sides) do
		local ai = aiK[side.id]
		local active = sideCount(side) > 0 and not side.gk
		ai.model.Parent = active and map or nil
		if active then
			local x = -side.dir * (Config.GoalLine - 5)
			local targetZ = math.clamp(ball.Position.Z, -GHW + 3, GHW - 3)
			ai.z += math.clamp(targetZ - ai.z, -26 * dt, 26 * dt)
			ai.model:PivotTo(CFrame.new(x, 0, ai.z) * CFrame.Angles(0, side.dir > 0 and math.rad(90) or math.rad(-90), 0))
			local center = Vector3.new(x, 3, ai.z)
			if not ball.Anchored and os.clock() > ai.cd and (ball.Position - center).Magnitude < 6 then
				ai.cd = os.clock() + 0.6
				holder = nil
				local wasShot = shot and shot.side ~= side
				shot = nil
				ball.AssemblyLinearVelocity = Vector3.new(side.dir * 45, 16, (ball.Position.Z - ai.z) * 4)
				if wasShot then feed("INFO", "🤖 Сейв ИИ-вратаря!", nil) end
			end
		end
	end
end)

----------------------------------------------------------------------
-- Цикл матча
----------------------------------------------------------------------
local function finishMatch()
	phase = "Ended"
	local a, b = sides[1], sides[2]
	local result
	if a.score > b.score then
		result = Config.Clubs[a.club] and Config.Clubs[a.club].Name or "Home"
	elseif b.score > a.score then
		result = Config.Clubs[b.club] and Config.Clubs[b.club].Name or "Away"
	end
	for plr, side in pairs(sideOf) do
		Stats.add(plr, "Games", 1)
		if (side == a and a.score > b.score) or (side == b and b.score > a.score) then
			Stats.add(plr, "Wins", 1)
		end
	end
	-- награды: MVP, Золотая бутса, Золотая перчатка, монеты
	local boot, glove, mvp
	local bg, gg, bm = 0, 0, -1
	for plr in pairs(sideOf) do
		local g = plr:GetAttribute("MGoals") or 0
		local sv = plr:GetAttribute("MSaves") or 0
		local score = g * 3 + (plr:GetAttribute("MAssists") or 0) * 2 + sv * 2 + (plr:GetAttribute("MTackles") or 0)
		if g > bg then boot, bg = plr, g end
		if sv > gg then glove, gg = plr, sv end
		if score > bm then mvp, bm = plr, score end
		Stats.add(plr, "Coins", 15)
		local ps = sideOf[plr]
		if (ps == a and a.score > b.score) or (ps == b and b.score > a.score) then Stats.add(plr, "Coins", 50) end
	end
	if mvp and bm > 0 then
		Stats.add(mvp, "Coins", 25)
		feed("INFO", "⭐ MVP: " .. mvp.DisplayName, nil)
	end
	if boot then feed("INFO", "👟 Золотая бутса: " .. boot.DisplayName .. " (" .. bg .. ")", nil) end
	if glove then feed("INFO", "🧤 Золотая перчатка: " .. glove.DisplayName .. " (" .. gg .. ")", nil) end
	local text = result and ("🏆 Победа: " .. result .. "  " .. a.score .. ":" .. b.score)
		or ("🤝 Ничья " .. a.score .. ":" .. b.score)
	setMessage(text)
	feed("INFO", text, nil)
end

task.spawn(function()
	resetBall()
	while true do
		phase = "Waiting"
		RS:SetAttribute("Phase", phase)
		RS:SetAttribute("TimeLeft", Config.MatchLength)
		setMessage("Ждём игроков: нужны люди в обеих командах (тренировка пока доступна)")
		repeat task.wait(0.5) until bothSidesHavePlayers()

		for _, s in ipairs(sides) do s.score = 0 end
		RS:SetAttribute("ScoreHome", 0)
		RS:SetAttribute("ScoreAway", 0)
		resetMatchStats()

		phase = "Countdown"
		RS:SetAttribute("Phase", phase)
		frozen = true
		for plr in pairs(sideOf) do applySpeed(plr) end
		for i = Config.CountdownTime, 1, -1 do
			setMessage("Матч начнётся через " .. i)
			task.wait(1)
			if not bothSidesHavePlayers() then break end
		end

		if bothSidesHavePlayers() then
			phase = "Playing"
			RS:SetAttribute("Phase", phase)
			setMessage("СТАРТ!")
			task.spawn(function()
				task.wait(1.5)
				if phase == "Playing" then setMessage("") end
			end)
			kickoff(0.5)

			local endTime = os.clock() + Config.MatchLength
			while os.clock() < endTime and bothSidesHavePlayers()
				and sides[1].score < Config.MaxGoals and sides[2].score < Config.MaxGoals do
				RS:SetAttribute("TimeLeft", math.max(0, math.ceil(endTime - os.clock())))
				task.wait(0.25)
			end

			if bothSidesHavePlayers() and sides[1].score == sides[2].score then
				phase = "Overtime"
				RS:SetAttribute("Phase", phase)
				overtimeDone = false
				setMessage("⏱ ОВЕРТАЙМ — золотой гол!")
				kickoff(2)
				setMessage("")
				local otEnd = os.clock() + 60
				while os.clock() < otEnd and not overtimeDone and bothSidesHavePlayers() do
					RS:SetAttribute("TimeLeft", math.max(0, math.ceil(otEnd - os.clock())))
					task.wait(0.25)
				end
				if overtimeDone then task.wait(Config.GoalCelebration) end
			end

			if bothSidesHavePlayers() then
				finishMatch()
				task.wait(10)
			else
				phase = "Waiting"
				setMessage("Матч прерван: в одной из команд не осталось игроков")
				task.wait(3)
			end
		end

		frozen = false
		for plr in pairs(sideOf) do applySpeed(plr) end
		goalLock = false
		ball.Anchored = false
		resetBall()
		for plr in pairs(sideOf) do positionPlayer(plr) end
	end
end)

----------------------------------------------------------------------
-- Игроки
----------------------------------------------------------------------
Players.PlayerAdded:Connect(function(plr)
	Stats.load(plr)
	for _, f in ipairs({ "Goals", "Assists", "Saves", "Tackles" }) do
		plr:SetAttribute("M" .. f, 0)
	end
end)
for _, plr in ipairs(Players:GetPlayers()) do
	task.spawn(function()
		Stats.load(plr)
	end)
end

Players.PlayerRemoving:Connect(function(plr)
	leave(plr)
	cooldowns[plr] = nil
	Stats.unload(plr)
end)

game:BindToClose(function()
	for _, plr in ipairs(Players:GetPlayers()) do
		Stats.save(plr)
	end
end)

task.spawn(function()
	while true do
		task.wait(120)
		for _, plr in ipairs(Players:GetPlayers()) do
			Stats.save(plr)
		end
	end
end)

publish()
RS:SetAttribute("ScoreHome", 0)
RS:SetAttribute("ScoreAway", 0)
RS:SetAttribute("Phase", phase)
