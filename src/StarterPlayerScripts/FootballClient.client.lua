-- LocalScript: StarterPlayer.StarterPlayerScripts.FootballClient
-- Меню выбора команды/роли, счёт, лента событий, статистика, управление.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")

local plr = Players.LocalPlayer
local Config = require(RS:WaitForChild("Config"))
local Remotes = RS:WaitForChild("Remotes")
local JoinRF = Remotes:WaitForChild("Join")
local LeaveRE = Remotes:WaitForChild("Leave")
local KickRE = Remotes:WaitForChild("Kick")
local ActionRE = Remotes:WaitForChild("Action")
local FeedRE = Remotes:WaitForChild("Feed")
local MoveRE = Remotes:WaitForChild("DoMove")
local PassRE = Remotes:WaitForChild("Pass")
local SprintRE = Remotes:WaitForChild("Sprint")

----------------------------------------------------------------------
-- UI helpers
----------------------------------------------------------------------
local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props or {}) do o[k] = v end
	if parent then o.Parent = parent end
	return o
end
local function corner(o, r)
	new("UICorner", { CornerRadius = UDim.new(0, r or 8) }, o)
end
local function label(props, parent)
	props.BackgroundTransparency = props.BackgroundTransparency or 1
	props.Font = props.Font or Enum.Font.GothamBold
	props.TextColor3 = props.TextColor3 or Color3.new(1, 1, 1)
	props.TextScaled = props.TextScaled == nil and true or props.TextScaled
	return new("TextLabel", props, parent)
end

local gui = new("ScreenGui", { Name = "FootballUI", ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, plr:WaitForChild("PlayerGui"))

local function clubName(i)
	return Config.Clubs[i] and Config.Clubs[i].Name or "—"
end
local function clubColor(i)
	return Config.Clubs[i] and Config.Clubs[i].Color or Color3.fromRGB(80, 80, 80)
end

----------------------------------------------------------------------
-- HUD: счёт и таймер
----------------------------------------------------------------------
local hud = new("Frame", { Size = UDim2.fromOffset(520, 64), Position = UDim2.new(0.5, -260, 0, 10), BackgroundColor3 = Color3.fromRGB(20, 20, 28), BackgroundTransparency = 0.15 }, gui)
corner(hud, 12)
local homeBar = new("Frame", { Size = UDim2.new(0, 6, 1, -12), Position = UDim2.fromOffset(6, 6), BorderSizePixel = 0 }, hud)
local awayBar = new("Frame", { Size = UDim2.new(0, 6, 1, -12), Position = UDim2.new(1, -12, 0, 6), BorderSizePixel = 0 }, hud)
local homeName = label({ Size = UDim2.fromOffset(170, 26), Position = UDim2.fromOffset(18, 6), TextXAlignment = Enum.TextXAlignment.Left, Text = "—" }, hud)
local awayName = label({ Size = UDim2.fromOffset(170, 26), Position = UDim2.new(1, -188, 0, 6), TextXAlignment = Enum.TextXAlignment.Right, Text = "—" }, hud)
local scoreLbl = label({ Size = UDim2.fromOffset(140, 40), Position = UDim2.new(0.5, -70, 0, 4), Text = "0 : 0", TextSize = 32 }, hud)
local timeLbl = label({ Size = UDim2.fromOffset(100, 18), Position = UDim2.new(0.5, -50, 1, -22), Text = "5:00", TextColor3 = Color3.fromRGB(200, 200, 200) }, hud)
local homeLine = label({ Size = UDim2.fromOffset(170, 16), Position = UDim2.fromOffset(18, 36), TextXAlignment = Enum.TextXAlignment.Left, Text = "", TextColor3 = Color3.fromRGB(170, 170, 170) }, hud)
local awayLine = label({ Size = UDim2.fromOffset(170, 16), Position = UDim2.new(1, -188, 0, 36), TextXAlignment = Enum.TextXAlignment.Right, Text = "", TextColor3 = Color3.fromRGB(170, 170, 170) }, hud)

local banner = label({ Size = UDim2.fromOffset(620, 34), Position = UDim2.new(0.5, -310, 0, 82), Text = "", BackgroundTransparency = 1, TextStrokeTransparency = 0.4 }, gui)

local function updateHud()
	local hc, ac = RS:GetAttribute("HomeClub") or 0, RS:GetAttribute("AwayClub") or 0
	homeName.Text = hc > 0 and clubName(hc) or "Свободно"
	awayName.Text = ac > 0 and clubName(ac) or "Свободно"
	homeBar.BackgroundColor3 = clubColor(hc)
	awayBar.BackgroundColor3 = clubColor(ac)
	scoreLbl.Text = (RS:GetAttribute("ScoreHome") or 0) .. " : " .. (RS:GetAttribute("ScoreAway") or 0)
	local t = RS:GetAttribute("TimeLeft") or 0
	timeLbl.Text = string.format("%d:%02d", t // 60, t % 60)
	banner.Text = RS:GetAttribute("Msg") or ""
end
for _, a in ipairs({ "HomeClub", "AwayClub", "ScoreHome", "ScoreAway", "TimeLeft", "Msg" }) do
	RS:GetAttributeChangedSignal(a):Connect(updateHud)
end
updateHud()

----------------------------------------------------------------------
-- Лента событий + большие уведомления
----------------------------------------------------------------------
local feedFrame = new("Frame", { Size = UDim2.fromOffset(340, 240), Position = UDim2.new(1, -350, 0, 90), BackgroundTransparency = 1 }, gui)
new("UIListLayout", { Padding = UDim.new(0, 4), VerticalAlignment = Enum.VerticalAlignment.Top, SortOrder = Enum.SortOrder.LayoutOrder }, feedFrame)

local kindColors = {
	GOAL = Color3.fromRGB(255, 214, 0),
	ASSIST = Color3.fromRGB(80, 200, 255),
	SAVE = Color3.fromRGB(90, 255, 140),
	TACKLE = Color3.fromRGB(255, 150, 70),
	INFO = Color3.fromRGB(255, 255, 255),
}
local bigText = {
	GOAL = "⚽ ГОЛ!", ASSIST = "🎯 АССИСТ!", SAVE = "🧤 СЕЙВ!", TACKLE = "🦵 ПОДКАТ!",
}
local popup = label({ Size = UDim2.fromOffset(500, 80), Position = UDim2.new(0.5, -250, 0.28, 0), Text = "", TextTransparency = 1, TextStrokeTransparency = 1 }, gui)

local feedOrder = 0
FeedRE.OnClientEvent:Connect(function(kind, text, userId)
	feedOrder += 1
	local color = kindColors[kind] or Color3.new(1, 1, 1)
	local row = label({
		Size = UDim2.new(1, 0, 0, 26), Text = text, TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Right,
		TextStrokeTransparency = 0.5, LayoutOrder = feedOrder,
	}, feedFrame)
	task.delay(7, function()
		TweenService:Create(row, TweenInfo.new(0.5), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		task.wait(0.6)
		row:Destroy()
	end)

	if userId == plr.UserId and bigText[kind] then
		popup.Text = bigText[kind]
		popup.TextColor3 = color
		popup.TextTransparency = 0
		popup.TextStrokeTransparency = 0.3
		popup.Size = UDim2.fromOffset(300, 50)
		popup.Position = UDim2.new(0.5, -150, 0.28, 15)
		TweenService:Create(popup, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(500, 80), Position = UDim2.new(0.5, -250, 0.28, 0) }):Play()
		task.delay(2, function()
			TweenService:Create(popup, TweenInfo.new(0.5), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end)
	end
end)

----------------------------------------------------------------------
-- Меню: выбор клуба и роли
----------------------------------------------------------------------
local menu = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(8, 10, 18), BackgroundTransparency = 0.35, Visible = true, ZIndex = 5 }, gui)
label({ Size = UDim2.fromOffset(600, 60), Position = UDim2.new(0.5, -300, 0, 20), Text = "⚽ ФУТБОЛ 4 на 4", ZIndex = 6 }, menu)
label({ Size = UDim2.fromOffset(600, 22), Position = UDim2.new(0.5, -300, 0, 80), Text = "Выбери клуб из топа, затем роль: вратарь или нападающий", TextColor3 = Color3.fromRGB(200, 200, 210), Font = Enum.Font.Gotham, ZIndex = 6 }, menu)

local listPanel = new("Frame", { Size = UDim2.fromOffset(420, 420), Position = UDim2.new(0.5, -440, 0, 130), BackgroundColor3 = Color3.fromRGB(22, 24, 36), ZIndex = 6 }, menu)
corner(listPanel, 14)
label({ Size = UDim2.new(1, -20, 0, 30), Position = UDim2.fromOffset(10, 6), Text = "🏆 ТОП КЛУБЫ", TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 7 }, listPanel)
local scroll = new("ScrollingFrame", { Size = UDim2.new(1, -20, 1, -50), Position = UDim2.fromOffset(10, 42), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6, CanvasSize = UDim2.new(0, 0, 0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 7 }, listPanel)
new("UIListLayout", { Padding = UDim.new(0, 6) }, scroll)

local detail = new("Frame", { Size = UDim2.fromOffset(420, 420), Position = UDim2.new(0.5, 20, 0, 130), BackgroundColor3 = Color3.fromRGB(22, 24, 36), ZIndex = 6 }, menu)
corner(detail, 14)
local dColor = new("Frame", { Size = UDim2.new(1, 0, 0, 8), BorderSizePixel = 0, ZIndex = 7 }, detail)
corner(dColor, 4)
local dName = label({ Size = UDim2.new(1, -20, 0, 44), Position = UDim2.fromOffset(10, 20), Text = "Выбери клуб слева", ZIndex = 7 }, detail)
local dInfo = label({ Size = UDim2.new(1, -20, 0, 60), Position = UDim2.fromOffset(10, 70), Text = "", TextScaled = false, TextSize = 18, Font = Enum.Font.Gotham, TextWrapped = true, TextColor3 = Color3.fromRGB(190, 190, 200), ZIndex = 7 }, detail)
local gkBtn = new("TextButton", { Size = UDim2.new(1, -40, 0, 64), Position = UDim2.fromOffset(20, 150), BackgroundColor3 = Color3.fromRGB(255, 140, 0), Text = "🧤 ЗАЙТИ ВРАТАРЁМ", Font = Enum.Font.GothamBold, TextSize = 22, TextColor3 = Color3.new(1, 1, 1), ZIndex = 7, AutoButtonColor = true }, detail)
corner(gkBtn, 12)
local fwBtn = new("TextButton", { Size = UDim2.new(1, -40, 0, 64), Position = UDim2.fromOffset(20, 228), BackgroundColor3 = Color3.fromRGB(40, 160, 80), Text = "⚽ ЗАЙТИ НАПАДАЮЩИМ", Font = Enum.Font.GothamBold, TextSize = 22, TextColor3 = Color3.new(1, 1, 1), ZIndex = 7, AutoButtonColor = true }, detail)
corner(fwBtn, 12)
local errLbl = label({ Size = UDim2.new(1, -40, 0, 40), Position = UDim2.fromOffset(20, 304), Text = "", TextScaled = false, TextSize = 16, TextWrapped = true, TextColor3 = Color3.fromRGB(255, 110, 110), Font = Enum.Font.Gotham, ZIndex = 7 }, detail)
local specBtn = new("TextButton", { Size = UDim2.new(1, -40, 0, 36), Position = UDim2.fromOffset(20, 366), BackgroundColor3 = Color3.fromRGB(60, 62, 80), Text = "👀 Наблюдать / выйти из команды", Font = Enum.Font.Gotham, TextSize = 16, TextColor3 = Color3.new(1, 1, 1), ZIndex = 7 }, detail)
corner(specBtn, 10)
local closeBtn = new("TextButton", { Size = UDim2.fromOffset(160, 32), Position = UDim2.new(0.5, -80, 0, 566), BackgroundColor3 = Color3.fromRGB(60, 62, 80), Text = "Закрыть меню (M)", Font = Enum.Font.Gotham, TextSize = 16, TextColor3 = Color3.new(1, 1, 1), ZIndex = 7, Visible = false }, menu)
corner(closeBtn, 10)

local selected = nil
local rows = {}
local lobby = { { club = 0, gk = false, fw = 0 }, { club = 0, gk = false, fw = 0 } }

local function readLobby()
	local raw = RS:GetAttribute("Lobby")
	if raw then
		local ok, data = pcall(HttpService.JSONDecode, HttpService, raw)
		if ok then lobby = data end
	end
end

local function sideForClub(i)
	for _, s in ipairs(lobby) do
		if s.club == i then return s end
	end
end
local function freeSide()
	for _, s in ipairs(lobby) do
		if s.club == 0 then return s end
	end
end

local function refreshMenu()
	readLobby()
	for i, row in ipairs(rows) do
		local s = sideForClub(i)
		if s then
			local n = (s.gk and 1 or 0) + s.fw
			row.status.Text = "В матче · " .. n .. "/4"
			row.status.TextColor3 = Color3.fromRGB(120, 230, 140)
		elseif freeSide() then
			row.status.Text = "Свободна"
			row.status.TextColor3 = Color3.fromRGB(200, 200, 210)
		else
			row.status.Text = "Занята другим матчем"
			row.status.TextColor3 = Color3.fromRGB(230, 120, 120)
		end
		row.frame.BackgroundColor3 = (selected == i) and Color3.fromRGB(60, 64, 96) or Color3.fromRGB(34, 36, 52)
	end
	if selected then
		local s = sideForClub(selected)
		dName.Text = clubName(selected)
		dColor.BackgroundColor3 = clubColor(selected)
		local gkTaken = s and s.gk
		local fwCount = s and s.fw or 0
		dInfo.Text = "Рейтинг: #" .. selected .. "\nВратарь: " .. (gkTaken and "занят" or "свободен") .. "   Нападающие: " .. fwCount .. "/" .. Config.ForwardSlots
		gkBtn.Active = not gkTaken
		gkBtn.BackgroundColor3 = gkTaken and Color3.fromRGB(80, 80, 80) or Color3.fromRGB(255, 140, 0)
		fwBtn.Active = fwCount < Config.ForwardSlots
		fwBtn.BackgroundColor3 = fwCount < Config.ForwardSlots and Color3.fromRGB(40, 160, 80) or Color3.fromRGB(80, 80, 80)
	end
end

for i, club in ipairs(Config.Clubs) do
	local f = new("TextButton", { Size = UDim2.new(1, -8, 0, 52), BackgroundColor3 = Color3.fromRGB(34, 36, 52), Text = "", AutoButtonColor = true, ZIndex = 8, LayoutOrder = i }, scroll)
	corner(f, 10)
	new("Frame", { Size = UDim2.new(0, 8, 1, -12), Position = UDim2.fromOffset(6, 6), BackgroundColor3 = club.Color, BorderSizePixel = 0, ZIndex = 9 }, f)
	label({ Size = UDim2.fromOffset(40, 28), Position = UDim2.fromOffset(20, 12), Text = "#" .. i, TextColor3 = Color3.fromRGB(255, 214, 0), ZIndex = 9 }, f)
	label({ Size = UDim2.new(1, -80, 0, 24), Position = UDim2.fromOffset(66, 4), Text = club.Name, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 9 }, f)
	local st = label({ Size = UDim2.new(1, -80, 0, 16), Position = UDim2.fromOffset(66, 30), Text = "", TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.Gotham, ZIndex = 9 }, f)
	rows[i] = { frame = f, status = st }
	f.MouseButton1Click:Connect(function()
		selected = i
		errLbl.Text = ""
		refreshMenu()
	end)
end

local menuOpen = true
local cam = workspace.CurrentCamera

local function setMenu(open)
	menuOpen = open
	menu.Visible = open
	if open then
		refreshMenu()
		cam.CameraType = Enum.CameraType.Scriptable
	else
		cam.CameraType = Enum.CameraType.Custom
		local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
		if hum then cam.CameraSubject = hum end
	end
end

RunService:BindToRenderStep("FootballMenuCam", Enum.RenderPriority.Camera.Value + 1, function()
	if not menuOpen then return end
	cam.CameraType = Enum.CameraType.Scriptable
	local t = os.clock() * 0.12
	cam.CFrame = CFrame.lookAt(Vector3.new(math.cos(t) * 120, 60, math.sin(t) * 120), Vector3.new(0, 0, 0))
end)

plr.CharacterAdded:Connect(function(char)
	if not menuOpen then
		local hum = char:WaitForChild("Humanoid")
		cam.CameraType = Enum.CameraType.Custom
		cam.CameraSubject = hum
	end
end)

local function tryJoin(role)
	if not selected then
		errLbl.Text = "Сначала выбери клуб"
		return
	end
	local ok, err = JoinRF:InvokeServer(selected, role)
	if ok then
		errLbl.Text = ""
		closeBtn.Visible = true
		setMenu(false)
	else
		errLbl.Text = tostring(err or "Не удалось зайти")
		refreshMenu()
	end
end
gkBtn.MouseButton1Click:Connect(function() tryJoin("GK") end)
fwBtn.MouseButton1Click:Connect(function() tryJoin("FW") end)
specBtn.MouseButton1Click:Connect(function()
	LeaveRE:FireServer()
	closeBtn.Visible = false
	setMenu(true)
end)
closeBtn.MouseButton1Click:Connect(function() setMenu(false) end)

RS:GetAttributeChangedSignal("Lobby"):Connect(function()
	if menuOpen then refreshMenu() end
end)
refreshMenu()

local menuBtn = new("TextButton", { Size = UDim2.fromOffset(110, 34), Position = UDim2.fromOffset(10, 10), BackgroundColor3 = Color3.fromRGB(30, 32, 46), BackgroundTransparency = 0.1, Text = "☰ Меню (M)", Font = Enum.Font.GothamBold, TextSize = 15, TextColor3 = Color3.new(1, 1, 1) }, gui)
corner(menuBtn, 8)
menuBtn.MouseButton1Click:Connect(function() setMenu(not menuOpen) end)

----------------------------------------------------------------------
-- Окно статистики
----------------------------------------------------------------------
local statsFrame = new("Frame", { Size = UDim2.fromOffset(420, 380), Position = UDim2.new(0.5, -210, 0.5, -190), BackgroundColor3 = Color3.fromRGB(20, 22, 34), Visible = false, ZIndex = 20 }, gui)
corner(statsFrame, 14)
label({ Size = UDim2.new(1, -20, 0, 36), Position = UDim2.fromOffset(10, 8), Text = "📊 МОЯ СТАТИСТИКА", ZIndex = 21 }, statsFrame)
label({ Size = UDim2.fromOffset(180, 22), Position = UDim2.fromOffset(20, 52), Text = "ЗА КАРЬЕРУ", TextColor3 = Color3.fromRGB(255, 214, 0), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 21 }, statsFrame)
label({ Size = UDim2.fromOffset(180, 22), Position = UDim2.fromOffset(230, 52), Text = "ЭТОТ МАТЧ", TextColor3 = Color3.fromRGB(80, 200, 255), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 21 }, statsFrame)

local statDefs = {
	{ "Goals", "⚽ Голы" }, { "Assists", "🎯 Ассисты" }, { "Saves", "🧤 Сейвы" }, { "Tackles", "🦵 Подкаты" },
	{ "Wins", "🏆 Победы" }, { "Games", "🎮 Матчи" }, { "Coins", "🪙 Монеты" },
}
local careerLbls, matchLbls = {}, {}
for i, def in ipairs(statDefs) do
	local y = 84 + (i - 1) * 38
	careerLbls[def[1]] = label({ Size = UDim2.fromOffset(190, 28), Position = UDim2.fromOffset(20, y), Text = "", TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 21 }, statsFrame)
	if i <= 4 then
		matchLbls[def[1]] = label({ Size = UDim2.fromOffset(170, 28), Position = UDim2.fromOffset(230, y), Text = "", TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 21 }, statsFrame)
	end
end

local function statValue(name)
	local obj = plr:FindFirstChild("leaderstats") and plr.leaderstats:FindFirstChild(name)
		or plr:FindFirstChild("Career") and plr.Career:FindFirstChild(name)
	return obj and obj.Value or 0
end

local function refreshStats()
	for _, def in ipairs(statDefs) do
		careerLbls[def[1]].Text = def[2] .. ": " .. statValue(def[1])
		if matchLbls[def[1]] then
			matchLbls[def[1]].Text = def[2] .. ": " .. (plr:GetAttribute("M" .. def[1]) or 0)
		end
	end
end
task.spawn(function()
	while true do
		if statsFrame.Visible then refreshStats() end
		task.wait(0.4)
	end
end)

local statsBtn = new("TextButton", { Size = UDim2.fromOffset(110, 34), Position = UDim2.fromOffset(10, 50), BackgroundColor3 = Color3.fromRGB(30, 32, 46), BackgroundTransparency = 0.1, Text = "📊 Стата (T)", Font = Enum.Font.GothamBold, TextSize = 15, TextColor3 = Color3.new(1, 1, 1) }, gui)
corner(statsBtn, 8)
local function toggleStats()
	statsFrame.Visible = not statsFrame.Visible
	if statsFrame.Visible then refreshStats() end
end
statsBtn.MouseButton1Click:Connect(toggleStats)

----------------------------------------------------------------------
-- Управление: удар с зарядом, подкат / прыжок вратаря
----------------------------------------------------------------------
local hint = label({ Size = UDim2.fromOffset(360, 60), Position = UDim2.new(0, 10, 1, -70), Text = "ЛКМ (держи) — удар  |  ПКМ — пас  |  Shift — спринт\nE — подкат / прыжок вратаря  |  M — меню  |  T — статистика", TextScaled = false, TextSize = 14, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.Gotham, TextStrokeTransparency = 0.5 }, gui)

local chargeBg = new("Frame", { Size = UDim2.fromOffset(260, 14), Position = UDim2.new(0.5, -130, 1, -60), BackgroundColor3 = Color3.fromRGB(20, 20, 28), Visible = false }, gui)
corner(chargeBg, 7)
local chargeFill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(255, 214, 0), BorderSizePixel = 0 }, chargeBg)
corner(chargeFill, 7)

local stamBg = new("Frame", { Size = UDim2.fromOffset(200, 8), Position = UDim2.new(0.5, -100, 1, -36), BackgroundColor3 = Color3.fromRGB(20, 20, 28) }, gui)
corner(stamBg, 4)
local stamFill = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(80, 200, 255), BorderSizePixel = 0 }, stamBg)
corner(stamFill, 4)
plr:GetAttributeChangedSignal("Stamina"):Connect(function()
	stamFill.Size = UDim2.fromScale((plr:GetAttribute("Stamina") or 100) / 100, 1)
end)

local chargeStart = nil
RunService.RenderStepped:Connect(function()
	if chargeStart then
		local p = math.clamp((os.clock() - chargeStart) / 1, 0, 1)
		chargeFill.Size = UDim2.fromScale(p, 1)
		chargeFill.BackgroundColor3 = Color3.fromRGB(255, 255 - 160 * p, 0)
	end
end)

local function getChar()
	local c = plr.Character
	local hrp = c and c:FindFirstChild("HumanoidRootPart")
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	return c, hrp, hum
end

local function startCharge()
	if menuOpen then return end
	chargeStart = os.clock()
	chargeBg.Visible = true
end

local function releaseKick()
	if not chargeStart then return end
	local power = math.clamp((os.clock() - chargeStart) / 1, 0.15, 1)
	chargeStart = nil
	chargeBg.Visible = false
	local _, hrp = getChar()
	if hrp then
		KickRE:FireServer(power, hrp.CFrame.LookVector)
	end
end

local function doAction()
	if menuOpen then return end
	local _, hrp, hum = getChar()
	if not hrp then return end
	local dir = hum and hum.MoveDirection.Magnitude > 0.1 and hum.MoveDirection or hrp.CFrame.LookVector
	ActionRE:FireServer(dir)
end

UIS.InputBegan:Connect(function(input, processed)
	if processed then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		startCharge()
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		if not menuOpen then
			local _, hrp = getChar()
			if hrp then PassRE:FireServer(hrp.CFrame.LookVector) end
		end
	elseif input.KeyCode == Enum.KeyCode.LeftShift then
		SprintRE:FireServer(true)
	elseif input.KeyCode == Enum.KeyCode.E then
		doAction()
	elseif input.KeyCode == Enum.KeyCode.M then
		setMenu(not menuOpen)
	elseif input.KeyCode == Enum.KeyCode.T then
		toggleStats()
	end
end)
UIS.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.LeftShift then
		SprintRE:FireServer(false)
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		releaseKick()
	end
end)

if UIS.TouchEnabled then
	local kickBtn = new("TextButton", { Size = UDim2.fromOffset(90, 90), Position = UDim2.new(1, -110, 1, -130), BackgroundColor3 = Color3.fromRGB(255, 190, 0), Text = "УДАР", Font = Enum.Font.GothamBold, TextSize = 20, TextColor3 = Color3.new(0, 0, 0) }, gui)
	corner(kickBtn, 45)
	kickBtn.MouseButton1Down:Connect(startCharge)
	kickBtn.MouseButton1Up:Connect(releaseKick)
	local actBtn = new("TextButton", { Size = UDim2.fromOffset(76, 76), Position = UDim2.new(1, -200, 1, -100), BackgroundColor3 = Color3.fromRGB(230, 90, 60), Text = "ПОДКАТ", Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = Color3.new(1, 1, 1) }, gui)
	corner(actBtn, 38)
	actBtn.MouseButton1Click:Connect(doAction)
end

-- Движение при подкате/прыжке (физику своего персонажа двигает клиент)
MoveRE.OnClientEvent:Connect(function(kind, dir)
	local _, hrp = getChar()
	if not hrp then return end
	local duration = kind == "dive" and 0.9 or 0.7
	local speed = kind == "dive" and 38 or 58
	local t0 = os.clock()
	if kind == "dive" then
		hrp.AssemblyLinearVelocity = Vector3.new(dir.X * speed, 28, dir.Z * speed)
	end
	local conn
	conn = RunService.Heartbeat:Connect(function()
		local t = os.clock() - t0
		if t >= duration or not hrp.Parent then
			conn:Disconnect()
			return
		end
		local k = 1 - t / duration
		local v = hrp.AssemblyLinearVelocity
		hrp.AssemblyLinearVelocity = Vector3.new(dir.X * speed * k, v.Y, dir.Z * speed * k)
	end)
end)
