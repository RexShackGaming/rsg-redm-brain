--[[
    Copyright (C) 2026 RexShackGaming
    SPDX-License-Identifier: GPL-3.0-or-later
    Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY. See LICENSE.
]]

local RSGCore = exports['rsg-core']:GetCoreObject()

local REASON = 'rsg-searchprops'
local HOUR = 3600

local loaded = false
local searched = {}        -- [propKey] = expires_at (os.time)
local searchedPos = {}     -- [propKey] = vector3 (same keys as `searched`)
local pending = {}         -- [src] = { key, model, coords, started, cid }
local lastSearch = {}      -- [citizenid] = os.time() of last finished search
local history = {}         -- [citizenid] = { start = os.time(), count = n } (hourly cap)

local function notify(src, description, ntype)
    TriggerClientEvent('RSGCore:Client:Notify', src, {
        title = locale('title'),
        description = description,
        type = ntype or 'inform',
    })
end

local function clearPending(src)
    pending[src] = nil
end

local function toVector(coords)
    if type(coords) ~= 'table' then return nil end
    local x, y, z = tonumber(coords.x), tonumber(coords.y), tonumber(coords.z)
    if not x or not y or not z then return nil end
    if x ~= x or y ~= y or z ~= z then return nil end                          -- NaN
    if math.abs(x) > 20000 or math.abs(y) > 20000 or math.abs(z) > 20000 then return nil end
    return vector3(x, y, z)
end

local function isNear(src, coords)
    local pcoords = GetEntityCoords(GetPlayerPed(src))
    return #(pcoords - coords) <= (Config.SearchDistance + Config.ServerDistanceTolerance)
end

local function isDead(Player)
    local meta = Player.PlayerData.metadata
    return meta and meta.isdead or false
end

local function overHourlyLimit(cid, now)
    local max = Config.MaxSearchesPerHour
    if not max or max <= 0 then return false end
    local h = history[cid]
    return h ~= nil and now - h.start < HOUR and h.count >= max
end

local function addHistory(cid, now)
    local h = history[cid]
    if not h or now - h.start >= HOUR then
        history[cid] = { start = now, count = 1 }
    else
        h.count = h.count + 1
    end
end

-- Returns 'searched' / 'taken' when a searched or in-use prop sits within Config.PropSpacing.
local function blockedAt(vec, src, now)
    local spacing = Config.PropSpacing
    local r2 = spacing * spacing
    for key, expires in pairs(searched) do
        if expires > now then
            local p = searchedPos[key]
            if p and #(p - vec) <= spacing then return 'searched' end
        end
    end
    for otherSrc, p in pairs(pending) do
        if otherSrc ~= src then
            local d = p.coords - vec
            if d.x * d.x + d.y * d.y + d.z * d.z <= r2 then return 'taken' end
        end
    end
    return nil
end

-- Weighted pick from a loot table's entries.
local function pickEntry(entries)
    local total = 0
    for i = 1, #entries do total = total + (tonumber(entries[i].weight) or 0) end
    if total <= 0 then return nil end
    local roll = math.random() * total
    for i = 1, #entries do
        roll = roll - (tonumber(entries[i].weight) or 0)
        if roll <= 0 then return entries[i] end
    end
    return entries[#entries]
end

-- Whole-number range from config values (handles floats and min > max).
local function randomWhole(min, max)
    min = math.max(1, math.floor(tonumber(min) or 1))
    max = math.max(min, math.floor(tonumber(max) or min))
    return math.random(min, max)
end

local function setSearched(key, vec, expires)
    searched[key] = expires
    searchedPos[key] = vec
end

local function clearSearched(key)
    searched[key] = nil
    searchedPos[key] = nil
end

-- ---------------------------------------------------------------------------
-- Startup: database, load saved searched props
-- ---------------------------------------------------------------------------

CreateThread(function()
    if Config.AutoDatabase and not SearchProps.EnsureDatabase() then return end

    local now = os.time()
    MySQL.query.await('DELETE FROM `rsg_searchprops_searched` WHERE `expires_at` <= ?', { now })
    local rows = MySQL.query.await('SELECT `prop_key`, `expires_at` FROM `rsg_searchprops_searched`') or {}
    for i = 1, #rows do
        local vec = SearchProps.KeyPos(rows[i].prop_key)
        if vec then setSearched(rows[i].prop_key, vec, rows[i].expires_at) end
    end
    loaded = true

    -- Warn about config that points at things the server does not have.
    Wait(5000)
    for name, tbl in pairs(Config.Loot) do
        for i = 1, #tbl.entries do
            local e = tbl.entries[i]
            if e.type == 'item' and not RSGCore.Shared.Items[e.name] then
                print(('^3[rsg-searchprops] loot table "%s" uses unknown item "%s", it will be skipped^7'):format(name, tostring(e.name)))
            end
        end
    end
    for model, cfg in pairs(Config.Props) do
        if not Config.Loot[cfg.loot] then
            print(('^3[rsg-searchprops] prop "%s" uses unknown loot table "%s"^7'):format(model, tostring(cfg.loot)))
        end
    end
end)

-- Expire searched props and stale state.
CreateThread(function()
    while true do
        Wait(30000)
        local now = os.time()

        if loaded then
            local expired = {}
            for key, expires in pairs(searched) do
                if expires <= now then expired[#expired + 1] = key end
            end
            if #expired > 0 then
                for i = 1, #expired do clearSearched(expired[i]) end
                TriggerClientEvent('rsg-searchprops:client:setSearched', -1, expired, false)
                MySQL.update('DELETE FROM `rsg_searchprops_searched` WHERE `expires_at` <= ?', { now })
            end
        end

        local timer = GetGameTimer()
        for src, p in pairs(pending) do
            if timer - p.started > Config.SearchTime + 15000 then clearPending(src) end
        end
        for cid, t in pairs(lastSearch) do
            if now - t > math.max(Config.PlayerCooldown, 1) then lastSearch[cid] = nil end
        end
        for cid, h in pairs(history) do
            if now - h.start >= HOUR then history[cid] = nil end
        end
    end
end)

-- ---------------------------------------------------------------------------
-- Callbacks
-- ---------------------------------------------------------------------------

-- Searched prop keys for the client's target option. nil = not ready yet (client retries).
RSGCore.Functions.CreateCallback('rsg-searchprops:server:getSearched', function(source, cb)
    if not loaded then return cb(nil) end
    local list, now = {}, os.time()
    for key, expires in pairs(searched) do
        if expires > now then list[#list + 1] = key end
    end
    cb(list)
end)

-- Returns a single string: 'ok' or a failure reason (matches the err_* locale keys).
RSGCore.Functions.CreateCallback('rsg-searchprops:server:startSearch', function(source, cb, model, coords)
    local src = source
    local Player = RSGCore.Functions.GetPlayer(src)
    if not Player or not loaded or isDead(Player) then return cb('invalid') end

    if type(model) ~= 'string' or not Config.Props[model] then return cb('invalid') end
    local vec = toVector(coords)
    if not vec then return cb('invalid') end

    if pending[src] then return cb('busy') end

    local cid = Player.PlayerData.citizenid
    local now = os.time()
    if lastSearch[cid] and now - lastSearch[cid] < Config.PlayerCooldown then return cb('slow') end
    if overHourlyLimit(cid, now) then return cb('limit') end

    if not isNear(src, vec) then return cb('far') end

    local blocked = blockedAt(vec, src, now)
    if blocked then return cb(blocked) end

    pending[src] = {
        key = SearchProps.PropKey(model, vec.x, vec.y, vec.z),
        model = model,
        coords = vec,
        started = GetGameTimer(),
        cid = cid,
    }
    cb('ok')
end)

-- ---------------------------------------------------------------------------
-- Events
-- ---------------------------------------------------------------------------

RegisterNetEvent('rsg-searchprops:server:cancelSearch', function()
    clearPending(source)
end)

RegisterNetEvent('rsg-searchprops:server:finishSearch', function()
    local src = source
    local Player = RSGCore.Functions.GetPlayer(src)
    if not Player then return end

    local p = pending[src]
    if not p then return end -- no search was started (or it timed out)
    clearPending(src)

    -- The search must have run for (almost) its full duration.
    if GetGameTimer() - p.started < Config.SearchTime * 0.8 then return end
    if isDead(Player) then return end

    if not isNear(src, p.coords) then
        notify(src, locale('err_far'), 'error')
        return
    end

    local now = os.time()
    lastSearch[p.cid] = now
    addHistory(p.cid, now)

    -- Mark the prop as searched (success or not), save and sync.
    local expires = now + Config.PropCooldown
    setSearched(p.key, p.coords, expires)
    MySQL.insert('INSERT INTO `rsg_searchprops_searched` (`prop_key`, `model`, `searched_by`, `expires_at`) VALUES (?, ?, ?, ?) ON DUPLICATE KEY UPDATE `searched_by` = VALUES(`searched_by`), `expires_at` = VALUES(`expires_at`)',
        { p.key, p.model, p.cid, expires })
    TriggerClientEvent('rsg-searchprops:client:setSearched', -1, { p.key }, true)

    -- Roll the result. All values come from server config.
    local lootTable = Config.Loot[Config.Props[p.model].loot]
    if not lootTable then return end

    if math.random(100) > (lootTable.successChance or Config.SuccessChance) then
        return notify(src, locale('found_nothing'), 'inform')
    end

    local entry = pickEntry(lootTable.entries)
    if not entry then return notify(src, locale('found_nothing'), 'inform') end

    if entry.type == 'money' then
        -- Work in whole cents so values like 0.29 never lose a cent to float error.
        local min = math.floor((tonumber(entry.min) or 0) * 100 + 0.5)
        local max = math.max(min, math.floor((tonumber(entry.max) or 0) * 100 + 0.5))
        local cents = math.random(min, max)
        if cents <= 0 then return notify(src, locale('found_nothing'), 'inform') end
        local amount = cents / 100
        Player.Functions.AddMoney('cash', amount, REASON)
        notify(src, locale('found_money', ('%.2f'):format(amount)), 'success')

    elseif entry.type == 'item' then
        local shared = RSGCore.Shared.Items[entry.name]
        if not shared then return notify(src, locale('found_nothing'), 'inform') end
        local amount = randomWhole(entry.min, entry.max)
        if not exports['rsg-inventory']:CanAddItem(src, entry.name, amount) then
            return notify(src, locale('inventory_full', shared.label), 'error')
        end
        if exports['rsg-inventory']:AddItem(src, entry.name, amount, nil, nil, REASON) then
            notify(src, locale('found_item', amount, shared.label), 'success')
        end
    end
end)

AddEventHandler('playerDropped', function()
    clearPending(source)
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    pending = {}
end)
