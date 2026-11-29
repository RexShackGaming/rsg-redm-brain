-- HISTORICAL TEST FIXTURE ONLY. Never deploy this as the resource manifest.
-- TEMPORARY economic gate; no legacy/general production startup.
fx_version 'cerulean'
game 'rdr3'
rdr3_warning 'I acknowledge that this is a prerelease build of RedM, and I am aware my resources *will* become incompatible once RedM ships.'
lua54 'yes'
shared_scripts {
 'configs/config.lua','shared/constants.lua','shared/definitions/ammunition.lua','shared/definitions/weapons.lua',
 'shared/validation.lua','shared/ammunition/character_ammunition.lua','shared/ammunition/character_ammunition_runtime.lua',
 'shared/ammunition/character_ammunition_catalog.lua','shared/ammunition/character_ammunition_policy.lua',
 'shared/ammunition/character_ammunition_item.lua','shared/ammunition/character_ammunition_materialization.lua'
}
server_script 'tests/archive/server/jane_ammunition_economic.lua'
client_scripts {
 'client/ammunition/character_ammunition_context.lua','client/ammunition/character_ammunition_context_native.lua',
 'client/ammunition/character_ammunition_creation_native.lua','client/ammunition/character_ammunition_native.lua',
 'tests/archive/client/jane_ammunition_economic.lua'
}
files { 'data/weapon_holsters.meta' }
data_file 'WEAPONINFO_FILE_PATCH' 'data/weapon_holsters.meta'
dependencies { 'feather-core','feather-character','feather-medical','feather-inventory' }
