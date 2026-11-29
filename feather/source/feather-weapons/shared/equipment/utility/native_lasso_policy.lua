-- Staged family policy only; NOT manifest-loaded or runtime admission.
-- Original tested wheel behavior requires explicit unequip before switching.
WeaponNativeLassoPolicy={}
local P=WeaponNativeLassoPolicy
local profiles={
    utility_lasso={itemName='weapon_lasso',nativeWeaponName='WEAPON_LASSO'},
    utility_lasso_reinforced={itemName='weapon_lasso_reinforced',nativeWeaponName='WEAPON_LASSO_REINFORCED'},
}
local order={'utility','utility_secondary','utility_tertiary','utility_quaternary',
    'utility_quinary','utility_senary','utility_septenary','utility_octonary'}
function P.Resolve(def)
    local p=type(def)=='table' and profiles[def.id]
    if not WeaponNativeUtilityPolicy.ValidateDefinition(def) or not p
        or def.itemName~=p.itemName or def.nativeWeaponName~=p.nativeWeaponName or def.family~='lasso' then
        return nil,'unsupported_native_lasso_definition'
    end
    return {id=def.id,itemName=p.itemName,nativeWeaponName=p.nativeWeaponName,usesAmmunition=false,nativeGrantAmount=0}
end
-- Caller supplies a trusted owned snapshot; this checks family coexistence only,
-- not metadata/session/Inventory ownership or permission to create a native copy.
function P.ValidateAssignments(equipment,catalog)
    if type(equipment)~='table' or type(catalog)~='table' or type(catalog.weapons)~='table' then
        return nil,'lasso_assignments_required'
    end
    local selected,seen=nil,{}
    for _,slot in ipairs(order) do
        seen[slot]=true
        local row=equipment[slot]
        if row~=nil then
            local def=type(row)=='table' and type(row.metadata)=='table' and catalog.weapons[row.metadata.weaponDefinitionId]
            if not def then return nil,'utility_definition_required' end
            if def.family=='lasso' then
                local profile,why=P.Resolve(def)
                if not profile or row.itemName~=profile.itemName then return nil,why or 'lasso_item_mismatch' end
                if selected then return nil,'one_equipped_lasso_required' end
                selected={slot=slot,equipmentSlot='weapon_'..slot,definitionId=profile.id}
            end
        end
    end
    for slot in pairs(equipment) do if not seen[slot] then return nil,'unsupported_utility_slot' end end
    return selected or false -- no reconciliation/deletion of conflicting items
end
