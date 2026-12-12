arg=arg or {};arg[2]='extended-fixture'
local fixture=dofile('tests/equipment/regular_knife_carriers_spec.lua');arg[2]=nil
local profiles=WeaponNativeThrowablePolicy.ExtendedProfiles()
assert(#profiles==8)
local registry=assert(WeaponCharacterAmmoPolicy.Build(WeaponDefinitionCatalog))
local ammunitionCount=0
for id in pairs(WeaponDefinitionCatalog.ammunition) do
 if id=='ammo_dynamite_volatile' or id=='ammo_molotov_volatile' then
  assert(not registry.names[id] and not registry.limits[id],'explicit opt-out excludes volatile pools')
 else
 assert(registry.names[id] and registry.limits[id],'current catalog ammunition has a native quantity policy: '..id)
 ammunitionCount=ammunitionCount+1
 end
end
assert(ammunitionCount==43)
local baseline=fixture.baseline
baseline.pools.ammo_tomahawk_regular=0;baseline.pools.ammo_throwing_knives_regular=0
for _,profile in ipairs(profiles) do
 local accepted=assert(WeaponNativeThrowablePolicy.QuantityProfile(WeaponDefinitionCatalog,profile.definitionId))
 assert(accepted.recoveryVerified==false and accepted.ammunition.maxTotal==profile.capacity)
 baseline.pools[profile.ammunitionId]=math.min(2,profile.capacity)
end
assert(fixture.root.Create(baseline))
local grants=fixture.counters();assert(grants==8,'one zero-ammo carrier per funded type')
for _,profile in ipairs(profiles) do fixture.native[profile.nativeAmmoName]=baseline.pools[profile.ammunitionId] end
assert(fixture.root.Observe(baseline))
local status=fixture.root.Status()
for _,profile in ipairs(profiles) do
 local value=status.additional[profile.ammunitionId]
 assert(value.fundedQuantity==value.observedQuantity and value.recoveryEnabled==false and value.pickupAllowed==false)
end
local next=fixture.copy(baseline);next.revision=next.revision+1
for _,profile in ipairs(profiles) do
 next.pools[profile.ammunitionId]=next.pools[profile.ammunitionId]-1
 fixture.native[profile.nativeAmmoName]=next.pools[profile.ammunitionId]
end
assert(fixture.root.Observe(next))
next.phase='sealed';fixture.seal(next);assert(fixture.root.Release())
local _,removed,writes=fixture.counters();assert(removed==8 and writes==0)
for _,profile in ipairs(profiles) do assert(fixture.native[profile.nativeAmmoName]==0) end
for _,allowed in pairs(fixture.permissions) do assert(allowed==true,'declared prior pickup policy is restored') end
GetConvarInt=function() return 0 end
assert(not WeaponNativeThrowablePolicy.QuantityProfile(WeaponDefinitionCatalog,profiles[1].definitionId))
print('PASS eight quantity throwable profiles: independent funded pools/GUIDs, consumption, no recovery, aggregate sealed cleanup and opt-out')

dofile('shared/ammunition/character_ammunition_client.lua')
dofile('shared/ammunition/character_ammunition_runtime.lua')
for _,profile in ipairs(profiles) do
 local id=profile.ammunitionId;local limits={[id]=profile.capacity}
 local runtime=WeaponCharacterAmmoRuntime.New(function() return true end)
 local opened=assert(runtime.Open({source=1,characterId='jane',sessionId='session'},
  {characterId='jane',revision=0,pools={[id]=0}},limits,'epoch'))
 local client=WeaponCharacterAmmoClient.New();assert(client.Begin(opened,limits,7))
 local restore=assert(client.Prepare(7,opened.pools,true))
 local active=assert(runtime.ConfirmRestore(1,restore.report));assert(client.Accept(restore.id,{ok=true,value=active},7))
 local pickup=assert(client.PrepareNativePickup(7,{[id]=1},true,true))
 assert(pickup.ammunitionId==id)
 local request=assert(runtime.PrepareQuantityPickup(1,pickup.report,{version=1,bucket=0,position={x=0,y=0,z=0}}))
 assert(request.spec.nativePickupPlan.ammunitionId==id)
 local complete=assert(runtime.Complete(request.context,{ok=true,value={characterId='jane',revision=1,
  pools={[id]=0},quantityDeclined=true,recovered=0}}))
 local accepted,reason=client.Accept(pickup.id,{ok=true,value=complete,quantityDeclined=true,quantityAccepted=0},7)
 assert(accepted and reason=='quantity_declined' and accepted.pools[id]==0)
end
print('PASS remaining quantity pickup protocol: exact type binding and zero-credit acknowledgements keep every client/server pool active')

arg[2]='volatile-fixture'
local staged=dofile('tests/equipment/regular_knife_carriers_spec.lua')
arg[2]=nil
local funded=staged.baseline
funded.pools.ammo_tomahawk_regular=0
funded.pools.ammo_throwing_knives_regular=0
funded.pools.ammo_dynamite=1
funded.pools.ammo_dynamite_volatile=8
funded.pools.ammo_molotov_volatile=1
assert(staged.root.Create(funded))
assert(staged.counters()==2,'funded companion pools must share one carrier per family')
staged.native.AMMO_DYNAMITE=1
staged.native.AMMO_DYNAMITE_VOLATILE=8
staged.native.AMMO_MOLOTOV_VOLATILE=1
assert(staged.root.Observe(funded))
assert(staged.root.Status().additional.ammo_dynamite.companion.observedQuantity==8)
funded.phase='sealed'
staged.seal(funded)
assert(staged.root.Release())
local _,removed,writes=staged.counters()
assert(removed==2 and writes==0 and staged.native.AMMO_DYNAMITE_VOLATILE==0
 and staged.native.AMMO_MOLOTOV_VOLATILE==0 and staged.native.AMMO_DYNAMITE==0)
print('PASS opt-in volatile funded shared carriers and typed sealed cleanup')
