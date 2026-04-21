fx_version 'cerulean'
game 'gta5'

author 'derkleinlord'
description 'dkl-Tow - Fladbed abschleppscript'
version '1.1.0'

shared_scripts {
    '@ox_lib/init.lua',
    '@qbx_core/shared/locale.lua',
    'config.lua',
}

client_scripts {
    'client/main.lua'
}

dependencies  {
    'qbx_core',
    'ox_lib',
    'ox_target'
}

lua54 'yes'