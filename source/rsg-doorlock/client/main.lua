local RSGCore = exports['rsg-core']:GetCoreObject()

-- eDoorState (natives/db/OBJECT.md): 0 = UNLOCKED, 1 = LOCKED_UNBREAKABLE (3 is HOLD_OPEN_POSITIVE)
local DOOR_LOCKED, DOOR_UNLOCKED = 1, 0
local keyProp
local promptGroup = GetRandomIntInRange(0, 0xffffff)
local lockPrompt
local pickPrompt
local pickShown = false
local nearestDoor
local nearestCanUse -- nil = not asked yet, true / false = the server's answer for the nearest door
local lastAccessCheck, checkedDoor = 0, nil
local busy = false

Doors = {} -- shared with client/editor.lua

---------------------------------------------
-- door system helpers
---------------------------------------------
local function setDoorHash(hash, locked)
    if not IsDoorRegisteredWithSystem(hash) then
        Citizen.InvokeNative(0xD99229FE93B46286, hash, 1, 1, 0, 0, 0, 0) -- AddDoorToSystemNew
    end
    local wanted = locked and DOOR_LOCKED or DOOR_UNLOCKED
    if DoorSystemGetDoorState(hash) ~= wanted then
        DoorSystemSetDoorState(hash, wanted)
        if locked then DoorSystemSetOpenRatio(hash, 0.0, true) end
    end
end

-- custom / MLO door: find the object and freeze it shut
-- (tracks frozen state itself; IsEntityPositionFrozen is not a RedM native)
local customState = {} -- [entity] = true when we froze it

local function headingDiff(a, b)
    local d = math.abs((a - b) % 360.0)
    return d > 180.0 and 360.0 - d or d
end

local function dbg(...)
    if Config.Debug then print(('[rsg-doorlock] ' .. string.format(...))) end
end

-- find the MLO door object: native lookup first, then scan the object pool
local entCache = {} -- [doorHash] = entity
local nextScan = {} -- [doorHash] = GetGameTimer() before which we don't rescan
local function findCustomDoor(d)
    local cached = entCache[d.hash]
    if cached and DoesEntityExist(cached) then return cached end
    entCache[d.hash] = nil
    local now = GetGameTimer()
    if (nextScan[d.hash] or 0) > now then return nil end
    local c = d.coords
    local ent = GetClosestObjectOfType(c.x, c.y, c.z, 1.5, d.object, false, false, false)
    if ent and ent ~= 0 then entCache[d.hash] = ent return ent end
    local best, bestDist
    for _, obj in ipairs(GetGamePool('CObject')) do
        if GetEntityModel(obj) == d.object then
            local dist = #(GetEntityCoords(obj) - c)
            if dist < 3.0 and (not bestDist or dist < bestDist) then best, bestDist = obj, dist end
        end
    end
    entCache[d.hash] = best
    if not best then nextScan[d.hash] = now + 5000 end
    return best
end

local warned = {}
local function setCustomDoor(d, locked)
    local ent = findCustomDoor(d)
    if not ent then
        if not warned[d.hash] then dbg('MLO door %s (model %s) not found near %.2f %.2f %.2f', d.hash, d.object, d.coords.x, d.coords.y, d.coords.z) warned[d.hash] = true end
        return
    end
    if locked then
        local closed = d.heading and headingDiff(GetEntityHeading(ent), d.heading) <= 1.0
        if not closed and d.heading then
            dbg('closing MLO door %s: heading %.1f -> %.1f', d.hash, GetEntityHeading(ent), d.heading)
            FreezeEntityPosition(ent, false)
            local r = GetEntityRotation(ent, 2)
            SetEntityRotation(ent, r.x, r.y, d.heading, 2, true)
            SetEntityHeading(ent, d.heading)
            customState[ent] = nil
        end
        -- re-assert the freeze every pass: something else (physics, another script, a re-stream)
        -- can release it, and a released MLO door can be pushed open by any player or animal
        FreezeEntityPosition(ent, true)
        if not customState[ent] then
            customState[ent] = true
            dbg('locked MLO door %s (entity %s)', d.hash, ent)
        end
    elseif customState[ent] ~= false then
        FreezeEntityPosition(ent, false)
        ActivatePhysics(ent)
        customState[ent] = false
        dbg('unlocked MLO door %s (entity %s)', d.hash, ent)
    end
end

-- customOnly = only the MLO / custom parts (used between SyncDistance and CustomDoorRange)
local function applyDoor(door, forceUnlock, customOnly)
    for i = 1, #door.doors do
        local d = door.doors[i]
        local locked = not forceUnlock and door.locked
        if d.object then setCustomDoor(d, locked) elseif not customOnly then setDoorHash(d.hash, locked) end
    end
end

local function hasCustomPart(door)
    for i = 1, #door.doors do
        if door.doors[i].object then return true end
    end
    return false
end

---------------------------------------------
-- prompt
---------------------------------------------
local function createPrompt()
    lockPrompt = PromptRegisterBegin()
    PromptSetControlAction(lockPrompt, RSGCore.Shared.Keybinds['ENTER'])
    PromptSetText(lockPrompt, CreateVarString(10, 'LITERAL_STRING', locale('cl_use_door')))
    PromptSetEnabled(lockPrompt, true)
    PromptSetVisible(lockPrompt, true)
    PromptSetHoldMode(lockPrompt, Config.HoldDuration)
    PromptSetGroup(lockPrompt, promptGroup)
    PromptRegisterEnd(lockPrompt)
end

-- "Pick lock" prompt (rsg-lockpick): hidden until the door is locked, pickable and the player has no key
local function createPickPrompt()
    if not Config.Lockpick or not Config.Lockpick.Enabled then return end
    pickPrompt = PromptRegisterBegin()
    PromptSetControlAction(pickPrompt, RSGCore.Shared.Keybinds[Config.Lockpick.Key] or RSGCore.Shared.Keybinds['G'])
    PromptSetText(pickPrompt, CreateVarString(10, 'LITERAL_STRING', locale('cl_pick_door')))
    PromptSetEnabled(pickPrompt, false)
    PromptSetVisible(pickPrompt, false)
    PromptSetHoldMode(pickPrompt, Config.Lockpick.HoldDuration)
    PromptSetGroup(pickPrompt, promptGroup)
    PromptRegisterEnd(pickPrompt)
end

local function setPickPrompt(show)
    if not pickPrompt or pickShown == show then return end
    pickShown = show
    PromptSetEnabled(pickPrompt, show)
    PromptSetVisible(pickPrompt, show)
end

-- prompt group title, built once per state instead of every frame
local statusLabels = {}
local function statusLabel(locked, noKey)
    local key = (locked and 'lock' or 'unlock') .. (noKey and '_nokey' or '')
    if not statusLabels[key] then
        local status = locale(locked and 'cl_door_status_lock' or 'cl_door_status_unlock')
        if noKey then status = status .. ' · ' .. locale('cl_door_nokey') end
        statusLabels[key] = CreateVarString(10, 'LITERAL_STRING', locale('cl_door_status_base', status))
    end
    return statusLabels[key]
end

-- ask the server whether the nearest door is usable (job, gang, key item, admin) so the prompt can say "No key"
local function refreshAccess(id)
    lastAccessCheck, checkedDoor = GetGameTimer(), id
    RSGCore.Functions.TriggerCallback('rsg-doorlock:server:canUse', function(ok)
        if nearestDoor == id and ok ~= nil then nearestCanUse = ok end
    end, id)
end

-- after a hold completes: wait for the key to be released so one long hold can't fire twice
local function releaseWhenReleased(prompt, alsoNui)
    CreateThread(function()
        Wait(1500)
        while PromptHasHoldModeCompleted(prompt) or (alsoNui and IsNuiFocused()) do Wait(50) end
        busy = false
    end)
end

local function canUseDoors()
    local ped = PlayerPedId()
    return not (IsEntityDead(ped)
        or IsPedCuffed(ped)
        or Citizen.InvokeNative(0x3AA24CCC0D451379, ped) -- IsPedHogtied
        or Citizen.InvokeNative(0x9682F850056C9ADE, ped)) -- IsPedLassoed
end

---------------------------------------------
-- init
---------------------------------------------
CreateThread(function()
    for _, hash in ipairs(Config.JailDoors) do setDoorHash(hash, true) end
    createPrompt()
    createPickPrompt()
    -- retry until the server has finished loading the database
    while true do
        local doors = RSGCore.Functions.AwaitCallback('rsg-doorlock:server:getDoors', 15000)
        if doors then Doors = doors break end
        Wait(2000)
    end
end)

-- slow loop: find nearest door, keep nearby doors in the right state
CreateThread(function()
    while true do
        local coords = GetEntityCoords(PlayerPedId())
        local closest, closestDist
        for id, door in pairs(Doors) do
            local dist = #(coords - door.textCoords)
            if dist < Config.SyncDistance then
                applyDoor(door)
                if dist < door.distance and (not closestDist or dist < closestDist) then
                    closest, closestDist = id, dist
                end
            elseif dist < (Config.CustomDoorRange or 0.0) and hasCustomPart(door) then
                -- custom doors are only frozen on each player's own game, so keep them frozen
                -- for anyone who can see them: an animal is moved by whichever player's game
                -- controls it, and that player may be further away than SyncDistance
                applyDoor(door, false, true)
            end
        end
        if closest ~= nearestDoor then nearestCanUse, checkedDoor = nil, nil end
        nearestDoor = closest
        if closest and (checkedDoor ~= closest or GetGameTimer() - lastAccessCheck > 3000) then refreshAccess(closest) end
        for ent in pairs(customState) do
            if not DoesEntityExist(ent) then customState[ent] = nil end
        end
        Wait(500)
    end
end)

-- fast loop: only runs while next to a door
CreateThread(function()
    while true do
        local door = nearestDoor and Doors[nearestDoor]
        if door and lockPrompt and not busy and not LocalPlayer.state.doorEditor and canUseDoors() then
            local noKey = nearestCanUse == false
            local showPick = pickPrompt ~= nil and door.lockpick ~= nil and door.locked and noKey and not IsNuiFocused()
            PromptSetEnabled(lockPrompt, not noKey)
            setPickPrompt(showPick)
            PromptSetActiveGroupThisFrame(promptGroup, statusLabel(door.locked, noKey))
            if showPick and PromptHasHoldModeCompleted(pickPrompt) then
                busy = true
                TriggerServerEvent('rsg-doorlock:server:requestLockpick', nearestDoor)
                releaseWhenReleased(pickPrompt, true) -- the lockpick UI opens on its own
            elseif PromptHasHoldModeCompleted(lockPrompt) then
                busy = true
                TriggerServerEvent('rsg-doorlock:server:requestToggle', nearestDoor)
                releaseWhenReleased(lockPrompt)
            end
            Wait(0)
        else
            setPickPrompt(false)
            Wait(250)
        end
    end
end)

---------------------------------------------
-- events
---------------------------------------------
RegisterNetEvent('rsg-doorlock:client:playKeyAnim', function(doorID)
    local door = Doors[doorID]
    if not door then return end
    busy = true

    local ped = PlayerPedId()
    local dict = 'script_common@jail_cell@unlock@key'
    local model = `P_KEY02X`
    local pedCoords = GetEntityCoords(ped)
    SetPedDesiredHeading(ped, GetHeadingFromVector_2d(door.textCoords.x - pedCoords.x, door.textCoords.y - pedCoords.y))

    local okDict = pcall(RSGCore.Functions.RequestAnimDict, dict, 3000)
    local okModel = pcall(RSGCore.Functions.RequestModel, model, 3000)
    if okDict then
        TaskPlayAnim(ped, dict, 'action', 8.0, -8.0, 2500, 31, 0, true, 0, false, 0, false)
    end
    Wait(750)
    if okModel then
        keyProp = CreateObject(model, pedCoords.x, pedCoords.y, pedCoords.z + 0.2, false, false, false)
        SetModelAsNoLongerNeeded(model)
        AttachEntityToEntity(keyProp, ped, GetEntityBoneIndexByName(ped, 'SKEL_R_Finger12'), 0.02, 0.012, -0.0085, 0.024, -160.0, 200.0, true, true, false, true, 1, true)
    end
    Wait(1750)
    ClearPedSecondaryTask(ped)
    if keyProp and DoesEntityExist(keyProp) then DeleteObject(keyProp) end
    keyProp = nil
    if okDict then RemoveAnimDict(dict) end
    busy = false
end)

RegisterNetEvent('rsg-doorlock:client:setState', function(doorID, locked)
    local door = Doors[doorID]
    if not door then return end
    door.locked = locked
    applyDoor(door)
end)

RegisterNetEvent('rsg-doorlock:client:syncAll', function(all)
    Doors = all or {}
end)

-- admin created / edited / deleted a door
RegisterNetEvent('rsg-doorlock:client:syncDoor', function(id, door, old)
    if old then applyDoor(old, true) end -- release hashes that may no longer be managed
    Doors[id] = door
    if door then applyDoor(door) end
    TriggerEvent('rsg-doorlock:client:editorRefresh')
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    if lockPrompt then PromptDelete(lockPrompt) end
    if pickPrompt then PromptDelete(pickPrompt) end
    if keyProp and DoesEntityExist(keyProp) then DeleteObject(keyProp) end
    for ent in pairs(customState) do
        if DoesEntityExist(ent) then FreezeEntityPosition(ent, false) end
    end
end)
