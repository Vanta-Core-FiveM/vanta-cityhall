-- vanta-cityhall client: blips, the clerks, target options or [E] prompts, and the city hall page.
-- It only asks the server: which hall you're at, prices, licences and jobs are all decided there.

local Core = exports['vanta-core']:GetCoreObject()
RegisterNetEvent('Vanta:Client:UpdateObject', function() Core = exports['vanta-core']:GetCoreObject() end)

local isOpen = false
local peds = {}
local blips = {}

local function notify(text, kind) Core.Functions.Notify(text, kind) end

--- Server answers carry an error key; the page gets readable text.
local function translate(result)
    if type(result) ~= 'table' then return { error = 'error', message = Lang:t('error.error') } end
    if result.error then result.message = Lang:t('error.' .. result.error, { cost = result.cost }) end
    return result
end

-- ── Page ───────────────────────────────────────────────────────────────────

local function openCityhall()
    if isOpen then return end
    local data = Core.Functions.TriggerCallback('vanta-cityhall:server:Open')
    if not data or data.error then
        return notify(Lang:t('error.' .. ((data and data.error) or 'error')), 'error')
    end
    isOpen = true
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'open', data = data })
end

local function close()
    if not isOpen then return end
    isOpen = false
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
end

RegisterNUICallback('close', function(_, cb)
    close()
    cb('ok')
end)

RegisterNUICallback('buy', function(data, cb)
    local item = type(data) == 'table' and data.item or nil
    cb(translate(Core.Functions.TriggerCallback('vanta-cityhall:server:Buy', item)))
end)

RegisterNUICallback('job', function(data, cb)
    local name = type(data) == 'table' and data.name or nil
    cb(translate(Core.Functions.TriggerCallback('vanta-cityhall:server:TakeJob', name)))
end)

RegisterNUICallback('vantaAccent', function(_, cb)
    cb({ accent = exports['vanta-core']:GetUIAccent() })
end)

local function requestLessons()
    TriggerServerEvent('vanta-cityhall:server:DrivingLessons')
end

-- ── Blips ──────────────────────────────────────────────────────────────────

local function createBlip(coords, data)
    local blip = AddBlipForCoord(coords.x, coords.y, coords.z)
    SetBlipSprite(blip, data.sprite or 1)
    SetBlipDisplay(blip, data.display or 4)
    SetBlipScale(blip, data.scale or 1.0)
    SetBlipColour(blip, data.colour or 1)
    SetBlipAsShortRange(blip, true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(data.title or 'City Hall')
    EndTextCommandSetBlipName(blip)
    blips[#blips + 1] = blip
end

local function initBlips()
    for _, place in ipairs(Config.Cityhalls) do
        if place.showBlip then createBlip(place.coords, place.blipData or {}) end
    end
    for _, place in ipairs(Config.DrivingSchools) do
        if place.showBlip then createBlip(place.coords, place.blipData or {}) end
    end
end

-- ── Clerks ─────────────────────────────────────────────────────────────────

local function loadModel(model)
    model = type(model) == 'string' and joaat(model) or model
    RequestModel(model)
    local timeout = GetGameTimer() + 5000
    while not HasModelLoaded(model) do
        if GetGameTimer() > timeout then return nil end
        Wait(10)
    end
    return model
end

local function spawnPeds()
    if #peds > 0 then return end
    for i, current in ipairs(Config.Peds) do
        local model = loadModel(current.model)
        if model then
            local ped = CreatePed(0, model, current.coords.x, current.coords.y, current.coords.z, current.coords.w, false, false)
            SetModelAsNoLongerNeeded(model)
            FreezeEntityPosition(ped, true)
            SetEntityInvincible(ped, true)
            SetBlockingOfNonTemporaryEvents(ped, true)
            if current.scenario then TaskStartScenarioInPlace(ped, current.scenario, 0, true) end
            peds[i] = ped
            if Config.UseTarget then
                local opt = current.drivingschool
                    and { icon = 'fas fa-car-side', label = Lang:t('info.target_lessons'), action = requestLessons }
                    or { icon = 'fas fa-city', label = Lang:t('info.target_cityhall'), action = function() CreateThread(openCityhall) end }
                exports['vanta-target']:AddTargetEntity(ped, { options = { opt }, distance = 2.0 })
            end
        end
    end
end

local function deletePeds()
    for i, ped in pairs(peds) do
        if DoesEntityExist(ped) then DeletePed(ped) end
        peds[i] = nil
    end
end

RegisterNetEvent('Vanta:Client:OnPlayerLoaded', function() CreateThread(spawnPeds) end)
RegisterNetEvent('Vanta:Client:OnPlayerUnload', function()
    close()
    deletePeds()
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    if isOpen then SetNuiFocus(false, false) end
    deletePeds()
    for _, blip in ipairs(blips) do RemoveBlip(blip) end
end)

CreateThread(function()
    initBlips()
    if Config.UseTarget then while GetResourceState('vanta-target') ~= 'started' do Wait(100) end end -- target needs it running
    if LocalPlayer.state.isLoggedIn then spawnPeds() end
end)

-- Without target: [E] prompts in a box around each clerk
if not Config.UseTarget then
    local here = nil -- 'cityhall' | 'school'
    for _, current in ipairs(Config.Peds) do
        local opts = current.zoneOptions
        if opts then
            local kind = current.drivingschool and 'school' or 'cityhall'
            Zones.AddBox(current.coords.xyz, opts.length, opts.width,
                { heading = current.coords.w, minZ = current.coords.z - 3.0, maxZ = current.coords.z + 2.0 },
                function() here = kind end,
                function() if here == kind then here = nil end end)
        end
    end

    CreateThread(function()
        local shown = nil
        while true do
            local wait = 500
            local prompt = (not isOpen and LocalPlayer.state.isLoggedIn) and here or nil
            if prompt ~= shown then
                shown = prompt
                if prompt then
                    exports['vanta-core']:DrawText(Lang:t(prompt == 'school' and 'info.take_lessons' or 'info.open_cityhall'), 'left')
                else
                    exports['vanta-core']:HideText()
                end
            end
            if prompt then
                wait = 0
                if IsControlJustPressed(0, 38) then
                    exports['vanta-core']:HideText()
                    shown = nil
                    if prompt == 'school' then requestLessons() else CreateThread(openCityhall) end
                    Wait(1000)
                end
            end
            Wait(wait)
        end
    end)
end
