-- Sealed release, logout and restore acknowledgements.
WeaponNativeEquipmentLifecycle=WeaponNativeEquipmentLifecycle or {}
function WeaponNativeEquipmentLifecycle.Install(equipmentContext)
    local copy=equipmentContext.copy
    local denied=equipmentContext.denied
    local identity=equipmentContext.identity
    local same=equipmentContext.same
    local pending=equipmentContext.pending
    local pickupRequests=equipmentContext.pickupRequests
    local pickupHistory=equipmentContext.pickupHistory
    local pickupCurrent=equipmentContext.pickupCurrent
    local stopping=equipmentContext.stopping
    local enabled=equipmentContext.enabled
    local proofInactive=equipmentContext.proofInactive
    local attachmentEnabled=equipmentContext.attachmentEnabled
    local logoutPending=equipmentContext.logoutPending
    local replyLogout=equipmentContext.replyLogout
    local replyUI=equipmentContext.replyUI
    local allowUI=equipmentContext.allowUI
    function WeaponNativeEquipmentBindings.Attach(source,bundle)
        local request=pending[source]
        local state=equipmentContext.coordinator.Status(source)
        if request and state and state.phase=='rebuilding' then
            bundle.equipmentTransition={ticket=request.ticket,oldEpoch=request.identity.epoch}
        end
    end
    function WeaponNativeEquipmentBindings.IsStopping(source) return stopping[source]~=nil or (equipmentContext.drain and equipmentContext.drain.IsLatched()) or false end
    exports('ValidateNativeEquipmentCommit',function(context,spec)
        -- Inventory cannot manufacture or reuse an intent after the writing phase.
        return GetInvokingResource()=='feather-inventory' and enabled()
            and type(spec)=='table' and (spec.action=='equip' or spec.action=='unequip' or spec.action=='move' or spec.action=='unequip_primary'
                or (spec.action=='throwable-funding' and WeaponNativeThrowablePolicy and WeaponNativeThrowablePolicy.Enabled())
                or (spec.action=='throwable-pickup' and WeaponNativeThrowablePolicy and WeaponNativeThrowablePolicy.UnitsEnabled()
                    and pickupCurrent(context.actorSource,context))
                or (spec.action=='repair' and Config.NativeAlphaRepairEnabled==true)
                or (spec.action=='maintenance' and Config.NativeAlphaMaintenanceEnabled==true)
                or ((spec.action=='attachment-install' or spec.action=='attachment-remove') and attachmentEnabled()
                    and type(spec.before)=='table' and WeaponNativeAttachmentMappings.Resolve(
                        WeaponDefinitionCatalog.weapons[spec.before.weaponDefinitionId],WeaponDefinitionCatalog.attachments[spec.attachmentId],true)~=nil)
                or (spec.action=='shutdown' and spec.lifecycleSnapshot~=nil and Config.NativeAlphaLifecycleWearEnabled==true))
            -- Shutdown wear is a metadata-only reserved commit, not equipment removal.
            and (spec.lifecycleSnapshot==nil or Config.NativeAlphaLifecycleWearEnabled==true)
            and (spec.throwableUnits~=true or (WeaponNativeThrowablePolicy and WeaponNativeThrowablePolicy.UnitsEnabled
                and WeaponNativeThrowablePolicy.UnitsEnabled()))
            and (spec.periodic~=true or Config.NativeAlphaPeriodicWearEnabled==true)
            -- Maintenance uses the same exact reservation and released authority.
            and equipmentContext.coordinator.CanCommit(context,spec)==true
    end)
    RegisterNetEvent('feather-weapons:server:native-equipment-released',function(ticket,identity,success,wear)
        local playerSource=source
        if not enabled() then return end
        local request=pending[playerSource]
        if not request or ticket~=request.ticket or not same(identity,request.identity) then return end
        if success~=true then
            equipmentContext.coordinator.Cancel(playerSource,request.identity.sessionId)
            replyLogout(playerSource,denied('logout_wear_release_failed_no_retry'))
            replyUI(playerSource,denied('equipment_release_failed_no_retry'))
            return print('[WeaponNativeEquipmentDryRun] FAIL client release refused; ownership retained')
        end
        local cleanWear
        if request.collectWear then
            if type(wear)~='table' or wear.epoch~=request.identity.epoch or type(wear.items)~='table' then
                return print('[WeaponNativeEquipmentTransition] FAIL final wear report missing; no commit requested')
            end
            cleanWear={epoch=wear.epoch,items={}}
            local count=0
            for index,item in pairs(wear.items) do
                count=count+1
                if count>4 or type(index)~='number' or index<1 or index>4 or index%1~=0 or type(item)~='table'
                    or type(item.itemInstanceId)~='number' or item.itemInstanceId<1 or item.itemInstanceId%1~=0 or item.itemInstanceId==math.huge
                    or type(item.itemRevision)~='number' or item.itemRevision<0 or item.itemRevision%1~=0 or item.itemRevision==math.huge
                    or type(item.maintenance)~='table' then return print('[WeaponNativeEquipmentTransition] FAIL invalid final wear report; no commit requested') end
                local maintenance={}
                for _,key in ipairs({'degradation','permanentDegradation','damage','dirt','soot'}) do
                    local v=item.maintenance[key]
                    if type(v)~='number' or v~=v or v<0 or v>1 then return print('[WeaponNativeEquipmentTransition] FAIL invalid final wear values; no commit requested') end
                    maintenance[key]=v
                end
                cleanWear.items[index]={itemInstanceId=item.itemInstanceId,itemRevision=item.itemRevision,maintenance=maintenance}
            end
        end
        local result=equipmentContext.coordinator.Released(playerSource,ticket,identity,cleanWear)
        if result.ok and result.value.phase=='parked' then
            pending[playerSource]=nil
            replyLogout(playerSource,{ok=true,value={released=true}})
            print('[WeaponNativePrepareStop] PASS final seal/owned cleanup/server release; ready to stop resource; no equipment/ammo economic writes')
        end
        if not result.ok then
            if request.periodic then equipmentContext.periodic.Complete(playerSource,request.identity,'commit_or_rebuild_refused') end
            replyLogout(playerSource,result)
            replyUI(playerSource,result)
            local state=equipmentContext.coordinator.Status(playerSource)
            print('[WeaponNativeEquipmentTransition] FAIL '..tostring(result.error.code)
                ..' commitOutcome='..tostring(state and state.commitOutcome or 'not_started')
                ..' committed='..tostring(state and state.committed==true)
                ..' rebuildReason='..tostring(state and state.rebuildReason))
        end
    end)
    RegisterNetEvent('feather-weapons:server:native-logout-wear',function(id,scope)
        local target=source
        if not enabled() or Config.NativeAlphaLifecycleWearEnabled~=true
            or not proofInactive()
            or type(id)~='string' or #id<1 or #id>128 or not identity(scope)
            or logoutPending[target] then return end
        local bound={characterId=scope.characterId,sessionId=scope.sessionId,epoch=scope.epoch}
        if not allowUI(target,'change') then
            TriggerClientEvent('feather-weapons:client:native-logout-wear-result',target,id,bound,denied('logout_wear_rate_limited')); return
        end
        local request={id=id,scope=bound}
        logoutPending[target]=request -- reserve before Core/Inventory preflight yields
        local called,result=pcall(equipmentContext.coordinator.Begin,target,{action='shutdown',scope=bound})
        if logoutPending[target]~=request then return end
        if not called or not result or not result.ok then
            replyLogout(target,(called and type(result)=='table') and result or denied('logout_wear_request_uncertain_no_retry')); return
        end
        SetTimeout(45000,function()
            if logoutPending[target]==request then
                equipmentContext.coordinator.Cancel(target,bound.sessionId)
                replyLogout(target,denied('logout_wear_timeout_no_retry'))
            end
        end)
    end)
    RegisterNetEvent('feather-weapons:server:native-equipment-restored',function(ticket,identity)
        local playerSource=source
        if not enabled() then return end
        local result=equipmentContext.coordinator.Restored(playerSource,ticket,identity)
        if result.ok then
            if pending[playerSource] and pending[playerSource].periodic then
                equipmentContext.periodic.Complete(playerSource,pending[playerSource].identity,'persisted')
                print('[WeaponNativePeriodicWear] PASS changed wear persisted/restored; no ammo/material economic writes')
            end
            local repair=pending[playerSource] and pending[playerSource].action=='repair'
            local funding=pending[playerSource] and pending[playerSource].action=='throwable-funding'
            local maintenance=pending[playerSource] and pending[playerSource].action=='maintenance'
            local attachment=pending[playerSource] and (pending[playerSource].action=='attachment-install' or pending[playerSource].action=='attachment-remove')
            local physicalUnits=pending[playerSource] and pending[playerSource].physicalUnits==true
            local pickup=pickupRequests[playerSource]
            if pickup and pickup.receipt then
                pickup.restored=true;pickupHistory[playerSource]=pickup;pickupRequests[playerSource]=nil
            end
            pending[playerSource]=nil
            replyUI(playerSource,{ok=true,value={identity=copy(identity),phase='active',refreshInventory=physicalUnits or nil}})
            local state=equipmentContext.coordinator.Status(playerSource)
            print(funding and '[WeaponNativeThrowableFunding] PASS loose-ammo/character-ledger transaction/fresh same-session restore; no pickup credits'
                or attachment and '[WeaponNativeAttachmentChange] PASS attachment payment/metadata CAS/fresh same-session restore; no ammo economic writes'
                or maintenance and '[WeaponNativeMaintenanceCheckpoint] PASS monotonic wear CAS/fresh same-session restore; no ammo/material economic writes'
                or repair and '[WeaponNativeRepair] PASS material payment/metadata CAS/fresh same-session restore; no ammo economic writes'
                or state.committed and '[WeaponNativeEquipmentChange] PASS conditional equipment commit/fresh same-session restore; no ammo economic writes'
                or '[WeaponNativeEquipmentDryRun] PASS final seal/owned cleanup/server release/fresh same-session restore; no equipment/ammo economic writes')
        end
    end)


end
function WeaponNativeEquipmentLifecycle.InstallRetirement(equipmentContext)
    local denied=equipmentContext.denied
    local identity=equipmentContext.identity
    local pending=equipmentContext.pending
    local stopping=equipmentContext.stopping
    local enabled=equipmentContext.enabled
    local attachmentDisconnect=equipmentContext.attachmentDisconnect
    local uiPending=equipmentContext.uiPending
    local wearPending=equipmentContext.wearPending
    local periodicIntent=equipmentContext.periodicIntent
    local logoutPending=equipmentContext.logoutPending
    local replyLogout=equipmentContext.replyLogout
    local uiRates=equipmentContext.uiRates
    local replyUI=equipmentContext.replyUI
    function WeaponNativeEquipmentBindings.RetireSession(target,sessionId)
        if type(target)=='number' and type(sessionId)=='string' then
            if attachmentDisconnect[target] and attachmentDisconnect[target].identity.sessionId==sessionId then attachmentDisconnect[target]=nil end
            local session={source=target,sessionId=sessionId}
            equipmentContext.periodic.Forget(session.source,session.sessionId)
            if logoutPending[session.source] and logoutPending[session.source].scope.sessionId==session.sessionId then
                replyLogout(session.source,denied('logout_wear_session_closed_no_retry'))
            end
            equipmentContext.coordinator.Cancel(session.source,session.sessionId)
            equipmentContext.coordinator.Retire(session.source,session.sessionId)
            if pending[target] and pending[target].identity.sessionId==sessionId then pending[target]=nil end
            if periodicIntent[target] and periodicIntent[target].sessionId==sessionId then periodicIntent[target]=nil end
            if wearPending[session.source] and wearPending[session.source].identity.sessionId==session.sessionId then wearPending[session.source]=nil end
            if stopping[session.source] and stopping[session.source].sessionId==session.sessionId then stopping[session.source]=nil end
            local request=uiPending[session.source]
            if request and request.scope.sessionId==session.sessionId then replyUI(session.source,denied('equipment_session_closed_no_retry')) end
        end
    end
    function WeaponNativeEquipmentBindings.ReconcileSession(target,context)
        if not enabled() or type(context)~='table' or not WeaponNativeEnrollment.Allows(Config,context.characterId)
            or not CoreAdapter.IsSessionCurrent(target,context.sessionId,context.characterId) then return denied('recovery_session_required') end
        local state=equipmentContext.coordinator.Status(target)
        if state and not state.sessionId then return denied('recovery_transition_identity_pending') end
        if state and state.sessionId==context.sessionId and state.phase~='active' then return denied('recovery_same_session_release_required') end
        if state and state.sessionId~=context.sessionId then
            if not equipmentContext.coordinator.Retire(target,state.sessionId) then return denied('recovery_transition_still_current') end
            WeaponNativeEquipmentBindings.RetireSession(target,state.sessionId)
        end
        for _,map in ipairs({pending,wearPending,stopping,uiPending,logoutPending,periodicIntent}) do
            local value=map[target]
            local identity=value and (value.identity or value.scope or value)
            if identity and identity.sessionId and identity.sessionId~=context.sessionId then
                WeaponNativeEquipmentBindings.RetireSession(target,identity.sessionId)
            end
        end
        return {ok=true,value=true}
    end
    AddEventHandler('core.session.left.v1',function(session)
        if type(session)=='table' then WeaponNativeEquipmentBindings.RetireSession(session.source,session.sessionId) end
    end)
    AddEventHandler('playerDropped',function() equipmentContext.coordinator.Cancel(source); equipmentContext.periodic.Forget(source); periodicIntent[source]=nil; uiPending[source]=nil; uiRates[source]=nil; stopping[source]=nil; wearPending[source]=nil; logoutPending[source]=nil end)

end
