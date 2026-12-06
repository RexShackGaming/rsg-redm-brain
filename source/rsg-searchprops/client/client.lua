--[[
    Copyright (C) 2026 RexShackGaming
    SPDX-License-Identifier: GPL-3.0-or-later
    Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY. See LICENSE.
]]

local RSGCore = exports['rsg-core']:GetCoreObject()

local OPTION_SEARCH = 'rsg_searchprops:search'
local OPTION_DONE = 'rsg_searchprops:searched'

local searched = {}   -- [propKey] = vector3, synced from the server (display only; the server decides)
local busy = false
local models = {}
local hashToModel = {}

for model in pairs(Config.Props) do
    models[#models + 1] = model
    hashToModel[joaat(model)] = model
end

local function notify(description, ntype)
    RSGCore.Functions.Notify({
        title = locale('title'),
        description = description,
        type = ntype or 'inform',
    })
end

local function keyForEntity(entity)
    local model = hashToModel[GetEntityModel(entity)]
    if not model then return nil end
    local c = GetEntityCoords(entity)
    return SearchProps.PropKey(model, c.x, c.y, c.z), model, c
end

-- True when this prop (or one reported at nearly the same spot) is already searched.
local function isSearched(entity)
    local key, _, c = keyForEntity(entity)
    if not key then return false end
    if searched[key] then return true end
    return SearchProps.IsNearAny(searched, c.x, c.y, c.z, Config.PropSpacing)
end

local function setSearched(keys, state)
    for i = 1, #keys do
        local key = keys[i]
        if type(key) == 'string' then
            searched[key] = state and SearchProps.KeyPos(key) or nil
        end
    end
end

-- The server answers nil until its database has loaded, so retry a few times.
local function syncSearched()
    for _ = 1, 5 do
        local list = RSGCore.Functions.AwaitCallback('rsg-searchprops:server:getSearched', 10000)
        if type(list) == 'table' then
            searched = {}
            setSearched(list, true)
            return
        end
        Wait(3000)
    end
end

local function canSearchNow()
    local ped = PlayerPedId()
    return not busy and not IsEntityDead(ped) and not IsPedOnMount(ped) and not IsPedInAnyVehicle(ped, false)
end

local function startSearch(entity)
    if not canSearchNow() or not entity or not DoesEntityExist(entity) then return end
    local key, model, c = keyForEntity(entity)
    if not key then return end

    busy = true
    local result = RSGCore.Functions.AwaitCallback('rsg-searchprops:server:startSearch', 5000, model, { x = c.x, y = c.y, z = c.z })
    if result ~= 'ok' then
        if result == 'searched' then searched[key] = c end
        notify(locale('err_' .. tostring(result or 'invalid')), 'error')
        busy = false
        return
    end

    local ped = PlayerPedId()
    TaskTurnPedToFaceEntity(ped, entity, 1000)
    Wait(600)

    local finished = RSGCore.Functions.ProgressBar({
        duration = Config.SearchTime,
        label = locale('progress_label'),
        canCancel = true,
        useWhileDead = false,
        anim = { scenario = Config.Scenario },
        disable = { move = true, sprint = true, combat = true, mount = true },
    })

    ClearPedTasks(PlayerPedId())

    if finished then
        TriggerServerEvent('rsg-searchprops:server:finishSearch')
    else
        TriggerServerEvent('rsg-searchprops:server:cancelSearch')
        notify(locale('cancelled'), 'inform')
    end
    busy = false
end

-- ---------------------------------------------------------------------------
-- Target
-- ---------------------------------------------------------------------------

CreateThread(function()
    exports['rsg-target']:addModel(models, {
        {
            name = OPTION_SEARCH,
            icon = 'fa-solid fa-magnifying-glass',
            label = locale('target_label'),
            distance = Config.SearchDistance,
            canInteract = function(entity)
                return canSearchNow() and not isSearched(entity)
            end,
            onSelect = function(data)
                startSearch(data.entity)
            end,
        },
        {
            -- Shows why the search option is gone instead of the prop looking dead.
            name = OPTION_DONE,
            icon = 'fa-solid fa-ban',
            label = locale('target_searched'),
            distance = Config.SearchDistance,
            canInteract = function(entity)
                return not busy and isSearched(entity)
            end,
            onSelect = function()
                notify(locale('err_searched'), 'inform')
            end,
        },
    })
    Wait(2000)
    syncSearched()
end)

-- ---------------------------------------------------------------------------
-- Sync with the server
-- ---------------------------------------------------------------------------

RegisterNetEvent('rsg-searchprops:client:setSearched', function(keys, state)
    if type(keys) ~= 'table' then return end
    setSearched(keys, state)
end)

RegisterNetEvent('RSGCore:Client:OnPlayerLoaded', function()
    syncSearched()
end)

-- ---------------------------------------------------------------------------
-- Cleanup
-- ---------------------------------------------------------------------------

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    exports['rsg-target']:removeModel(models, { OPTION_SEARCH, OPTION_DONE })
    if busy and RSGCore.Functions.IsProgressActive() then RSGCore.Functions.CancelProgress() end
    ClearPedTasks(PlayerPedId())
end)
