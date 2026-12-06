-- Copyright (C) 2026 RexShackGaming
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY. See LICENSE.
fx_version 'cerulean'
rdr3_warning 'I acknowledge that this is a prerelease build of RedM, and I am aware my resources *will* become incompatible once RedM ships.'
game 'rdr3'
lua54 'yes'
license 'GPL-3.0-or-later'

name 'rsg-scratchcards'
description 'Old western scratch cards for RSG Framework'
version '3.0.1'

shared_scripts { '@rsg-core/shared/locale.lua', 'shared/config.lua' }
client_scripts { 'client/client.lua' }
server_scripts { '@oxmysql/lib/MySQL.lua', 'server/database.lua', 'server/server.lua', 'server/versionchecker.lua' }

ui_page 'html/index.html'
files { 'locales/*.json', 'html/index.html', 'html/style.css', 'html/script.js' }

dependencies { 'rsg-core', 'rsg-inventory', 'oxmysql' }
