local RSGCore = exports['rsg-core']:GetCoreObject()

local cooldowns = {}

local function notify(src, key, ntype)
    TriggerClientEvent('RSGCore:Client:Notify', src, {
        title = locale('wardrobe_title'),
        description = locale(key),
        type = ntype or 'error',
        duration = 4000,
    })
end

local function hasAcePerms(src)
    if not Config.RequiredPermission or Config.RequiredPermission == '' then return true end
    return IsPlayerAceAllowed(src, 'command.' .. Config.RequiredPermission)
end

-- Shared checks for every command: permission, jail and spam cooldown
local function canUse(src, checkJail)
    if not hasAcePerms(src) then
        notify(src, 'no_permission')
        return nil
    end
    local Player = RSGCore.Functions.GetPlayer(src)
    if not Player then return nil end
    if checkJail and (tonumber(Player.PlayerData.metadata['injail']) or 0) > 0 then
        notify(src, 'jailed')
        return nil
    end
    local now = GetGameTimer()
    if cooldowns[src] and now - cooldowns[src] < Config.CommandCooldown then return nil end
    cooldowns[src] = now
    return Player
end

local function getSavedClothes(citizenid)
    local clothes = MySQL.scalar.await('SELECT clothes FROM playerskins WHERE citizenid = ?', { citizenid })
    clothes = clothes and json.decode(clothes)
    if type(clothes) == 'table' and next(clothes) then return clothes end
    return nil
end

local function dressPlayer(src, Player)
    local clothes = getSavedClothes(Player.PlayerData.citizenid)
    if not clothes then
        notify(src, 'no_outfit', 'inform')
        return
    end
    TriggerClientEvent('rsg-wardrobe:client:dress', src, clothes)
end

RSGCore.Functions.CreateCallback('rsg-wardrobe:server:getPlayerSkin', function(source, cb)
    local Player = RSGCore.Functions.GetPlayer(source)
    if not Player then return cb(nil) end
    cb(MySQL.scalar.await('SELECT skin FROM playerskins WHERE citizenid = ?', { Player.PlayerData.citizenid }))
end)

----------------------------------------------------------------
-- Commands
----------------------------------------------------------------
local toggleCommands = {
    { cmd = 'hat',             name = 'hat',                 desc = 'sv_text_02' },
    { cmd = 'shirt',           name = 'shirt',               desc = 'sv_text_03' },
    { cmd = 'pants',           name = 'pants',               desc = 'sv_text_04' },
    { cmd = 'boots',           name = 'boots',               desc = 'sv_text_05' },
    { cmd = 'coat',            name = 'coats',               desc = 'sv_text_06' },
    { cmd = 'closedcoat',      name = 'closedcoats',         desc = 'sv_text_07' },
    { cmd = 'gloves',          name = 'glove',               desc = 'sv_text_08' },
    { cmd = 'poncho',          name = 'ponchos',             desc = 'sv_text_09' },
    { cmd = 'vest',            name = 'vest',                desc = 'sv_text_10' },
    { cmd = 'sleeve',          name = 'sleeve',              desc = 'sv_text_11' },
    { cmd = 'eyewear',         name = 'eyewear',             desc = 'sv_text_12' },
    { cmd = 'belt',            name = 'belts',               desc = 'sv_text_13' },
    { cmd = 'cloak',           name = 'cloaks',              desc = 'sv_text_14' },
    { cmd = 'chaps',           name = 'chaps',               desc = 'sv_text_15' },
    { cmd = 'mask',            name = 'masks',               desc = 'sv_text_16' },
    { cmd = 'neckwear',        name = 'neckwear',            desc = 'sv_text_17' },
    { cmd = 'accessories',     name = 'accessories',         desc = 'sv_text_18' },
    { cmd = 'gauntlets',       name = 'gauntlets',           desc = 'sv_text_19' },
    { cmd = 'neckties',        name = 'neckties',            desc = 'sv_text_20' },
    { cmd = 'loadouts',        name = 'loadouts',            desc = 'sv_text_21' },
    { cmd = 'suspenders',      name = 'suspenders',          desc = 'sv_text_22' },
    { cmd = 'satchels',        name = 'satchels',            desc = 'sv_text_23' },
    { cmd = 'gunbelt',         name = 'gunbelts',            desc = 'sv_text_24' },
    { cmd = 'buckle',          name = 'buckles',             desc = 'sv_text_25' },
    { cmd = 'skirt',           name = 'skirts',              desc = 'sv_text_26' },
    { cmd = 'armor',           name = 'armor',               desc = 'sv_text_27' },
    { cmd = 'hairaccessories', name = 'hair_accessories',    desc = 'sv_text_28' },
    { cmd = 'leftring',        name = 'jewelry_rings_left',  desc = 'sv_text_29' },
    { cmd = 'rightring',       name = 'jewelry_rings_right', desc = 'sv_text_30' },
    { cmd = 'leftholster',     name = 'holster_left',        desc = 'sv_text_31' },
    { cmd = 'rightholster',    name = 'holster_right',       desc = 'sv_text_36' },
    { cmd = 'collar1',         name = 'collar1',             desc = 'sv_text_32' },
    { cmd = 'collar2',         name = 'collar2',             desc = 'sv_text_33' },
}

for _, c in ipairs(toggleCommands) do
    RSGCore.Commands.Add(c.cmd, locale(c.desc), {}, false, function(source)
        if not canUse(source, false) then return end
        TriggerClientEvent('rsg-wardrobe:client:OnOffClothing', source, c.name)
    end)
end

RSGCore.Commands.Add('undress', locale('sv_text_35'), {}, false, function(source)
    if not canUse(source, true) then return end
    TriggerClientEvent('rsg-wardrobe:client:removeAllClothing', source)
end)

RSGCore.Commands.Add('dress', locale('sv_text_34'), {}, false, function(source)
    local Player = canUse(source, true)
    if not Player then return end
    dressPlayer(source, Player)
end)

AddEventHandler('playerDropped', function()
    cooldowns[source] = nil
end)

----------------------------------------------------------------
-- Wardrobe menu
----------------------------------------------------------------
local validSlots = {}
for _, c in ipairs(toggleCommands) do validSlots[c.name] = true end

RSGCore.Commands.Add(Config.Menu.Command, locale('cmd_wardrobe'), {}, false, function(source)
    if not hasAcePerms(source) then return notify(source, 'no_permission') end
    TriggerClientEvent('rsg-wardrobe:client:openFromCommand', source)
end)

RegisterNetEvent('rsg-wardrobe:server:toggle', function(name)
    local src = source
    if type(name) ~= 'string' or not validSlots[name] then return end
    if not canUse(src, false) then return end
    TriggerClientEvent('rsg-wardrobe:client:OnOffClothing', src, name)
end)

RegisterNetEvent('rsg-wardrobe:server:undress', function()
    local src = source
    if not canUse(src, true) then return end
    TriggerClientEvent('rsg-wardrobe:client:removeAllClothing', src)
end)

RegisterNetEvent('rsg-wardrobe:server:dress', function()
    local src = source
    local Player = canUse(src, true)
    if Player then dressPlayer(src, Player) end
end)

----------------------------------------------------------------
-- Outfits: uses rsg-character's playeroutfit table (id, citizenid, name, clothes, is_default)
-- Only outfits the player already owns/wears can be saved, so nothing here can create free clothing.
----------------------------------------------------------------
local function outfitPlayer(src, checkJail)
    if not Config.Outfits.Enabled or not hasAcePerms(src) then return nil end
    return canUse(src, checkJail)
end

local function cleanName(name)
    if type(name) ~= 'string' then return '' end
    name = (name:gsub('[%c<>]', ''):gsub('^%s+', ''):gsub('%s+$', ''))
    local length = utf8.len(name)
    if not length then return '' end -- not valid UTF-8
    if length > 40 then name = name:sub(1, utf8.offset(name, 41) - 1) end
    return name
end

RSGCore.Functions.CreateCallback('rsg-wardrobe:server:getOutfits', function(source, cb)
    local Player = RSGCore.Functions.GetPlayer(source)
    if not Player or not Config.Outfits.Enabled then return cb({}) end
    local rows = MySQL.query.await('SELECT id, name, is_default FROM playeroutfit WHERE citizenid = ? ORDER BY is_default DESC, id', { Player.PlayerData.citizenid }) or {}
    for i = 1, #rows do rows[i].is_default = rows[i].is_default == 1 or rows[i].is_default == true end
    cb(rows)
end)

RSGCore.Functions.CreateCallback('rsg-wardrobe:server:saveOutfit', function(source, cb, name)
    local Player = outfitPlayer(source, true)
    if not Player then return cb(false) end
    local citizenid = Player.PlayerData.citizenid
    local count = MySQL.scalar.await('SELECT COUNT(*) FROM playeroutfit WHERE citizenid = ? AND is_default = 0', { citizenid }) or 0
    if count >= Config.Outfits.MaxOutfits then
        notify(source, 'outfit_limit')
        return cb(false)
    end
    -- copy what the player currently owns/wears (never clothing sent by the client)
    local clothes = MySQL.scalar.await('SELECT clothes FROM playerskins WHERE citizenid = ?', { citizenid })
    if not clothes or clothes == '' or clothes == '[]' or clothes == '{}' then
        notify(source, 'no_outfit')
        return cb(false)
    end
    name = cleanName(name)
    if name == '' then name = locale('outfit_auto_name', count + 1) end
    MySQL.insert.await('INSERT INTO playeroutfit (citizenid, name, clothes, is_default) VALUES (?, ?, ?, 0)', { citizenid, name, clothes })
    notify(source, 'outfit_saved', 'success')
    cb(true)
end)

RSGCore.Functions.CreateCallback('rsg-wardrobe:server:deleteOutfit', function(source, cb, id)
    id = tonumber(id)
    local Player = id and outfitPlayer(source, false)
    if not Player then return cb(false) end
    local affected = MySQL.update.await('DELETE FROM playeroutfit WHERE id = ? AND citizenid = ? AND is_default = 0', { id, Player.PlayerData.citizenid })
    if affected and affected > 0 then notify(source, 'outfit_deleted', 'success') end
    cb(affected and affected > 0)
end)

----------------------------------------------------------------
-- Outfit items: a saved outfit is MOVED from playeroutfit into a unique inventory item and back.
-- Clothing data lives in the item's server-side info; the client only ever sends ids / slots.
----------------------------------------------------------------
local itemLocks = {}
local useCooldowns = {}

local function itemsEnabled()
    return Config.OutfitItem.Enabled and RSGCore.Shared.Items[Config.OutfitItem.Item] ~= nil
end

-- one pack / return / wear at a time per character, so nothing can be moved twice
local function withLock(citizenid, fn)
    if itemLocks[citizenid] then return false end
    itemLocks[citizenid] = true
    local ok, result = pcall(fn)
    itemLocks[citizenid] = nil
    if not ok then
        print(('^1[rsg-wardrobe] outfit item error: %s^7'):format(tostring(result)))
        return false
    end
    return result
end

local function bodyType(Player)
    return tonumber(Player.PlayerData.charinfo and Player.PlayerData.charinfo.gender) or 0
end

local function decodeClothes(value)
    if type(value) ~= 'string' or value == '' then return nil end
    local ok, decoded = pcall(json.decode, value)
    if ok and type(decoded) == 'table' and next(decoded) then return decoded end
    return nil
end

-- Checks an outfit item for this player. Returns bundle, clothes or nil (and notifies why).
local function readBundle(src, Player, item)
    local bundle = item and item.info and item.info.bundle
    local clothes = type(bundle) == 'table' and decodeClothes(bundle.clothes)
    if not clothes then
        notify(src, 'outfit_invalid')
        return nil
    end
    if Config.OutfitItem.OwnerOnly and bundle.owner ~= Player.PlayerData.citizenid then
        notify(src, 'outfit_not_yours')
        return nil
    end
    if bundle.body ~= bodyType(Player) then
        notify(src, 'outfit_wrong_body')
        return nil
    end
    return bundle, clothes
end

-- save straight away so a crash can't lose (or double) a moved outfit
local function savePlayer(src)
    local Player = RSGCore.Functions.GetPlayer(src)
    if Player then Player.Functions.Save() end
end

local function insertOutfit(citizenid, name, clothes)
    local ok, id = pcall(function()
        return MySQL.insert.await('INSERT INTO playeroutfit (citizenid, name, clothes, is_default) VALUES (?, ?, ?, 0)', { citizenid, name, clothes })
    end)
    return ok and id or nil
end

-- same clothing, regardless of JSON key order
local function sameValue(a, b)
    if type(a) ~= 'table' or type(b) ~= 'table' then return a == b end
    for k, v in pairs(a) do
        if not sameValue(v, b[k]) then return false end
    end
    for k in pairs(b) do
        if a[k] == nil then return false end
    end
    return true
end

local function currentClothes(citizenid)
    local raw = MySQL.scalar.await('SELECT clothes FROM playerskins WHERE citizenid = ?', { citizenid })
    local decoded = decodeClothes(raw)
    if decoded then return raw, decoded end
    return nil
end

local function setCurrentClothes(citizenid, clothes)
    MySQL.update.await('UPDATE playerskins SET clothes = ? WHERE citizenid = ?', { clothes, citizenid })
end

-- wardrobe row holding these clothes (a normal outfit is preferred over the Default one)
local function findSavedOutfit(citizenid, decoded)
    local rows = MySQL.query.await('SELECT id, name, clothes, is_default FROM playeroutfit WHERE citizenid = ? ORDER BY is_default, id', { citizenid }) or {}
    for i = 1, #rows do
        if sameValue(decodeClothes(rows[i].clothes), decoded) then
            rows[i].is_default = rows[i].is_default == 1 or rows[i].is_default == true
            return rows[i]
        end
    end
    return nil
end

local function isCarried(Player, decoded)
    for _, item in pairs(Player.PlayerData.items or {}) do
        local bundle = item.name == Config.OutfitItem.Item and item.info and item.info.bundle
        if bundle and (not Config.OutfitItem.OwnerOnly or bundle.owner == Player.PlayerData.citizenid)
            and sameValue(decodeClothes(bundle.clothes), decoded) then
            return true
        end
    end
    return false
end

-- Remember the name of the worn outfit (saved with the character in metadata), so it survives
-- being moved out of the wardrobe. The clothes are kept too, so a stale name is never reused.
local function rememberWorn(src, name, clothes)
    local Player = RSGCore.Functions.GetPlayer(src)
    if Player then Player.Functions.SetMetaData('wardrobeworn', { name = name, clothes = clothes }) end
end

-- Name for what is currently worn: saved outfit, then the remembered name, then a fallback
local function wornName(src, decoded, saved)
    if saved then return saved.name end
    local Player = RSGCore.Functions.GetPlayer(src)
    local worn = Player and Player.PlayerData.metadata.wardrobeworn
    if type(worn) == 'table' and sameValue(decodeClothes(worn.clothes), decoded) then
        local name = cleanName(worn.name)
        if name ~= '' then return name end
    end
    return locale('outfit_previous')
end

-- Before the wardrobe replaces what is worn: a look taken from an outfit item may not be stored anywhere
-- else, so save it. Returns false if it can't be saved (wardrobe full), and the change must not happen.
local function preserveCurrent(src, Player, newDecoded)
    local citizenid = Player.PlayerData.citizenid
    local raw, decoded = currentClothes(citizenid)
    if not raw or sameValue(decoded, newDecoded) or isCarried(Player, decoded) or findSavedOutfit(citizenid, decoded) then
        return true
    end
    local count = MySQL.scalar.await('SELECT COUNT(*) FROM playeroutfit WHERE citizenid = ? AND is_default = 0', { citizenid }) or 0
    if count >= Config.Outfits.MaxOutfits or not insertOutfit(citizenid, wornName(src, decoded), raw) then
        notify(src, 'outfit_keep_full')
        return false
    end
    return true
end

local function packOutfit(src, Player, id)
    local citizenid = Player.PlayerData.citizenid
    local itemName = Config.OutfitItem.Item
    local row = MySQL.single.await('SELECT name, clothes FROM playeroutfit WHERE id = ? AND citizenid = ? AND is_default = 0', { id, citizenid })
    if not row or not decodeClothes(row.clothes) then
        notify(src, 'outfit_invalid')
        return false
    end
    if not exports['rsg-inventory']:CanAddItem(src, itemName, 1) then
        notify(src, 'outfit_no_space')
        return false
    end
    -- remove from the wardrobe first; only whoever deletes the row gets the item
    local affected = MySQL.update.await('DELETE FROM playeroutfit WHERE id = ? AND citizenid = ? AND is_default = 0', { id, citizenid })
    if not affected or affected < 1 then return false end

    local info = {
        outfit = row.name, -- shown in the inventory tooltip
        bundle = {         -- nested tables are hidden from the tooltip
            uid = ('%d-%d'):format(os.time(), math.random(100000, 999999)),
            owner = citizenid,
            body = bodyType(Player),
            clothes = row.clothes,
        },
    }
    local ok, added = pcall(function()
        return exports['rsg-inventory']:AddItem(src, itemName, 1, info, nil, 'rsg-wardrobe:pack-outfit')
    end)
    if not ok or not added then
        insertOutfit(citizenid, row.name, row.clothes)
        notify(src, 'outfit_no_space')
        return false
    end
    local _, worn = currentClothes(citizenid)
    if worn and sameValue(worn, decodeClothes(row.clothes)) then rememberWorn(src, row.name, row.clothes) end
    savePlayer(src)
    notify(src, 'outfit_packed', 'success')
    return true
end

local function returnOutfit(src, Player, slot, uid)
    local citizenid = Player.PlayerData.citizenid
    local itemName = Config.OutfitItem.Item
    local function findItem()
        local item = exports['rsg-inventory']:GetItemBySlot(src, slot)
        if item and item.name == itemName and item.info and item.info.bundle and item.info.bundle.uid == uid then return item end
    end

    local item = findItem()
    if not item then
        notify(src, 'outfit_invalid')
        return false
    end
    if not readBundle(src, Player, item) then return false end
    local count = MySQL.scalar.await('SELECT COUNT(*) FROM playeroutfit WHERE citizenid = ? AND is_default = 0', { citizenid }) or 0
    -- if these are the Default outfit's clothes there is nothing to add back
    local saved = findSavedOutfit(citizenid, decodeClothes(item.info.bundle.clothes))
    local isDefault = saved and saved.is_default
    if not isDefault and count >= Config.Outfits.MaxOutfits then
        notify(src, 'outfit_limit')
        return false
    end

    -- the item may have moved while we were querying: check the slot again right before removing it
    item = findItem()
    if not item then return false end
    local info, clothes = item.info, item.info.bundle.clothes
    local name = cleanName(info.outfit)
    if name == '' then name = locale('outfit_auto_name', count + 1) end
    if not exports['rsg-inventory']:RemoveItem(src, itemName, 1, slot, 'rsg-wardrobe:return-outfit') then return false end

    if not isDefault and not insertOutfit(citizenid, name, clothes) then
        exports['rsg-inventory']:AddItem(src, itemName, 1, info, slot, 'rsg-wardrobe:return-failed')
        notify(src, 'outfit_failed')
        return false
    end
    savePlayer(src)
    notify(src, 'outfit_returned', 'success')
    return true
end

RSGCore.Functions.CreateCallback('rsg-wardrobe:server:packOutfit', function(source, cb, id)
    id = math.tointeger(tonumber(id))
    local Player = id and itemsEnabled() and outfitPlayer(source, true)
    if not Player then return cb(false) end
    cb(withLock(Player.PlayerData.citizenid, function() return packOutfit(source, Player, id) end))
end)

RSGCore.Functions.CreateCallback('rsg-wardrobe:server:returnOutfit', function(source, cb, slot, uid)
    slot = math.tointeger(tonumber(slot))
    local Player = slot and type(uid) == 'string' and itemsEnabled() and outfitPlayer(source, true)
    if not Player then return cb(false) end
    cb(withLock(Player.PlayerData.citizenid, function() return returnOutfit(source, Player, slot, uid) end))
end)

-- outfit items in the player's inventory (never sends the clothing data)
RSGCore.Functions.CreateCallback('rsg-wardrobe:server:getPackedOutfits', function(source, cb)
    local Player = RSGCore.Functions.GetPlayer(source)
    local list = {}
    if not Player or not itemsEnabled() or not hasAcePerms(source) then return cb(list) end
    for _, item in pairs(Player.PlayerData.items or {}) do
        local bundle = item.name == Config.OutfitItem.Item and item.info and item.info.bundle
        if bundle then
            list[#list + 1] = {
                slot = item.slot,
                uid = bundle.uid,
                name = item.info.outfit,
                mine = not Config.OutfitItem.OwnerOnly or bundle.owner == Player.PlayerData.citizenid,
            }
        end
    end
    table.sort(list, function(a, b) return a.slot < b.slot end)
    cb(list)
end)

RSGCore.Functions.CreateCallback('rsg-wardrobe:server:wearOutfit', function(source, cb, id)
    id = tonumber(id)
    local Player = id and outfitPlayer(source, true)
    if not Player then return cb(false) end
    local citizenid = Player.PlayerData.citizenid
    cb(withLock(citizenid, function()
        local row = MySQL.single.await('SELECT name, clothes FROM playeroutfit WHERE id = ? AND citizenid = ?', { id, citizenid })
        local clothes = row and row.clothes
        local decoded = decodeClothes(clothes)
        if not decoded then return false end
        if itemsEnabled() and not preserveCurrent(source, Player, decoded) then return false end
        setCurrentClothes(citizenid, clothes)
        rememberWorn(source, row.name, clothes)
        savePlayer(source)
        TriggerClientEvent('rsg-wardrobe:client:dress', source, decoded)
        return true
    end))
end)

RSGCore.Functions.CreateCallback('rsg-wardrobe:server:renameOutfit', function(source, cb, id, name)
    id = math.tointeger(tonumber(id))
    local Player = id and outfitPlayer(source, false)
    if not Player then return cb(false) end
    name = cleanName(name)
    if name == '' then
        notify(source, 'outfit_name_invalid')
        return cb(false)
    end
    local citizenid = Player.PlayerData.citizenid
    cb(withLock(citizenid, function()
        local row = MySQL.single.await('SELECT clothes FROM playeroutfit WHERE id = ? AND citizenid = ? AND is_default = 0', { id, citizenid })
        if not row then return false end
        MySQL.update.await('UPDATE playeroutfit SET name = ? WHERE id = ? AND citizenid = ? AND is_default = 0', { name, id, citizenid })
        -- if it is the outfit being worn, the remembered name follows
        local _, worn = currentClothes(citizenid)
        if worn and sameValue(worn, decodeClothes(row.clothes)) then
            rememberWorn(source, name, row.clothes)
            savePlayer(source)
        end
        notify(source, 'outfit_renamed', 'success')
        return true
    end))
end)

-- Using the item swaps outfits: you change into the one inside and what you were wearing goes into the item.
local function swapOutfit(src, Player, slot)
    local citizenid = Player.PlayerData.citizenid
    -- read the item from the server's inventory, not from what was passed in
    local item = exports['rsg-inventory']:GetItemBySlot(src, slot)
    if not item or item.name ~= Config.OutfitItem.Item then return false end
    local bundle, clothes = readBundle(src, Player, item)
    if not bundle then return false end
    local uid = bundle.uid

    local oldRaw, oldDecoded = currentClothes(citizenid)
    if oldRaw and sameValue(oldDecoded, clothes) then
        notify(src, 'outfit_already_worn', 'inform')
        return false
    end
    local saved = oldRaw and findSavedOutfit(citizenid, oldDecoded)

    -- the item may have moved while we were querying
    item = exports['rsg-inventory']:GetItemBySlot(src, slot)
    if not item or item.name ~= Config.OutfitItem.Item or not (item.info and item.info.bundle) or item.info.bundle.uid ~= uid then
        return false
    end
    local newClothes, newName = item.info.bundle.clothes, item.info.outfit
    local oldName = oldRaw and wornName(src, oldDecoded, saved) -- read before the remembered name changes

    if oldRaw then
        local info = {
            outfit = oldName,
            bundle = {
                uid = ('%d-%d'):format(os.time(), math.random(100000, 999999)),
                owner = citizenid,
                body = bodyType(Player),
                clothes = oldRaw,
            },
        }
        if not exports['rsg-inventory']:SetItemInfo(src, slot, info) then
            notify(src, 'outfit_invalid')
            return false
        end
    end
    -- with nothing to swap back (no current clothes) the item is left as it is
    setCurrentClothes(citizenid, newClothes)
    rememberWorn(src, newName, newClothes)
    -- the old outfit now lives in the item, so take it out of the wardrobe (never the Default outfit)
    if saved and not saved.is_default then
        MySQL.update.await('DELETE FROM playeroutfit WHERE id = ? AND citizenid = ? AND is_default = 0', { saved.id, citizenid })
    end
    savePlayer(src)
    TriggerClientEvent('rsg-wardrobe:client:dress', src, clothes)
    if oldRaw then notify(src, 'outfit_swapped', 'success') end
    return true
end

-- The item is not consumed.
if Config.OutfitItem.Enabled then
    RSGCore.Functions.CreateUseableItem(Config.OutfitItem.Item, function(source, used)
        local Player = RSGCore.Functions.GetPlayer(source)
        if not Player or not used or not used.slot then return end
        local meta = Player.PlayerData.metadata or {}
        if meta.isdead or meta.inlaststand or meta.ishandcuffed then return end

        local now = GetGameTimer()
        if useCooldowns[source] and now - useCooldowns[source] < Config.OutfitItem.UseCooldown then return end
        if not canUse(source, true) then return end -- ACE permission, jail, command cooldown

        withLock(Player.PlayerData.citizenid, function()
            useCooldowns[source] = now
            return swapOutfit(source, Player, used.slot)
        end)
    end)

    CreateThread(function()
        if not RSGCore.Shared.Items[Config.OutfitItem.Item] then
            print(('^1[rsg-wardrobe] item "%s" is missing from rsg-core/shared/items.lua; outfit items are disabled^7'):format(Config.OutfitItem.Item))
        end
    end)
end

AddEventHandler('playerDropped', function()
    useCooldowns[source] = nil
end)

----------------------------------------------------------------
-- Exports (server-side, trusted callers only)
----------------------------------------------------------------
exports('TogglePlayerClothing', function(source, name)
    if type(name) ~= 'string' then return end
    TriggerClientEvent('rsg-wardrobe:client:OnOffClothing', source, name)
end)

exports('RemovePlayerClothing', function(source)
    TriggerClientEvent('rsg-wardrobe:client:removeAllClothing', source)
end)

exports('DressPlayer', function(source)
    local Player = RSGCore.Functions.GetPlayer(source)
    if not Player then return end
    local clothes = getSavedClothes(Player.PlayerData.citizenid)
    if clothes then TriggerClientEvent('rsg-wardrobe:client:dress', source, clothes) end
end)
