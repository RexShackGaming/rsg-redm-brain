fx_version 'cerulean'
rdr3_warning 'I acknowledge that this is a prerelease build of RedM, and I am aware my resources *will* become incompatible once RedM ships.'
game 'rdr3'

name 'rsg-lumberjack'
description 'Lumberjack gameplay: grow, chop, carry, and sell wagon loads of logs'
version '3.3.3'
license 'GPL-3.0-or-later'

shared_scripts {
    '@rsg-core/shared/locale.lua',
    'shared/config.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/database.lua',
    'server/main.lua',
    'server/versionchecker.lua'
}

client_scripts {
    'client/main.lua'
}

dependencies {
    'rsg-core',
    'rsg-target',
    'rsg-inventory',
    'oxmysql',
}

files {
    'locales/*.json'
}

lua54 'yes'
