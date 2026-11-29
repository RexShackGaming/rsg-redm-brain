Config={AmmunitionPools={enabled=false}}
dofile('shared/constants.lua')
dofile('shared/definitions/weapons.lua')
dofile('shared/equipment/utility/native_utility_policy.lua')
local function copy(value)
    if type(value)~='table' then return value end
    local result={}
    for key,item in pairs(value) do result[key]=copy(item) end
    return result
end
local profiles={
    {'lasso','Lasso','utility_lasso'},
    {'davy_lantern','DavyLantern','utility_davy_lantern'},
    {'binoculars','Binoculars','utility_binoculars'},
    {'camera','Camera','utility_camera'},
    {'advanced_camera','AdvancedCamera','utility_camera_advanced'},
    {'improved_binoculars','ImprovedBinoculars','utility_binoculars_improved'},
    {'fishing_rod','FishingRod','utility_fishing_rod'},
    {'metal_detector','MetalDetector','utility_metal_detector'},
}
local invalid={kind=false,slot=false,usesAmmunition=true,capacity=1,ammunitionType='ammo_arrow_regular',
    multiTypeAmmunition=true,ammunitionTypes={'ammo_arrow_regular'},nativeGrantAmount=1,
    condition=false,policies=false,attachmentSlots={'scope'},attachmentDefaults={'scope'}}
for _,profile in ipairs(profiles) do
    dofile('shared/equipment/utility/native_'..profile[1]..'_policy.lua')
    local policy=_G['WeaponNative'..profile[2]..'Policy']
    local definition=WeaponDefinitionCatalog.weapons[profile[3]]
    assert(policy.Resolve(definition))
    for field,value in pairs(invalid) do
        local changed=copy(definition);changed[field]=value
        local result,why=policy.Resolve(changed)
        assert(result==nil and why=='unsupported_native_'..profile[1]..'_definition',field)
    end
    local changed=copy(definition);changed.multiTypeAmmunition='legacy-false-like'
    assert(policy.Resolve(changed),'preserve original literal-true exclusion')
    assert(not policy.Resolve(false))
end
print('PASS common utility validation across eight policies: malformed shapes, exact refusal codes and original multi-type semantics')
