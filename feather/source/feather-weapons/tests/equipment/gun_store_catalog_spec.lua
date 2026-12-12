local root=arg[1]
local registered={}
exports=function(name,fn) registered[name]=fn end
local caller='feather-shops'
GetInvokingResource=function() return caller end
DefinitionRegistry={IsReady=function() return true end}
IssuanceService={PurchaseAvailable=function() return true end}
dofile(root..'/configs/shop_config.lua')
vector3=function(x,y,z) return {x=x,y=y,z=z} end
dofile(root..'/configs/config.lua')
for _,name in ipairs({'weapons','ammunition','attachments'}) do dofile(root..'/shared/definitions/'..name..'.lua') end
GetConvarInt=function(_,default) return default end
dofile(root..'/shared/equipment/native_melee_catalog.lua')
dofile(root..'/server/services/commerce/gun_store_catalog.lua')
local function copy(v) if type(v)~='table' then return v end;local t={};for k,x in pairs(v) do t[k]=copy(x) end;return t end
local baseline=copy(WeaponStoreConfig)
local function build(c) return WeaponGunStore.Build(c or copy(baseline),WeaponDefinitionCatalog) end
do
    dofile(root..'/shared/equipment/throwables/native_throwable_policy.lua')
    Config.NativeThrowableQuantityContract=1
    local function offered(c)
        local result=build(c)
        assert(result.ok,result.message)
        local offers={}
        for _,offer in ipairs(result.value.stores[1].offers) do offers[offer.itemName]=offer end
        return offers
    end
    assert(offered().ammo_dynamite_volatile.unitPrice==500)
    assert(offered().ammo_molotov_volatile.unitPrice==100)
    local older=copy(baseline)
    older.ammunition.ammo_dynamite_volatile=nil
    assert(offered(older).ammo_dynamite_volatile.unitPrice==500)
    GetConvarInt=function(name,default) if name=='feather_volatile_throwables' then return 0 end;return default end
    assert(not offered().ammo_dynamite_volatile and not offered().ammo_molotov_volatile)
    GetConvarInt=function(_,default) return default end
    Config.NativeThrowableQuantityContract=0
    WeaponNativeThrowablePolicy=nil
end
local result=build();assert(result.ok,result.message)
local shop=result.value.stores[1];assert(#shop.offers==111)
local ids,items={},{}
for _,offer in ipairs(shop.offers) do
    assert(not ids[offer.id] and #offer.id==36 and not items[offer.itemName])
    ids[offer.id]=true;items[offer.itemName]=offer
    assert(offer.maximumQuantity*offer.packSize<=100 and offer.unitPrice%1==0)
end
assert(items.weapon_revolver_cattleman.unitPrice==1200)
assert(items.weapon_shotgun_pump.unitPrice==1688)
assert(items.ammo_revolver_regular.packSize==50 and items.ammo_rifle_regular.packSize==20)
assert(items.ammo_repeater_regular.packSize==50 and items.ammo_shotgun_regular.packSize==25)
assert(items.ammo_varmint.packSize==50 and items.gun_oil.unitPrice==25)
dofile(root..'/shared/equipment/utility/native_utility_policy.lua')
dofile(root..'/shared/equipment/utility/native_lasso_policy.lua')
dofile(root..'/shared/equipment/utility/native_utility_catalog.lua')
local originalConvar=GetConvarInt
GetConvarInt=function(name,default)
 if name=='feather_native_utility' or name=='feather_native_lasso_reinforced' then return 1 end
 return default
end
local utilityShop=build();assert(utilityShop.ok,utilityShop.message)
local utilityOffers={}
for _,offer in ipairs(utilityShop.value.stores[1].offers) do utilityOffers[offer.itemName]=offer end
assert(utilityOffers.weapon_lasso.unitPrice==200 and utilityOffers.weapon_lasso_reinforced.unitPrice==500)
assert(utilityOffers.weapon_lasso.category=='utility' and utilityOffers.weapon_lasso.maximumQuantity==1)
assert(utilityOffers.weapon_lasso_reinforced.category=='utility' and utilityOffers.weapon_lasso_reinforced.maximumQuantity==1)
for _,name in ipairs({'native_davy_lantern_policy','native_binoculars_policy','native_camera_policy',
 'native_advanced_camera_policy','native_improved_binoculars_policy','native_metal_detector_policy','native_fishing_rod_policy'}) do dofile(root..'/shared/equipment/utility/'..name..'.lua') end
GetConvarInt=function() return 1 end
local expanded=build();assert(expanded.ok,expanded.message)
local expandedOffers={};for _,offer in ipairs(expanded.value.stores[1].offers) do expandedOffers[offer.itemName]=offer end
assert(expandedOffers.weapon_kit_binoculars_improved.unitPrice==1000)
assert(expandedOffers.weapon_kit_camera_advanced.unitPrice==1500)
assert(expandedOffers.weapon_kit_binoculars_improved.maximumQuantity==1 and expandedOffers.weapon_kit_camera_advanced.category=='utility')
for name,price in pairs({weapon_kit_camera=1000,weapon_kit_binoculars=500,weapon_melee_davy_lantern=300,
 weapon_fishingrod=200,weapon_kit_metal_detector=2500}) do
 assert(expandedOffers[name].unitPrice==price and expandedOffers[name].category=='utility' and expandedOffers[name].maximumQuantity==1)
end
GetConvarInt=originalConvar
assert(#build().value.stores[1].offers==120,'all accepted utilities are available with unset switches')
local utilityGates={feather_native_utility=true,feather_native_lasso_reinforced=true,feather_native_davy_lantern=true,
 feather_native_binoculars=true,feather_native_camera=true,feather_native_camera_advanced=true,
 feather_native_binoculars_improved=true,feather_native_metal_detector=true,feather_native_fishing_rod=true}
GetConvarInt=function(name,default) if utilityGates[name] then return 0 end;return default end
assert(#build().value.stores[1].offers==111,'disabled utilities remain hidden')
local config=copy(baseline);config.ammunition.ammo_revolver_regular.price=.62
local changed=build(config);assert(changed.ok)
for _,offer in ipairs(changed.value.stores[1].offers) do
    assert(offer.id==items[offer.itemName].id,'price edits must not replace offer identities')
    if offer.itemName=='ammo_revolver_regular' then assert(offer.unitPrice==62) end
end
config.weapons.revolver_cattleman=false;assert(#build(config).value.stores[1].offers==110)
config=copy(baseline);config.ammunition.ammo_revolver_regular.price=false
assert(#build(config).value.stores[1].offers==110)
for _,bad in ipairs({0,-1,0/0,math.huge,.001,'12'}) do
    config=copy(baseline);config.gunOil=bad;assert(not build(config).ok)
end
config=copy(baseline);config.ammunition.ammo_revolver_regular.rounds=101;assert(not build(config).ok)
config=copy(baseline);config.ammunition.ammo_revolver_regular.rounds=0;assert(not build(config).ok)
config=copy(baseline);config.weapons.melee_knife=5;assert(build(config).ok)
assert(items.weapon_melee_knife.category=='melee' and items.weapon_melee_knife.unitPrice==100)
for _,key in ipairs({'knife','machete','hammer','cleaver','hatchet'}) do assert(items['weapon_melee_'..key].maximumQuantity==1) end
config=copy(baseline);config.weapons.throwable_tomahawk=5;assert(not build(config).ok)
WeaponNativeThrowablePolicy={UnitsEnabled=function() return true end}
local physical=build(config);assert(physical.ok)
local tomahawk,loose
for _,offer in ipairs(physical.value.stores[1].offers) do
 if offer.itemName=='weapon_thrown_tomahawk' then tomahawk=offer end
 if offer.itemName=='ammo_tomahawk_regular' then loose=offer end
end
assert(tomahawk and tomahawk.category=='throwables' and tomahawk.packSize==1 and tomahawk.unitPrice==500 and not loose,
 'actual unit offer replaces the separate Tomahawk ammunition purchase')
WeaponNativeThrowablePolicy=nil
config=copy(baseline);config.weapons.bow=5
local gated=build(config);assert(gated.ok)
for _,offer in ipairs(gated.value.stores[1].offers) do assert(offer.itemName~='weapon_bow','bow offer requires explicit regular-arrow admission') end
config=copy(baseline);config.weapons.typo=5;assert(not build(config).ok)
config=copy(baseline);config.attachments.cattleman_wide_sight=nil;assert(not build(config).ok)
config=copy(baseline);config.enabled=false;assert(#build(config).value.stores==0)
config=copy(baseline);config.stores[2]=copy(config.stores[1]);assert(not build(config).ok)
assert(registered.GetGunStoreCatalog().ok)
caller='untrusted';assert(not registered.GetGunStoreCatalog().ok)
print('PASS gun-store full catalog, stable identities, exact box prices, disabled offers and configuration refusal')

GetConvarInt=function() return 0 end
assert(#build().value.stores[1].offers==106,'explicit melee disable omits melee without breaking firearm shop')
