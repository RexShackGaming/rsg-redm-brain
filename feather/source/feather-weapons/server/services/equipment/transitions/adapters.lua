-- Canonical Inventory commit/rebuild ports; no independent state authority.
WeaponNativeEquipmentAdapters={}
function WeaponNativeEquipmentAdapters.New(equipmentContext)
    local copy=equipmentContext.copy
    local denied=equipmentContext.denied
    local identity=equipmentContext.identity
    local same=equipmentContext.same
    local pending=equipmentContext.pending
    local pickupRequests=equipmentContext.pickupRequests
    local pickupCurrent=equipmentContext.pickupCurrent
    local stopping=equipmentContext.stopping
    local enabled=equipmentContext.enabled
    local attachmentDisconnect=equipmentContext.attachmentDisconnect
    local attachmentEnabled=equipmentContext.attachmentEnabled
    local periodicIntent=equipmentContext.periodicIntent
    return {
        enabled=enabled,
        prepare=WeaponNativeEquipmentPreparation.New(equipmentContext),
        current=function(source,identity)
            return enabled() and WeaponNativeEnrollment.Allows(Config,identity.characterId)
                and CoreAdapter.IsSessionCurrent(source,identity.sessionId,identity.characterId)==true
        end,
        released=function(source,identity)
            local state=WeaponCharacterAmmoDispatcher.Status(source)
            return state and state.phase=='released' and not state.busy and same(state.identity,identity) or false
        end,
        ticket=function(source) equipmentContext.sequence=equipmentContext.sequence+1; return ('equipment:%s:%s:%s'):format(source,GetGameTimer(),equipmentContext.sequence) end,
        requestRelease=function(source,request)
            pending[source]=copy(request)
            if periodicIntent[source] and same(periodicIntent[source],request.identity) then pending[source].periodic=true end
            TriggerClientEvent('feather-weapons:client:native-equipment-release',source,request)
            local deadline=WeaponGuidAcceptanceServer and WeaponGuidAcceptanceServer.Timeout(source) or 45000
            SetTimeout(deadline,function()
                if pending[source] and pending[source].ticket==request.ticket then
                    local state=equipmentContext.coordinator.Status(source)
                    if state and state.phase~='active' then equipmentContext.coordinator.Cancel(source,request.identity.sessionId) end
                end
            end)
            return true
        end,
        finalizeSpec=function(context,spec,wear)
            if not spec.lifecycleSnapshot then return {ok=true,value=spec} end
            if Config.NativeAlphaLifecycleWearEnabled~=true then return denied('final_wear_gate_changed') end
            local changes,reason,detached=WeaponCharacterLifecycleWear.Plan(spec.lifecycleSnapshot,wear,WeaponDefinitionCatalog,context.epoch,true)
            if not changes then return denied(reason) end
            if next(detached or {}) and spec.brokenEquipmentContract~=1 then return denied('broken_equipment_inventory_update_required') end
            if detached and detached.weapon_offhand and detached.weapon_offhand.promote and spec.brokenPromotionContract~=1 then return denied('broken_promotion_inventory_update_required') end
            spec.lifecycleWear=changes
            spec.brokenEquipment=detached
            if spec.action=='throwable-pickup' then
                if not WeaponNativeThrowablePolicy.UnitsEnabled() or not pickupCurrent(context.actorSource,context) then return denied('pickup_reservation_changed') end
                local read=exports['feather-inventory']:GetCharacterFirearmRuntimeSnapshot(context,spec.limits)
                local value=read and read.ok and read.value
                if not value or type(value.pools)~='table' or not pickupCurrent(context.actorSource,context) then return denied('pickup_ledger_unavailable') end
                if spec.pickupContract==2 and value.pools.ammo_tomahawk_regular~=0 then return denied('native_pickup_empty_carry_required') end
                local binding=copy(spec.pickupBinding)
                binding.phase=nil;binding.kind=spec.pickupContract==2 and 'physical_throwable_native_claim' or 'physical_throwable_prompt_claim'
                binding.expectedRevision=value.revision;binding.expectedPools=copy(value.pools)
                binding.collector={characterId=context.characterId,sessionId=context.sessionId,epoch=context.epoch}
                spec.pickupClaim=binding
            end
            if spec.throwableUnits then
                if not WeaponNativeThrowablePolicy.UnitsEnabled() then return denied('physical_throwable_disabled') end
                local read=exports['feather-inventory']:ReadNativeEquipmentTransition(context,spec.unitItemId,spec.limits)
                if not read or not read.ok or type(read.value.expected)~='table' then return denied('throwable_units_equipment_changed') end
                for slot,row in pairs(read.value.expected) do
                    local prior=spec.expected[slot]
                    if not prior or prior.itemId~=row.itemId or prior.revision~=row.revision then return denied('throwable_units_equipment_changed') end
                end
                for slot in pairs(spec.expected) do if not read.value.expected[slot] then return denied('throwable_units_equipment_changed') end end
                local refreshed,why=WeaponNativeThrowableItem.PrepareUnits(read.value,WeaponDefinitionCatalog,
                    {characterId=context.characterId,sessionId=context.sessionId,epoch=context.epoch},
                    {action=spec.action,slot='weapon_throwable',itemId=spec.action=='equip' and spec.unitItemId or nil,
                        selectedItemId=spec.action=='unequip' and spec.unitItemId or nil})
                if not refreshed then return denied(why) end
                spec.unitStorage=refreshed.unitStorage
            end
            if spec.action=='throwable-funding' then
                -- Read only after final seal/release: a last throw may have advanced
                -- the durable ledger since equipment preflight.
                if not WeaponNativeThrowablePolicy.Enabled() then return denied('native_throwable_disabled') end
                local read=exports['feather-inventory']:GetCharacterFirearmRuntimeSnapshot(context,spec.limits)
                local snapshot=read and read.ok and read.value
                local approval=snapshot and WeaponNativeThrowableItem.Assigned(snapshot.throwableEquipment,
                    WeaponDefinitionCatalog,{characterId=context.characterId,sessionId=context.sessionId,epoch=context.epoch},spec.limits)
                if not approval or approval.row.id~=spec.throwableId or approval.row.revision~=spec.throwableRevision then
                    return denied('throwable_funding_assignment_changed')
                end
                spec.expectedRevision=snapshot.revision; spec.expectedPools=copy(snapshot.pools)
            end
            if spec.action=='attachment-install' or spec.action=='attachment-remove' then
                for _,change in ipairs(changes) do
                    if change.itemId==spec.itemId then
                        spec.after.condition=change.after.condition
                        spec.after.maintenance=copy(change.after.maintenance)
                    end
                end
            end
            return {ok=true,value=spec}
        end,
        commit=function(context,spec)
            if not equipmentContext.coordinator.CanCommit(context,spec) then return denied('equipment_commit_ticket_denied') end
            if spec.periodic and Config.NativeAlphaPeriodicWearEnabled~=true then return denied('native_periodic_wear_disabled') end
            if spec.action=='throwable-pickup' then
                if not WeaponNativeThrowablePolicy.UnitsEnabled() or not pickupCurrent(context.actorSource,context) then return denied('pickup_commit_reservation_changed') end
                local result
                if spec.pickupContract==2 then result=exports['feather-inventory']:CommitNativeThrowableNativePickup(context,spec)
                else result=exports['feather-inventory']:CommitNativeThrowablePromptPickup(context,spec) end
                local request=pickupRequests[context.actorSource]
                if result and result.ok and request and same(request.identity,context) then request.receipt=copy(result.value) end
                return result
            end
            if spec.action=='shutdown' then
                if spec.lifecycleSnapshot then
                    local result=exports['feather-inventory']:CommitNativeEquipmentTransition(context,spec)
                    if not result or not result.ok then return result or denied('final_wear_commit_uncertain') end
                end
                stopping[context.actorSource]={characterId=context.characterId,sessionId=context.sessionId,epoch=context.epoch}
                return {ok=true,value={unchanged=true}}
            end
            if spec.action=='dry-run' then return {ok=true,value={unchanged=true}} end
            if spec.utility==true then
                if GetConvarInt('feather_native_utility',0)~=1 or not WeaponNativeUtilityItem
                    or Config.NativeAlphaLifecycleWearEnabled~=true or not equipmentContext.coordinator.CanCommit(context,spec)
                    or (spec.lassoFamily and not WeaponNativeUtilityCatalog.ReinforcedEnabled())
                    or (spec.davyFamily and not WeaponNativeUtilityCatalog.DavyEnabled())
                    or (spec.binocularsFamily and not WeaponNativeUtilityCatalog.BinocularsEnabled())
                    or (spec.cameraFamily and not WeaponNativeUtilityCatalog.CameraEnabled())
                    or (spec.advancedCameraFamily and not WeaponNativeUtilityCatalog.AdvancedCameraEnabled())
                    or (spec.metalDetectorFamily and not WeaponNativeUtilityCatalog.MetalDetectorEnabled())
                    or (spec.fishingRodFamily and not WeaponNativeUtilityCatalog.FishingRodEnabled())
                    or (spec.improvedBinocularsFamily and not WeaponNativeUtilityCatalog.ImprovedBinocularsEnabled()) then
                    return denied('native_utility_commit_disabled')
                end
                return exports['feather-inventory']:CommitNativeUtilityEquipment(context,spec)
            end
            if spec.throwable==true then
                if spec.throwableUnits then
                    if not WeaponNativeThrowablePolicy.UnitsEnabled() or not equipmentContext.coordinator.CanCommit(context,spec) then
                        return denied('physical_throwable_commit_disabled')
                    end
                    if pending[context.actorSource] then pending[context.actorSource].physicalUnits=true end
                    return exports['feather-inventory']:CommitNativeThrowableUnits(context,spec)
                end
                if not WeaponNativeThrowablePolicy or not WeaponNativeThrowablePolicy.Enabled() or not WeaponNativeThrowableItem
                    or not equipmentContext.coordinator.CanCommit(context,spec) then return denied('native_throwable_commit_disabled') end
                if spec.action=='throwable-funding' then
                    if pending[context.actorSource] then pending[context.actorSource].action=spec.action end
                    return exports['feather-inventory']:CommitNativeThrowableFunding(context,spec)
                end
                return exports['feather-inventory']:CommitNativeThrowableEquipment(context,spec)
            end
            if spec.melee==true then
                if GetConvarInt('feather_native_melee',1)~=1 or not WeaponNativeMeleeCatalog
                    or not equipmentContext.coordinator.CanCommit(context,spec) then return denied('native_melee_commit_disabled') end
                return exports['feather-inventory']:CommitNativeMeleeEquipment(context,spec)
            end
            if spec.slot=='weapon_melee' then
                if GetConvarInt('feather_native_knife',0)~=1 or not WeaponNativeKnife
                    or not equipmentContext.coordinator.CanCommit(context,spec) then return denied('native_knife_commit_disabled') end
                return exports['feather-inventory']:CommitNativeKnifeEquipment(context,spec)
            end
            if spec.action=='attachment-install' or spec.action=='attachment-remove' then
                if not attachmentEnabled() or not WeaponNativeAttachmentMappings.Resolve(
                    WeaponDefinitionCatalog.weapons[spec.before.weaponDefinitionId],
                    WeaponDefinitionCatalog.attachments[spec.attachmentId],true) then return denied('native_attachment_transactions_disabled') end
                local policy=AttachmentService.AuthorizeNativeModification(context.actorSource,context,
                    spec.action=='attachment-install' and 'install' or 'remove',
                    WeaponDefinitionCatalog.weapons[spec.before.weaponDefinitionId],WeaponDefinitionCatalog.attachments[spec.attachmentId])
                if not policy or not policy.ok then return policy or denied('attachment_authorization_unavailable') end
                if not equipmentContext.coordinator.CanCommit(context,spec) then return denied('attachment_commit_authority_changed') end
                local request=pending[context.actorSource]
                local probe=attachmentDisconnect[context.actorSource]
                local interrupt=probe and same(probe.identity,context) and probe.itemId==spec.itemId
                    and probe.action==spec.action and probe.attachmentId==spec.attachmentId
                    and GetConvarInt('feather_native_attachment_disconnect_probe',0)==1
                    and GetResourceState('feather-weapons-native-proof')=='stopped'
                -- Consume before yielding into storage: never disconnect twice or replay.
                if probe then attachmentDisconnect[context.actorSource]=nil end
                local result=exports['feather-inventory']:CommitNativeAttachmentTransition(context,spec)
                if interrupt and result and result.ok and attachmentEnabled()
                    and GetConvarInt('feather_native_attachment_disconnect_probe',0)==1
                    and CoreAdapter.IsSessionCurrent(context.actorSource,context.sessionId,context.characterId) then
                    print('[WeaponNativeAttachmentDisconnect] COMMIT confirmed; disconnecting scoped player before completion')
                    DropPlayer(context.actorSource,'Scoped attachment recovery test: reconnect to verify the durable result.')
                    for _=1,50 do
                        if not CoreAdapter.IsSessionCurrent(context.actorSource,context.sessionId,context.characterId) then break end
                        Wait(100)
                    end
                    if CoreAdapter.IsSessionCurrent(context.actorSource,context.sessionId,context.characterId) then
                        return denied('attachment_probe_retirement_unconfirmed_no_retry')
                    end
                    print('[WeaponNativeAttachmentDisconnect] OBSERVED old session retired before completion; verify reconnect snapshot')
                end
                if result and result.ok and request and pending[context.actorSource]==request
                    and same(request.identity,context) then
                    request.action=spec.action
                    request.repairSpec=copy(spec)
                end
                return result
            end
            if spec.action=='repair' or spec.action=='maintenance' then
                if spec.action=='repair' and Config.NativeAlphaRepairEnabled~=true then return denied('native_repair_disabled') end
                if spec.action=='maintenance' and Config.NativeAlphaMaintenanceEnabled~=true then return denied('native_maintenance_disabled') end
                local request=pending[context.actorSource]
                local result=exports['feather-inventory']:CommitNativeRepairTransition(context,spec)
                if result and result.ok and request and pending[context.actorSource]==request
                    and same(request.identity,context) then
                    request.action=spec.action; request.repairSpec=copy(spec)
                end
                return result
            end
            return exports['feather-inventory']:CommitNativeEquipmentTransition(context,spec)
        end,
        rebuild=function(source)
            if WeaponGuidAcceptanceServer and WeaponGuidAcceptanceServer.Reserved(source)
                and WeaponGuidAcceptanceServer.BeforeRebuild(source)~=true then return denied('guid_suite_cleanup_unconfirmed') end
            local request=pending[source]
            local spec=request and request.repairSpec
            if spec then
                local snapshot=exports['feather-inventory']:ReadNativeEquipmentTransition(
                    {actorSource=source,characterId=request.identity.characterId,sessionId=request.identity.sessionId},spec.itemId)
                if not snapshot or not snapshot.ok or type(snapshot.value)~='table' then return denied('repair_postcommit_snapshot_unavailable') end
                local value=snapshot.value
                if type(value.expected)~='table' then return denied('repair_postcommit_equipment_invalid') end
                local wearRevisions={}
                if spec.action=='attachment-install' or spec.action=='attachment-remove' then
                    for _,change in ipairs(spec.lifecycleWear or {}) do wearRevisions[change.itemId]=1 end
                end
                for slot,expected in pairs(spec.expected) do
                    local actual=value.expected[slot]
                    local revision=expected.revision+(expected.itemId==spec.itemId and 1 or 0)+(wearRevisions[expected.itemId] or 0)
                    local removed=spec.brokenEquipment and spec.brokenEquipment[slot]
                    local promotion=slot=='weapon' and spec.brokenEquipment and spec.brokenEquipment.weapon_offhand
                    if promotion and promotion.promote then
                        local old=spec.expected.weapon_offhand
                        if not actual or actual.itemId~=promotion.itemId or actual.revision~=old.revision+(wearRevisions[old.itemId] or 0)
                            +(old.itemId==spec.itemId and 1 or 0) then return denied('repair_postcommit_equipment_changed') end
                    elseif removed and (removed.itemId~=expected.itemId or actual~=nil)
                        or not removed and (not actual or actual.itemId~=expected.itemId or actual.revision~=revision) then
                        return denied('repair_postcommit_equipment_changed')
                    end
                end
                for slot in pairs(value.expected) do if not spec.expected[slot] then return denied('repair_postcommit_equipment_changed') end end
                local candidate=value.candidate
                local function equal(a,b,path)
                    if type(a)~=type(b) then return false end
                    if type(a)~='table' then
                        -- JSON decimal precision must not strand a confirmed wear
                        -- commit. Tolerance applies only to known unit wear fields.
                        local wear={['maintenance.degradation']=true,['maintenance.permanentDegradation']=true,
                            ['maintenance.damage']=true,['maintenance.dirt']=true,['maintenance.soot']=true}
                        if wear[path] and type(a)=='number' and a==a and b==b and a>=0 and a<=1 and b>=0 and b<=1 then
                            return math.abs(a-b)<=0.000000000001
                        end
                        return a==b
                    end
                    for k,v in pairs(a) do
                        if not equal(v,b[k],path and (path..'.'..tostring(k)) or tostring(k)) then return false end
                    end
                    for k in pairs(b) do if a[k]==nil then return false end end
                    return true
                end
                if not candidate or candidate.id~=spec.itemId or candidate.revision~=spec.itemRevision+1+(wearRevisions[spec.itemId] or 0)
                    or not equal(candidate.metadata,spec.after) then return denied('repair_postcommit_item_changed') end
            end
            return WeaponCharacterAmmoDispatcher.Start(source)
        end,
        restored=function(source,identity)
            local state=WeaponCharacterAmmoDispatcher.Status(source)
            return state and state.phase=='active' and not state.busy and same(state.identity,identity) or false
        end,
    }

end
