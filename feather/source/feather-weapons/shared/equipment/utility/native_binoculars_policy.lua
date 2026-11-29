-- Pure profile: manifest loading alone is not runtime admission.
-- Original native viewing controls remain authoritative; no ammo or zoom writes.
WeaponNativeBinocularsPolicy={}
function WeaponNativeBinocularsPolicy.Resolve(def)
    if not WeaponNativeUtilityPolicy.ValidateDefinition(def)
        or def.id~='utility_binoculars' or def.itemName~='weapon_kit_binoculars' or def.nativeWeaponName~='WEAPON_KIT_BINOCULARS' or def.family~='binoculars' then
        return nil,'unsupported_native_binoculars_definition'
    end
    return {id=def.id,itemName=def.itemName,nativeWeaponName=def.nativeWeaponName,
        family='binoculars',slot='utility',equipmentSlot='weapon_utility_tertiary',
        usesAmmunition=false,nativeGrantAmount=0}
end
