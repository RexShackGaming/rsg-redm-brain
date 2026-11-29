-- Pure profile: loading alone is not permission or native creation.
-- Preserve original combined viewing/wheel evidence and separate carrier identity.
WeaponNativeFishingRodPolicy={}
function WeaponNativeFishingRodPolicy.Resolve(def)
    if not WeaponNativeUtilityPolicy.ValidateDefinition(def)
        or def.id~='utility_fishing_rod' or def.itemName~='weapon_fishingrod' or def.nativeWeaponName~='WEAPON_FISHINGROD' or def.family~='fishing_rod' then
        return nil,'unsupported_native_fishing_rod_definition'
    end
    return {id=def.id,itemName=def.itemName,nativeWeaponName=def.nativeWeaponName,
        family='fishing_rod',ownershipGroup='fishing_rod',slot='utility',
        equipmentSlot='weapon_utility_octonary',usesAmmunition=false,nativeGrantAmount=0}
end

