-- Pure profile: manifest loading does not grant permission or create a copy.
-- Preserve the originally accepted Davy identity; Standard Lantern stays retired.
WeaponNativeDavyLanternPolicy={}
function WeaponNativeDavyLanternPolicy.Resolve(def)
    if not WeaponNativeUtilityPolicy.ValidateDefinition(def)
        or def.id~='utility_davy_lantern' or def.itemName~='weapon_melee_davy_lantern' or def.nativeWeaponName~='WEAPON_MELEE_DAVY_LANTERN' or def.family~='lantern' then
        return nil,'unsupported_native_davy_lantern_definition'
    end
    return {id=def.id,itemName=def.itemName,nativeWeaponName=def.nativeWeaponName,
        family='lantern',slot='utility',usesAmmunition=false,nativeGrantAmount=0}
end
