-- vanta-cityhall server. Clients only ask: the server works out which city hall or driving school the
-- player is standing at, which IDs and licences they may buy and for how much, and which jobs they may take,
-- all from config. Nothing the client sends (hall, price, coords, instructor list) is trusted.

Core = exports['vanta-core']:GetCoreObject()

local CH = {}
CityHall = CH -- for the tests

local jobs = {}     -- [job name] = grade: the job centre list (Config.SelfServiceJobs + AddCityJob)
for name, grade in pairs(Config.SelfServiceJobs) do jobs[name] = grade end
local cooldown = {} -- [src] = { [kind] = ms }

local function inventory()
    return (Core.Config and Core.Config.Integrations and Core.Config.Integrations.Inventory) or 'vanta-inventory'
end

local function notify(src, key, kind, subs)
    if src == 0 then return end
    Core.Functions.Notify(src, Lang:t(key, subs), kind or 'primary')
end

--- The closest place in `list` (Config.Cityhalls or Config.DrivingSchools) the player is within
--- Config.MaxDistance of, using the ped position the server sees.
function CH.Near(src, list)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return nil end
    local pos = GetEntityCoords(ped)
    local best, bestDist
    for i, place in ipairs(list) do
        local dist = #(pos - place.coords)
        if dist <= Config.MaxDistance and (not bestDist or dist < bestDist) then
            best, bestDist = i, dist
        end
    end
    return best, best and list[best]
end

--- Rate limit per player and action. Returns false while the cooldown is still running.
local function ready(src, kind)
    local now = GetGameTimer()
    cooldown[src] = cooldown[src] or {}
    local last = cooldown[src][kind]
    if last and now - last < (Config.Cooldowns[kind] or 0) * 1000 then return false end
    cooldown[src][kind] = now
    return true
end

local function licences(Player)
    return Player.PlayerData.metadata and Player.PlayerData.metadata.licences or {}
end

-- What gets written on the card, from the character's own data.
local function cardInfo(Player, item)
    local c = Player.PlayerData.charinfo or {}
    local info = { firstname = c.firstname, lastname = c.lastname, birthdate = c.birthdate }
    if item == 'id_card' then
        info.citizenid = Player.PlayerData.citizenid
        info.gender = c.gender
        info.nationality = c.nationality
    elseif item == 'driver_license' then
        info.type = 'Class C Driver License'
    end
    return info
end

local function jobList(current)
    local list = {}
    for name, grade in pairs(jobs) do
        local job = Core.Shared.Jobs[name]
        if job then
            local g = job.grades and (job.grades[tostring(grade)] or job.grades[grade]) or {}
            list[#list + 1] = { name = name, label = job.label or name, pay = g.payment or 0, current = name == current }
        end
    end
    table.sort(list, function(a, b) return a.label < b.label end)
    return list
end

--- Everything the city hall page shows, for the hall the player is standing at.
function CH.Overview(src)
    local Player = Core.Functions.GetPlayer(src)
    if not Player then return { error = 'error' } end
    local _, hall = CH.Near(src, Config.Cityhalls)
    if not hall then return { error = 'not_in_range' } end

    local owned = licences(Player)
    local items = {}
    for item, data in pairs(hall.licenses) do
        items[#items + 1] = {
            item = item,
            label = data.label,
            cost = data.cost,
            available = not data.metadata or owned[data.metadata] == true,
        }
    end
    table.sort(items, function(a, b) return a.label < b.label end)

    local job = Player.PlayerData.job or {}
    local c = Player.PlayerData.charinfo or {}
    return {
        hall = hall.label or 'City Hall',
        name = ('%s %s'):format(c.firstname or '', c.lastname or ''),
        money = Player.PlayerData.money and Player.PlayerData.money[Config.PayWith] or 0,
        payWith = Config.PayWith,
        job = job.label or job.name,
        licenses = items,
        jobs = jobList(job.name),
    }
end

--- Buys an ID or licence at the hall the player stands at. The price and whether they qualify come from config
--- and the character's 'licences' metadata.
function CH.Buy(src, item)
    local Player = Core.Functions.GetPlayer(src)
    if not Player or type(item) ~= 'string' then return { error = 'error' } end
    local _, hall = CH.Near(src, Config.Cityhalls)
    if not hall then return { error = 'not_in_range' } end
    local data = hall.licenses[item]
    if not data or not Core.Shared.Items[item] then return { error = 'error' } end
    if data.metadata and licences(Player)[data.metadata] ~= true then return { error = 'not_allowed' } end
    local inv = inventory()
    if GetResourceState(inv) ~= 'started' then return { error = 'error' } end
    if not ready(src, 'purchase') then return { error = 'too_fast' } end

    if not Player.Functions.RemoveMoney(Config.PayWith, data.cost, 'cityhall-' .. item) then
        return { error = 'no_money', cost = data.cost }
    end
    if not exports[inv]:AddItem(src, item, 1, false, cardInfo(Player, item), 'vanta-cityhall:buy') then
        Player.Functions.AddMoney(Config.PayWith, data.cost, 'cityhall-refund') -- qb kept the money here
        return { error = 'inventory_full' }
    end
    TriggerClientEvent(inv .. ':client:ItemBox', src, Core.Shared.Items[item], 'add')
    notify(src, 'success.received_license', 'success', { value = data.label, cost = data.cost })
    return CH.Overview(src)
end

--- Takes a job from the job centre list. The job name must be on the server's list.
function CH.TakeJob(src, name)
    local Player = Core.Functions.GetPlayer(src)
    if not Player or type(name) ~= 'string' then return { error = 'error' } end
    local grade = jobs[name]
    if grade == nil or not Core.Shared.Jobs[name] then return { error = 'error' } end
    if not CH.Near(src, Config.Cityhalls) then return { error = 'not_in_range' } end
    if Player.PlayerData.job and Player.PlayerData.job.name == name then return { error = 'same_job' } end
    if not ready(src, 'job') then return { error = 'too_fast' } end
    Player.Functions.SetJob(name, tostring(grade))
    notify(src, 'info.new_job', 'success', { job = Core.Shared.Jobs[name].label or name })
    return CH.Overview(src)
end

--- Lets the driving school's instructors know someone wants lessons (a notification when online, a text
--- through vanta-phone either way).
function CH.RequestLessons(src)
    local Player = Core.Functions.GetPlayer(src)
    if not Player then return false end
    local _, school = CH.Near(src, Config.DrivingSchools)
    if not school then notify(src, 'error.not_in_range_school', 'error') return false end
    if not ready(src, 'lessons') then notify(src, 'error.lessons_wait', 'error') return false end

    local c = Player.PlayerData.charinfo or {}
    local subs = { firstname = c.firstname or '', lastname = c.lastname or '', phone = c.phone or '?' }
    local text = Lang:t('info.lessons_text', subs)
    local phone = GetResourceState('vanta-phone') == 'started'
    for _, cid in ipairs(school.instructors) do
        local Instructor = Core.Functions.GetPlayerByCitizenId(cid)
        if Instructor then
            notify(Instructor.PlayerData.source, 'info.lessons_request', 'primary', subs)
        elseif phone and Core.Functions.GetOfflinePlayerByCitizenId then
            local ok, offline = pcall(Core.Functions.GetOfflinePlayerByCitizenId, cid)
            Instructor = ok and offline or nil
        end
        local number = Instructor and Instructor.PlayerData.charinfo and Instructor.PlayerData.charinfo.phone
        if phone and number then exports['vanta-phone']:SendText(school.label or 'Driving School', number, text) end
    end
    notify(src, 'success.lessons_sent', 'success')
    return true
end

local function isInstructor(citizenid)
    for _, school in ipairs(Config.DrivingSchools) do
        for _, cid in ipairs(school.instructors) do
            if cid == citizenid then return true end
        end
    end
    return false
end

--- An instructor marks a student, standing next to them, as passed (licences.driver = true).
function CH.GrantDriver(src, targetId)
    local Player = Core.Functions.GetPlayer(src)
    if not Player then return false end
    if not isInstructor(Player.PlayerData.citizenid) then notify(src, 'error.not_instructor', 'error') return false end
    local Student = Core.Functions.GetPlayer(tonumber(targetId) or -1)
    if not Student then notify(src, 'error.not_online', 'error') return false end
    local a, b = GetPlayerPed(src), GetPlayerPed(Student.PlayerData.source)
    if #(GetEntityCoords(a) - GetEntityCoords(b)) > Config.MaxDistance then notify(src, 'error.too_far', 'error') return false end
    local current = licences(Student)
    if current.driver then notify(src, 'error.already_licensed', 'error') return false end
    local updated = {}
    for k, v in pairs(current) do updated[k] = v end
    updated.driver = true
    Student.Functions.SetMetaData('licences', updated)
    notify(Student.PlayerData.source, 'success.passed', 'success')
    notify(src, 'success.granted', 'success', { id = Student.PlayerData.source })
    return true
end

-- ── Exports ────────────────────────────────────────────────────────────────

--- qb-cityhall's export: adds a job to the job centre list (grade from `data.grade`, default 0).
local function AddCityJob(jobName, data)
    if type(jobName) ~= 'string' then return false, 'invalid job' end
    if jobs[jobName] ~= nil then return false, 'already added' end
    if not Core.Shared.Jobs[jobName] then return false, 'unknown job' end
    jobs[jobName] = type(data) == 'table' and tonumber(data.grade) or 0
    return true, 'success'
end
exports('AddCityJob', AddCityJob)
CH.AddCityJob = AddCityJob

-- ── Client requests ────────────────────────────────────────────────────────

Core.Functions.CreateCallback('vanta-cityhall:server:Open', function(source, cb) cb(CH.Overview(source)) end)
Core.Functions.CreateCallback('vanta-cityhall:server:Buy', function(source, cb, item) cb(CH.Buy(source, item)) end)
Core.Functions.CreateCallback('vanta-cityhall:server:TakeJob', function(source, cb, name) cb(CH.TakeJob(source, name)) end)
RegisterNetEvent('vanta-cityhall:server:DrivingLessons', function() CH.RequestLessons(source) end)

Core.Commands.Add('drivinglicense', Lang:t('commands.drivinglicense'), { { name = 'id', help = Lang:t('commands.player_id') } }, true, function(source, args)
    CH.GrantDriver(source, args[1])
end, 'user')

AddEventHandler('playerDropped', function() cooldown[source] = nil end)
