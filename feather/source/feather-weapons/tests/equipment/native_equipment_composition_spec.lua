
local observed={}
Config={NativeThrowableQuantityOnly=true}
GetGameTimer=function() return 0 end
GetPlayers=function() return {} end
CreateThread=function() observed[#observed+1]='thread' end
RegisterNetEvent=function(name) observed[#observed+1]='event:'..name end
RegisterCommand=function(name) observed[#observed+1]='command:'..name end
AddEventHandler=function(name) observed[#observed+1]='handler:'..name end
exports=function(name) observed[#observed+1]='export:'..name end

local file=assert(io.open('fxmanifest.lua','r'));local manifest=file:read('*a');file:close()
local server=assert(manifest:match('server_scripts%s*{(.-)}'))
for path in server:gmatch("'([^']+)'") do
    path=path:gsub('^/','')
    if path:match('^server/services/equipment/transitions/') then dofile(path) end
end
assert(#observed==0,'component declarations must not register routes or start threads')
dofile('server/services/equipment/native_equipment_transition.lua')
local expected={
    'export:ReadNativeMaintenanceAuditSpec',
    'export:ReadNativeRepairAuditSpec',
    'event:feather-weapons:server:native-equipment-ui',
    'export:ValidateNativeEquipmentCommit',
    'event:feather-weapons:server:native-equipment-released',
    'event:feather-weapons:server:native-logout-wear',
    'event:feather-weapons:server:native-equipment-restored',
    'command:WeaponNativeEquipmentDryRun',
    'command:WeaponNativeOverlapProbe',
    'command:WeaponNativeEquipmentChange',
    'command:WeaponNativePrepareStop',
    'command:WeaponNativePrepareStopAll',
    'command:WeaponNativeShutdownStatus',
    'command:WeaponNativeRepair',
    'command:WeaponNativeRepairStatus',
    'command:WeaponNativeAttachmentChange',
    'command:WeaponNativeArmAttachmentDisconnect',
    'command:WeaponNativeAttachmentStatus',
    'command:WeaponNativeMaintenanceCheckpoint',
    'event:feather-weapons:server:native-maintenance-report',
    'command:WeaponNativePeriodicWearStatus',
    'thread',
    'handler:core.session.left.v1',
    'handler:playerDropped',
}
assert(#observed==#expected,'no route, export or sampler may be lost or duplicated')
for index,name in ipairs(expected) do assert(observed[index]==name,'registration order changed: '..index) end
assert(WeaponNativeEquipmentBindings.RecoveryContract==1)
print('PASS equipment composition: inert components, unchanged public registration sequence, one sampler and recovery contract')
