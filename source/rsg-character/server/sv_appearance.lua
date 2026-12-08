RSGCore = exports['rsg-core']:GetCoreObject()

-- Server-side session state. The client can never open these on its own:
-- a creator session only exists after the server itself sent OpenCreator.
CreatorSessions = {}   -- [src] = { cid = number|nil, isNew = bool, created = bool }
local assignedBuckets = {} -- [src] = bucket this resource put the player in
local previousBuckets = {} -- [src] = bucket the player was in before this resource moved them

local MAX_JSON_SIZE = 32768

---------------------------------------------------------------------------
-- Routing buckets
---------------------------------------------------------------------------
function RSG.SetPrivateBucket(src)
    -- already in one of our private buckets: keep it (no bucket churn, and the stored previous bucket stays correct)
    if assignedBuckets[src] and GetPlayerRoutingBucket(src) == assignedBuckets[src] then return end
    local bucket = math.random(10000, 0xfffff)
    previousBuckets[src] = GetPlayerRoutingBucket(src)
    SetRoutingBucketPopulationEnabled(bucket, false)
    SetPlayerRoutingBucket(src, bucket)
    assignedBuckets[src] = bucket
end

function RSG.ResetBucket(src)
    -- only ever undo a bucket this resource assigned, so players can't use
    -- this resource to escape instances created by other resources (jail etc.)
    if not assignedBuckets[src] then return end
    if GetPlayerRoutingBucket(src) == assignedBuckets[src] then
        -- put them back where they were, not blindly in bucket 0 (e.g. a house or jail instance)
        SetPlayerRoutingBucket(src, previousBuckets[src] or 0)
    end
    assignedBuckets[src] = nil
    previousBuckets[src] = nil
end

local function IsNearClothingStore(src, maxDist)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return false end
    local coords = GetEntityCoords(ped)
    for _, zone in ipairs(RSG.Zones1) do
        if #(coords - zone.fittingcoords.xyz) <= maxDist or #(coords - zone.promtcoords) <= maxDist then
            return true
        end
    end
    return false
end
RSG.IsNearClothingStore = IsNearClothingStore

function RSG.NotifyLoginFailed(src)
    TriggerClientEvent('RSGCore:Client:Notify', src, {
        title = locale('charselect.login_failed.title'),
        description = locale('charselect.login_failed.description'),
        type = 'error',
        duration = 5000,
    })
end

-- Only used by the clothing store now: random = enter fitting room, otherwise leave it.
RegisterNetEvent('rsg-character:server:SetPlayerBucket', function(_, random)
    local src = source
    if random then
        if not RSGCore.Functions.GetPlayer(src) then return end
        if not IsNearClothingStore(src, 10.0) then return end
        RSG.SetPrivateBucket(src)
    elseif not CreatorSessions[src] then
        RSG.ResetBucket(src)
    end
end)

AddEventHandler('playerDropped', function()
    CreatorSessions[source] = nil
    assignedBuckets[source] = nil
    previousBuckets[source] = nil
end)

---------------------------------------------------------------------------
-- Spawn select: the server decides where the player may spawn
---------------------------------------------------------------------------
local spawnOffers = {} -- [src] = { pos = vector4|table|nil } while a spawn menu is open

function RSG.OfferSpawn(src, lastPos, isNewCharacter)
    spawnOffers[src] = { pos = lastPos }
    TriggerClientEvent('rsg-character:client:OpenSpawnSelect', src, lastPos, isNewCharacter)
end

-- 'last' or 'preset_<n>' -> coordinates, only while an offer is open (one answer per offer)
RSGCore.Functions.CreateCallback('rsg-character:server:chooseSpawn', function(src, cb, value)
    local offer = spawnOffers[src]
    if not offer or type(value) ~= 'string' then return cb(nil) end

    if value == 'last' then
        local pos = offer.pos
        if not pos or not RSG.SpawnMenuWithLastLocation then return cb(nil) end
        spawnOffers[src] = nil
        return cb({ x = pos.x, y = pos.y, z = pos.z, w = pos.w or 0.0, fromMenu = false })
    end

    local idx = tonumber(value:match('^preset_(%d+)$'))
    local loc = idx and RSG.SpawnLocations and RSG.SpawnLocations[idx]
    if not loc then return cb(nil) end
    spawnOffers[src] = nil
    cb({ x = loc.coords.x, y = loc.coords.y, z = loc.coords.z, w = loc.coords.w, fromMenu = true })
end)

AddEventHandler('playerDropped', function()
    spawnOffers[source] = nil
end)

---------------------------------------------------------------------------
-- Creator sessions
---------------------------------------------------------------------------
-- data = nil reopens the creator for an existing character with no saved skin (e.g. after /resetskin);
-- sex (1 male, 2 female) then locks the creator to the gender on record instead of offering both
function RSG.OpenCreatorFor(src, data, sex)
    CreatorSessions[src] = { cid = data and data.cid, isNew = data ~= nil, created = false }
    RSG.SetPrivateBucket(src)
    TriggerClientEvent('rsg-character:client:OpenCreator', src, data, data == nil, sex)
end

local function ValidateSkin(skin)
    if type(skin) ~= 'table' then return false end
    local count = 0
    for k, v in pairs(skin) do
        count = count + 1
        if count > 150 or type(k) ~= 'string' or #k > 32 then return false end
        local t = type(v)
        if t == 'table' then
            for k2, v2 in pairs(v) do
                if type(k2) ~= 'string' or type(v2) ~= 'number' then return false end
            end
        elseif t ~= 'number' then
            return false
        end
    end
    return true
end

RegisterNetEvent('rsg-character:server:SaveSkin', function(skin, clothes)
    local src = source
    local session = CreatorSessions[src]
    if not session or session.saving then return end -- only valid once, at the end of a server-opened creator
    if session.isNew and not session.created then return end

    local Player = RSGCore.Functions.GetPlayer(src)
    if not Player then return end
    if not ValidateSkin(skin) or type(clothes) ~= 'table' then
        RSG.NotifyLoginFailed(src)
        return
    end

    local gender = tonumber(Player.PlayerData.charinfo and Player.PlayerData.charinfo.gender) or 0
    skin.sex = gender == 1 and 2 or 1 -- trust the character record, not the client
    if not ValidateClothesData(clothes, gender == 0) then
        RSG.NotifyLoginFailed(src)
        return
    end

    local encodedSkin, encodedClothes = json.encode(skin), json.encode(clothes)
    if #encodedSkin > MAX_JSON_SIZE or #encodedClothes > MAX_JSON_SIZE then
        RSG.NotifyLoginFailed(src)
        return
    end

    session.saving = true -- set before the first await: blocks a duplicate save / duplicate Default outfit
    local citizenid = Player.PlayerData.citizenid
    local affected = MySQL.update.await('UPDATE playerskins SET skin = ?, clothes = ? WHERE citizenid = ?', { encodedSkin, encodedClothes, citizenid })
    if not affected or affected == 0 then
        -- ON DUPLICATE KEY UPDATE: two near-simultaneous saves can never leave two rows (needs the unique key from sv_database.lua)
        MySQL.insert.await('INSERT INTO playerskins (citizenid, skin, clothes) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE skin = VALUES(skin), clothes = VALUES(clothes)', { citizenid, encodedSkin, encodedClothes })
    end

    -- first-time creation, or recreation after /resetskin (which deletes it): store the chosen clothes
    -- as the protected "Default" wardrobe outfit
    local hasDefault = MySQL.scalar.await('SELECT 1 FROM playeroutfit WHERE citizenid = ? AND is_default = 1 LIMIT 1', { citizenid })
    if not hasDefault then
        MySQL.insert.await('INSERT INTO playeroutfit (citizenid, name, clothes, is_default) VALUES (?, ?, ?, 1)', { citizenid, locale('default_outfit_name'), encodedClothes })
    end

    local isNew = session.isNew
    CreatorSessions[src] = nil
    RSG.ResetBucket(src)
    TriggerEvent('rsg-character:server:appearanceSaved', src, citizenid, isNew)
    RSG.OfferSpawn(src, nil, isNew)

    local identityFields = RSG.WebhookIdentityFields(src)
    RSG.SendWebhook('appearance_saved', {
        title = locale('webhooks.appearance_saved.title_initial'),
        description = locale('webhooks.appearance_saved.description', citizenid),
        fields = {
            { name = locale('webhooks.appearance_saved.field_citizenid'), value = citizenid, inline = true },
            identityFields[1],
            identityFields[2],
        },
    })
end)

local function SafeDecode(value, fallback)
    if type(value) ~= 'string' or value == '' then return fallback end
    local ok, decoded = pcall(json.decode, value)
    if ok and type(decoded) == 'table' then return decoded end
    return fallback
end

local function GetSkinRow(citizenid)
    return MySQL.single.await('SELECT skin, clothes FROM playerskins WHERE citizenid = ? ORDER BY id DESC LIMIT 1', { citizenid })
end

-- Returns true when a skin was found and applied, false when the creator was opened instead.
function RSG.LoadSkinForSource(src)
    local Player = RSGCore.Functions.GetPlayer(src)
    if not Player then return false end
    local row = GetSkinRow(Player.PlayerData.citizenid)
    local skin = row and SafeDecode(row.skin)
    if skin then
        -- legacy rows (rsg-appearance) can have NULL/empty clothes: fall back to an empty table
        TriggerClientEvent('rsg-character:client:ApplySkin', src, skin, SafeDecode(row.clothes, {}))
        return true
    end
    local gender = tonumber(Player.PlayerData.charinfo and Player.PlayerData.charinfo.gender) or 0
    RSG.OpenCreatorFor(src, nil, gender == 1 and 2 or 1)
    return false
end

local function GetAppearance(src)
    local Player = RSGCore.Functions.GetPlayer(src)
    if not Player then return nil end
    local row = GetSkinRow(Player.PlayerData.citizenid)
    local skin = row and SafeDecode(row.skin)
    if not skin then return nil end
    return { skin = skin, clothes = SafeDecode(row.clothes, {}) }
end

RSGCore.Functions.CreateCallback('rsg-character:server:getAppearance', function(src, cb)
    cb(GetAppearance(src))
end)

-- legacy name kept for external resources that still call it
RSGCore.Functions.CreateCallback('rsg-multicharacter:server:getAppearance', function(src, cb)
    cb(GetAppearance(src) or { skin = {}, clothes = {} })
end)

---------------------------------------------------------------------------
-- New character
---------------------------------------------------------------------------
local validNationality
local function IsValidNationality(value)
    if not validNationality then
        validNationality = {}
        -- The client builds the dropdown in its own locale language, which can
        -- differ from the server's language. Accept the translation from every locale
        -- file so players on any language can create a character.
        local resource = GetCurrentResourceName()
        local langs = { 'en', 'de', 'el', 'es', 'fr', 'ja', 'nl', 'pl', 'pt-br', 'ro', 'ru' }
        for _, lang in ipairs(langs) do
            local raw = LoadResourceFile(resource, ('locales/%s.json'):format(lang))
            local ok, data = pcall(json.decode, raw or '')
            local list = ok and type(data) == 'table' and data.nationalities
            if type(list) == 'table' then
                for _, key in ipairs(RSG.Nationalities) do
                    if type(list[key]) == 'string' then
                        validNationality[list[key]] = true
                    end
                end
            end
        end
        -- Always include the server's own locale as a fallback
        for _, key in ipairs(RSG.Nationalities) do
            validNationality[locale('nationalities.' .. key)] = true
        end
    end
    return validNationality[value] == true
end

-- name rules live in shared/functions.lua (RSG.IsValidName / RSG.IsReservedName)
local IsValidName = RSG.IsValidName

-- one row per character in rsg_character_names (indexed), so the uniqueness check never scans `players`
local function NamesTableOk()
    return RSG.NamesTableReady ~= false
end

function RSG.NameExists(firstname, lastname, excludeCitizenid)
    if not RSG.UniqueNames then return false end
    if NamesTableOk() then
        local ok, found = pcall(MySQL.scalar.await,
            'SELECT 1 FROM rsg_character_names WHERE firstname = ? AND lastname = ? AND citizenid <> ? LIMIT 1',
            { firstname, lastname, excludeCitizenid or '' })
        if ok then return found ~= nil end
        RSG.NamesTableReady = false -- table missing (manual install without install.sql): fall back below
    end
    return MySQL.scalar.await([[
        SELECT 1 FROM players
        WHERE JSON_UNQUOTE(JSON_EXTRACT(charinfo, '$.firstname')) = ?
          AND JSON_UNQUOTE(JSON_EXTRACT(charinfo, '$.lastname')) = ?
          AND citizenid <> ?
        LIMIT 1
    ]], { firstname, lastname, excludeCitizenid or '' }) ~= nil
end

function RSG.SetCharacterName(citizenid, firstname, lastname)
    if not NamesTableOk() or type(citizenid) ~= 'string' then return end
    pcall(MySQL.query.await,
        'INSERT INTO rsg_character_names (citizenid, firstname, lastname) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE firstname = VALUES(firstname), lastname = VALUES(lastname)',
        { citizenid, firstname, lastname })
end

function RSG.RemoveCharacterName(citizenid)
    if not NamesTableOk() or type(citizenid) ~= 'string' then return end
    pcall(MySQL.query.await, 'DELETE FROM rsg_character_names WHERE citizenid = ?', { citizenid })
end

-- the creator asks before the player spends time on the appearance steps
RSGCore.Functions.CreateCallback('rsg-character:server:isNameAvailable', function(src, cb, firstname, lastname)
    local session = CreatorSessions[src]
    if not session or not session.isNew or not IsValidName(firstname) or not IsValidName(lastname) then return cb(false) end
    if RSG.IsReservedName(firstname, lastname) then return cb(false) end
    cb(not RSG.NameExists(firstname, lastname))
end)

RegisterNetEvent('rsg-multicharacter:server:createCharacter', function(newData)
    local src = source
    local session = CreatorSessions[src]
    if not session or not session.isNew or session.created or session.busy then return end
    if RSGCore.Functions.GetPlayer(src) then return end -- already logged in
    if type(newData) ~= 'table' then return end

    local cid = tonumber(newData.cid)
    if not cid or cid ~= session.cid then return end

    if not IsValidName(newData.firstname) or not IsValidName(newData.lastname)
        or RSG.IsReservedName(newData.firstname, newData.lastname)
        or not IsValidNationality(newData.nationality) or not RSG.IsValidBirthdate(newData.birthdate) then
        -- never fail silently: the client has already closed the creator
        CreatorSessions[src] = nil
        TriggerClientEvent('RSGCore:Client:Notify', src, { title = locale('missing_character_info.title'), description = locale('missing_character_info.description'), type = 'error', duration = 7000 })
        TriggerClientEvent('rsg-character:client:OpenCharSelect', src)
        return
    end

    session.busy = true -- set before the first await: a second event must not create a second character

    local license = RSGCore.Functions.GetIdentifier(src, 'license')
    if not license then
        CreatorSessions[src] = nil
        RSG.NotifyLoginFailed(src)
        TriggerClientEvent('rsg-character:client:OpenCharSelect', src)
        return
    end

    if MySQL.scalar.await('SELECT citizenid FROM players WHERE license = ? AND cid = ?', { license, cid }) then
        CreatorSessions[src] = nil
        TriggerClientEvent('RSGCore:Client:Notify', src, { title = locale('charselect.slot_taken.title'), description = locale('charselect.slot_taken.desc'), type = 'error', duration = 5000 })
        TriggerClientEvent('rsg-character:client:OpenCharSelect', src)
        return
    end

    if RSG.NameExists(newData.firstname, newData.lastname) then
        CreatorSessions[src] = nil
        TriggerClientEvent('RSGCore:Client:Notify', src, { title = locale('name_taken.title'), description = locale('name_taken.description'), type = 'error', duration = 7000 })
        TriggerClientEvent('rsg-character:client:OpenCharSelect', src)
        return
    end

    local gender = tonumber(newData.gender) == 1 and 1 or 0
    session.created = true

    RSGCore.Player.Login(src, nil, {
        cid = cid,
        charinfo = {
            firstname = newData.firstname,
            lastname = newData.lastname,
            nationality = newData.nationality,
            birthdate = newData.birthdate,
            gender = gender,
        }
    })

    local Player = RSGCore.Functions.GetPlayer(src)
    if not Player then
        CreatorSessions[src] = nil
        RSG.NotifyLoginFailed(src)
        TriggerClientEvent('rsg-character:client:OpenCharSelect', src)
        return
    end

    RSG.SetCharacterName(Player.PlayerData.citizenid, newData.firstname, newData.lastname)

    for _, entry in ipairs(RSG.StarterItems or {}) do
        local itemName, amount = entry.item, tonumber(entry.amount) or 1
        if itemName and amount > 0 and RSGCore.Shared.Items[itemName] then
            exports['rsg-inventory']:AddItem(src, itemName, amount, nil, nil, 'rsg-character:starter-items')
            TriggerClientEvent('rsg-inventory:client:ItemBox', src, RSGCore.Shared.Items[itemName], 'add', amount)
        end
    end

    TriggerEvent('rsg-character:server:characterCreated', src, Player.PlayerData.citizenid, cid)

    local identityFields = RSG.WebhookIdentityFields(src)
    RSG.SendWebhook('character_created', {
        title = locale('webhooks.character_created.title'),
        description = locale('webhooks.character_created.description', newData.firstname, newData.lastname, cid),
        fields = {
            { name = locale('webhooks.character_created.field_citizenid'), value = Player.PlayerData.citizenid, inline = true },
            { name = locale('webhooks.character_created.field_gender'), value = gender == 0 and locale('webhooks.character_created.male') or locale('webhooks.character_created.female'), inline = true },
            { name = locale('webhooks.character_created.field_nationality'), value = newData.nationality, inline = true },
            { name = locale('webhooks.character_created.field_birthdate'), value = newData.birthdate, inline = true },
            identityFields[1],
            identityFields[2],
        },
    })
end)
