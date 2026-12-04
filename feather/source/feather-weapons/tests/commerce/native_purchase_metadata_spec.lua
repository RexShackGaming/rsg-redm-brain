Config={DevMode=false,NativeAlphaRuntime=true,CharacterAmmunitionEnabled=true,
 CharacterAmmoTransportEnabled=true,NativeAlphaLifecycleWearEnabled=true,AmmunitionPools={enabled=false},Escrow={maxTotal=200}}
for _,path in ipairs({'shared/constants.lua','shared/definitions/ammunition.lua','shared/definitions/weapons.lua',
 'shared/validation.lua','shared/ammunition/character_ammunition_item.lua'}) do dofile(path) end
WeaponResult={Ok=function(v) return {ok=true,value=v} end,
 Error=function(c,m) return {ok=false,error={code=c,message=m}} end}
WeaponErrors={AUTHORIZATION_INVALID='denied',ITEM_INVALID='invalid'}
local current,stopping,epoch=true,false,'epoch'
CoreAdapter={NormalizeCharacterId=function(v) return type(v)=='string' and v or nil end,
 IsSessionCurrent=function() return current end}
WeaponCharacterAmmoDispatcher={Status=function() return {phase='active',identity={characterId='buyer',sessionId='session',epoch=epoch}} end}
WeaponCharacterAmmoInventoryProvider={Status=function() return 'ready' end}
WeaponProvenanceService={IsReady=function() return true end}
WeaponNativeEquipmentBindings={IsStopping=function() return stopping end}
WeaponCharacterAmmoPolicy={Build=function() return {weapons={revolver_cattleman={}}} end}
GetResourceState=function() return 'stopped' end
GetConvarInt=function(_,default) return default end
dofile('shared/equipment/native_melee_catalog.lua')
dofile('shared/equipment/native_knife.lua')
exports=function() end
DefinitionRegistry={ValidateAttachmentSet=function() return WeaponResult.Ok(true) end}
dofile('server/services/metadata.lua')
dofile('server/services/ownership/issuance.lua')
local context={characterId='buyer',targetSource=3,sessionId='session',epoch='epoch'}
local request={orderId='00000000-0000-4000-8000-000000000001',itemName='weapon_revolver_cattleman',currency='dollars',total=12500}
assert(IssuanceService.PurchaseAvailable() and not IssuanceService.NativeAvailable(),
 'normal purchase metadata does not unlock developer grants')
local first=IssuanceService.PreparePurchase(context,request)
assert(first.ok and first.value.metadata.condition==100 and first.value.metadata.quality==100)
assert(first.value.metadata.provenance.reference==request.orderId and first.value.metadata.provenance.type=='purchase')
assert(first.value.metadata.ammo.ownership=='character' and first.value.metadata.ammo.clip==nil)
local second=IssuanceService.PreparePurchase(context,request)
assert(second.ok and second.value.fingerprint==first.value.fingerprint and second.value.metadata.serialNumber~=first.value.metadata.serialNumber,
 'receipt payload identity excludes generated serial/time; outcome must be committed once by coordinator')
for _,key in ipairs({'knife','machete','hammer','cleaver','hatchet'}) do
 local meleeRequest={orderId=request.orderId,itemName='weapon_melee_'..key,currency='dollars',total=100}
 local purchased=IssuanceService.PreparePurchase(context,meleeRequest)
 assert(purchased.ok,purchased.error and purchased.error.message)
 local m=purchased.value.metadata
 assert(m.weaponDefinitionId=='melee_'..key and m.condition==100 and m.ammo==nil and m.maintenance==nil)
 assert(m.provenance.type=='purchase' and m.provenance.reference==request.orderId and #m.serialNumber>0)
end
assert(not IssuanceService.PurchaseDefinition('weapon_thrown_tomahawk'))

dofile('shared/equipment/utility/native_utility_policy.lua')
dofile('shared/equipment/utility/native_lasso_policy.lua')
dofile('shared/equipment/utility/native_utility_catalog.lua')
dofile('shared/equipment/utility/native_utility_item.lua')
local originalConvar=GetConvarInt
GetConvarInt=function(name,default)
 if name=='feather_native_utility' or name=='feather_native_lasso_reinforced' then return 1 end
 return default
end
for _,entry in ipairs({{'utility_lasso','weapon_lasso'},{'utility_lasso_reinforced','weapon_lasso_reinforced'}}) do
 local purchase=IssuanceService.PreparePurchase(context,{orderId=request.orderId,itemName=entry[2],currency='dollars',total=200})
 assert(purchase.ok,purchase.error and purchase.error.message)
 local metadata=purchase.value.metadata
 assert(metadata.weaponDefinitionId==entry[1] and metadata.ammo==nil and metadata.maintenance==nil)
 assert(metadata.condition==100 and metadata.provenance.type=='purchase' and metadata.provenance.reference==request.orderId)
end
assert(not IssuanceService.PurchaseDefinition('weapon_kit_binoculars'),'other utilities remain outside commerce admission')
for _,name in ipairs({'native_davy_lantern_policy','native_binoculars_policy','native_camera_policy',
 'native_advanced_camera_policy','native_improved_binoculars_policy','native_metal_detector_policy','native_fishing_rod_policy'}) do dofile('shared/equipment/utility/'..name..'.lua') end
GetConvarInt=function() return 1 end
for _,entry in ipairs({{'utility_binoculars_improved','weapon_kit_binoculars_improved'},
 {'utility_camera_advanced','weapon_kit_camera_advanced'},{'utility_camera','weapon_kit_camera'},
 {'utility_binoculars','weapon_kit_binoculars'},{'utility_davy_lantern','weapon_melee_davy_lantern'},
 {'utility_metal_detector','weapon_kit_metal_detector'},{'utility_fishing_rod','weapon_fishingrod'}}) do
 local purchase=IssuanceService.PreparePurchase(context,{orderId=request.orderId,itemName=entry[2],currency='dollars',total=1000})
 assert(purchase.ok,purchase.error and purchase.error.message)
 assert(purchase.value.metadata.weaponDefinitionId==entry[1] and purchase.value.metadata.ammo==nil)
 assert(purchase.value.metadata.condition==100 and purchase.value.metadata.provenance.type=='purchase')
end
assert(not WeaponNativeUtilityCatalog.PurchaseProfile({id='utility_unknown'}),'unknown utility cannot enter commerce')
GetConvarInt=originalConvar
assert(IssuanceService.PurchaseDefinition('weapon_lasso'),'unset utility switches default on')
GetConvarInt=function() return 0 end
assert(not IssuanceService.PurchaseDefinition('weapon_lasso'),'disabled utility support refuses purchases')
assert(not IssuanceService.PurchaseDefinition('weapon_lasso_reinforced'))
assert(not IssuanceService.PurchaseDefinition('weapon_kit_binoculars_improved'))
assert(not IssuanceService.PurchaseDefinition('weapon_kit_camera_advanced'))
GetConvarInt=originalConvar
dofile('shared/equipment/throwables/native_throwable_policy.lua');dofile('shared/equipment/throwables/native_throwable_item.lua')
Config.NativeThrowableUnitsEnabled=true
local tomahawk=IssuanceService.PreparePurchase(context,{orderId=request.orderId,itemName='weapon_thrown_tomahawk',currency='dollars',total=100})
assert(tomahawk.ok and tomahawk.value.metadata.weaponDefinitionId=='throwable_tomahawk')
assert(tomahawk.value.metadata.provenance.type=='purchase' and tomahawk.value.metadata.provenance.reference==request.orderId)
assert(tomahawk.value.metadata.ammo.quantity==nil and tomahawk.value.metadata.maintenance==nil,
 'one paid physical instance, no ammunition or carrier quantity grant')
Config.NativeThrowableUnitsEnabled=false
assert(not IssuanceService.PurchaseDefinition('weapon_thrown_tomahawk'),'staged physical purchases disabled by default')
local defaults=GetConvarInt
GetConvarInt=function() return 0 end
assert(not IssuanceService.PurchaseDefinition('weapon_melee_knife'),'explicit disable cannot issue unusable melee')
GetConvarInt=defaults
stopping=true;assert(not IssuanceService.PreparePurchase(context,request).ok);stopping=false
current=false;assert(not IssuanceService.PreparePurchase(context,request).ok);current=true
epoch='other';assert(not IssuanceService.PreparePurchase(context,request).ok);epoch='epoch'
request.itemName='weapon_unknown';assert(not IssuanceService.PreparePurchase(context,request).ok)
request.itemName='weapon_revolver_cattleman';request.total=-1;assert(not IssuanceService.PreparePurchase(context,request).ok)
request.total=12500;request.ammo={clip=6};assert(not IssuanceService.PreparePurchase(context,request).ok)
print('Normal purchase metadata PASS (DevMode=false, admitted pristine/serial/provenance data, identity binding, no grants or payment)')

-- The owning provenance service stages its event on the supplied transaction.
local ddl, inserts, savedFact, failedInsert = 0, 0
DB={exec=function() ddl=ddl+1 end,insert=function() error('standalone insert forbidden in checkout') end}
json={encode=function(value) savedFact=value;return 'fact' end}
dofile('server/services/ownership/provenance.lua')
assert(WeaponProvenanceService.Start().ok and ddl==1)
local order={order_id=first.value.requestId,source_resource='feather-shops',quantity=1,
 item_name=first.value.itemName,buyer_character_id='buyer'}
local function query(sql,p)
 assert(sql:find('INSERT INTO `feather_weapon_events`',1,true) and p.n==15)
 assert(p[1]==101 and p[2]==first.value.metadata.serialNumber and p[3]==first.value.definitionId)
 assert(p[4]=='issuance' and p[5]=='purchase' and p[6]=='buyer' and p[7]==nil and p[8]=='buyer')
 assert(p[9]==nil and p[10]==2 and p[12]=='feather-shops' and p[13]==order.order_id)
 inserts=inserts+1
 if failedInsert then error('SQL failure') end
 return {insertId=88}
end
local staged=WeaponProvenanceService.StagePurchase(query,order,first.value,2,101)
assert(staged.ok and staged.value.eventId==88 and inserts==1)
assert(savedFact.operation=='purchase' and savedFact.toInventoryId==2)
order.buyer_character_id='other'
assert(not WeaponProvenanceService.StagePurchase(query,order,first.value,2,101).ok and inserts==1)
order.buyer_character_id='buyer';order.quantity=2
assert(not WeaponProvenanceService.StagePurchase(query,order,first.value,2,101).ok and inserts==1)
order.quantity=1;failedInsert=true
assert(not WeaponProvenanceService.StagePurchase(query,order,first.value,2,101).ok and inserts==2)
failedInsert=false
local cfx=setmetatable({__cfx_functionReference='checkout-query'},{__call=function(_,...) return query(...) end})
assert(WeaponProvenanceService.StagePurchase(cfx,order,first.value,2,101).ok and inserts==3)
print('Purchase provenance participant PASS (one SQL call, same-connection callback, NULL binding, buyer/order scope, SQL failure, CFX methods)')
