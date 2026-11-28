local RSGCore = exports['rsg-core']:GetCoreObject()

local Stills  = {}   -- [id] = data
local Objects = {}   -- [id] = entity
local Fx      = {}   -- [id] = { particle handles }
local spawning = {}  -- [id] = true while a prop model is loading
local placing = false
local opening = false -- waiting for the server before the NUI opens
local busy    = false -- an NUI action is waiting for the server
local uiOpen  = nil   -- still id while the NUI is open
local uiReady = false -- page confirmed it rendered

---------------------------------
-- helpers
---------------------------------
local function loadModel(model)
    if HasModelLoaded(model) then return true end
    RequestModel(model, false)
    local t = GetGameTimer() + 5000
    while not HasModelLoaded(model) and GetGameTimer() < t do Wait(10) end
    return HasModelLoaded(model)
end

local function notify(desc)
    RSGCore.Functions.Notify({ title = locale('cl_still'), description = desc, type = 'inform' })
end

---------------------------------
-- brewing particle effects
---------------------------------
local function stopFx(id)
    if not Fx[id] then return end
    for _, h in ipairs(Fx[id]) do StopParticleFxLooped(h, false) end
    Fx[id] = nil
end

local function loadPtfx(hash)
    if HasNamedPtfxAssetLoaded(hash) then return true end
    RequestNamedPtfxAsset(hash)
    local t = GetGameTimer() + 5000
    while not HasNamedPtfxAssetLoaded(hash) and GetGameTimer() < t do Wait(10) end
    return HasNamedPtfxAssetLoaded(hash)
end

local function startFx(id)
    if Fx[id] or not Objects[id] or not Config.BrewFx.enabled then return end
    local dict = Config.BrewFx.dict
    local hash = joaat(dict)
    if not loadPtfx(hash) then return end
    -- loading yields: the effect may have been started, or the still removed, in the meantime
    local obj = Objects[id]
    if Fx[id] or not obj or not (Stills[id] and Stills[id].brewing) then return end
    local handles = {}
    for _, e in ipairs(Config.BrewFx.effects) do
        UseParticleFxAsset(dict)
        local h = StartParticleFxLoopedOnEntity(e.name, obj, e.offset.x, e.offset.y, e.offset.z, 0.0, 0.0, 0.0, e.scale, false, false, false)
        if h and h ~= 0 then handles[#handles + 1] = h end
    end
    Fx[id] = handles
end

local function updateFx(id)
    if Stills[id] and Stills[id].brewing then startFx(id) else stopFx(id) end
end

---------------------------------
-- props
---------------------------------
local openStillMenu, closeUi

local function despawnStill(id)
    stopFx(id)
    local obj = Objects[id]
    if obj and DoesEntityExist(obj) then
        exports['rsg-target']:removeLocalEntity(obj)
        DeleteObject(obj)
    end
    Objects[id] = nil
end

local function spawnStill(s)
    if Objects[s.id] or spawning[s.id] then return end
    local model = Config.StillProp
    spawning[s.id] = true
    local loaded = loadModel(model)
    spawning[s.id] = nil
    if not loaded or not Stills[s.id] or Objects[s.id] then return end
    local obj = CreateObject(model, s.coords.x, s.coords.y, s.coords.z, false, false, false)
    SetEntityHeading(obj, s.heading)
    PlaceObjectOnGroundProperly(obj)
    FreezeEntityPosition(obj, true)
    SetEntityInvincible(obj, true)
    Objects[s.id] = obj
    SetModelAsNoLongerNeeded(model)

    exports['rsg-target']:addLocalEntity(obj, {
        {
            name = 'moonshine_check_' .. s.id,
            icon = 'fa-solid fa-whiskey-glass',
            label = locale('cl_check'),
            distance = 2.5,
            canInteract = function() return Stills[s.id] ~= nil and Stills[s.id].mine end,
            onSelect = function() openStillMenu(s.id) end,
        },
    })
    updateFx(s.id)
end

local function refreshNearby()
    local pos = GetEntityCoords(PlayerPedId())
    -- drop props for stills the server no longer tells us about (removed, or out of sync range)
    for id in pairs(Objects) do if not Stills[id] then despawnStill(id) end end
    for id, s in pairs(Stills) do
        local near = #(pos - s.coords) <= Config.SpawnDist
        if near and not Objects[id] then
            spawnStill(s)
        elseif not near and Objects[id] then
            despawnStill(id)
        end
    end
end

local streamGen = 0 -- bumping this stops the running stream thread
local function startStreaming()
    streamGen = streamGen + 1
    local gen = streamGen
    CreateThread(function()
        local tick = 0
        while gen == streamGen do
            -- the server only sends stills near us, so ask again every few seconds as we move
            if tick % 3 == 0 then
                local list = RSGCore.Functions.AwaitCallback('rsg-moonshine:server:getStills', 4000)
                if gen ~= streamGen then return end -- logged out or stopped while waiting
                if list then
                    local fresh = {}
                    for _, st in ipairs(list) do fresh[st.id] = st end
                    Stills = fresh
                    for id in pairs(Objects) do if Stills[id] then updateFx(id) end end
                end
            end
            tick = tick + 1
            refreshNearby()
            Wait(2000)
        end
    end)
end

local function clearStills()
    for id in pairs(Objects) do despawnStill(id) end
    Stills = {}
end

local function loadStills()
    clearStills()
    startStreaming()
end

RegisterNetEvent('RSGCore:Client:OnPlayerLoaded', loadStills)
RegisterNetEvent('RSGCore:Client:OnPlayerUnload', function()
    streamGen = streamGen + 1
    closeUi()
    clearStills()
end)
AddEventHandler('onResourceStart', function(res)
    if res == GetCurrentResourceName() and LocalPlayer.state.isLoggedIn then loadStills() end
end)
AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    streamGen = streamGen + 1
    closeUi()
    clearStills()
end)

RegisterNetEvent('rsg-moonshine:client:syncStill', function(s)
    Stills[s.id] = s
    if Objects[s.id] then
        updateFx(s.id)
    elseif #(GetEntityCoords(PlayerPedId()) - s.coords) <= Config.SpawnDist then
        spawnStill(s)
    end
end)

RegisterNetEvent('rsg-moonshine:client:removeStill', function(id)
    if uiOpen == id then closeUi() end
    Stills[id] = nil
    despawnStill(id)
end)

---------------------------------
-- still NUI
---------------------------------
local UiLocale = {
    'ui_title', 'ui_subtitle', 'ui_recipe', 'ui_choose_recipe', 'ui_hopper', 'ui_per_batch', 'ui_loaded', 'ui_have',
    'ui_load', 'ui_load_all', 'ui_unload', 'ui_idle', 'ui_brewing', 'ui_waiting', 'ui_full',
    'ui_current_batch', 'ui_queued', 'ui_tank', 'ui_collect', 'ui_pickup', 'ui_change_recipe', 'ui_batch_time',
    'ui_makes', 'ui_close', 'ui_select', 'ui_firebox', 'ui_fuel_left', 'ui_burns', 'ui_each', 'ui_nofuel',
    'ui_paused', 'ui_add', 'ui_jugs', 'ui_need_jugs',
}

-- every focus change goes through here so push-to-talk keeps working while the menu is open
local uiFocus, blocking = false, false

-- SetNuiFocusKeepInput lets every key through, so block all controls except push-to-talk while focused
local function blockControls()
    if blocking then return end
    blocking = true
    CreateThread(function()
        while uiFocus do
            DisableAllControlActions(0)
            DisableAllControlActions(1)
            DisableAllControlActions(2)
            for _, c in ipairs(Config.PushToTalkControls) do
                EnableControlAction(0, c, true)
                EnableControlAction(1, c, true)
                EnableControlAction(2, c, true)
            end
            Wait(0)
        end
        blocking = false
    end)
end

local function applyNuiFocus(enable)
    uiFocus = enable
    SetNuiFocus(enable, enable)
    SetNuiFocusKeepInput(enable and Config.AllowPushToTalkWhileOpen)
    if enable and Config.AllowPushToTalkWhileOpen then blockControls() end
end

closeUi = function()
    if not uiOpen then return end
    uiOpen, uiReady = nil, false
    applyNuiFocus(false)
    SendNUIMessage({ action = 'close' })
end

openStillMenu = function(id)
    if uiOpen or opening or placing then return end
    opening = true
    local state = RSGCore.Functions.AwaitCallback('rsg-moonshine:server:getState', 5000, id)
    opening = false
    if not state or not Stills[id] then return end
    uiOpen = id

    local strings = {}
    for _, k in ipairs(UiLocale) do strings[k] = locale(k) end
    Wait(150) -- let rsg-target finish closing and release its own focus first
    if uiOpen ~= id then return end
    -- focus is only given once the page confirms it rendered (see 'opened' callback)
    SendNUIMessage({ action = 'open', state = state, locale = strings, imagePath = Config.ImagePath })
    SetTimeout(2000, function()
        if uiOpen == id and not uiReady then
            print('^1[rsg-moonshine] NUI did not respond - check the html files are on the server and run "refresh" then "ensure rsg-moonshine"^7')
            closeUi()
        end
    end)

    -- refresh loop + auto close when walking away / dying
    CreateThread(function()
        local ticks = 0
        while uiOpen == id do
            Wait(500)
            ticks = ticks + 1
            local ped = PlayerPedId()
            local s = Stills[id]
            if not s or IsEntityDead(ped) or #(GetEntityCoords(ped) - s.coords) > Config.InteractDist then
                closeUi()
                break
            end
            if ticks % 6 == 0 and not busy then -- every 3 seconds
                local st = RSGCore.Functions.AwaitCallback('rsg-moonshine:server:getState', 4000, id)
                if uiOpen == id and not busy and st then SendNUIMessage({ action = 'update', state = st }) end
            end
        end
    end)
end

RegisterNUICallback('opened', function(_, cb)
    if uiOpen then
        uiReady = true
        applyNuiFocus(true)
    end
    cb('ok')
end)

RegisterNUICallback('uiError', function(data, cb)
    print(('^1[rsg-moonshine] NUI error: %s^7'):format(tostring(data and data.msg)))
    closeUi()
    cb('ok')
end)

-- emergency release if the cursor ever gets stuck
RegisterCommand('moonshine_unfocus', function()
    uiOpen, uiReady = nil, false
    applyNuiFocus(false)
    SendNUIMessage({ action = 'close' })
end, false)

RegisterNUICallback('close', function(_, cb)
    closeUi()
    cb('ok')
end)

RegisterNUICallback('action', function(data, cb)
    local id = uiOpen
    if not id or busy then return cb('ok') end
    busy = true
    local state = RSGCore.Functions.AwaitCallback('rsg-moonshine:server:action', 5000, id, data.action, data.data)
    busy = false
    if uiOpen == id then
        if state then
            SendNUIMessage({ action = 'update', state = state })
        elseif state == false then
            closeUi()
        end
    end
    cb('ok')
end)

---------------------------------
-- placement
---------------------------------
local function runPlacement()
    local res = exports['rsg-gizmo']:Place(Config.StillProp, {
        rotation = 'z',
        maxDistance = Config.PlaceDist,
        allowWater = false,
        validate = function(coords)
            for _, st in pairs(Stills) do
                if #(coords - st.coords) < Config.MinStillDist then return false, locale('sv_too_close') end
            end
            return true
        end,
    })
    if not res then return notify(locale('cl_place_cancel')) end

    TaskTurnPedToFaceCoord(PlayerPedId(), res.coords.x, res.coords.y, res.coords.z, 1000)
    Wait(1000)
    local done = RSGCore.Functions.ProgressBar({
        duration = 5000, label = locale('cl_loading'), useWhileDead = false, canCancel = true,
        disable = { move = true, combat = true, mount = true },
        anim = { dict = 'amb_work@world_human_crouch_inspect@male_c@idle_a', clip = 'idle_a', flag = 1 },
    })
    if not done then return notify(locale('cl_place_cancel')) end

    TriggerServerEvent('rsg-moonshine:server:placeStill', res.coords, res.heading)
end

RegisterNetEvent('rsg-moonshine:client:placeStill', function()
    if placing or opening or uiOpen then return end
    placing = true
    CreateThread(function()
        local ok, err = pcall(runPlacement)
        placing = false -- always released, so an error can't block placing until relog
        if not ok then print(('^1[rsg-moonshine] placement failed: %s^7'):format(err)) end
    end)
end)
