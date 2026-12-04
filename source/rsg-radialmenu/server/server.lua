local RSGCore = exports['rsg-core']:GetCoreObject()
local cooldowns = {}

-- Unknown or missing keys clear the state, so a character without a saved style never inherits the previous character's
local function setWalkstyleState(src, key)
    if key and not Config.Walkstyles[key] then key = nil end
    Player(src).state:set('walkstyle', key, true)
end

RegisterNetEvent('rsg-radialmenu:server:setWalkstyle', function(key)
    local src = source
    if type(key) ~= 'string' or not Config.Walkstyles[key] then return end

    local now = os.time()
    if cooldowns[src] and now - cooldowns[src] < Config.WalkstyleCooldown then return end
    cooldowns[src] = now

    setWalkstyleState(src, key)

    -- persist so it survives relogs
    local ply = RSGCore.Functions.GetPlayer(src)
    if ply then ply.Functions.SetMetaData('walkstyle', key) end
end)

-- restore saved walkstyle when a character loads
AddEventHandler('RSGCore:Server:PlayerLoaded', function(ply)
    if not ply or not ply.PlayerData then return end
    setWalkstyleState(ply.PlayerData.source, ply.PlayerData.metadata and ply.PlayerData.metadata.walkstyle)
end)

-- restore for everyone already online after a resource restart
AddEventHandler('onResourceStart', function(res)
    if res ~= GetCurrentResourceName() then return end
    for _, src in ipairs(GetPlayers()) do
        local ply = RSGCore.Functions.GetPlayer(tonumber(src))
        if ply then setWalkstyleState(ply.PlayerData.source, ply.PlayerData.metadata and ply.PlayerData.metadata.walkstyle) end
    end
end)

-- medic emergency button: job, cooldown and message are all decided here, never by the client
local emergencyTimes = {}

RegisterNetEvent('rsg-radialmenu:server:medicEmergency', function()
    local src = source
    local ply = RSGCore.Functions.GetPlayer(src)
    local job = ply and ply.PlayerData.job
    if not job or not Config.MedicJobs[job.name] then return end

    local now = os.time()
    if emergencyTimes[src] and now - emergencyTimes[src] < Config.EmergencyCooldown then return end
    emergencyTimes[src] = now

    local ci = ply.PlayerData.charinfo or {}
    local msg = locale('emergency_alert', locale('prefix_medic'), ci.firstname or '', ci.lastname or '')
    local coords = GetEntityCoords(GetPlayerPed(src))

    for target, other in pairs(RSGCore.Functions.GetRSGPlayers()) do
        local j = other.PlayerData.job
        if target ~= src and j and Config.MedicJobs[j.name] and j.onduty then
            TriggerClientEvent('rsg-radialmenu:client:medicEmergency', target, coords, msg)
        end
    end
end)

AddEventHandler('playerDropped', function()
    cooldowns[source] = nil
    emergencyTimes[source] = nil
end)
