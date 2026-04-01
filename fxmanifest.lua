fx_version 'cerulean'
game 'gta5'
lua54 'yes'

author 'LN-firma'
description 'Realistisches Firmen-System fuer ESX/QBCore'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
    'shared/utils.lua'
}

client_scripts {
    'client/main.lua'
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/framework.lua',
    'server/main.lua'
}
