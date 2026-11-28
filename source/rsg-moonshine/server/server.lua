local RSGCore = exports['rsg-core']:GetCoreObject()

-- [id] = { id, citizenid, coords, heading, recipe, hopper = {item=count}, output, fuel, fuel_mix = {item=seconds}, batch_left, last_tick }
local Stills = {}
local ready = false -- true once the stills are loaded from the database
local Recipes = {}
for _, r in ipairs(Config.Recipes) do Recipes[r.key] = r end
local Fuels = {}
for _, f in ipairs(Config.Fuels) do Fuels[f.item] = f end

---------------------------------
-- helpers
---------------------------------
local function notify(src, desc, ntype)
    TriggerClientEvent('RSGCore:Client:Notify', src, { title = locale('cl_still'), description = desc, type = ntype or 'inform', duration = 5000 })
end

local function isBrewing(s) return s.batch_left ~= nil and s.fuel > 0 end

local function isOwner(Player, s) return s.citizenid == Player.PlayerData.citizenid end

-- what a client is allowed to know about a still
local function publicStill(s, Player)
    return { id = s.id, coords = s.coords, heading = s.heading, brewing = isBrewing(s), mine = isOwner(Player, s) }
end

local function isIncapacitated(Player)
    local meta = Player.PlayerData.metadata
    return meta.isdead or meta.ishandcuffed
end

-- whole, finite, positive number from client input (0 for anything else)
local function toCount(v)
    v = tonumber(v)
    if not v or v ~= v or v < 1 or v == math.huge then return 0 end
    return math.floor(math.min(v, 100000))
end

local function itemCount(src, item)
    return exports['rsg-inventory']:GetItemCount(src, item) or 0
end

-- largest amount (up to max) the player can currently carry
local function carryable(src, item, max)
    for n = max, 1, -1 do
        if exports['rsg-inventory']:CanAddItem(src, item, n) then return n end
    end
    return 0
end

local function itemInfo(name)
    local i = RSGCore.Shared.Items[name]
    return (i and i.label or name), (i and i.image or (name .. '.png'))
end

-- recipe names come from locales (recipe_<key>), falling back to the label in config
local function recipeLabel(r)
    local key = 'recipe_' .. r.key
    local l = locale(key)
    return (l and l ~= key) and l or r.label
end

local function isNear(src, coords, dist)
    local ped = GetPlayerPed(src)
    if ped == 0 then return false end
    return #(GetEntityCoords(ped) - coords) <= (dist or Config.InteractDist)
end

-- per-player throttles: throttled('action', src, 300) is true if called again within 300ms
local Throttle = { action = {}, state = {}, list = {}, place = {} }
local function throttled(bucket, src, ms)
    local now, last = GetGameTimer(), Throttle[bucket][src]
    if last and now - last < ms then return true end
    Throttle[bucket][src] = now
    return false
end
AddEventHandler('playerDropped', function()
    for _, b in pairs(Throttle) do b[source] = nil end
end)

-- tell only the players close enough to care about a still (keeps far still locations private)
local function syncStillNear(s)
    for _, id in ipairs(GetPlayers()) do
        local src = tonumber(id)
        local Player = RSGCore.Functions.GetPlayer(src)
        if Player and isNear(src, s.coords, Config.SyncDist) then
            TriggerClientEvent('rsg-moonshine:client:syncStill', src, publicStill(s, Player))
        end
    end
end

local function countOwned(cid)
    local n = 0
    for _, s in pairs(Stills) do if s.citizenid == cid then n = n + 1 end end
    return n
end

local function hopperEmpty(s)
    for _, c in pairs(s.hopper) do if c > 0 then return false end end
    return true
end

-- nothing in the hopper, pot or tank (the recipe can change and the still can be packed up)
local function isIdle(s)
    return hopperEmpty(s) and not s.batch_left and s.output <= 0
end

local function saveStill(s)
    MySQL.update('UPDATE rsg_moonshine_stills SET recipe = ?, hopper = ?, output = ?, fuel = ?, fuel_mix = ?, batch_left = ?, last_tick = ? WHERE id = ?',
        { s.recipe, json.encode(s.hopper), s.output, math.floor(s.fuel + 0.5), json.encode(s.fuel_mix), s.batch_left and math.floor(s.batch_left + 0.5) or nil, s.last_tick, s.id })
end

-- fuel_mix remembers which items the firebox was filled with, so packing up can't turn cheap fuel into better fuel.
-- Fuels burn in Config.Fuels order. Call this before adding or refunding fuel.
local function trimFuelMix(s)
    local total = 0
    for _, f in ipairs(Config.Fuels) do total = total + (s.fuel_mix[f.item] or 0) end

    local burned = total - s.fuel
    if burned < 0 then -- fuel saved before fuel_mix existed counts as the first fuel in the list
        local first = Config.Fuels[1].item
        s.fuel_mix[first] = (s.fuel_mix[first] or 0) - burned
        return
    end
    for _, f in ipairs(Config.Fuels) do
        local take = math.min(burned, s.fuel_mix[f.item] or 0)
        if take > 0 then
            s.fuel_mix[f.item] = s.fuel_mix[f.item] - take
            burned = burned - take
        end
    end
end

---------------------------------
-- brewing logic (lazy, restart safe)
---------------------------------
local function hasBatch(s, r)
    for _, ing in ipairs(r.ingredients) do
        if (s.hopper[ing.item] or 0) < ing.amount then return false end
    end
    return true
end

local function consumeBatch(s, r)
    for _, ing in ipairs(r.ingredients) do
        s.hopper[ing.item] = s.hopper[ing.item] - ing.amount
        if s.hopper[ing.item] <= 0 then s.hopper[ing.item] = nil end
    end
end

local function queuedBatches(s, r)
    local n = math.huge
    for _, ing in ipairs(r.ingredients) do
        n = math.min(n, (s.hopper[ing.item] or 0) // ing.amount)
    end
    return n == math.huge and 0 or n
end

-- advances a still to "now". A batch only cooks while there is fuel in the firebox.
-- The result depends only on (saved state + last_tick), so the background tick never needs to write to the DB.
local function simulate(s, now)
    local elapsed = math.max(0, now - (s.last_tick or now))
    s.last_tick = now

    local r = s.recipe and Recipes[s.recipe]
    if not r then
        s.batch_left = nil
        return
    end

    while true do
        -- a new batch needs fuel, a full batch in the hopper and room in the tank
        if not s.batch_left and s.fuel > 0 and hasBatch(s, r) and s.output + r.output.amount <= Config.OutputCap then
            consumeBatch(s, r)
            s.batch_left = r.time
        end
        if elapsed <= 0 or not s.batch_left or s.fuel <= 0 then return end

        local step = math.min(elapsed, s.batch_left, s.fuel)
        elapsed = elapsed - step
        s.fuel = s.fuel - step
        s.batch_left = s.batch_left - step
        if s.batch_left <= 0 then
            s.batch_left = nil
            s.output = math.min(Config.OutputCap, s.output + r.output.amount)
        end
    end
end

-- advances in memory and syncs the brewing flag (smoke and fire) to clients; callers save when needed
local function processStill(s, now)
    local wasBrewing = isBrewing(s)
    simulate(s, now)
    if isBrewing(s) ~= wasBrewing then syncStillNear(s) end
end

-- after a config change a still can hold things its recipe no longer uses, which the menu can't show.
-- Hand them back to the owner so the still can't get stuck.
local function returnStrayItems(src, s)
    local r = s.recipe and Recipes[s.recipe]
    local wanted = {}
    if r then
        for _, ing in ipairs(r.ingredients) do wanted[ing.item] = true end
    end

    local stray = {}
    for item, count in pairs(s.hopper) do
        if not wanted[item] then stray[item] = count end
    end

    local changed, blocked = false, false
    for item, count in pairs(stray) do
        local n = carryable(src, item, count)
        if n > 0 and exports['rsg-inventory']:AddItem(src, item, n, nil, nil, 'moonshine-stray') then
            s.hopper[item] = count > n and count - n or nil
            changed = true
        end
        if s.hopper[item] then blocked = true end
    end

    -- the recipe was removed from the config: reset the still once the hopper is clear
    if s.recipe and not r and not blocked then
        s.recipe, s.batch_left, s.output = nil, nil, 0
        changed = true
    end
    if changed then saveStill(s) end
end

local function removeStill(s)
    Stills[s.id] = nil
    MySQL.query('DELETE FROM rsg_moonshine_stills WHERE id = ?', { s.id })
    TriggerClientEvent('rsg-moonshine:client:removeStill', -1, s.id)
end

---------------------------------
-- state for the NUI
---------------------------------
local function buildState(src, s)
    processStill(s, os.time())

    local counts = {}
    local function have(item)
        if not counts[item] then counts[item] = itemCount(src, item) end
        return counts[item]
    end

    local state = {
        id = s.id,
        recipe = s.recipe,
        output = s.output,
        outputCap = Config.OutputCap,
        hopperEmpty = hopperEmpty(s),
        fuel = math.ceil(s.fuel),
        maxFuel = Config.MaxFuel,
        jugs = have(Config.EmptyJug),
        status = 'idle',
        queued = 0,
        fuels = {},
        recipes = {},
    }

    for _, f in ipairs(Config.Fuels) do
        local label, img = itemInfo(f.item)
        state.fuels[#state.fuels + 1] = { item = f.item, label = label, image = img, burnTime = f.burnTime, have = have(f.item) }
    end

    for _, r in ipairs(Config.Recipes) do
        local outLabel, outImg = itemInfo(r.output.item)
        local rec = {
            key = r.key, label = recipeLabel(r), time = r.time,
            output = { item = r.output.item, label = outLabel, image = outImg, amount = r.output.amount },
            ingredients = {},
        }
        for _, ing in ipairs(r.ingredients) do
            local label, img = itemInfo(ing.item)
            rec.ingredients[#rec.ingredients + 1] = {
                item = ing.item, label = label, image = img, perBatch = ing.amount,
                loaded = (r.key == s.recipe) and (s.hopper[ing.item] or 0) or 0,
                capacity = ing.amount * Config.MaxBatches,
                have = have(ing.item),
            }
        end
        state.recipes[#state.recipes + 1] = rec
    end

    local r = s.recipe and Recipes[s.recipe]
    if r then
        state.queued = queuedBatches(s, r)
        if s.batch_left then
            state.batch = { remaining = math.ceil(s.batch_left), total = r.time, running = s.fuel > 0 }
            state.status = s.fuel > 0 and 'brewing' or 'nofuel'
        elseif s.output + r.output.amount > Config.OutputCap then
            state.status = 'full'
        elseif hasBatch(s, r) and s.fuel <= 0 then
            state.status = 'nofuel'
        else
            state.status = 'waiting'
        end
    end
    return state
end

---------------------------------
-- startup
---------------------------------
local function ensureDatabase()
    local ok, err = pcall(MySQL.query.await, [[
        CREATE TABLE IF NOT EXISTS `rsg_moonshine_stills` (
            `id` INT NOT NULL AUTO_INCREMENT,
            `citizenid` VARCHAR(50) NOT NULL,
            `x` FLOAT NOT NULL, `y` FLOAT NOT NULL, `z` FLOAT NOT NULL,
            `heading` FLOAT NOT NULL DEFAULT 0,
            `recipe` VARCHAR(50) DEFAULT NULL,
            `hopper` LONGTEXT DEFAULT NULL,
            `output` INT NOT NULL DEFAULT 0,
            `fuel` INT NOT NULL DEFAULT 0,
            `fuel_mix` LONGTEXT DEFAULT NULL,
            `batch_left` INT DEFAULT NULL,
            `last_tick` INT DEFAULT NULL,
            PRIMARY KEY (`id`)
        )
    ]])
    if not ok then
        print(('^1[rsg-moonshine] could not create the database table: %s^7'):format(err))
        return false
    end
    -- upgrade tables created by early versions (works on MySQL and MariaDB)
    for _, col in ipairs({
        { 'recipe', 'VARCHAR(50) DEFAULT NULL' }, { 'hopper', 'LONGTEXT DEFAULT NULL' }, { 'output', 'INT NOT NULL DEFAULT 0' },
        { 'fuel', 'INT NOT NULL DEFAULT 0' }, { 'fuel_mix', 'LONGTEXT DEFAULT NULL' }, { 'batch_left', 'INT DEFAULT NULL' }, { 'last_tick', 'INT DEFAULT NULL' },
    }) do
        local exists = MySQL.scalar.await('SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ? AND COLUMN_NAME = ?',
            { 'rsg_moonshine_stills', col[1] })
        if (tonumber(exists) or 0) == 0 then
            local added, alterErr = pcall(MySQL.query.await, ('ALTER TABLE `rsg_moonshine_stills` ADD COLUMN `%s` %s'):format(col[1], col[2]))
            if not added then
                print(('^1[rsg-moonshine] could not add column %s: %s^7'):format(col[1], alterErr))
                return false
            end
        end
    end
    print('^2[rsg-moonshine] database tables ready^7')
    return true
end

CreateThread(function()
    if Config.AutoDatabase and not ensureDatabase() then return end

    local loaded = 0
    for _, r in ipairs(MySQL.query.await('SELECT * FROM rsg_moonshine_stills') or {}) do
        -- barrels and shared map stills from older versions are skipped and left in the database untouched
        if r.kind ~= 'barrel' and r.citizenid ~= 'world' then
            loaded = loaded + 1
            Stills[r.id] = {
                id = r.id, citizenid = r.citizenid, coords = vector3(r.x, r.y, r.z), heading = r.heading,
                recipe = r.recipe, hopper = (r.hopper and json.decode(r.hopper)) or {}, output = r.output or 0,
                fuel = r.fuel or 0, fuel_mix = (r.fuel_mix and json.decode(r.fuel_mix)) or {}, batch_left = r.batch_left, last_tick = r.last_tick,
            }
        end
    end
    print(('[rsg-moonshine] loaded %d stills'):format(loaded))

    ready = true

    RSGCore.Functions.CreateUseableItem(Config.StillItem, function(source)
        local Player = RSGCore.Functions.GetPlayer(source)
        if not Player or isIncapacitated(Player) then return end
        -- tell the player now rather than after they have positioned the still
        if countOwned(Player.PlayerData.citizenid) >= Config.MaxStills then return notify(source, locale('sv_max'), 'error') end
        TriggerClientEvent('rsg-moonshine:client:placeStill', source)
    end)

    -- keep stills brewing while nobody is looking at them
    while true do
        Wait(Config.TickInterval * 1000)
        local now = os.time()
        for _, s in pairs(Stills) do processStill(s, now) end
    end
end)

-- persist progress on stop so a config change between restarts can't rewrite history
AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    local now = os.time()
    for _, s in pairs(Stills) do processStill(s, now) saveStill(s) end
end)

-- nil means "no answer, keep what you have"; an empty list means there are no stills nearby
RSGCore.Functions.CreateCallback('rsg-moonshine:server:getStills', function(src, cb)
    local Player = RSGCore.Functions.GetPlayer(src)
    if not ready or not Player or throttled('list', src, 1000) then return cb(nil) end
    local list = {}
    for _, s in pairs(Stills) do
        if isNear(src, s.coords, Config.SyncDist) then list[#list + 1] = publicStill(s, Player) end
    end
    return cb(list)
end)

RSGCore.Functions.CreateCallback('rsg-moonshine:server:getState', function(src, cb, id)
    local Player = RSGCore.Functions.GetPlayer(src)
    local s = Stills[id]
    if not Player or not s or throttled('state', src, 250) or not isNear(src, s.coords) or isIncapacitated(Player) then return cb(nil) end
    if not isOwner(Player, s) then
        notify(src, locale('sv_not_owner'), 'error')
        return cb(nil)
    end
    returnStrayItems(src, s)
    return cb(buildState(src, s))
end)

---------------------------------
-- NUI actions (owner only, checked in the action callback)
---------------------------------
local Actions = {}

Actions.selectRecipe = function(src, Player, s, data)
    local r = Recipes[data.recipe]
    if not r or s.recipe == r.key then return end
    if not isIdle(s) then return notify(src, locale('sv_empty_first'), 'error') end
    s.recipe = r.key
    saveStill(s)
end

Actions.clearRecipe = function(src, Player, s)
    if not isIdle(s) then return notify(src, locale('sv_empty_first'), 'error') end
    s.recipe = nil
    saveStill(s)
end

Actions.load = function(src, Player, s, data)
    local r = s.recipe and Recipes[s.recipe]
    if not r then return end
    local ing
    for _, i in ipairs(r.ingredients) do if i.item == data.item then ing = i break end end
    if not ing then return end

    local space = ing.amount * Config.MaxBatches - (s.hopper[ing.item] or 0)
    local amount = math.min(toCount(data.amount), space, itemCount(src, ing.item))
    if amount <= 0 then return notify(src, locale(space <= 0 and 'sv_hopper_full' or 'sv_missing'), 'error') end
    if not exports['rsg-inventory']:RemoveItem(src, ing.item, amount, nil, 'moonshine-load') then return end

    s.hopper[ing.item] = (s.hopper[ing.item] or 0) + amount
    processStill(s, os.time())
    saveStill(s)
    notify(src, locale('sv_loaded', amount, (itemInfo(ing.item))), 'success')
end

Actions.unload = function(src, Player, s, data)
    if type(data.item) ~= 'string' then return end
    local loaded = s.hopper[data.item] or 0
    if loaded <= 0 then return end
    local amount = carryable(src, data.item, loaded)
    if amount <= 0 or not exports['rsg-inventory']:AddItem(src, data.item, amount, nil, nil, 'moonshine-unload') then
        return notify(src, locale('sv_no_space'), 'error')
    end
    s.hopper[data.item] = loaded > amount and loaded - amount or nil
    saveStill(s)
    notify(src, locale('sv_unloaded', amount, (itemInfo(data.item))), 'success')
end

Actions.loadFuel = function(src, Player, s, data)
    local f = Fuels[data.item]
    if not f then return end
    local room = math.floor((Config.MaxFuel - s.fuel) / f.burnTime)
    local amount = math.min(toCount(data.amount), room, itemCount(src, f.item))
    if amount <= 0 then return notify(src, locale(room <= 0 and 'sv_fuel_full' or 'sv_missing'), 'error') end
    if not exports['rsg-inventory']:RemoveItem(src, f.item, amount, nil, 'moonshine-fuel') then return end
    trimFuelMix(s)
    s.fuel = s.fuel + amount * f.burnTime
    s.fuel_mix[f.item] = (s.fuel_mix[f.item] or 0) + amount * f.burnTime
    processStill(s, os.time())
    saveStill(s)
    notify(src, locale('sv_fuel_loaded', amount, (itemInfo(f.item))), 'success')
end

-- one empty jug per bottle; collects as many as the player has jugs for
Actions.collect = function(src, Player, s)
    local r = s.recipe and Recipes[s.recipe]
    if not r or s.output <= 0 then return notify(src, locale('sv_not_ready'), 'error') end
    local jugs = itemCount(src, Config.EmptyJug)
    if jugs <= 0 then return notify(src, locale('sv_no_jugs', (itemInfo(Config.EmptyJug))), 'error') end
    local amount = carryable(src, r.output.item, math.min(s.output, jugs))
    if amount <= 0 then return notify(src, locale('sv_no_space'), 'error') end
    if not exports['rsg-inventory']:RemoveItem(src, Config.EmptyJug, amount, nil, 'moonshine-bottle') then return end
    if not exports['rsg-inventory']:AddItem(src, r.output.item, amount, nil, nil, 'moonshine-collect') then
        exports['rsg-inventory']:AddItem(src, Config.EmptyJug, amount, nil, nil, 'moonshine-refund')
        return notify(src, locale('sv_no_space'), 'error')
    end
    s.output = s.output - amount
    processStill(s, os.time()) -- the tank has room again, the next batch can start
    saveStill(s)
    notify(src, locale('sv_collected', amount, (itemInfo(r.output.item))), 'success')
end

Actions.pickup = function(src, Player, s)
    if not isIdle(s) then return notify(src, locale('sv_empty_first'), 'error') end
    if not exports['rsg-inventory']:CanAddItem(src, Config.StillItem, 1)
        or not exports['rsg-inventory']:AddItem(src, Config.StillItem, 1, nil, nil, 'moonshine-pickup') then
        return notify(src, locale('sv_no_space'), 'error')
    end
    removeStill(s)
    notify(src, locale('sv_picked_up'), 'success')

    -- give back whole unburned fuel items; part-burned fuel and anything that can't be carried is lost
    trimFuelMix(s)
    for _, f in ipairs(Config.Fuels) do
        local n = carryable(src, f.item, math.floor((s.fuel_mix[f.item] or 0) / f.burnTime))
        if n > 0 and exports['rsg-inventory']:AddItem(src, f.item, n, nil, nil, 'moonshine-pickup-fuel') then
            notify(src, locale('sv_fuel_returned', n, (itemInfo(f.item))), 'inform')
        end
    end
    return 'closed'
end

-- replies: state table = refresh the menu, false = the still is gone (close the menu), nil = nothing to update
RSGCore.Functions.CreateCallback('rsg-moonshine:server:action', function(src, cb, id, action, data)
    local Player = RSGCore.Functions.GetPlayer(src)
    local s = Stills[id]
    if not Player or not s or type(action) ~= 'string' or not Actions[action] then return cb(nil) end
    if throttled('action', src, 300) or isIncapacitated(Player) then return cb(nil) end
    if not isOwner(Player, s) then
        notify(src, locale('sv_not_owner'), 'error')
        return cb(nil)
    end
    if not isNear(src, s.coords) then
        notify(src, locale('sv_too_far'), 'error')
        return cb(nil)
    end
    returnStrayItems(src, s)
    processStill(s, os.time())
    if Actions[action](src, Player, s, type(data) == 'table' and data or {}) == 'closed' then return cb(false) end
    return cb(buildState(src, s))
end)

---------------------------------
-- place
---------------------------------
local pending = {} -- [citizenid] = coords while a placement DB insert is in flight

local function tooClose(coords)
    for _, s in pairs(Stills) do
        if #(coords - s.coords) < Config.MinStillDist then return true end
    end
    for _, c in pairs(pending) do
        if #(coords - c) < Config.MinStillDist then return true end
    end
    return false
end

RegisterNetEvent('rsg-moonshine:server:placeStill', function(coords, heading)
    local src = source
    local Player = RSGCore.Functions.GetPlayer(src)
    if not ready or not Player or isIncapacitated(Player) or throttled('place', src, 1000) then return end
    if type(coords) ~= 'vector3' or type(heading) ~= 'number' or heading ~= heading or math.abs(heading) == math.huge then return end
    heading = heading % 360.0
    local cid = Player.PlayerData.citizenid
    if pending[cid] then return end

    -- also rejects non-finite coords
    if not exports['rsg-gizmo']:IsPlacementValid(src, coords, Config.PlaceDist) then return notify(src, locale('sv_too_far'), 'error') end
    if countOwned(cid) >= Config.MaxStills then return notify(src, locale('sv_max'), 'error') end
    if tooClose(coords) then return notify(src, locale('sv_too_close'), 'error') end
    if not exports['rsg-inventory']:RemoveItem(src, Config.StillItem, 1, nil, 'moonshine-place') then return notify(src, locale('sv_missing'), 'error') end

    pending[cid] = coords
    local ok, id = pcall(MySQL.insert.await, 'INSERT INTO rsg_moonshine_stills (citizenid, x, y, z, heading, hopper, fuel_mix, output) VALUES (?, ?, ?, ?, ?, ?, ?, 0)',
        { cid, coords.x, coords.y, coords.z, heading, '{}', '{}' })
    pending[cid] = nil
    if not ok or not id then
        exports['rsg-inventory']:AddItem(src, Config.StillItem, 1, nil, nil, 'moonshine-place-failed')
        return
    end
    Stills[id] = { id = id, citizenid = cid, coords = coords, heading = heading, hopper = {}, fuel_mix = {}, output = 0, fuel = 0, last_tick = os.time() }
    syncStillNear(Stills[id])
    notify(src, locale('sv_placed'), 'success')
end)
