fx_version 'cerulean'
game 'gta5'
author 'pScripts [pscripts-store.com - discord.gg/piotreqscripts]'
description 'pScripts Dead Drops - burner phone, anonymous jobs and hidden drops'
lua54 'yes'
version '1.1.0'

-- the page is drawn on the burner phone's screen (DUI); as the NUI page it stays empty
ui_page 'web/build/index.html'

shared_scripts {
	'@ox_lib/init.lua',
	'@p_bridge/imports.lua',
	'config/main.lua',
	'modules/core/shared.lua'
}

client_scripts {
	'modules/screen/client.lua',
	'modules/drops/client.lua',
	'modules/jobs/client.lua',
	'modules/risks/client.lua',
	'modules/bigscore/client.lua',
	'modules/police/client.lua',
	'modules/phone/client.lua'
}

server_scripts {
	'@oxmysql/lib/MySQL.lua',
	'modules/core/server.lua',
	'modules/jobs/server.lua',
	'modules/bigscore/server.lua',
	'modules/police/server.lua',
	'modules/phone/server.lua'
}

files {
	'locales/*.json',
	'stream/p_deaddrops_props.ytyp',
	'web/build/index.html',
	'web/build/**/*'
}

-- the burner phone prop (models/ has its source)
data_file 'DLC_ITYP_REQUEST' 'stream/p_deaddrops_props.ytyp'

dependencies {
	'ox_lib',
	'oxmysql',
	'p_bridge' -- https://github.com/PiotreeQ/p_bridge
}
