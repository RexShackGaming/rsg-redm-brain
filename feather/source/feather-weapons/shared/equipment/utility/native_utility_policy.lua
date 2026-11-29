-- Common definition shape for zero-ammunition utility carriers.
-- Individual policies retain identity, assignment and refusal contracts.
WeaponNativeUtilityPolicy={}
function WeaponNativeUtilityPolicy.ValidateDefinition(def)
    return type(def)=='table' and def.kind=='weapon' and def.slot=='utility'
        and def.usesAmmunition==false and def.capacity==0 and def.ammunitionType==nil
        and def.multiTypeAmmunition~=true
        and type(def.ammunitionTypes)=='table' and next(def.ammunitionTypes)==nil
        and (def.nativeGrantAmount==nil or def.nativeGrantAmount==0)
        and type(def.condition)=='table' and def.condition.minimum==0
        and def.condition.maximum==100 and def.condition.equipMinimum==1
        and type(def.policies)=='table' and def.policies.serialRequired==true
        and type(def.attachmentSlots)=='table' and next(def.attachmentSlots)==nil
        and type(def.attachmentDefaults)=='table' and next(def.attachmentDefaults)==nil
end
