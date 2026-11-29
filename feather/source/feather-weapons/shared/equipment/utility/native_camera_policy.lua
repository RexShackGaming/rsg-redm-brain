-- Pure profile: manifest loading alone does not enable runtime admission.
-- Equipment carrier only: no camera controls, film, shutter or photo storage.
WeaponNativeCameraPolicy={}
function WeaponNativeCameraPolicy.Resolve(def)
    if not WeaponNativeUtilityPolicy.ValidateDefinition(def)
        or def.id~='utility_camera' or def.itemName~='weapon_kit_camera' or def.nativeWeaponName~='WEAPON_KIT_CAMERA' or def.family~='camera' then
        return nil,'unsupported_native_camera_definition'
    end
    return {id=def.id,itemName=def.itemName,nativeWeaponName=def.nativeWeaponName,
        family='camera',slot='utility',equipmentSlot='weapon_utility_quaternary',
        usesAmmunition=false,nativeGrantAmount=0}
end
