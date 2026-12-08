RSGCore = exports['rsg-core']:GetCoreObject()
ComponentsMale = {}
ComponentsFemale = {}
ComponentsReady = false
LoadedComponents = {}
CreatorCache = {}

Firstname = nil
Lastname = nil
Nationality = nil
Selectedsex = nil
Birthdate = nil
Cid = nil

local Data = require 'data.features'
local Overlays = require 'data.overlays'
local clotheslist = require 'data.clothes_list'
local hairs_list = require 'data.hairs_list'


local MainMenus = {
    ["body"] = function()
        OpenBodyMenu()
    end,
    ["face"] = function()
        OpenFaceMenu()
    end,
    ["hair"] = function()
        OpenHairMenu()
    end,
    ["makeup"] = function()
        OpenMakeupMenu()
    end
}

local BodyFunctions = {
    ["head"] = function(target, data)
        LoadBoody(target, data)
    end,
    ["face_width"] = function(target, data)
        LoadFeatures(target, data)
    end,
    ["skin_tone"] = function(target, data)
        LoadBoody(target, data)
        LoadOverlays(target, data)
    end,
    ["body_size"] = function(target, data)
        LoadBodyFeature(target, data.body_size, Data.Appearance.body_size)
        LoadBoody(target, data)
    end,
    ["body_waist"] = function(target, data)
        LoadBodyFeature(target, data.body_waist, Data.Appearance.body_waist)
    end,
    ["chest_size"] = function(target, data)
        LoadBodyFeature(target, data.chest_size, Data.Appearance.chest_size)
    end,
    ["height"] = function(target, data)
        LoadHeight(target, data)
    end
}

local FaceFunctions = {
    ["eyes"] = function() OpenEyesMenu() end,
    ["eyelids"] = function() OpenEyelidsMenu() end,
    ["eyebrows"] = function() OpenEyebrowsMenu() end,
    ["nose"] = function() OpenNoseMenu() end,
    ["mouth"] = function() OpenMouthMenu() end,
    ["cheekbones"] = function() OpenCheekbonesMenu() end,
    ["jaw"] = function() OpenJawMenu() end,
    ["ears"] = function() OpenEarsMenu() end,
    ["chin"] = function() OpenChinMenu() end,
    ["defects"] = function() OpenDefectsMenu() end
}

local HairFunctions = {
    ["hair"] = function(target, data)
        LoadHair(target, data)
    end,
    ["beard"] = function(target, data)
        LoadBeard(target, data)
    end
}

CreateThread(function()
    for i, v in pairs(clotheslist) do
        if v.category_hashname == "BODIES_LOWER" or v.category_hashname == "BODIES_UPPER" or v.category_hashname ==
            "heads" or v.category_hashname == "hair" or v.category_hashname == "teeth" or v.category_hashname == "eyes" then
            if v.ped_type == "female" and v.is_multiplayer and v.hashname ~= "" then
                if ComponentsFemale[v.category_hashname] == nil then
                    ComponentsFemale[v.category_hashname] = {}
                end
                table.insert(ComponentsFemale[v.category_hashname], v.hash)
            elseif v.ped_type == "male" and v.is_multiplayer and v.hashname ~= "" then
                if ComponentsMale[v.category_hashname] == nil then
                    ComponentsMale[v.category_hashname] = {}
                end
                table.insert(ComponentsMale[v.category_hashname], v.hash)
            end
        end
        if v.category_hashname == "heads" and v.is_multiplayer and v.hashname ~= "" then
            if HeadHashTable == nil then
                HeadHashTable = {}
            end
            HeadHashTable[v.hashname] = v.hash
        end
    end
    if not IsImapActive(183712523) then
        RequestImap(183712523)
    end
    if not IsImapActive(-1699673416) then
        RequestImap(-1699673416)
    end
    if not IsImapActive(1679934574) then
        RequestImap(1679934574)
    end
    ComponentsReady = true
end)

local function ApplySkinInner()
    local data = RSGCore.Functions.AwaitCallback('rsg-character:server:getAppearance', 10000)
    if not data or not data.skin then return end

    local ped = PlayerPedId()
    local currentHealth = GetEntityHealth(ped)
    local dirtClothes = GetAttributeBaseRank(ped, 16)
    local dirtHat = GetAttributeBaseRank(ped, 17)
    local dirtSkin = GetAttributeBaseRank(ped, 22)
    local skin = data.skin

    LoadModel(ped, GetPedModel(tonumber(skin.sex)))
    ped = PlayerPedId()
    SetEntityAlpha(ped, 0)
    LoadedComponents = skin

    local ok, err = pcall(function()
        FixIssues(ped)
        LoadHeight(ped, skin)
        LoadBoody(ped, skin)
        LoadHead(ped, skin)
        LoadHair(ped, skin)
        LoadBeard(ped, skin)
        LoadEyes(ped, skin)
        LoadFeatures(ped, skin)
        LoadBodyFeature(ped, skin.body_size, Data.Appearance.body_size)
        LoadBodyFeature(ped, skin.body_waist, Data.Appearance.body_waist)
        LoadBodyFeature(ped, skin.chest_size, Data.Appearance.chest_size)
        LoadOverlays(ped, skin)
        SetEntityHealth(ped, currentHealth, 0)
        Citizen.InvokeNative(0x8899C244EBCF70DE, PlayerId(), 0.0) -- health recharge multiplier
        Citizen.InvokeNative(0xDE1B1907A83A1550, ped, 0)
    end)
    if not ok then
        print(('[rsg-character] ApplySkin appearance apply failed: %s'):format(tostring(err)))
        SetEntityAlpha(ped, 255)
        return
    end

    TriggerEvent('rsg-character:client:ApplyClothes', data.clothes, ped, skin)
    SetAttributeBaseRank(ped, 16, dirtClothes)
    SetAttributeBaseRank(ped, 17, dirtHat)
    SetAttributeBaseRank(ped, 22, dirtSkin)
end

-- flag the skin reload so other resources (rsg-medic) ignore the ped swap
function ApplySkin()
    LocalPlayer.state:set('isLoadingSkin', true, false)
    local ok, err = pcall(ApplySkinInner)
    Wait(1000) -- let the new ped settle before death checks resume
    LocalPlayer.state:set('isLoadingSkin', false, false)
    if not ok then
        print(('[rsg-character] ApplySkin failed: %s'):format(tostring(err)))
        return
    end
    TriggerEvent('rsg-character:client:skinApplied')
end

local function ApplySkinMultiChar(SkinData, Target, ClothesData)
    local wasHiddenLocally = false
    if Target == PlayerPedId() then
        local model = GetPedModel(tonumber(SkinData.sex))
        LoadModel(Target, model)
        Target = PlayerPedId()
        SetEntityAlpha(Target, 0)
        wasHiddenLocally = true
    end
    local ok, err = pcall(function()
        FixIssues(Target)
        LoadHeight(Target, SkinData)
        LoadBoody(Target, SkinData)
        LoadHead(Target, SkinData)
        LoadHair(Target, SkinData)
        LoadBeard(Target, SkinData)
        LoadEyes(Target, SkinData)
        LoadFeatures(Target, SkinData)
        LoadBodyFeature(Target, SkinData.body_size, Data.Appearance.body_size)
        LoadBodyFeature(Target, SkinData.body_waist, Data.Appearance.body_waist)
        LoadBodyFeature(Target, SkinData.chest_size, Data.Appearance.chest_size)
        LoadOverlays(Target, SkinData)
        if Target == PlayerPedId() then
            local playerData = RSGCore.Functions.GetPlayerData()
            local savedHealth = playerData.metadata and playerData.metadata.health
            if savedHealth then
                SetEntityHealth(Target, savedHealth)
            end
        end
    end)
    if not ok then
        print(('[rsg-character] ApplySkinMultiChar appearance apply failed: %s'):format(tostring(err)))
        if wasHiddenLocally then
            SetEntityAlpha(Target, 255)
        end
        return
    end
    TriggerEvent('rsg-character:client:ApplyClothes', ClothesData, Target, SkinData)
end

exports('ApplySkinMultiChar', ApplySkinMultiChar)

RegisterNetEvent('rsg-character:client:OpenCreator', function(data, empty, sex)
    Cid = data and data.cid or nil
    -- existing character without a skin (after /resetskin): the server sends the gender on record, so the
    -- male/female pick is skipped (choosing the other gender made the server reject the save)
    PendingSelectedSex = data and data.selectedSex or (empty and tonumber(sex)) or nil
    Skinkosong = (not data and empty) and true or false

    StartCreator()

end)

local loadingSkin = false
RegisterCommand('loadskin', function()
    if loadingSkin or IsInCharCreation or LocalPlayer.state.inClothingStore then return end

    local ped = PlayerPedId()
    local isdead = IsEntityDead(ped)
    local cuffed = IsPedCuffed(ped)
    local hogtied = Citizen.InvokeNative(0x3AA24CCC0D451379, ped)
    local lassoed = Citizen.InvokeNative(0x9682F850056C9ADE, ped)
    local dragged = Citizen.InvokeNative(0xEF3A8772F085B4AA, ped)
    local ragdoll = IsPedRagdoll(ped)
    local falling = IsPedFalling(ped)
    local playerData = RSGCore.Functions.GetPlayerData()
    local isJailed = (playerData and playerData.metadata and playerData.metadata.injail) or 0

    if isdead or cuffed or hogtied or lassoed or dragged or ragdoll or falling or isJailed > 0 then
        RSGCore.Functions.Notify({ title = locale('loadskin_blocked.title'), description = locale('loadskin_blocked.description'), type = 'error', duration = 5000 })
        return
    end

    loadingSkin = true
    ApplySkin()
    loadingSkin = false
end, false)

local function checkStrings(input)
    if not RSG.IsValidName(input) then
        RSGCore.Functions.Notify({ title = locale('invalid_character_name.title'), description = locale('invalid_character_name.description'), type = 'error', duration = 7000 })
        return false
    end
    return true
end

function StartCreator()
    for i, m in pairs(Overlays.overlay_all_layers) do
        Overlays.overlay_all_layers[i] =
        {name = m.name, visibility = 0, tx_id = 1, tx_normal = 0, tx_material = 0, tx_color_type = 0, tx_opacity = 1.0, tx_unk = 0, palette = 0, palette_color_primary = 0, palette_color_secondary = 0, palette_color_tertiary = 0, var = 0, opacity = 0.0}
    end
    UI.CloseAll()

    if PendingSelectedSex then
        local sex = PendingSelectedSex
        PendingSelectedSex = nil
        StartCreatorSimple(sex)
    else
        SpawnPeds()
    end
end

local finishing = false -- blocks a double click on Start while the server is answering

function FirstMenu()
    UI.HideLoadingScreen()
    UI.CloseAll()

    local elements = {}
    local requireCharInfo = IsInCharCreation and not Skinkosong

    local function AllRequiredFieldsFilled()
        if not requireCharInfo then return true end
        return Firstname ~= nil and Lastname ~= nil and Nationality ~= nil and Birthdate ~= nil
    end

    if IsInCharCreation then
        elements[#elements + 1] = {
            label = locale('creator.randomize.label'),
            value = "randomize",
            desc = locale('creator.randomize.desc'),
            highlight = true,
        }
    end

    if (IsInCharCreation or Skinkosong) then
        elements[#elements + 1] = { type = "section", label = locale('creator.sections.look'), value = "section_look" }
        elements[#elements + 1] = {
            label = locale('creator.appearance.label'),
            value = "appearance",
            desc = locale('creator.appearance.desc'),
        }
        elements[#elements + 1] = {
            label = locale('creator.clothing.label'),
            value = "clothes",
            desc = locale('creator.clothing.desc'),
        }
    end

    if requireCharInfo then
        elements[#elements + 1] = { type = "section", label = locale('creator.sections.details'), value = "section_details" }
        elements[#elements + 1] = {
            label = Firstname or RSG.Texts.firsmenu.label_firstname .. "<br><span style='opacity:0.6;'>" .. RSG.Texts.firsmenu.none .. "</span>",
            value = "firstname",
            desc = locale('creator.firstname.desc'),
        }
        elements[#elements + 1] = {
            label = Lastname or
                RSG.Texts.firsmenu.label_lastname ..
                "<br><span style='opacity:0.6;'>" .. "" .. RSG.Texts.firsmenu.none .. "" .. "</span>",
            value = "lastname",
            desc = locale('creator.lastname.desc')
        }
        elements[#elements + 1] = {
            label = Nationality or
                RSG.Texts.firsmenu.Nationality ..
                "<br><span style='opacity:0.6;'>" .. "" .. RSG.Texts.firsmenu.none .. "" .. "</span>",
            value = "nationality",
            desc = locale('creator.nationality.desc')

        }

        elements[#elements + 1] = {
            label = Birthdate or
                RSG.Texts.firsmenu.Birthdate ..
                "<br><span style='opacity:0.6;'>" .. "" .. RSG.Texts.firsmenu.none .. "" .. "</span>",
            value = "birthdate",
            desc = locale('creator.birthdate.desc')
        }
    end

    local startReady = AllRequiredFieldsFilled()
    local startElementIndex = #elements + 1
    elements[startElementIndex] = {
        label = startReady and RSG.Texts.firsmenu.Start
            or ("<span style='opacity:0.5;'>" .. RSG.Texts.firsmenu.Start .. "<br>" .. RSG.Texts.firsmenu.empty .. "</span>"),
        value = "save",
        desc = "",
        cta = true,
        disabled = not startReady,
    }

    local function RefreshStartButton(menu)
        local ready = AllRequiredFieldsFilled()
        menu.setElement(startElementIndex, "label", ready and RSG.Texts.firsmenu.Start
            or ("<span style='opacity:0.5;'>" .. RSG.Texts.firsmenu.Start .. "<br>" .. RSG.Texts.firsmenu.empty .. "</span>"))
        menu.setElement(startElementIndex, "disabled", not ready)
        menu.refresh()
    end

    local function IndexOf(value)
        for i, e in ipairs(elements) do
            if e.value == value then return i end
        end
    end

    UI.Open('default', GetCurrentResourceName(), 'FirstMenu',
        {
            title = RSG.Texts.Creator,
            subtext = RSG.Texts.Options,
            align = RSG.Texts.align,
            elements = elements,
            itemHeight = "4vh"
        }, function(data, menu)
            if (data.current.value == 'appearance') then
                return MainMenu()
            end

            if (data.current.value == 'clothes') then
                return OpenClothingMenu()
            end

            if (data.current.value == 'randomize') then
                PlaySoundFrontend("SELECT", "RDRO_Character_Creator_Sounds", true, 0)
                RandomizeCreatorAppearance(PlayerPedId())
                return
            end

            if (data.current.value == 'firstname') then

                :: noMatch ::

                local dialog = UI.inputDialog(locale('creator.firstname.input.header'), {
                    {
                        type = 'input',
                        required = true,
                        icon = 'user-pen',
                        label = locale('creator.firstname.input.label'),
                        placeholder = locale('creator.firstname.input.placeholder'),
                        default = Firstname
                    },
                })
                if not dialog then return false end
                local firstName = dialog[1]
                if not checkStrings(firstName) then
                    goto noMatch
                end

                Firstname = firstName
                menu.setElement(IndexOf("firstname"), "label", Firstname)
                menu.setElement(IndexOf("firstname"), "itemHeight", "4vh")
                RefreshStartButton(menu)
            end
            if (data.current.value == 'lastname') then

                :: noMatch ::

                local dialog = UI.inputDialog(locale('creator.lastname.input.header'), {
                    {
                        type = 'input',
                        required = true,
                        icon = 'user-pen',
                        label = locale('creator.lastname.input.label'),
                        placeholder = locale('creator.lastname.input.placeholder'),
                        default = Lastname
                    },
                })
                if not dialog then return false end
                local lastname = dialog[1]
                if not checkStrings(lastname) then
                    goto noMatch
                end
                Lastname = lastname
                menu.setElement(IndexOf("lastname"), "label", Lastname)
                menu.setElement(IndexOf("lastname"), "itemHeight", "4vh")
                RefreshStartButton(menu)
            end

            if (data.current.value == 'nationality') then

                :: noMatch ::

                local nationalityOptions, validNationality = {}, {}
                for _, key in ipairs(RSG.Nationalities) do
                    local name = locale('nationalities.' .. key)
                    nationalityOptions[#nationalityOptions + 1] = { value = name, label = name }
                    validNationality[name] = true
                end
                local dialog = UI.inputDialog(locale('creator.nationality.input.header'), {
                    {
                        type = 'select',
                        required = true,
                        icon = 'user-shield',
                        label = locale('creator.nationality.input.label'),
                        placeholder = locale('creator.nationality.input.placeholder'),
                        default = Nationality,
                        options = nationalityOptions,
                    },
                })
                if not dialog then return false end
                local national = dialog[1]
                if not validNationality[national] then
                    goto noMatch
                end
                Nationality = national
                menu.setElement(IndexOf("nationality"), "label", Nationality)
                menu.setElement(IndexOf("nationality"), "itemHeight", "4vh")
                RefreshStartButton(menu)
            end

            if (data.current.value == 'birthdate') then

                local dialog = UI.inputDialog(locale('creator.birthdate.input.header'), {
                    {
                        type = 'date',
                        required = true,
                        icon = 'calendar-days',
                        label = locale('creator.birthdate.input.label'),
                        format = 'YYYY-MM-DD',
                        returnString = true,
                        min = select(1, RSG.GetBirthdateRange()),
                        max = select(2, RSG.GetBirthdateRange()),
                        default = Birthdate or RSG.Birthdate.Default
                    }
                })
                if not dialog then return false end
                if not RSG.IsValidBirthdate(dialog[1]) then
                    RSGCore.Functions.Notify({ title = locale('creator.birthdate.input.header'), description = locale('creator.birthdate.invalid', RSG.GetBirthdateRange()), type = 'error', duration = 7000 })
                    return false
                end
                Birthdate = dialog[1]
                menu.setElement(IndexOf("birthdate"), "label", Birthdate)
                menu.setElement(IndexOf("birthdate"), "itemHeight", "4vh")
                RefreshStartButton(menu)
            end
            if data.current.value == 'save' then
                if finishing then return end
                if not AllRequiredFieldsFilled() then
                    RSGCore.Functions.Notify({ title = locale('missing_character_info.title'), description = locale('missing_character_info.description'), type = 'error', duration = 7000 })
                    return
                end

                LoadedComponents = CreatorCache
                if Skinkosong then
                    UI.CloseAll()
                    Skinkosong = false
                    local charinfo = RSGCore.Functions.GetPlayerData().charinfo or {}
                    Firstname = charinfo.firstname or ''
                    Lastname = charinfo.lastname or ''
                    FotoMugshots()
                elseif Firstname and Lastname and Nationality and Selectedsex and Birthdate and Cid then
                    finishing = true
                    local available = RSGCore.Functions.AwaitCallback('rsg-character:server:isNameAvailable', nil, Firstname, Lastname)
                    finishing = false
                    if not available then
                        RSGCore.Functions.Notify({ title = locale('name_taken.title'), description = locale('name_taken.description'), type = 'error', duration = 7000 })
                        return
                    end
                    UI.CloseAll()
                    local newData = {
                        firstname = Firstname,
                        lastname = Lastname,
                        nationality = Nationality,
                        gender = Selectedsex == 1 and 0 or 1,
                        birthdate = Birthdate,
                        cid = Cid
                    }
                    TriggerServerEvent('rsg-multicharacter:server:createCharacter', newData)
                    FotoMugshots()
                else
                    RSGCore.Functions.Notify({ title = locale('missing_character_info.title'), description = locale('missing_character_info.description'), type = 'error', duration = 7000 })
                end
            end
        end, function(data, menu)
        end)
end

function MainMenu()
    UI.CloseAll()
    local elements = {
        {label = RSG.Texts.Body,       value = 'body',   desc = ""},
        {label = RSG.Texts.Face,       value = 'face',   desc = ""},
        {label = RSG.Texts.Hair_beard, value = 'hair',   desc = ""},
        {label = RSG.Texts.Makeup,     value = 'makeup', desc = ""},
    }
    UI.Open('default', GetCurrentResourceName(), 'main_character_creator_menu',
        {title = RSG.Texts.Appearance, subtext = RSG.Texts.Options, align = RSG.Texts.align, elements = elements, itemHeight = "4vh"}, function(data, menu)
        MainMenus[data.current.value]()
    end, function(data, menu)
        FirstMenu()
    end)
end

local function Slider(label, category, default, min, max, hop)
    return { label = label, value = CreatorCache[category] or default, category = category, desc = "", type = "slider", min = min, max = max, hop = hop }
end

-- face shape slider: -100 .. 100 in steps of 5
local function FeatureSlider(label, category)
    return Slider(label, category, 0, -100, 100, 5)
end

-- every plain slider page: store the value, then apply(category) only when it changed
local function OpenSliderMenu(name, title, elements, onBack, apply)
    UI.Open('default', GetCurrentResourceName(), name,
        { title = title, subtext = RSG.Texts.Options, align = RSG.Texts.align, elements = elements, itemHeight = "4vh" },
        function() end,
        function() onBack() end,
        function(data)
            local category = data.current.category
            if CreatorCache[category] ~= data.current.value then
                CreatorCache[category] = data.current.value
                apply(category)
            end
        end)
end

local function ApplyFeatures()
    LoadFeatures(PlayerPedId(), CreatorCache)
end

local function ApplyOverlayData()
    LoadOverlays(PlayerPedId(), CreatorCache)
end

function OpenBodyMenu()
    UI.CloseAll()
    OpenSliderMenu('body_character_creator_menu', RSG.Texts.Appearance, {
        Slider(RSG.Texts.Face, "head", 1, 1, 120, 6),
        Slider(RSG.Texts.Width, "face_width", 0, -100, 100, 5),
        Slider(RSG.Texts.SkinTone, "skin_tone", 1, 1, 6),
        Slider(RSG.Texts.Size, "body_size", 1, 1, #Data.Appearance.body_size),
        Slider(RSG.Texts.Waist, "body_waist", 1, 1, #Data.Appearance.body_waist),
        Slider(RSG.Texts.Chest, "chest_size", 1, 1, #Data.Appearance.chest_size),
        Slider(RSG.Texts.Height, "height", 100, 95, 105),
    }, MainMenu, function(category)
        BodyFunctions[category](PlayerPedId(), CreatorCache)
    end)
end

function OpenFaceMenu()
    UI.CloseAll()
    local elements = {
        {label = RSG.Texts.Eyes,       value = 'eyes',       desc = ""},
        {label = RSG.Texts.Eyelids,    value = 'eyelids',    desc = ""},
        {label = RSG.Texts.Eyebrows,   value = 'eyebrows',   desc = ""},
        {label = RSG.Texts.Nose,       value = 'nose',       desc = ""},
        {label = RSG.Texts.Mouth,      value = 'mouth',      desc = ""},
        {label = RSG.Texts.Cheekbones, value = 'cheekbones', desc = ""},
        {label = RSG.Texts.Jaw,        value = 'jaw',        desc = ""},
        {label = RSG.Texts.Ears,       value = 'ears',       desc = ""},
        {label = RSG.Texts.Chin,       value = 'chin',       desc = ""},
        {label = RSG.Texts.Defects,    value = 'defects',    desc = ""}
    }
    UI.Open('default', GetCurrentResourceName(), 'face_main_character_creator_menu',
        {title = RSG.Texts.Face, subtext = RSG.Texts.Options, align = RSG.Texts.align, elements = elements, itemHeight = "4vh"}, function(data, menu)
        FaceFunctions[data.current.value]()
    end, function(data, menu)
        MainMenu()
    end)
end

function OpenHairMenu()
    UI.CloseAll()
    local elements = {}
    local isMale = IsPedMale(PlayerPedId())
    local gender = isMale and "male" or "female"
    local id = 0

    -- one style slider and one colour slider per category
    local function AddPair(category, styleLabel, colorLabel)
        if type(CreatorCache[category]) ~= "table" then
            CreatorCache[category] = { model = 0, texture = 1 }
        end
        local current = CreatorCache[category]
        id = id + 1
        elements[#elements + 1] = {
            label = styleLabel, value = current.model or 0, category = category, desc = "", type = "slider",
            min = 0, max = #hairs_list[gender][category], change_type = "model", id = id,
        }
        id = id + 1
        elements[#elements + 1] = {
            label = colorLabel, value = current.texture or 1, category = category, desc = "", type = "slider",
            min = 1, max = GetMaxTexturesForModel(category, current.model or 1, false), change_type = "texture", id = id,
        }
    end

    if isMale then
        AddPair("hair", RSG.Texts.HairStyle, RSG.Texts.HairColor)
        AddPair("beard", RSG.Texts.BeardStyle, RSG.Texts.BeardColor)
    else
        AddPair("hair", RSG.Texts.Hair, RSG.Texts.HairColor)
    end
    UI.Open('default', GetCurrentResourceName(), 'hair_main_character_creator_menu',
        {title = RSG.Texts.Hair_beard, subtext = RSG.Texts.Options, align = RSG.Texts.align, elements = elements, itemHeight = "4vh"}, function(data, menu)
    end, function(data, menu)
        MainMenu()
    end, function(data, menu)
        if data.current.change_type == "model" then
            if CreatorCache[data.current.category].model ~= data.current.value then
                CreatorCache[data.current.category].texture = 1
                CreatorCache[data.current.category].model = data.current.value
                if data.current.value > 0 then
                    menu.setElement(data.current.id + 1, "max", GetMaxTexturesForModel(data.current.category, data.current.value, false))
                    menu.setElement(data.current.id + 1, "min", 1)
                    menu.setElement(data.current.id + 1, "value", 1)
                    menu.refresh()
                else
                    menu.setElement(data.current.id + 1, "max", 0)
                    menu.setElement(data.current.id + 1, "min", 0)
                    menu.setElement(data.current.id + 1, "value", 0)
                    menu.refresh()
                end
                HairFunctions[data.current.category](PlayerPedId(), CreatorCache)
            end
        elseif data.current.change_type == "texture" then
            if CreatorCache[data.current.category].texture ~= data.current.value then
                CreatorCache[data.current.category].texture = data.current.value
                HairFunctions[data.current.category](PlayerPedId(), CreatorCache)
            end
        end
    end)
end

function OpenEyesMenu()
    UI.CloseAll()
    OpenSliderMenu('eyes_character_creator_menu', RSG.Texts.Eyes, {
        Slider(RSG.Texts.Color, "eyes_color", 1, 1, 18),
        FeatureSlider(RSG.Texts.Depth, "eyes_depth"),
        FeatureSlider(RSG.Texts.Angle, "eyes_angle"),
        FeatureSlider(RSG.Texts.Distance, "eyes_distance"),
    }, OpenFaceMenu, function(category)
        if category == "eyes_color" then
            LoadEyes(PlayerPedId(), CreatorCache)
        else
            ApplyFeatures()
        end
    end)
end

function OpenEyelidsMenu()
    UI.CloseAll()
    OpenSliderMenu('eyelid_character_creator_menu', RSG.Texts.Eyelids, {
        FeatureSlider(RSG.Texts.Height, "eyelid_height"),
        FeatureSlider(RSG.Texts.Width, "eyelid_width"),
    }, OpenFaceMenu, ApplyFeatures)
end

function OpenEyebrowsMenu()
    UI.CloseAll()
    OpenSliderMenu('eyebrows_character_creator_menu', RSG.Texts.Eyebrows, {
        FeatureSlider(RSG.Texts.Height, "eyebrow_height"),
        FeatureSlider(RSG.Texts.Width, "eyebrow_width"),
        FeatureSlider(RSG.Texts.Depth, "eyebrow_depth"),
        Slider(RSG.Texts.Type, "eyebrows_t", 1, 1, 15),
        Slider(RSG.Texts.Visibility, "eyebrows_op", 100, 0, 100, 5),
        Slider(RSG.Texts.ColorPalette, "eyebrows_id", 10, 1, 25),
        Slider(RSG.Texts.ColorFirstrate, "eyebrows_c1", 0, 0, 64),
    }, OpenFaceMenu, function(category)
        if category:find("^eyebrows_") then
            ApplyOverlayData()
        else
            ApplyFeatures()
        end
    end)
end

function OpenNoseMenu()
    UI.CloseAll()
    OpenSliderMenu('nose_character_creator_menu', RSG.Texts.Nose, {
        FeatureSlider(RSG.Texts.Width, "nose_width"),
        FeatureSlider(RSG.Texts.Size, "nose_size"),
        FeatureSlider(RSG.Texts.Height, "nose_height"),
        FeatureSlider(RSG.Texts.Angle, "nose_angle"),
        FeatureSlider(RSG.Texts.NoseCurvature, "nose_curvature"),
        FeatureSlider(RSG.Texts.Distance, "nostrils_distance"),
    }, OpenFaceMenu, ApplyFeatures)
end

function OpenMouthMenu()
    UI.CloseAll()

    RequestAnimDict("FACE_HUMAN@GEN_MALE@BASE")
    local animDeadline = GetGameTimer() + 5000
    while not HasAnimDictLoaded("FACE_HUMAN@GEN_MALE@BASE") and GetGameTimer() < animDeadline do
        Wait(100)
    end

    TaskPlayAnim(PlayerPedId(), "FACE_HUMAN@GEN_MALE@BASE", "Face_Dentistry_Loop", 1090519040, -4, -1, 17, 0, 0, 0, 0, 0, 0)

    OpenSliderMenu('mouth_character_creator_menu', RSG.Texts.Mouth, {
        Slider(RSG.Texts.Teeth, "teeth", 1, 1, 7),
        FeatureSlider(RSG.Texts.Width, "mouth_width"),
        FeatureSlider(RSG.Texts.Depth, "mouth_depth"),
        FeatureSlider(RSG.Texts.UP_DOWN, "mouth_x_pos"),
        FeatureSlider(RSG.Texts.left_right, "mouth_y_pos"),
        FeatureSlider(RSG.Texts.UpperLipHeight, "upper_lip_height"),
        FeatureSlider(RSG.Texts.UpperLipWidth, "upper_lip_width"),
        FeatureSlider(RSG.Texts.UpperLipDepth, "upper_lip_depth"),
        FeatureSlider(RSG.Texts.LowerLipHeight, "lower_lip_height"),
        FeatureSlider(RSG.Texts.LowerLipWidth, "lower_lip_width"),
        FeatureSlider(RSG.Texts.LowerLipDepth, "lower_lip_depth"),
    }, function()
        ClearPedTasks(PlayerPedId())
        OpenFaceMenu()
    end, ApplyFeatures)
end

function OpenCheekbonesMenu()
    UI.CloseAll()
    OpenSliderMenu('cheekbones_character_creator_menu', RSG.Texts.Cheekbones, {
        FeatureSlider(RSG.Texts.Height, "cheekbones_height"),
        FeatureSlider(RSG.Texts.Width, "cheekbones_width"),
        FeatureSlider(RSG.Texts.Depth, "cheekbones_depth"),
    }, OpenFaceMenu, ApplyFeatures)
end

function OpenJawMenu()
    UI.CloseAll()
    OpenSliderMenu('jaw_character_creator_menu', RSG.Texts.Jaw, {
        FeatureSlider(RSG.Texts.Height, "jaw_height"),
        FeatureSlider(RSG.Texts.Width, "jaw_width"),
        FeatureSlider(RSG.Texts.Depth, "jaw_depth"),
    }, OpenFaceMenu, ApplyFeatures)
end

function OpenEarsMenu()
    UI.CloseAll()
    OpenSliderMenu('ears_character_creator_menu', RSG.Texts.Ears, {
        FeatureSlider(RSG.Texts.Width, "ears_width"),
        FeatureSlider(RSG.Texts.Angle, "ears_angle"),
        FeatureSlider(RSG.Texts.Height, "ears_height"),
        FeatureSlider(RSG.Texts.Size, "ears_size"),
    }, OpenFaceMenu, ApplyFeatures)
end

function OpenChinMenu()
    UI.CloseAll()
    OpenSliderMenu('chin_character_creator_menu', RSG.Texts.Chin, {
        FeatureSlider(RSG.Texts.Height, "chin_height"),
        FeatureSlider(RSG.Texts.Width, "chin_width"),
        FeatureSlider(RSG.Texts.Depth, "chin_depth"),
    }, OpenFaceMenu, ApplyFeatures)
end

function OpenDefectsMenu()
    UI.CloseAll()
    OpenSliderMenu('defects_character_creator_menu', RSG.Texts.Disadvantages, {
        Slider(RSG.Texts.Scars, "scars_t", 1, 1, 16),
        Slider(RSG.Texts.Clarity, "scars_op", 50, 0, 100, 5),
        Slider(RSG.Texts.Older, "ageing_t", 1, 1, 24),
        Slider(RSG.Texts.Clarity, "ageing_op", 50, 0, 100, 5),
        Slider(RSG.Texts.Freckles, "freckles_t", 1, 1, 15),
        Slider(RSG.Texts.Clarity, "freckles_op", 50, 0, 100, 5),
        Slider(RSG.Texts.Moles, "moles_t", 1, 1, 16),
        Slider(RSG.Texts.Clarity, "moles_op", 50, 0, 100, 5),
        Slider(RSG.Texts.Spots, "spots_t", 1, 1, 16),
        Slider(RSG.Texts.Clarity, "spots_op", 50, 0, 100, 5),
    }, OpenFaceMenu, ApplyOverlayData)
end

function OpenMakeupMenu()
    UI.CloseAll()
    local elements = {
        Slider(RSG.Texts.Shadow, "shadows_t", 1, 1, 5),
        Slider(RSG.Texts.Clarity, "shadows_op", 0, 0, 100, 5),
        Slider(RSG.Texts.ColorShadow, "shadows_id", 1, 1, 25),
        Slider(RSG.Texts.ColorFirst_Class, "shadows_c1", 0, 0, 64),
        Slider(RSG.Texts.Blushing_Cheek, "blush_t", 1, 1, 4),
        Slider(RSG.Texts.Clarity, "blush_op", 0, 0, 100, 5),
        Slider(RSG.Texts.blush_id, "blush_id", 1, 1, 25),
        Slider(RSG.Texts.blush_c1, "blush_c1", 0, 0, 64),
        Slider(RSG.Texts.Lipstick, "lipsticks_t", 1, 1, 7),
        Slider(RSG.Texts.Clarity, "lipsticks_op", 0, 0, 100, 5),
        Slider(RSG.Texts.ColorLipstick, "lipsticks_id", 1, 1, 25),
        Slider(RSG.Texts.lipsticks_c1, "lipsticks_c1", 0, 0, 64),
        Slider(RSG.Texts.lipsticks_c2, "lipsticks_c2", 0, 0, 64),
        Slider(RSG.Texts.Eyeliners, "eyeliners_t", 1, 1, 15),
        Slider(RSG.Texts.Clarity, "eyeliners_op", 0, 0, 100, 5),
        Slider(RSG.Texts.eyeliners_id, "eyeliners_id", 1, 1, 25),
        Slider(RSG.Texts.eyeliners_c1, "eyeliners_c1", 0, 0, 64),
    }
    for _, el in ipairs(elements) do
        el.group = el.category:match("^(.-)_%w+$")
    end
    OpenSliderMenu('makeup_character_creator_menu', RSG.Texts.Make_up, elements, MainMenu, ApplyOverlayData)
end

exports('GetComponentId', function(name)
    return LoadedComponents[name]
end)

exports('GetBodyComponents', function()
    return {ComponentsMale, ComponentsFemale}
end)

exports('GetBodyCurrentComponentHash', function(name)
    local hash
    if name == "hair" or name == "beard" then
        local info = LoadedComponents[name]

        if type(info) ~= "table" then return end
        if info.hash then return info.hash end -- saved skins store the hash directly

        local texture = info.texture
        local model = info.model
        if model == 0 or texture == 0 then
            return
        end
        if type(info) == "table" then
            if IsPedMale(PlayerPedId()) then
                if hairs_list["male"][name][model][texture] ~= nil then
                    hash = hairs_list["male"][name][model][texture].hash
                end
            else
                if hairs_list["female"][name][model][texture] ~= nil then
                    hash = hairs_list["female"][name][model][texture].hash
                end
            end
        end
    elseif name == "BODIES_UPPER" or name == "BODIES_LOWER" then
        local body_size = tonumber(LoadedComponents.body_size or 1)
        local skin_tone = tonumber(LoadedComponents.skin_tone or 1)
        local id = GetSkinColorFromBodySize(body_size, skin_tone) or 1
        if IsPedMale(PlayerPedId()) then
            if ComponentsMale[name] ~= nil then
                hash = ComponentsMale[name][id]
            end
        else
            if ComponentsFemale[name] ~= nil then
                hash = ComponentsFemale[name][id]
            end
        end
    else
        local id = LoadedComponents[name]
        if not id then
            id = 1
        end
        if IsPedMale(PlayerPedId()) then
            if ComponentsMale[name] ~= nil then
                hash = ComponentsMale[name][id]
            end
        else
            if ComponentsFemale[name] ~= nil then
                hash = ComponentsFemale[name][id]
            end
        end
    end
    return hash
end)

exports('SetFaceOverlays', function(target, data)
    LoadOverlays(target, data)
end)

exports('SetHair', function(target, data)
    LoadHair(target, data)
end)

exports('SetBeard', function(target, data)
    LoadBeard(target, data)
end)

exports('GetComponentsMax', function(name)
    if name == "hair" or name == "beard" then
        if IsPedMale(PlayerPedId()) then
            if hairs_list["male"][name] ~= nil then
                return #hairs_list["male"][name]
            end
        else
            if hairs_list["female"][name] ~= nil then
                return #hairs_list["female"][name]
            end
        end
    else
        if IsPedMale(PlayerPedId()) then
            if ComponentsMale[name] ~= nil then
                return #ComponentsMale[name]
            end
        else
            if ComponentsFemale[name] ~= nil then
                return #ComponentsFemale[name]
            end
        end
    end
end)

exports('GetMaxTexturesForModel', function(category, model, isClothing)
    return GetMaxTexturesForModel(category, model, isClothing)
end)

exports('ApplySkin', ApplySkin)
-- true while the character creator (new character or appearance-only) is open
exports('IsInCreator', function()
    return IsInCharCreation == true or InCharacterCreator == true or Skinkosong == true
end)
