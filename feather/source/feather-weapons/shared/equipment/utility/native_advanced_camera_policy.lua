-- Pure profile: loading alone is not runtime admission or photography.
-- Both cameras coexisted in the original gate. Preserve their separate carriers.
WeaponNativeAdvancedCameraPolicy={}
function WeaponNativeAdvancedCameraPolicy.Resolve(def)
    if not WeaponNativeUtilityPolicy.ValidateDefinition(def)
        or def.id~='utility_camera_advanced' or def.itemName~='weapon_kit_camera_advanced' or def.nativeWeaponName~='WEAPON_KIT_CAMERA_ADVANCED' or def.family~='camera' then
        return nil,'unsupported_native_advanced_camera_definition'
    end
    return {id=def.id,itemName=def.itemName,nativeWeaponName=def.nativeWeaponName,
        family='camera',ownershipGroup='camera_advanced',slot='utility',
        equipmentSlot='weapon_utility_quinary',usesAmmunition=false,nativeGrantAmount=0}
end
