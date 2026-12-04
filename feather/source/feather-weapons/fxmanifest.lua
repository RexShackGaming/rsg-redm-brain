fx_version 'cerulean'
game 'rdr3'
rdr3_warning 'I acknowledge that this is a prerelease build of RedM, and I am aware my resources *will* become incompatible once RedM ships.'
lua54 'yes'

description 'The official weapon system for Feather framework.'
author 'Feather Framework'
name 'feather-weapons'
version '0.28.0'

-- Normal startup includes the supported quantity path. Retired exact-item
-- experiments remain offline research and are not loaded by this manifest.

shared_scripts {
    'configs/config.lua',
    '/shared/ammunition/throwable_mode.lua',
    '/shared/constants.lua',
    '/shared/errors.lua',
    '/shared/definitions/ammunition.lua',
    '/shared/definitions/attachments.lua',
    '/shared/definitions/weapons.lua',
    '/shared/validation.lua',
    '/shared/diagnostics/native_acceptance_view.lua',
    '/shared/diagnostics/native_guid_acceptance.lua',
    '/shared/ammunition/ammunition_pools.lua',
    '/shared/ammunition/character_ammunition.lua',
    '/shared/ammunition/character_ammunition_runtime.lua',
    '/shared/ammunition/character_ammunition_client.lua',
    '/shared/ammunition/character_ammunition_catalog.lua',
    '/shared/ammunition/character_ammunition_policy.lua',
    '/shared/ammunition/character_ammunition_item.lua',
    '/shared/equipment/native_melee_catalog.lua',
    '/shared/equipment/native_knife.lua',
    '/shared/equipment/utility/native_utility_policy.lua',
    '/shared/equipment/utility/native_lasso_policy.lua',
    '/shared/equipment/utility/native_davy_lantern_policy.lua',
    '/shared/equipment/utility/native_binoculars_policy.lua',
    '/shared/equipment/utility/native_camera_policy.lua',
    '/shared/equipment/utility/native_advanced_camera_policy.lua',
    '/shared/equipment/utility/native_improved_binoculars_policy.lua',
    '/shared/equipment/utility/native_fishing_rod_policy.lua',
    '/shared/equipment/utility/native_metal_detector_policy.lua',
    '/shared/equipment/utility/native_utility_catalog.lua',
    '/shared/equipment/utility/native_utility_item.lua',
    '/shared/equipment/utility/native_utility_collection.lua',
    '/shared/equipment/throwables/native_throwable_policy.lua',
    '/shared/equipment/throwables/native_throwable_item.lua',
    '/shared/equipment/attachments/character_attachments.lua',
    '/shared/equipment/maintenance/character_maintenance.lua',
    '/shared/equipment/maintenance/character_lifecycle_wear.lua',
    '/shared/ammunition/character_ammunition_materialization.lua',
    '/shared/ammunition/character_ammunition_loadout_lease.lua',
    '/shared/ammunition/character_ammunition_transport.lua',
    '/shared/ammunition/character_ammunition_dispatch.lua',
    '/shared/ammunition/character_ammunition_activation.lua',
    '/shared/ammunition/character_ammunition_readiness.lua'
}

server_scripts {
    '@feather-mysql/lib/DB.lua',
    'configs/shop_config.lua',
    '/server/adapters/core.lua',
    '/server/services/ammunition/character_ammunition_runtime.lua',
    '/server/adapters/character_ammunition_inventory.lua',
    '/server/services/ammunition/character_ammunition_dispatch.lua',
    '/server/services/ammunition/character_ammunition_routes.lua',
    '/server/services/equipment/transitions/support.lua',
    '/server/services/equipment/transitions/coordinator.lua',
    '/server/services/equipment/transitions/shutdown.lua',
    '/server/services/equipment/transitions/periodic_wear.lua',
    '/server/services/equipment/transitions/preparation.lua',
    '/server/services/equipment/transitions/adapters.lua',
    '/server/services/equipment/transitions/ui.lua',
    '/server/services/equipment/transitions/lifecycle.lua',
    '/server/services/equipment/transitions/diagnostics.lua',
    '/server/services/equipment/transitions/maintenance.lua',
    '/server/services/equipment/native_equipment_transition.lua',
    '/server/services/definition_registry.lua',
    '/server/services/metadata.lua',
    '/server/services/equipment/attachments/attachments.lua',
    '/server/services/ownership/provenance.lua',
    '/server/services/ownership/move_delivery.lua',
    '/server/services/ownership/evidence.lua',
    '/server/services/ownership/ownership.lua',
    '/server/services/ownership/issuance.lua',
    '/server/services/commerce/shop_purchases.lua',
    '/server/services/commerce/gun_store_catalog.lua',
    '/server/services/diagnostics/native_acceptance_suite.lua',
    '/server/services/diagnostics/native_guid_acceptance.lua',
    '/shared/diagnostics/native_restart_acceptance.lua',
    '/server/services/diagnostics/native_restart_acceptance.lua',
    '/server/services/commands.lua',
    '/server/services/api.lua',
    '/server/main.lua'
}

client_scripts {
    '/client/ammunition/character_ammunition_native.lua',
    '/client/ammunition/character_ammunition_controller.lua',
    '/client/ammunition/character_ammunition_loadout.lua',
    '/client/equipment/maintenance/character_maintenance_native.lua',
    '/client/ammunition/character_ammunition_creation_native.lua',
    '/client/ammunition/character_ammunition_dual_native.lua',
    '/client/ammunition/character_ammunition_session.lua',
    '/client/ammunition/character_ammunition_owner.lua',
    '/client/ammunition/character_ammunition_receiver.lua',
    '/client/ammunition/character_ammunition_release.lua',
    '/client/ammunition/character_ammunition_checkpoint.lua',
    '/client/ammunition/character_ammunition_context.lua',
    '/client/ammunition/character_ammunition_context_native.lua',
    '/client/ammunition/character_ammunition_host.lua',
    '/client/ammunition/character_ammunition_lifecycle.lua',
    '/client/ammunition/character_ammunition_driver.lua',
    '/client/ammunition/character_ammunition_client_runtime.lua',
    '/client/ammunition/character_ammunition_routes.lua',
    '/client/equipment/native_knife_owner.lua',
    '/client/equipment/native_melee_owner.lua',
    '/client/equipment/throwables/throwable_quantity_owner.lua',
    '/client/equipment/throwables/native_throwable_adapter.lua',
    '/client/equipment/utility/native_utility_owner.lua',
    '/client/equipment/utility/native_utility_collection.lua',
    '/client/equipment/utility/native_utility_adapter.lua',
    '/client/ammunition/character_ammunition_native_owner.lua',
    '/client/ammunition/character_ammunition_startup.lua',
    '/client/diagnostics/native_acceptance_suite.lua',
    '/client/diagnostics/native_guid_acceptance.lua',
    '/client/ammunition/character_ammunition_actions.lua',
    '/client/equipment/native_equipment_actions.lua',
    '/client/equipment/maintenance/native_maintenance_checkpoint.lua',
    '/client/equipment/throwables/native_throwable_pickup_permissions.lua',
}

files {
    '/data/weapon_holsters.meta'
}

data_file 'WEAPONINFO_FILE_PATCH' '/data/weapon_holsters.meta'

dependencies {
    'feather-mysql',
    'feather-core',
    'feather-character',
    'feather-medical',
    'feather-inventory',
    'feather-menu-v2'
}
