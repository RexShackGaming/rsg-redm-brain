-- Copyright (C) 2026 RexShackGaming
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY. See LICENSE.
local RSGCore = exports['rsg-core']:GetCoreObject()

local ready = false
local busy, lastUse = {}, {}

local function notify(src, key, kind, ...)
    TriggerClientEvent('RSGCore:Client:Notify', src, { title = locale('title'), description = locale(key, ...), type = kind })
end

local function validateConfig()
    local used = 0
    local seen = {}
    local rtp = 0
    for _, p in ipairs(Config.Prizes) do
        if seen[p.symbol] or p.prize <= 0 or p.weight < 0 or math.type(p.prize) ~= 'integer' then return false end
        seen[p.symbol] = true
        used = used + p.weight
        rtp = rtp + p.prize * p.weight
    end
    if #Config.Prizes < 5 or used > Config.TotalWeight then return false end
    print(('[rsg-scratchcards] win chance %.2f%%, average payout $%.2f per card'):format(
        used / Config.TotalWeight * 100, rtp / Config.TotalWeight))
    return true
end

local function shuffle(t)
    for i = #t, 2, -1 do
        local j = math.random(i)
        t[i], t[j] = t[j], t[i]
    end
    return t
end

local function rollPrize()
    local roll, total = math.random(Config.TotalWeight), 0
    for _, p in ipairs(Config.Prizes) do
        total = total + p.weight
        if roll <= total then return p end
    end
end

-- Nine panels: a winner has exactly three of its symbol, nothing else reaches three.
local function buildGrid(win)
    local pool = {}
    for _, p in ipairs(Config.Prizes) do
        if not win or p.symbol ~= win.symbol then
            pool[#pool + 1] = p.symbol
            pool[#pool + 1] = p.symbol
        end
    end
    shuffle(pool)
    local grid = {}
    if win then grid = { win.symbol, win.symbol, win.symbol } end
    local i = 1
    while #grid < 9 do
        grid[#grid + 1] = pool[i]
        i = i + 1
    end
    return shuffle(grid)
end

-- Marks the card claimed first, so it can only ever be paid once.
local function payCard(Player, id)
    local citizenid = Player.PlayerData.citizenid
    local prize = MySQL.scalar.await('SELECT prize FROM rsg_scratchcards WHERE id = ? AND citizenid = ? AND claimed = 0', { id, citizenid })
    if not prize then return end
    local changed = MySQL.update.await('UPDATE rsg_scratchcards SET claimed = 1 WHERE id = ? AND claimed = 0', { id })
    if changed ~= 1 then return end
    if prize > 0 then
        -- the player may have left during the queries
        local current = RSGCore.Functions.GetPlayerByCitizenId(citizenid)
        if not current or not current.Functions.AddMoney(Config.PayType, prize, 'scratchcard-prize') then
            MySQL.update.await('UPDATE rsg_scratchcards SET claimed = 0 WHERE id = ?', { id })
            return
        end
    end
    return prize
end

local function payPending(Player)
    if not ready or not Player then return end
    local src, total = Player.PlayerData.source, 0
    local rows = MySQL.query.await('SELECT id FROM rsg_scratchcards WHERE citizenid = ? AND claimed = 0 AND prize > 0', { Player.PlayerData.citizenid })
    for _, row in ipairs(rows or {}) do
        total = total + (payCard(Player, row.id) or 0)
    end
    if total > 0 then notify(src, 'pending_paid', 'success', total) end
end

MySQL.ready(function()
    if Config.AutoDatabase and not EnsureDatabase() then return end
    if not validateConfig() then
        return print('^1[rsg-scratchcards] invalid Config.Prizes / Config.TotalWeight, cards disabled^7')
    end
    if not RSGCore.Shared.Items[Config.Item] then
        print(('^3[rsg-scratchcards] item "%s" is missing from rsg-core shared items^7'):format(Config.Item))
    end
    ready = true
end)

RSGCore.Functions.CreateUseableItem(Config.Item, function(source, item)
    local src = source
    local Player = RSGCore.Functions.GetPlayer(src)
    if not Player or not ready or busy[src] then return end
    if Player.PlayerData.metadata.isdead or Player.PlayerData.metadata.ishandcuffed then return end
    local now = os.time()
    if lastUse[src] and now - lastUse[src] < Config.UseCooldown then return end

    busy[src], lastUse[src] = true, now
    local ok, err = pcall(function()
        payPending(Player) -- settle any card left open earlier
        if not exports['rsg-inventory']:RemoveItem(src, Config.Item, 1, item.slot, 'scratchcard-used') then return end

        local win = rollPrize()
        local id = MySQL.insert.await('INSERT INTO rsg_scratchcards (citizenid, prize) VALUES (?, ?)',
            { Player.PlayerData.citizenid, win and win.prize or 0 })
        if not id then
            exports['rsg-inventory']:AddItem(src, Config.Item, 1, nil, nil, 'scratchcard-refund')
            return
        end

        TriggerClientEvent('rsg-scratchcards:client:open', src, {
            id = id,
            grid = buildGrid(win),
            prizes = Config.Prizes,
            win = win and { symbol = win.symbol, prize = win.prize } or false,
        })
    end)
    busy[src] = nil
    if not ok then print(('^1[rsg-scratchcards] %s^7'):format(tostring(err))) end
end)

RegisterNetEvent('rsg-scratchcards:server:claim', function(id)
    local src = source
    local Player = RSGCore.Functions.GetPlayer(src)
    if not Player or not ready or math.type(id) ~= 'integer' then return end
    local prize = payCard(Player, id)
    if not prize or prize <= 0 then return end
    notify(src, 'won', 'success', prize)
    if Config.LogWinsFrom > 0 and prize >= Config.LogWinsFrom then
        TriggerEvent('rsg-log:server:CreateLog', 'default', 'Scratch Card Win', 'green',
            ('%s won $%s on card #%s'):format(Player.PlayerData.citizenid, prize, id))
    end
end)

AddEventHandler('RSGCore:Server:PlayerLoaded', function(Player)
    CreateThread(function()
        Wait(5000)
        local current = Player and RSGCore.Functions.GetPlayer(Player.PlayerData.source)
        if current then payPending(current) end
    end)
end)

AddEventHandler('playerDropped', function()
    busy[source], lastUse[source] = nil, nil
end)
