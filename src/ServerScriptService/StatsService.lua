-- ModuleScript: ServerScriptService.StatsService
-- Общая (карьерная) статистика игрока с сохранением в DataStore.
local DataStoreService = game:GetService("DataStoreService")

local Stats = {}

local LEADER = { "Goals", "Assists", "Saves", "Tackles" } -- видны в таблице игроков
local CAREER = { "Wins", "Games", "Coins" }                        -- видны в окне статистики

local store
pcall(function()
	store = DataStoreService:GetDataStore("FootballStats_v1")
end)

local loaded = {} -- [player] = true, если данные удалось загрузить (иначе не перезаписываем)

local function key(plr)
	return "u_" .. plr.UserId
end

function Stats.load(plr)
	local leader = Instance.new("Folder")
	leader.Name = "leaderstats"
	local career = Instance.new("Folder")
	career.Name = "Career"

	local function make(parent, name)
		local v = Instance.new("IntValue")
		v.Name = name
		v.Parent = parent
		return v
	end
	for _, n in ipairs(LEADER) do make(leader, n) end
	for _, n in ipairs(CAREER) do make(career, n) end

	if store then
		local ok, data
		for _ = 1, 3 do
			ok, data = pcall(function()
				return store:GetAsync(key(plr))
			end)
			if ok then break end
			task.wait(1)
		end
		if ok then
			loaded[plr] = true
			if type(data) == "table" then
				for _, n in ipairs(LEADER) do
					if type(data[n]) == "number" then leader[n].Value = data[n] end
				end
				for _, n in ipairs(CAREER) do
					if type(data[n]) == "number" then career[n].Value = data[n] end
				end
			end
		else
			warn("[Stats] Не удалось загрузить данные для " .. plr.Name .. " (включите Studio Access to API Services)")
		end
	end

	career.Parent = plr
	leader.Parent = plr
end

function Stats.get(plr, field)
	local obj = plr:FindFirstChild("leaderstats") and plr.leaderstats:FindFirstChild(field)
		or plr:FindFirstChild("Career") and plr.Career:FindFirstChild(field)
	return obj
end

function Stats.add(plr, field, n)
	local obj = Stats.get(plr, field)
	if obj then
		obj.Value += (n or 1)
	end
end

function Stats.save(plr)
	if not store or not loaded[plr] then return end
	local leader, career = plr:FindFirstChild("leaderstats"), plr:FindFirstChild("Career")
	if not (leader and career) then return end
	local data = {}
	for _, n in ipairs(LEADER) do data[n] = leader[n].Value end
	for _, n in ipairs(CAREER) do data[n] = career[n].Value end
	local ok, err = pcall(function()
		store:SetAsync(key(plr), data)
	end)
	if not ok then warn("[Stats] Ошибка сохранения: " .. tostring(err)) end
end

function Stats.unload(plr)
	Stats.save(plr)
	loaded[plr] = nil
end

return Stats
