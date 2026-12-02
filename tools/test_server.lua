-- Tests for vanta-cityhall's server, run with stock Lua 5.4 against fake natives and a fake Vanta Core.
-- Usage (from the repo root): lua tools/test_server.lua
local failures, passes = 0, 0
local realPrint = print
local function check(name, cond, detail)
    if cond then passes = passes + 1 else
        failures = failures + 1
        realPrint('FAIL ' .. name .. (detail ~= nil and (': ' .. tostring(detail)) or ''))
    end
end
print = function() end

local function loadFile(path)
    local f = assert(io.open(path, 'rb'))
    local src = f:read('a')
    f:close()
    assert(load(src, '@' .. path, 't', _G))()
end

-- ── natives ──
local V = {}
V.__sub = function(a, b) return setmetatable({ x = a.x - b.x, y = a.y - b.y, z = a.z - b.z }, V) end
V.__len = function(v) return math.sqrt(v.x * v.x + v.y * v.y + v.z * v.z) end
function vector3(x, y, z) return setmetatable({ x = x, y = y, z = z }, V) end
vec3 = vector3
function vec4(x, y, z, w) local v = vector3(x, y, z) v.w = w return v end
local now = 100000
function GetGameTimer() return now end
function GetConvar(_, d) return d end
local started = { ['vanta-inventory'] = true, ['vanta-phone'] = true }
function GetResourceState(name) return started[name] and 'started' or 'missing' end

local pos = {}
function GetPlayerPed(id) return pos[tonumber(id)] and (1000 + tonumber(id)) or 0 end
function GetEntityCoords(ped) return pos[ped - 1000] end

local sent, net, handlers = {}, {}, {}
function TriggerClientEvent(name, target, ...) sent[#sent + 1] = { name = name, target = target, args = { ... } } end
function RegisterNetEvent(name, fn) net[name] = fn end
function AddEventHandler(name, fn) handlers[name] = fn end

-- ── fake core, inventory and phone ──
local players, callbacks, commands, notes, offline = {}, {}, {}, {}, {}
local bag, full = {}, {}
local texts = {}
local inventory = {
    AddItem = function(_, src, item, amount, _, info)
        if full[src] then return false end
        bag[src][#bag[src] + 1] = { name = item, amount = amount, info = info }
        return true
    end,
}
local phone = { SendText = function(_, from, to, text) texts[#texts + 1] = { from = from, to = to, text = text } return true end }
local Core = {
    Functions = {}, Commands = {}, Config = { Integrations = { Inventory = 'vanta-inventory' } },
    Shared = {
        Items = { id_card = { name = 'id_card' }, driver_license = { name = 'driver_license' }, weaponlicense = { name = 'weaponlicense' } },
        Jobs = {
            unemployed = { label = 'Civilian', grades = { ['0'] = { payment = 10 } } },
            taxi = { label = 'Taxi', grades = { ['0'] = { payment = 50 } } },
            tow = { label = 'Towing', grades = { ['0'] = { payment = 50 } } },
            trucker = { label = 'Trucker', grades = { ['0'] = { payment = 50 } } },
            garbage = { label = 'Garbage', grades = { ['0'] = { payment = 50 } } },
            bus = { label = 'Bus', grades = { ['0'] = { payment = 50 } } },
            reporter = { label = 'Reporter', grades = { ['0'] = { payment = 50 } } },
            hotdog = { label = 'Hotdog', grades = { ['0'] = { payment = 50 } } },
            police = { label = 'Police', grades = { ['0'] = { payment = 100 }, ['4'] = { payment = 500 } } },
            mechanic = { label = 'Mechanic', grades = { ['0'] = { payment = 50 } } },
        },
    },
}
function Core.Functions.GetPlayer(id) return players[id] end
function Core.Functions.GetPlayerByCitizenId(cid) for _, p in pairs(players) do if p.PlayerData.citizenid == cid then return p end end end
function Core.Functions.GetOfflinePlayerByCitizenId(cid) return offline[cid] end
function Core.Functions.Notify(id, text, kind) notes[#notes + 1] = { id = id, text = text, kind = kind } end
function Core.Functions.CreateCallback(name, fn) callbacks[name] = fn end
function Core.Commands.Add(name, _, _, _, fn, perm) commands[name] = { fn = fn, perm = perm } end
exports = setmetatable({}, {
    __call = function(_, name, fn) _G['export_' .. name] = fn end,
    __index = function(_, name)
        if name == 'vanta-core' then return { GetCoreObject = function() return Core end } end
        if name == 'vanta-inventory' then return inventory end
        if name == 'vanta-phone' then return phone end
    end,
})

local HALL = vector3(-265.0, -963.6, 31.2)
local SCHOOL = vector3(240.3, -1379.89, 33.74)

local function join(id, at, opts)
    opts = opts or {}
    local p = {
        PlayerData = {
            source = id, citizenid = opts.cid or ('C' .. id),
            charinfo = { firstname = 'First' .. id, lastname = 'Last', birthdate = '1990-01-01', gender = 0, nationality = 'US', phone = '555' .. id },
            money = { cash = opts.cash or 500, bank = 1000 },
            metadata = { licences = opts.licences or { driver = false, weapon = false, business = false } },
            job = { name = opts.job or 'unemployed', label = 'Civilian' },
        },
        Functions = {},
    }
    function p.Functions.RemoveMoney(kind, amount)
        if p.PlayerData.money[kind] - amount < 0 then return false end
        p.PlayerData.money[kind] = p.PlayerData.money[kind] - amount
        return true
    end
    function p.Functions.AddMoney(kind, amount) p.PlayerData.money[kind] = p.PlayerData.money[kind] + amount return true end
    function p.Functions.SetJob(name, grade) p.PlayerData.job = { name = name, label = Core.Shared.Jobs[name].label, grade = grade } return true end
    function p.Functions.SetMetaData(k, v) p.PlayerData.metadata[k] = v end
    players[id] = p
    pos[id] = at
    bag[id] = {}
    return p
end

local function call(name, src, ...)
    local r
    callbacks[name](src, function(v) r = v end, ...)
    return r
end
local function buy(src, item, ...) return call('vanta-cityhall:server:Buy', src, item, ...) end
local function takeJob(src, name, ...) return call('vanta-cityhall:server:TakeJob', src, name, ...) end
local function from(src, name, ...) _G.source = src if net[name] then net[name](...) end _G.source = nil end
local function has(src, item) for _, s in ipairs(bag[src]) do if s.name == item then return s end end end
local function count(src, item) local n = 0 for _, s in ipairs(bag[src]) do if s.name == item then n = n + 1 end end return n end
local function lastNote(id) for i = #notes, 1, -1 do if notes[i].id == id then return notes[i] end end end

loadFile('../vanta-core/shared/locale.lua')
loadFile('locales/en.lua')
loadFile('config.lua')
loadFile('server/main.lua')
local CH = CityHall

local near = vector3(HALL.x + 2, HALL.y, HALL.z)
local A = join(1, near)
join(2, vector3(0, 0, 0))
local W = join(3, near, { licences = { driver = true, weapon = true } })

-- ── the old holes ──
from(1, 'qb-cityhall:server:getIDs')
check('the free starter items event is gone (qb gave anyone IDs and licences, any time, free)', net['qb-cityhall:server:getIDs'] == nil and #bag[1] == 0)
check('nor the old buy event that took the hall and price lookup from the client', net['qb-cityhall:server:requestId'] == nil)
check('nor the old job event that trusted client coords', net['qb-cityhall:server:ApplyJob'] == nil)
check('nor the driving school event that took the instructor list from the client', net['qb-cityhall:server:sendDriverTest'] == nil)

local r = buy(1, 'weaponlicense')
check('a weapon licence needs the weapon licence from the police (qb sold it to anyone)', r.error == 'not_allowed' and not has(1, 'weaponlicense') and A.PlayerData.money.cash == 500)
r = buy(1, 'driver_license')
check('a driver licence needs the driving school to pass you', r.error == 'not_allowed' and not has(1, 'driver_license'))
r = buy(2, 'id_card')
check('buying from across the map is refused (qb never checked where you were)', r.error == 'not_in_range' and not has(2, 'id_card') and players[2].PlayerData.money.cash == 500)
r = takeJob(2, 'taxi', HALL)
check('the job centre ignores coords from the client (qb trusted them for its distance check)', r.error == 'not_in_range' and players[2].PlayerData.job.name == 'unemployed')
r = takeJob(1, 'police')
check('jobs not on the list are refused', r.error == 'error' and A.PlayerData.job.name == 'unemployed')
r = buy(1, 'lockpick')
check('items not sold at the hall are refused', r.error == 'error' and #bag[1] == 0)
r = buy(1, { 'id_card' })
check('a bad item argument is refused', r.error == 'error')

-- ── buying ──
r = buy(1, 'id_card', 1, 0)
local card = has(1, 'id_card')
check('an ID card can be bought at the hall', card ~= nil and r.hall == 'City Services')
check('for the price in config', A.PlayerData.money.cash == 450)
check('with the character\'s own details on it', card and card.info.citizenid == 'C1' and card.info.firstname == 'First1' and card.info.nationality == 'US')
check('and the item box shown', sent[#sent].name == 'vanta-inventory:client:ItemBox' and sent[#sent].target == 1)
r = buy(1, 'id_card')
check('buying again straight away is rate limited', r.error == 'too_fast' and count(1, 'id_card') == 1)
now = now + 3000
r = buy(3, 'weaponlicense')
check('with the weapon licence granted, it can be bought', has(3, 'weaponlicense') ~= nil and W.PlayerData.money.cash == 450)
now = now + 3000
r = buy(3, 'driver_license')
check('driver licence after passing', has(3, 'driver_license') and has(3, 'driver_license').info.type == 'Class C Driver License')
now = now + 3000
local poor = join(4, near, { cash = 20 })
r = buy(4, 'id_card')
check('not enough cash, no card', r.error == 'no_money' and not has(4, 'id_card') and poor.PlayerData.money.cash == 20)
check('and the message names the price', Lang:t('error.no_money', { cost = r.cost }):find('$50', 1, true) ~= nil)
now = now + 3000
full[1] = true
r = buy(1, 'id_card')
check('a full inventory gets the money back (qb kept it)', r.error == 'inventory_full' and A.PlayerData.money.cash == 450)
full[1] = nil
started['vanta-inventory'] = nil
now = now + 3000
r = buy(1, 'id_card')
check('no inventory running, no sale and no charge', r.error == 'error' and A.PlayerData.money.cash == 450)
started['vanta-inventory'] = true

-- ── overview ──
local ov = call('vanta-cityhall:server:Open', 1)
local weapon
for _, l in ipairs(ov.licenses) do if l.item == 'weaponlicense' then weapon = l end end
check('the page shows the licences with server prices', #ov.licenses == 3 and weapon.cost == 50)
check('and which ones you don\'t qualify for', weapon.available == false)
local names = {}
for _, j in ipairs(ov.jobs) do names[j.name] = j end
check('the job list is the server config', names.taxi and names.bus and names.unemployed and names.reporter and names.hotdog and not names.police)
check('with pay from the shared jobs', names.taxi.pay == 50 and names.unemployed.current)
check('the page won\'t open away from a hall', call('vanta-cityhall:server:Open', 2).error == 'not_in_range')
check('the default job list matches vanta-phone\'s (plus reporter and hotdog)', (function()
    for _, n in ipairs({ 'unemployed', 'taxi', 'tow', 'trucker', 'garbage', 'bus' }) do if Config.SelfServiceJobs[n] == nil then return false end end
    return true
end)())

-- ── job centre ──
r = takeJob(1, 'taxi')
check('taking a job from the list', A.PlayerData.job.name == 'taxi' and A.PlayerData.job.grade == '0' and r.jobs)
check('with a notification', lastNote(1).text:find('Taxi', 1, true) ~= nil)
r = takeJob(1, 'tow')
check('changing jobs again straight away is rate limited', r.error == 'too_fast' and A.PlayerData.job.name == 'taxi')
now = now + 11000
r = takeJob(1, 'taxi')
check('taking the job you have is refused', r.error == 'same_job')
check('AddCityJob adds a known job', CH.AddCityJob('mechanic', { label = 'Mechanic' }) == true)
check('but not an unknown one', CH.AddCityJob('nope', {}) == false)
check('nor twice', CH.AddCityJob('mechanic', {}) == false)
r = takeJob(1, 'mechanic')
check('an added job can be taken', A.PlayerData.job.name == 'mechanic')
check('qb-cityhall export kept', _G.export_AddCityJob ~= nil)

-- ── driving school ──
local nearSchool = vector3(SCHOOL.x + 1, SCHOOL.y, SCHOOL.z)
join(5, nearSchool)
join(6, vector3(0, 0, 0), { cid = 'DJD56142' })
offline['DXT09752'] = { PlayerData = { charinfo = { phone = '5559999' } } }
from(2, 'vanta-cityhall:server:DrivingLessons')
check('asking for lessons away from the school is refused', #texts == 0 and lastNote(2).text == Lang:t('error.not_in_range_school'))
from(5, 'vanta-cityhall:server:DrivingLessons', { 'C1', 'C2' })
check('online instructors from config are told', lastNote(6) and lastNote(6).text:find('First5', 1, true) ~= nil)
check('players the client names are not (qb mailed whoever the client listed)', lastNote(1) == nil or lastNote(1).text:find('First5', 1, true) == nil)
check('instructors get a text, offline ones too', #texts == 2 and texts[1].to == '5556' and texts[2].to == '5559999')
from(5, 'vanta-cityhall:server:DrivingLessons')
check('asking again is rate limited', #texts == 2 and lastNote(5).text == Lang:t('error.lessons_wait'))

-- ── /drivinglicense ──
check('/drivinglicense registered', commands.drivinglicense ~= nil)
commands.drivinglicense.fn(1, { '5' })
check('only instructors can grant it', players[5].PlayerData.metadata.licences.driver == false and lastNote(1).text == Lang:t('error.not_instructor'))
commands.drivinglicense.fn(6, { '5' })
check('not from across the map', players[5].PlayerData.metadata.licences.driver == false and lastNote(6).text == Lang:t('error.too_far'))
pos[6] = vector3(SCHOOL.x + 2, SCHOOL.y, SCHOOL.z)
commands.drivinglicense.fn(6, { '5' })
check('an instructor next to the student grants it', players[5].PlayerData.metadata.licences.driver == true)
check('other licences are kept', players[5].PlayerData.metadata.licences.weapon == false and players[5].PlayerData.metadata.licences.business == false)
commands.drivinglicense.fn(6, { '5' })
check('granting twice is refused', lastNote(6).text == Lang:t('error.already_licensed'))
commands.drivinglicense.fn(6, { '99' })
check('offline student', lastNote(6).text == Lang:t('error.not_online'))

-- ── cleanup ──
_G.source = 1 handlers.playerDropped() _G.source = nil
check("dropping a player clears their cooldowns", takeJob(1, "taxi").jobs ~= nil)

-- ── every text key exists ──
for _, file in ipairs({ 'server/main.lua', 'client/main.lua' }) do
    local f = assert(io.open(file, 'rb'))
    local src = f:read('a')
    f:close()
    for key in src:gmatch("Lang:t%('([%w_%.]+)'") do
        if key:sub(-1) ~= '.' then check('English has ' .. key, Lang:t(key) ~= key) end
    end
end
for _, key in ipairs({ 'error', 'not_in_range', 'not_allowed', 'no_money', 'inventory_full', 'too_fast', 'same_job' }) do
    check('English has error.' .. key .. ' (server answers)', Lang:t('error.' .. key) ~= 'error.' .. key)
end

realPrint(('%d passed, %d failed'):format(passes, failures))
os.exit(failures == 0 and 0 or 1)
