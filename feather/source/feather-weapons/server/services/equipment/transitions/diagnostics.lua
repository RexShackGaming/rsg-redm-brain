-- Server-local acceptance bindings, audit readers and gated operator commands.
WeaponNativeEquipmentDiagnostics=WeaponNativeEquipmentDiagnostics or {}
function WeaponNativeEquipmentDiagnostics.InstallAcceptance(equipmentContext)
    local copy=equipmentContext.copy
    local denied=equipmentContext.denied
    local identity=equipmentContext.identity
    local same=equipmentContext.same
    local pending=equipmentContext.pending
    local pickupRequests=equipmentContext.pickupRequests
    local pickupHistory=equipmentContext.pickupHistory
    local nativeCollectionEnabled=equipmentContext.nativeCollectionEnabled
    local pickupCurrent=equipmentContext.pickupCurrent
    local enabled=equipmentContext.enabled
    local proofInactive=equipmentContext.proofInactive
    -- Development orchestrator uses the same coordinator, never console parsing or
    -- a parallel equipment implementation. It cannot request economic writes.
    function WeaponNativeEquipmentBindings.AcceptanceTransition(target,overlap)
        if Config.DevMode~=true or not enabled() or not (GetConvarInt('feather_native_acceptance_suite',0)==1
            or (overlap~=true and GetConvarInt('feather_native_restart_suite',0)==1))
            or GetResourceState('feather-weapons-native-proof')~='stopped' then return denied('acceptance_disabled') end
        local state=WeaponCharacterAmmoDispatcher.Status(target)
        if not state or state.phase~='active' or state.busy or not identity(state.identity) then return denied('active_owner_required') end
        return overlap and WeaponNativeEquipmentTransition.ProbeOverlap(equipmentContext.coordinator,target,copy(state.identity))
            or equipmentContext.coordinator.Begin(target,{action='dry-run'})
    end
    function WeaponNativeEquipmentBindings.GuidValidationTransition(target)
        if not WeaponGuidAcceptanceServer or not WeaponGuidAcceptanceServer.Reserved(target)
            or GetConvarInt('feather_native_guid_suite',0)~=1 or not enabled()
            or (GetResourceState('feather-weapons-native-proof')~='stopped' and GetResourceState('feather-weapons-native-proof')~='missing') then return denied('guid_suite_not_reserved') end
        return equipmentContext.coordinator.Begin(target,{action='dry-run'})
    end
    function WeaponNativeEquipmentBindings.AcceptanceStatus(target) return equipmentContext.coordinator.Status(target) end
    -- Server-local admission only. No client route accepts this action or authority callback.
    local function pickupTransition(target,binding,bound,current,native)
        local callable=type(current)=='function' or type(current)=='table' and type(rawget(current,'__cfx_functionReference'))=='string'
        if type(target)~='number' or target<1 or target%1~=0 or target==math.huge
            or not enabled() or not WeaponNativeThrowablePolicy or not WeaponNativeThrowablePolicy.UnitsEnabled()
            or not proofInactive() or not callable or not identity(bound) or type(binding)~='table'
            or binding.version~=(native and 4 or 3) or binding.kind~=(native and 'paid_tomahawk_native_pickup' or 'paid_tomahawk_pickup') or binding.phase~='available'
            or (native and (not nativeCollectionEnabled() or binding.presentation~='native'))
            or (not native and binding.presentation~=nil and binding.presentation~='prompt')
            or pickupRequests[target] then return denied('pickup_admission_denied') end
        local state=WeaponCharacterAmmoDispatcher.Status(target)
        if not state or state.phase~='active' or state.busy or not same(state.identity,bound) then return denied('pickup_owner_changed') end
        local request={binding=copy(binding),identity=copy(bound),current=current,native=native==true}
        pickupRequests[target]=request
        if not pickupCurrent(target,bound) then pickupRequests[target]=nil;return denied('pickup_reservation_changed') end
        local result=equipmentContext.coordinator.Begin(target,{action='throwable-pickup',scope=copy(bound)})
        if not result or not result.ok then
            local state=equipmentContext.coordinator.Status(target)
            if not state or state.phase=='active' then pickupRequests[target]=nil end
        end
        return result
    end
    function WeaponNativeEquipmentBindings.PickupTransition(target,binding,bound,current)
        return pickupTransition(target,binding,bound,current,false)
    end
    function WeaponNativeEquipmentBindings.NativePickupTransition(target,binding,bound,current)
        return pickupTransition(target,binding,bound,current,true)
    end
    local function pickupTransitionStatus(target,pickupId,native)
        local request=pickupRequests[target] or pickupHistory[target]
        if not request or request.native~=native or request.binding.pickupId~=pickupId
            or not CoreAdapter.IsSessionCurrent(target,request.identity.sessionId,request.identity.characterId) then return nil end
        local state=equipmentContext.coordinator.Status(target)
        local live=WeaponCharacterAmmoDispatcher.Status(target)
        local settled=request.restored and live and live.phase=='active' and not live.busy and identity(live.identity)
            and live.identity.characterId==request.identity.characterId and live.identity.sessionId==request.identity.sessionId
        return {phase=settled and 'claimed' or 'pending',transition=state,
            id=request.binding.pickupId,revision=request.binding.pickupRevision,itemId=request.binding.itemId,
            collector=copy(request.identity),identity=settled and copy(live.identity) or nil,
            receipt=settled and copy(request.receipt) or nil}
    end
    function WeaponNativeEquipmentBindings.PickupTransitionStatus(target,pickupId)
        return pickupTransitionStatus(target,pickupId,false)
    end
    function WeaponNativeEquipmentBindings.NativePickupTransitionStatus(target,pickupId)
        return pickupTransitionStatus(target,pickupId,true)
    end



end
function WeaponNativeEquipmentDiagnostics.InstallAudits(equipmentContext)
    local copy=equipmentContext.copy
    local denied=equipmentContext.denied
    local identity=equipmentContext.identity
    local same=equipmentContext.same
    local enabled=equipmentContext.enabled
    local proofInactive=equipmentContext.proofInactive
    local adapters=equipmentContext.adapters
    exports('ReadNativeMaintenanceAuditSpec',function(target,itemId)
        if GetInvokingResource()~='feather-inventory' or not enabled() or Config.NativeAlphaMaintenanceEnabled~=true
            or type(itemId)~='number' or itemId<1 or itemId%1~=0 or itemId==math.huge then return denied('maintenance_audit_denied') end
        local session=CoreAdapter.ResolveSession(target)
        local state=WeaponCharacterAmmoDispatcher.Status(target)
        local transition=equipmentContext.coordinator.Status(target)
        if not session or not session.ok or not WeaponNativeEnrollment.Allows(Config,session.value.characterId)
            or not state or state.phase~='active' or state.busy or not identity(state.identity)
            or (transition and transition.phase~='active') then return denied('maintenance_audit_owner_required') end
        local bound=copy(state.identity)
        if bound.characterId~=session.value.characterId or bound.sessionId~=session.value.sessionId then return denied('maintenance_audit_context_changed') end
        local read=exports['feather-inventory']:ReadNativeEquipmentTransition(
            {actorSource=target,characterId=bound.characterId,sessionId=bound.sessionId},itemId)
        local value=read and read.ok and read.value
        local item=value and value.candidate
        local assigned=false
        for _,row in pairs(value and value.expected or {}) do if row.itemId==itemId then assigned=true end end
        local definition=item and item.metadata and WeaponDefinitionCatalog.weapons[item.metadata.weaponDefinitionId]
        local now=WeaponCharacterAmmoDispatcher.Status(target)
        if not assigned or not definition or item.itemName~=definition.itemName
            or not WeaponCharacterAmmoItem.Validate(item.metadata,definition)
            or not now or now.phase~='active' or now.busy or not same(now.identity,bound)
            or not CoreAdapter.IsSessionCurrent(target,bound.sessionId,bound.characterId) then return denied('maintenance_audit_snapshot_changed') end
        return {ok=true,value={characterId=bound.characterId,itemId=itemId,itemRevision=item.revision,
            before=copy(item.metadata),conditionMaximum=definition.condition.maximum}}
    end)
    exports('ReadNativeRepairAuditSpec',function(target,itemId)
        if GetInvokingResource()~='feather-inventory' or not enabled()
            or Config.NativeAlphaRepairEnabled~=true or not proofInactive()
            or type(target)~='number' or target<1 or target%1~=0 or target==math.huge then return denied('repair_audit_denied') end
        local state=equipmentContext.coordinator.Status(target)
        if state and state.phase~='active' then return denied('repair_transition_in_flight') end
        local result=adapters.prepare(target,{action='repair',itemId=itemId})
        if type(result)~='table' then return denied('equipment_prepare_unavailable') end
        if not result.ok then return result end
        state=equipmentContext.coordinator.Status(target)
        if state and state.phase~='active' then return denied('repair_transition_in_flight') end
        return {ok=true,value=copy(result.value.spec)} -- no reservation/release/write
    end)


end
function WeaponNativeEquipmentDiagnostics.InstallEquipmentCommands(equipmentContext)
    local copy=equipmentContext.copy
    local identity=equipmentContext.identity
    local stopping=equipmentContext.stopping
    local enabled=equipmentContext.enabled
    RegisterCommand('WeaponNativeEquipmentDryRun',function(source,args)
        if Config.DevMode~=true then return end
        if source~=0 or not enabled() or GetResourceState('feather-weapons-native-proof')~='stopped' then return end
        local target=tonumber(args and args[1])
        local result=equipmentContext.coordinator.Begin(target,{action='dry-run'})
        print('[WeaponNativeEquipmentDryRun] '..(result.ok and 'STARTED; no equipment write requested' or 'REFUSED '..tostring(result.error.code)))
    end,true)
    RegisterCommand('WeaponNativeOverlapProbe',function(source,args)
        if Config.DevMode~=true then return end
        if source~=0 or not enabled() or GetConvarInt('feather_native_overlap_probe',0)~=1
            or GetResourceState('feather-weapons-native-proof')~='stopped' then return end
        if not args or #args~=1 then return print('[WeaponNativeOverlapProbe] REFUSED current-server-id required') end
        local target=tonumber(args[1])
        if not target or target<1 or target%1~=0 then return print('[WeaponNativeOverlapProbe] REFUSED current-server-id required') end
        SetConvar('feather_native_overlap_probe','0') -- consume before any yielding admission
        local state=WeaponCharacterAmmoDispatcher.Status(target)
        if not state or state.phase~='active' or state.busy or not identity(state.identity) then
            return print('[WeaponNativeOverlapProbe] REFUSED active idle native owner required; opt-in consumed')
        end
        local result=WeaponNativeEquipmentTransition.ProbeOverlap(equipmentContext.coordinator,target,copy(state.identity))
        print('[WeaponNativeOverlapProbe] '..(result and result.ok and 'PASS boundary checks; await normal restore ' or 'FAIL inspect before retry ')
            ..json.encode(result))
    end,true)
    RegisterCommand('WeaponNativeEquipmentChange',function(source,args)
        if Config.DevMode~=true then return end
        if source~=0 or not enabled() or GetResourceState('feather-weapons-native-proof')~='stopped' then return end
        local action=args and args[2]
        if not args or (action~='equip' and action~='unequip') or (action=='equip' and #args~=4)
            or (action=='unequip' and #args~=3) then return print('[WeaponNativeEquipmentChange] usage: serverId equip|unequip slot [itemId]') end
        local result=equipmentContext.coordinator.Begin(tonumber(args[1]),{action=action,slot=args[3],itemId=action=='equip' and tonumber(args[4]) or nil})
        print('[WeaponNativeEquipmentChange] '..(result.ok and 'STARTED; conditional equipment write requested' or 'REFUSED '..tostring(result.error.code)))
    end,true)
    RegisterCommand('WeaponNativePrepareStop',function(source,args)
        if source~=0 or not WeaponNativeShutdownDrain.RuntimeAvailable(Config,GetResourceState('feather-weapons-native-proof')) then return end
        if not args or #args~=1 then return print('[WeaponNativePrepareStop] usage: current-server-id') end
        local result=equipmentContext.coordinator.Begin(tonumber(args[1]),{action='shutdown'})
        print('[WeaponNativePrepareStop] '..(result.ok and 'STARTED; wait for PASS before stopping' or 'REFUSED '..tostring(result.error.code)))
    end,true)
    if Config.NativeThrowableQuantityOnly~=true then RegisterCommand('WeaponNativeThrowableFunding',function(source,args)
        if Config.DevMode~=true then return end
        if source~=0 or not enabled() or GetResourceState('feather-weapons-native-proof')~='stopped' then return end
        if not args or #args~=3 then return print('[WeaponNativeThrowableFunding] usage: serverId +1|-1 stable-operation-id') end
        local result=equipmentContext.coordinator.Begin(tonumber(args[1]),{action='throwable-funding',slot='weapon_throwable',
            amount=tonumber(args[2]),operationId=args[3]})
        print('[WeaponNativeThrowableFunding] '..(result.ok and 'STARTED; released-owner funding requested' or 'REFUSED '..tostring(result.error.code)))
    end,true) end


end
function WeaponNativeEquipmentDiagnostics.InstallCustomizationCommands(equipmentContext)
    local copy=equipmentContext.copy
    local identity=equipmentContext.identity
    local same=equipmentContext.same
    local enabled=equipmentContext.enabled
    local attachmentDisconnect=equipmentContext.attachmentDisconnect
    local attachmentEnabled=equipmentContext.attachmentEnabled
    RegisterCommand('WeaponNativeRepair',function(source,args)
        if Config.DevMode~=true then return end
        if source~=0 or not enabled() or Config.NativeAlphaRepairEnabled~=true
            or GetResourceState('feather-weapons-native-proof')~='stopped' then return end
        if not args or #args~=2 then return print('[WeaponNativeRepair] usage: current-server-id owned-item-id') end
        local result=equipmentContext.coordinator.Begin(tonumber(args[1]),{action='repair',itemId=tonumber(args[2])})
        print('[WeaponNativeRepair] '..(result.ok and 'STARTED; canonical repair material payment requested'
            or 'REFUSED '..tostring(result.error.code)))
    end,true)
    RegisterCommand('WeaponNativeRepairStatus',function(source,args)
        if Config.DevMode~=true then return end
        if source~=0 or not enabled() or Config.NativeAlphaRepairEnabled~=true then return end
        local target,itemId=tonumber(args and args[1]),tonumber(args and args[2])
        if not args or #args~=2 or not target or target<1 or target%1~=0 or target==math.huge
            or not itemId or itemId<1 or itemId%1~=0 or itemId==math.huge then
            return print('[WeaponNativeRepairStatus] REFUSED usage: current-server-id owned-item-id')
        end
        local ok,value=pcall(function()
            local state=WeaponCharacterAmmoDispatcher.Status(target)
            local session=CoreAdapter.ResolveSession(target)
            if not state or state.phase~='active' or state.busy or not identity(state.identity)
                or not session or not session.ok or not WeaponNativeEnrollment.Allows(Config,session.value.characterId)
                or session.value.characterId~=state.identity.characterId or session.value.sessionId~=state.identity.sessionId then return nil end
            local scope=copy(state.identity)
            local context={actorSource=target,characterId=scope.characterId,sessionId=scope.sessionId}
            local snapshot=exports['feather-inventory']:ReadNativeEquipmentTransition(context,itemId)
            local item=snapshot and snapshot.ok and snapshot.value.candidate
            local definition=item and item.metadata and WeaponDefinitionCatalog.weapons[item.metadata.weaponDefinitionId]
            if not definition or item.id~=itemId or item.itemName~=definition.itemName then return nil end
            local after,cost=WeaponCharacterMaintenance.Repair(item.metadata,definition)
            if not after then
                local now=WeaponCharacterAmmoDispatcher.Status(target)
                if not now or now.phase~='active' or now.busy or not same(now.identity,scope)
                    or not CoreAdapter.IsSessionCurrent(target,scope.sessionId,scope.characterId)
                    or Config.NativeAlphaRepairEnabled~=true then return nil end
                return {itemId=itemId,itemRevision=item.revision,repairAvailable=false,reason=cost,noSQLWrites=true,noNativeWrites=true}
            end
            if type(cost)~='table' then return nil end
            local material=exports['feather-inventory']:ReadNativeRepairMaterial(context,cost.itemDefinitionId)
            local now=WeaponCharacterAmmoDispatcher.Status(target)
            local quantity=material and material.ok and material.value and material.value.quantity
            if type(quantity)~='number' or quantity<0 or quantity%1~=0 or quantity==math.huge
                or not now or now.phase~='active' or now.busy or not same(now.identity,scope)
                or not CoreAdapter.IsSessionCurrent(target,scope.sessionId,scope.characterId) or Config.NativeAlphaRepairEnabled~=true then return nil end
            return {identity=scope,itemId=itemId,itemRevision=item.revision,condition=item.metadata.condition,
                maintenance=copy(item.metadata.maintenance),materialQuantity=material.value.quantity,
                material=cost.itemDefinitionId,required=cost.quantity,repairAvailable=material.value.quantity>=cost.quantity,
                repairedCondition=after.condition,noSQLWrites=true,noNativeWrites=true}
        end)
        print('[WeaponNativeRepairStatus] '..(ok and value and json.encode(value) or 'REFUSED current repair snapshot unavailable'))
    end,true)
    RegisterCommand('WeaponNativeAttachmentChange',function(source,args)
        if Config.DevMode~=true then return end
        if source~=0 then return end
        if not attachmentEnabled() or GetResourceState('feather-weapons-native-proof')~='stopped' then
            return print('[WeaponNativeAttachmentChange] REFUSED scoped attachment flags/final-wear runtime required; proof must be stopped')
        end
        if not args or (#args~=3 and #args~=4) or (args[2]~='install' and args[2]~='remove') then
            return print('[WeaponNativeAttachmentChange] usage: current-server-id install|remove equipped-item-id [attachment-id]')
        end
        local result=equipmentContext.coordinator.Begin(tonumber(args[1]),{action='attachment-'..args[2],itemId=tonumber(args[3]),attachmentId=args[4]})
        print('[WeaponNativeAttachmentChange] '..(result.ok and 'STARTED; canonical attachment payment/return requested'
            or 'REFUSED '..tostring(result.error.code)))
    end,true)
    RegisterCommand('WeaponNativeArmAttachmentDisconnect',function(source,args)
        if Config.DevMode~=true then return end
        if source~=0 then return end
        local target,itemId=tonumber(args and args[1]),tonumber(args and args[2])
        local action=args and args[3]
        local attachmentId=args and args[4]
        if not attachmentEnabled() or GetConvarInt('feather_native_attachment_disconnect_probe',0)~=1
            or GetResourceState('feather-weapons-native-proof')~='stopped'
            or not args or #args~=4 or not target or target<1 or target%1~=0 or target==math.huge
            or not itemId or itemId<1 or itemId%1~=0 or itemId==math.huge
            or (action~='install' and action~='remove')
            or not WeaponDefinitionCatalog.attachments[attachmentId] then
            return print('[WeaponNativeArmAttachmentDisconnect] REFUSED scoped opt-in/current-server-id owned-item-id install|remove attachment-id required')
        end
        local state=WeaponCharacterAmmoDispatcher.Status(target)
        if not state or state.phase~='active' or state.busy or not identity(state.identity)
            or not WeaponNativeEnrollment.Allows(Config,state.identity.characterId)
            or not CoreAdapter.IsSessionCurrent(target,state.identity.sessionId,state.identity.characterId)
            or (equipmentContext.coordinator.Status(target) and equipmentContext.coordinator.Status(target).phase~='active') then
            return print('[WeaponNativeArmAttachmentDisconnect] REFUSED current scoped idle owner required')
        end
        local probe={identity=copy(state.identity),itemId=itemId,action='attachment-'..action,attachmentId=attachmentId}
        attachmentDisconnect[target]=probe
        SetTimeout(60000,function() if attachmentDisconnect[target]==probe then attachmentDisconnect[target]=nil end end)
        print('[WeaponNativeArmAttachmentDisconnect] ARMED matching action/current epoch only; expires in 60s; confirmed commit disconnects player')
    end,true)
    RegisterCommand('WeaponNativeAttachmentStatus',function(source,args)
        if Config.DevMode~=true then return end
        if source~=0 then return end
        local target=tonumber(args and args[1])
        local itemId=tonumber(args and args[2])
        local attachment=WeaponDefinitionCatalog.attachments and WeaponDefinitionCatalog.attachments[args and args[3] or 'carbine_wide_sight']
        if not attachmentEnabled() or not args or (#args~=2 and #args~=3) or not attachment or not target or target<1 or target%1~=0 or target==math.huge
            or not itemId or itemId<1 or itemId%1~=0 or itemId==math.huge then
            return print('[WeaponNativeAttachmentStatus] REFUSED usage: current-server-id owned-item-id [attachment-id]; scoped flags required')
        end
        local called,value=pcall(function()
            local state=WeaponCharacterAmmoDispatcher.Status(target)
            local session=CoreAdapter.ResolveSession(target)
            if not state or state.phase~='active' or state.busy or not session or not session.ok
                or not WeaponNativeEnrollment.Allows(Config,state.identity.characterId) or state.identity.sessionId~=session.value.sessionId
                or state.identity.characterId~=session.value.characterId then return nil end
            local scope=copy(state.identity)
            local context={actorSource=target,characterId=scope.characterId,sessionId=scope.sessionId}
            local snapshot=exports['feather-inventory']:ReadNativeEquipmentTransition(context,itemId)
            local item=snapshot and snapshot.ok and snapshot.value.candidate
            local definition=item and item.metadata and WeaponDefinitionCatalog.weapons[item.metadata.weaponDefinitionId]
            if not definition or item.id~=itemId or item.itemName~=definition.itemName
                or not WeaponNativeAttachmentMappings.Resolve(definition,attachment,true) then return nil end
            local material=exports['feather-inventory']:ReadNativeAttachmentMaterial(context,attachment.itemName)
            local after=WeaponCharacterAmmoDispatcher.Status(target)
            if not snapshot or not snapshot.ok or not material or not material.ok or not after or after.phase~='active'
                or after.busy or not same(after.identity,scope) or not CoreAdapter.IsSessionCurrent(target,scope.sessionId,scope.characterId)
                or not attachmentEnabled() then return nil end
            return {identity=scope,itemId=item.id,itemRevision=item.revision,attachments=copy(item.metadata.attachments),
                attachmentId=attachment.id,materialQuantity=material.value.quantity,expected=copy(snapshot.value.expected),noSQLWrites=true,noNativeWrites=true}
        end)
        print('[WeaponNativeAttachmentStatus] '..(called and value and json.encode(value) or 'REFUSED current owned weapon/material snapshot unavailable'))
    end,true)


end
