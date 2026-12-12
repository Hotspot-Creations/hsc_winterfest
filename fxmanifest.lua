fx_version 'cerulean'
game 'gta5'

author 'Hotspot Creations'
description 'HSC Winterfest — Seasonal Activities, Operation Santa and Celebrations'
version '1.1.0-rc.1'

shared_scripts {
    '@ox_lib/init.lua',
    'shared/config.lua',
    'racing/routes.lua',
    'control_center/config.lua',
    'celebration/extras_config.lua',
    'bridge/prompt_sandy_config.lua',
    'celebration/extras_visuals_config.lua',
    'celebration/extras_patterns.lua',
    'operation_santa/config.lua',
    'operation_santa/chapters.lua',
    'onboarding/config.lua',
    'secrets/bell_prop_config.lua',
}

server_scripts {
    'bridge/server.lua',
    'bridge/prompt_sandy_server.lua',
    'server/answers.lua',
    'core/server.lua',
    'utils/server.lua',
    'advent/server.lua',
    'charity/server.lua',
    'santa/server.lua',
    'scavenger/server.lua',
    'deliveries/server.lua',
    'heist/server.lua',
    'fair/server.lua',
    'fair/wheel_server.lua',
    'puzzles/server.lua',
    'decorations/server.lua',
    'reindeer/server.lua',
    'racing/server.lua',
    'workshop/server.lua',
    'photos/server.lua',
    'rescues/server.lua',
    'secrets/server.lua',
    'celebration/server.lua',
    'control_center/server.lua',
    'celebration/extras_server.lua',
    'control_center/celebration_extras_server.lua',
    'operation_santa/server_config.lua',
    'operation_santa/server.lua',
    'onboarding/server.lua',
}

ui_page 'ui/index.html'

data_file 'DLC_ITYP_REQUEST' 'stream/christmasdecor.ytyp'

files {
    'ui/index.html',
    'ui/app.js',
    'ui/style.css',
    'ui/icons.js',
    'ui/mark.svg',
    'ui/fair.webp',
    'ui/body.woff2',
    'ui/display.woff2',
    'stream/christmasdecor.ytyp',
}

client_scripts {
    'client/diagnostics.lua',
    'core/client.lua',
    'bridge/prompt_sandy_client.lua',
    'scavenger/client.lua',
    'deliveries/client.lua',
    'santa/client.lua',
    'rescues/client.lua',
    'heist/client.lua',
    'puzzles/client.lua',
    'fair/client.lua',
    'fair/wheel_client.lua',
    'racing/client.lua',
    'decorations/client.lua',
    'celebration/client.lua',
    'client/main.lua',
    'advent/client.lua',
    'charity/client.lua',
    'ui/client.lua',
    'workshop/client.lua',
    'photos/client.lua',
    'secrets/client.lua',
    'control_center/client.lua',
    'celebration/extras_client.lua',
    'operation_santa/client.lua',
    'onboarding/client.lua',
    'secrets/bell_prop_client.lua',
}

dependency 'ox_lib'

escrow_ignore {
    'shared/config.lua',
    'racing/routes.lua',
    'control_center/config.lua',
    'celebration/extras_config.lua',
    'celebration/extras_visuals_config.lua',
    'celebration/extras_patterns.lua',
    'bridge/prompt_sandy_config.lua',
    'operation_santa/config.lua',
    'operation_santa/chapters.lua',
    'operation_santa/server_config.lua',
    'onboarding/config.lua',
    'secrets/bell_prop_config.lua',
    'ui/index.html',
    'ui/app.js',
    'ui/style.css',
    'ui/icons.js',
    'ui/mark.svg',
    'ui/fair.webp',
    'ui/body.woff2',
    'ui/display.woff2',
    'README.md',
    'docs/*.md',
}
