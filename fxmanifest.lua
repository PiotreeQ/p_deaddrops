fx_version 'cerulean'
game 'gta5'
author 'pScripts [tebex.pscripts.store]'
description 'pScripts resource'
lua54 'yes'
version '1.0.0'

ui_page 'web/build/index.html'

shared_scripts {
	'@ox_lib/init.lua',
	'@p_bridge/imports.lua',
	'config/main.lua'
}

client_scripts {
	'modules/ui/client.lua'
}

server_scripts {
	'@oxmysql/lib/MySQL.lua',
	'modules/core/server.lua'
}

files {
	'locales/*.json',
	'web/build/index.html',
	'web/build/**/*'
}

escrow_ignore {
	'config/*.lua'
}

dependencies {
	'ox_lib',
	'oxmysql',
	'p_bridge'
}
