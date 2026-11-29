-- Pure reservation/commit/rebuild state machine.
WeaponNativeEquipmentTransition={}
local support=WeaponNativeEquipmentSupport
local copy,denied,identity,same=support.Copy,support.Denied,support.Identity,support.Same
function WeaponNativeEquipmentTransition.ProbeOverlap(coordinator,target,bound)
    local first=coordinator.Begin(target,{action='dry-run'})
    if not first or not first.ok then return first end
    local before=coordinator.Status(target)
    if not before or before.phase~='releasing' then return denied('overlap_probe_not_in_release') end
    local competing=coordinator.Begin(target,{action='dry-run'})
    local stale=coordinator.Released(target,'',copy(bound)) -- real tickets are never empty
    local after=coordinator.Status(target)
    if not competing or competing.ok or not competing.error
        or competing.error.code~='equipment_transition_in_flight'
        or not stale or stale.ok or not after or after.phase~=before.phase
        or after.sessionId~=before.sessionId or after.commitOutcome~=before.commitOutcome then
        return denied('overlap_probe_boundary_failed')
    end
    return {ok=true,value={competingRefused=true,staleAcknowledgementRefused=true,
        phase=after.phase,noEquipmentWriteRequested=true,restorePending=true}}
end
function WeaponNativeEquipmentTransition.New(api)
    for _,key in ipairs({'enabled','prepare','current','released','requestRelease','commit','rebuild','restored','ticket'}) do
        if type(api[key])~='function' then return nil,'missing_transition_adapter_'..key end
    end
    local states,retired={},{}
    local T={}
    local function frozen(source,state,code)
        if states[source]~=state then return denied('equipment_transition_superseded') end
        state.phase,state.reason='frozen',code
        return denied(code) -- retains evidence; never auto-reverts a committed write
    end
    local function current(source,state)
        if states[source]~=state or state.phase=='frozen' or api.enabled()~=true then return false end
        local called,valid=pcall(api.current,source,copy(state.identity))
        return called and valid==true and states[source]==state and state.phase~='frozen' and api.enabled()==true
    end
    function T.Begin(source,intent)
        if api.enabled()~=true then return denied('equipment_transition_disabled') end
        if type(source)~='number' or source<1 or source%1~=0 or type(intent)~='table' then return denied('invalid_equipment_intent') end
        local previous=states[source]
        if previous and previous.phase~='active' then return denied('equipment_transition_in_flight') end
        local state={phase='preparing'}; states[source]=state
        -- prepare must resolve actual Core identity, active native epoch, owned
        -- item/catalog/slot policy and expected equipment snapshot server-side.
        local called,prepared=pcall(api.prepare,source,copy(intent))
        if states[source]~=state then return denied('equipment_transition_superseded') end
        if not called or type(prepared)~='table' or prepared.ok~=true then
            -- No release was requested, so a policy refusal must not strand an
            -- otherwise active owner. A concurrent lifecycle cancellation wins.
            if state.phase~='preparing' then return denied('equipment_context_changed') end
            states[source]=previous
            return denied(type(prepared)=='table' and prepared.error and prepared.error.code or 'equipment_preflight_failed')
        end
        local value=prepared.value
        if type(value)~='table' or not identity(value.identity) or type(value.spec)~='table'
            or value.spec.characterId~=value.identity.characterId then return frozen(source,state,'equipment_preflight_invalid') end
        state.identity,state.spec=copy(value.identity),copy(value.spec)
        if state.cancelledSessions and state.cancelledSessions[state.identity.sessionId] then
            return frozen(source,state,'equipment_transition_cancelled')
        end
        if not current(source,state) then return frozen(source,state,'equipment_context_changed') end
        local made,ticket=pcall(api.ticket,source,copy(state.identity))
        if state.phase~='preparing' or not current(source,state) then return frozen(source,state,'equipment_context_changed') end
        if not made or type(ticket)~='string' or ticket=='' or #ticket>128 then return frozen(source,state,'equipment_ticket_failed') end
        state.ticket=ticket; state.phase='releasing'
        local sent,accepted=pcall(api.requestRelease,source,{ticket=ticket,identity=copy(state.identity),collectWear=state.spec.lifecycleSnapshot~=nil})
        if states[source]~=state or state.phase~='releasing' then return denied('equipment_release_lifecycle_changed') end
        if not sent or accepted~=true then return frozen(source,state,'equipment_release_dispatch_failed') end
        return {ok=true,value={phase='releasing'}}
    end
    function T.Released(source,ticket,hint,wear)
        local state=states[source]
        if not state or state.phase~='releasing' or ticket~=state.ticket or not same(hint,state.identity) then
            return denied('stale_equipment_release')
        end
        state.phase='checking_release' -- reserve before authoritative adapters yield
        if not current(source,state) then return frozen(source,state,'equipment_context_changed') end
        local checked,released=pcall(api.released,source,copy(state.identity))
        if not checked or released~=true or not current(source,state) then return frozen(source,state,'equipment_release_not_acknowledged') end
        if api.finalizeSpec then
            state.phase='finalizing_spec'
            local context={actorSource=source,characterId=state.identity.characterId,sessionId=state.identity.sessionId,
                epoch=state.identity.epoch,ticket=state.ticket}
            local called,final=pcall(api.finalizeSpec,copy(context),copy(state.spec),copy(wear))
            if not current(source,state) or state.phase~='finalizing_spec' then return denied('final_wear_lifecycle_changed') end
            if not called or type(final)~='table' or final.ok~=true or type(final.value)~='table'
                or final.value.characterId~=state.spec.characterId or final.value.action~=state.spec.action then
                return frozen(source,state,type(final)=='table' and final.error and final.error.code or 'final_wear_plan_failed')
            end
            state.spec=copy(final.value)
        end
        state.phase='writing'
        local context={actorSource=source,characterId=state.identity.characterId,sessionId=state.identity.sessionId,
            epoch=state.identity.epoch,ticket=state.ticket}
        state.commitOutcome='pending'
        local called,committed=pcall(api.commit,copy(context),copy(state.spec))
        -- Record the observed outcome even if lifecycle cancellation occurred
        -- while Inventory yielded. This is evidence, not permission to resume.
        if not called then state.commitOutcome='uncertain'
        elseif type(committed)=='table' and committed.ok==true then
            state.commitOutcome='confirmed'
            state.committed=not (type(committed.value)=='table' and committed.value.unchanged==true)
        elseif type(committed)=='table' and committed.ok==false and
            (committed.outcome=='unknown' or (type(committed.error)=='table' and
                (committed.error.code=='transaction_outcome_unknown' or
                 (type(committed.error.details)=='table' and committed.error.details.outcome=='unknown')))) then
            state.commitOutcome='uncertain'
        elseif type(committed)=='table' and committed.ok==false then state.commitOutcome='refused'
        else state.commitOutcome='uncertain' end
        if states[source]~=state or state.phase~='writing' then return denied('equipment_commit_lifecycle_changed') end
        if state.commitOutcome=='uncertain' then return frozen(source,state,'equipment_commit_uncertain_no_retry') end
        if type(committed)~='table' or committed.ok~=true then
            if type(committed)=='table' and type(committed.error)=='table' then
                -- Preserve the provider refusal, not item metadata, for diagnosis.
                state.commitRefusal={code=type(committed.error.code)=='string' and committed.error.code:sub(1,128) or nil,
                    message=type(committed.error.message)=='string' and committed.error.message:sub(1,256) or nil}
                print('[WeaponNativeEquipmentCommit] REFUSED '..tostring(state.commitRefusal.code)..': '..tostring(state.commitRefusal.message))
            end
            return frozen(source,state,'equipment_commit_refused')
        end
        if not current(source,state) then return frozen(source,state,'equipment_committed_context_changed') end
        if state.spec.action=='shutdown' then
            if state.committed then return frozen(source,state,'shutdown_mutation_forbidden') end
            state.phase='parked'
            return {ok=true,value={phase='parked'}}
        end
        state.phase='rebuilding'
        local started,result=pcall(api.rebuild,source,copy(context))
        if states[source]~=state or state.phase~='rebuilding' then return denied('equipment_rebuild_lifecycle_changed') end
        local new=type(result)=='table' and result.ok==true and result.value
        if not started or type(new)~='table' or not identity(new) or new.characterId~=state.identity.characterId
            or new.sessionId~=state.identity.sessionId or new.epoch==state.identity.epoch then
            state.rebuildReason=not started and 'rebuild_adapter_exception'
                or (type(result)=='table' and type(result.error)=='table' and type(result.error.code)=='string'
                    and result.error.code:sub(1,128)) or 'invalid_fresh_rebuild_identity'
            return frozen(source,state,'equipment_committed_rebuild_failed')
        end
        state.newIdentity=copy(new)
        return {ok=true,value={phase='rebuilding'}}
    end
    function T.CanCommit(context,spec)
        local state=type(context)=='table' and states[context.actorSource]
        if not state or state.phase~='writing' or context.ticket~=state.ticket or not same(context,state.identity)
            or type(spec)~='table' then return false end
        local function equal(a,b)
            if type(a)~=type(b) then return false end
            if type(a)~='table' then return a==b end
            for k,v in pairs(a) do if not equal(v,b[k]) then return false end end
            for k in pairs(b) do if a[k]==nil then return false end end
            return true
        end
        if not equal(spec,state.spec) or not current(context.actorSource,state) then return false end
        local called,released=pcall(api.released,context.actorSource,copy(state.identity))
        return called and released==true and current(context.actorSource,state) and state.phase=='writing'
    end
    function T.Restored(source,ticket,hint)
        local state=states[source]
        if not state or state.phase~='rebuilding' or ticket~=state.ticket or not same(hint,state.newIdentity) then
            return denied('stale_equipment_restore')
        end
        state.phase='checking_restore'
        local called,active=pcall(api.restored,source,copy(state.newIdentity))
        if not called or active~=true or not current(source,state) then return frozen(source,state,'equipment_restore_not_acknowledged') end
        state.phase='active'
        return {ok=true,value={phase='active'}}
    end
    function T.Cancel(source,sessionId)
        local state=states[source]
        if not state then return false end
        if sessionId and not state.identity then
            -- Core/SQL preflight may be yielding. Do not let a delayed old
            -- session event cancel a different session whose identity is unread.
            state.cancelledSessions=state.cancelledSessions or {}
            state.cancelledSessions[sessionId]=true
            return true
        end
        if sessionId and sessionId~=state.identity.sessionId then return false end
        if state.phase=='active' or state.phase=='parked' then
            -- Completed restore has no outstanding write/release authority.
            -- Keep the last completed evidence, but allow next-login preflight.
            retired[source]=state; states[source]=nil; return true
        end
        state.phase,state.reason='frozen','equipment_transition_cancelled'; return true
    end
    function T.Status(source)
        local state=states[source]
        return state and {phase=state.phase,reason=state.reason,sessionId=state.identity and state.identity.sessionId,committed=state.committed==true,
            commitOutcome=state.commitOutcome,rebuildReason=state.rebuildReason,
            commitRefusal=state.commitRefusal and copy(state.commitRefusal) or nil} or nil
    end
    function T.Retire(source,sessionId)
        local state=states[source]
        if not state then return true end
        if not state.identity or state.identity.sessionId~=sessionId then return false end
        local called,valid=pcall(api.current,source,copy(state.identity))
        if not called or valid~=false or states[source]~=state then return false end
        if state.commitOutcome=='pending' then state.commitOutcome='uncertain' end
        retired[source]=state; states[source]=nil -- evidence retained, no economic replay/native cleanup claim
        return true
    end
    return T
end
