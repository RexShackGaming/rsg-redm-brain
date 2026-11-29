-- Pure profile: loading alone is not permission or native creation.
-- Preserve original combined viewing/wheel evidence and separate carrier identity.
WeaponNativeImprovedBinocularsPolicy={}
function WeaponNativeImprovedBinocularsPolicy.Resolve(def)
    if not WeaponNativeUtilityPolicy.ValidateDefinition(def)
        or def.id~='utility_binoculars_improved' or def.itemName~='weapon_kit_binoculars_improved' or def.nativeWeaponName~='WEAPON_KIT_BINOCULARS_IMPROVED' or def.family~='binoculars' then
        return nil,'unsupported_native_improved_binoculars_definition'
    end
    return {id=def.id,itemName=def.itemName,nativeWeaponName=def.nativeWeaponName,
        family='binoculars',ownershipGroup='binoculars_improved',slot='utility',
        equipmentSlot='weapon_utility_senary',usesAmmunition=false,nativeGrantAmount=0}
end
