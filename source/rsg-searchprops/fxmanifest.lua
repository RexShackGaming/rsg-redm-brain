fx_version 'cerulean'
rdr3_warning 'I acknowledge that this is a prerelease build of RedM, and I am aware my resources *will* become incompatible once RedM ships.'
game 'rdr3'
lua54 'yes'

name 'rsg-searchprops'
description 'Search props (crates, barrels, chests...) for money or items'
author 'RexShackGaming'
version '3.0.0'
license 'GPL-3.0-or-later'

shared_scripts {
    '@rsg-core/shared/locale.lua',
    'shared/config.lua',
    'shared/shared.lua',
}

client_scripts {
    'client/client.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/database.lua',
    'server/server.lua',
    'server/versionchecker.lua',
}

files {
    'locales/*.json',
}

dependencies {
    'rsg-core',
    'rsg-inventory',
    'rsg-target',
    'oxmysql',
}
