-- ModuleScript: ReplicatedStorage.Config
-- Все настройки игры в одном месте.
local Config = {}

Config.ForwardSlots = 3          -- 3 нападающих + 1 вратарь = 4 игрока в команде
Config.MatchLength = 300         -- длительность матча, сек
Config.MaxGoals = 10             -- матч заканчивается досрочно при таком счёте
Config.CountdownTime = 5         -- отсчёт перед матчем
Config.GoalCelebration = 3       -- пауза после гола

-- Поле (размеры в studs)
Config.HalfLength = 78           -- внутренняя грань задней стенки по X
Config.HalfWidth = 44            -- боковые стенки по Z
Config.GoalLine = 76.5           -- линия ворот по X
Config.GoalHalfWidth = 12        -- половина ширины ворот
Config.GoalHeight = 9

-- Скорости
Config.ForwardSpeed = 22
Config.KeeperSpeed = 18

-- Перезарядки (сек)
Config.KickCooldown = 0.35
Config.ActionCooldown = 2.2

-- Топ-клубы. Порядок = рейтинг популярности (первый — самый популярный).
-- Названия и цвета можно менять как угодно.
Config.Clubs = {
	{ Name = "Real Madrid",       Color = Color3.fromRGB(245, 245, 245) },
	{ Name = "FC Barcelona",      Color = Color3.fromRGB(0, 77, 152) },
	{ Name = "Manchester United", Color = Color3.fromRGB(218, 41, 28) },
	{ Name = "Liverpool",         Color = Color3.fromRGB(200, 16, 46) },
	{ Name = "Manchester City",   Color = Color3.fromRGB(108, 171, 221) },
	{ Name = "Bayern Munich",     Color = Color3.fromRGB(180, 20, 40) },
	{ Name = "PSG",               Color = Color3.fromRGB(0, 40, 100) },
	{ Name = "Juventus",          Color = Color3.fromRGB(30, 30, 30) },
	{ Name = "Chelsea",           Color = Color3.fromRGB(3, 70, 148) },
	{ Name = "Borussia Dortmund", Color = Color3.fromRGB(253, 225, 0) },
}

-- Цвета вратарей для 1-й и 2-й стороны
Config.GKColors = { Color3.fromRGB(255, 140, 0), Color3.fromRGB(0, 200, 90) }

return Config
