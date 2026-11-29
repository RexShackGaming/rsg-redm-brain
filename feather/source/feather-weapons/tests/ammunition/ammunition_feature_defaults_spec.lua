-- No startup convars are required; explicit replicated zero remains an opt-out.
vector3=function(x,y,z) return {x=x,y=y,z=z} end
local flags={}
GetConvar=function(name,default) return flags[name]~=nil and tostring(flags[name]) or default end
GetConvarInt=function(name,default) return flags[name]~=nil and flags[name] or default end
dofile('configs/config.lua')
for _,path in ipairs({'shared/ammunition/throwable_mode.lua','shared/constants.lua',
 'shared/definitions/ammunition.lua','shared/definitions/weapons.lua','shared/definitions/attachments.lua',
 'shared/ammunition/character_ammunition_catalog.lua','shared/ammunition/character_ammunition_policy.lua',
 'shared/equipment/throwables/native_throwable_policy.lua'}) do dofile(path) end
assert(WeaponNativeThrowablePolicy.QuantityEnabled())
assert(WeaponNativeThrowablePolicy.KnivesEnabled())
assert(WeaponRegularArrowPolicy.Enabled())
assert(WeaponSpecialAmmunitionPolicy.Enabled('bow'))
assert(WeaponSpecialAmmunitionPolicy.Enabled('throwing_knife'))
local limits=assert(WeaponCharacterAmmoPolicy.Build(WeaponDefinitionCatalog)).limits
assert(limits.ammo_tomahawk_regular==3 and limits.ammo_throwing_knives_regular==8)
assert(limits.ammo_arrow_regular==40 and limits.ammo_arrow_small_game==40)
assert(limits.ammo_arrow_poison==8 and limits.ammo_arrow_fire==8 and limits.ammo_arrow_dynamite==8)
assert(limits.ammo_throwing_knives_poison==8)
flags.feather_special_arrows=0;assert(not WeaponSpecialAmmunitionPolicy.Enabled('bow'))
flags.feather_poison_knives=0;assert(not WeaponSpecialAmmunitionPolicy.Enabled('throwing_knife'))
flags.feather_throwing_knife_quantities=0;assert(not WeaponNativeThrowablePolicy.KnivesEnabled())
flags.feather_regular_arrows=0;assert(not WeaponRegularArrowPolicy.Enabled())
flags.feather_throwing_knife_quantities=nil -- dependent default must not defeat the master opt-out
flags.feather_throwable_quantities=0
assert(pcall(dofile,'shared/ammunition/throwable_mode.lua'),'disabling Tomahawks also disables dependent knife mode cleanly')
assert(not WeaponNativeThrowablePolicy.QuantityEnabled())
assert(not WeaponNativeThrowablePolicy.KnivesEnabled())
assert(Config.NativeThrowableUnitsEnabled==false and Config.NativeThrowableNativeCollectionContract==0)
print('PASS supported ammunition defaults: all five enabled when unset, explicit zero honored, retired paths remain off')
