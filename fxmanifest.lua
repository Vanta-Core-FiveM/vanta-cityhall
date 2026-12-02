fx_version 'cerulean'
game 'gta5'
lua54 'yes'
use_fxv2_oal 'yes'
name 'vanta-cityhall'
author 'Vanta Core'
description 'City hall for Vanta Core: ID cards, licences, the job centre and driving lessons, forked from qb-cityhall'
version '3.0.0'
repository 'https://github.com/Vanta-Core-FiveM/vanta-cityhall'

-- Lets resources that use exports['qb-cityhall'] or depend on it run with this one instead.
provide 'qb-cityhall'

shared_scripts {
    '@vanta-core/shared/locale.lua',
    'locales/en.lua',
    'locales/*.lua',
    'config.lua',
}

-- No PolyZone or qb-menu needed: lib/zones.lua does the box checks and the menu is in the page.
client_scripts {
    'lib/zones.lua',
    'client/main.lua',
}

server_script 'server/main.lua'

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/vanta.css',
    'html/cityhall.css',
    'html/app.js',
}

dependency 'vanta-core'
