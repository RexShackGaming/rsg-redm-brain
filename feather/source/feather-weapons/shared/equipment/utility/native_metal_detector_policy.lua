-- Pure profile: loading alone is not permission or native creation.
-- Preserve original combined viewing/wheel evidence and separate carrier identity.
WeaponNativeMetalDetectorPolicy={}
function WeaponNativeMetalDetectorPolicy.Resolve(def)
    if not WeaponNativeUtilityPolicy.ValidateDefinition(def)
        or def.id~='utility_metal_detector' or def.itemName~='weapon_kit_metal_detector' or def.nativeWeaponName~='WEAPON_KIT_METAL_DETECTOR' or def.family~='metal_detector' then
        return nil,'unsupported_native_metal_detector_definition'
    end
    return {id=def.id,itemName=def.itemName,nativeWeaponName=def.nativeWeaponName,
        family='metal_detector',ownershipGroup='metal_detector',slot='utility',
        equipmentSlot='weapon_utility_septenary',usesAmmunition=false,nativeGrantAmount=0}
end

