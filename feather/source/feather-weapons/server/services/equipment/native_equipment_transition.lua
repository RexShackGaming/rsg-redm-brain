-- Normal-host composition only. Component files declare factories first;
-- this file installs the same server routes once, after all factories exist.
local function Install()
    local equipmentContext={sequence=0}
    local support=WeaponNativeEquipmentSupport
    local copy,denied,identity,same=support.Copy,support.Denied,support.Identity,support.Same
    WeaponNativeEquipmentBindings={}
    WeaponNativeEquipmentBindings.RecoveryContract=1
    local pending={}
    local pickupRequests,pickupHistory={},{}
    local function nativeCollectionEnabled()
        return Config.NativeThrowableNativeCollectionContract==1 and type(GetConvarInt)=='function'
            and GetConvarInt('feather_native_paid_collection',0)==1
    end
    local function pickupCurrent(target,bound)
        local request=pickupRequests[target]
        if not request or not same(request.identity,bound) or (request.native and not nativeCollectionEnabled()) then return false end
        local ok,value=pcall(request.current)
        return ok and value==true
    end
    local stopping={}

    local function enabled()
        return Config.NativeAlphaRuntime==true
            and Config.CharacterAmmunitionEnabled==true and Config.CharacterAmmoTransportEnabled==true
    end
    local function proofInactive()
        local state=GetResourceState('feather-weapons-native-proof')
        return state=='missing' or state=='stopped'
    end
    local attachmentDisconnect={}
    local function attachmentEnabled()
        return enabled() and Config.NativeAlphaLifecycleWearEnabled==true and type(GetConvarInt)=='function'
            and GetConvarInt('feather_native_attachment_transactions',1)==1
            and GetConvarInt('feather_native_saved_attachments',1)==1 and GetConvarInt('feather_native_guid_ownership',1)==1
    end
    local uiPending={}
    local wearPending={}
    local periodicIntent={}
    local logoutPending={}
    local function replyLogout(target,result)
        local request=logoutPending[target]
        if not request then return end
        logoutPending[target]=nil
        if type(result)=='table' and result.ok==false then
            print('[WeaponNativeLogoutCheckpoint] REFUSED '..tostring(result.error and result.error.code or result.code or 'unknown'))
        end
        TriggerClientEvent('feather-weapons:client:native-logout-wear-result',target,request.id,request.scope,result)
    end
    local uiRates={}

    equipmentContext.copy=copy
    equipmentContext.denied=denied
    equipmentContext.identity=identity
    equipmentContext.same=same
    equipmentContext.pending=pending
    equipmentContext.pickupRequests=pickupRequests
    equipmentContext.pickupHistory=pickupHistory
    equipmentContext.nativeCollectionEnabled=nativeCollectionEnabled
    equipmentContext.pickupCurrent=pickupCurrent
    equipmentContext.stopping=stopping
    equipmentContext.enabled=enabled
    equipmentContext.proofInactive=proofInactive
    equipmentContext.attachmentDisconnect=attachmentDisconnect
    equipmentContext.attachmentEnabled=attachmentEnabled
    equipmentContext.uiPending=uiPending
    equipmentContext.wearPending=wearPending
    equipmentContext.periodicIntent=periodicIntent
    equipmentContext.logoutPending=logoutPending
    equipmentContext.replyLogout=replyLogout
    equipmentContext.uiRates=uiRates

    equipmentContext.adapters=WeaponNativeEquipmentAdapters.New(equipmentContext)
    equipmentContext.coordinator=assert(WeaponNativeEquipmentTransition.New(equipmentContext.adapters))
    WeaponNativeEquipmentDiagnostics.InstallAcceptance(equipmentContext)
    WeaponNativeEquipmentDiagnostics.InstallAudits(equipmentContext)
    WeaponNativeEquipmentUI.Install(equipmentContext)
    WeaponNativeEquipmentLifecycle.Install(equipmentContext)
    WeaponNativeEquipmentDiagnostics.InstallEquipmentCommands(equipmentContext)
    WeaponNativeShutdownDrain.Install(equipmentContext)
    WeaponNativeEquipmentDiagnostics.InstallCustomizationCommands(equipmentContext)
    WeaponNativeEquipmentMaintenance.Install(equipmentContext)
    WeaponNativeEquipmentLifecycle.InstallRetirement(equipmentContext)
end
if type(RegisterNetEvent)=='function' and type(RegisterCommand)=='function' then Install() end
