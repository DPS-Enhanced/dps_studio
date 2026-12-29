fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'dps-studio'
author 'DPS Enhanced'
description 'DPS Studio (/studio): build the rooms players use every day. Rooms, saved looks, furniture, shells, inspect, spots, doors, voices and history on one panel.'
version '1.24.0'

shared_scripts {
    '@ox_lib/init.lua',
    'shared/logic.lua',
    'shared/snap.lua',
    'shared/shellmeta.lua',
    'shared/shells.lua',
    'shared/ipls.lua',
    'shared/gameinteriors.lua',
    'shared/interiorkinds.lua',
    'shared/crowds.lua',
    'shared/propfiles.lua',
}
client_scripts {
    'client/body.lua',     -- holds the admin's body and lets go of it: every screen that moves them
    'client/rooms.lua',
    'client/view.lua',     -- walk or fly: the camera place.lua aims from
    'client/place.lua',
    'client/inspect.lua',
    'client/mark.lua',
    'client/stage.lua',    -- the photo stage booth.lua, pedbooth.lua and shellbooth.lua share
    'client/booth.lua',
    'client/pedbooth.lua',
    'client/floor.lua',    -- where to stand in a shell: shellcheck.lua, shellbooth.lua and panel.lua need it
    'client/shellcheck.lua',
    'client/shellbooth.lua',
    'client/placebooth.lua', -- needs floor.lua and stage.lua
    'client/doorfind.lua',  -- needs floor.lua and stage.lua
    'client/carbooth.lua',
    'client/flyover.lua',
    'client/ipl.lua',
    'client/doors.lua',
    'client/manage.lua',   -- room owners and managers, /roomowner, /roomexit (needs doors.lua)
    'client/portals.lua',  -- portals: two places joined, made one side at a time (/portal, /portals)
    'client/voices.lua',   -- pick the ped that gets a line (needs rooms.lua)
    'client/panel.lua',
    'client/crowds.lua',
    'client/falls.lua',    -- who falls near you, for the game log
}
server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/main.lua',
    'server/flyover.lua',
    'server/carphotos.lua',
    'server/pedphotos.lua',   -- needs carphotos.lua
    'server/shellphotos.lua', -- needs carphotos.lua
    'server/shellcheck.lua',
    'server/crowds.lua',
    'server/voices.lua',
}

ui_page 'html/index.html'
data_file 'DLC_ITYP_REQUEST' 'mp_residential.ytyp'
data_file 'DLC_ITYP_REQUEST' 'm24_1_dlc_int_01.ytyp'
data_file 'DLC_ITYP_REQUEST' 'sum_int_mp_yacht.ytyp'

files { 'html/index.html', 'html/style.css', 'html/dps-look.css', 'html/propwords.js', 'html/app.js', 'html/library.json', 'html/dps-logo.svg', 'data/timecycle_studio.xml' }
data_file 'TIMECYCLEMOD_FILE' 'data/timecycle_studio.xml'

dependencies { 'ox_lib', 'oxmysql' }

provide 'jg-vehiclestudio'   -- vehicle photos: scripts that ask jg-vehiclestudio for getImages get Studio's
