-- Copyright (C) 2026 RexShackGaming
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY. See LICENSE.

fx_version 'cerulean'
game 'rdr3'
rdr3_warning 'I acknowledge that this is a prerelease build of RedM, and I am aware my resources *will* become incompatible once RedM ships.'

lua54 'yes'

name 'rsg-loading'
author 'RexShack'
description 'RSG RedM Loading Screen'
version '3.0.7'
license 'GPL-3.0-or-later'

shared_scripts {
    '@rsg-core/shared/locale.lua',
    'config.lua'
}

server_scripts {
    'server/server.lua',
    'server/versionchecker.lua'
}

loadscreen 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/script.js',
    'html/fonts.css',
    'html/fonts/*',
    'html/music/*',
    'locales/*.json',
    'html/config.json',
    'html/images/*',
    'config.lua'
}

loadscreen_manual_shutdown 'yes'

dependencies {
    'rsg-core'
}
