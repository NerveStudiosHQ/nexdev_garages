shared_script "@ReaperV4/imports/bypass.lua"
shared_script "@ReaperV4/imports/bypass_s.lua"
shared_script "@ReaperV4/imports/bypass_c.lua"
lua54 "yes" -- needed for Reaper

fx_version "cerulean"
game "gta5"
lua54 "yes"

name "nex_garages"
author "NEX.dev (donk & 6disr)"
description "NEX Garages — garage & impound system for QBCore / Qbox / ESX"
version "1.0.0"

shared_scripts {
  "@ox_lib/init.lua",
  "config/main.lua", -- must load first: creates Nex.Config
  "config/word-filter.lua",
  "config/features.lua",
  "config/integrations.lua",
  "config/controls.lua",
  "config/park-vehicle.lua",
  "config/store-animation.lua",
  "config/vehicle-mods.lua",
  "config/vehicles.lua",
  "config/vehicle-images.lua",
  "config/impound.lua",
  "config/private-garages.lua",
  "config/custom-garages.lua",
  "config/commands.lua",
  "config/garage-defaults.lua",
  "config/public-garages.lua",
  "config/job-garages.lua",
  "config/gang-garages.lua",
  "config/impound-locations.lua",
  "config/interior.lua",
  "core/shared.lua",
  "bridge/init.lua",
}

client_scripts {
  "bridge/client.lua",
  "bridge/qb/client.lua",
  "bridge/qbx/client.lua",
  "bridge/esx/client.lua",
  "config/hooks-client.lua",
  "core/client/*.lua",
}

server_scripts {
  "@oxmysql/lib/MySQL.lua",
  "bridge/server.lua",
  "bridge/qb/server.lua",
  "bridge/esx/server.lua",
  "config/hooks-server.lua",
  "core/server/webhooks.lua",
  "core/server/*.lua",
}

ui_page "web/dist/index.html"

files {
  "web/dist/index.html",
  "web/dist/**/*",
  "locales/*.json",
}

dependencies {
  "oxmysql",
  "ox_lib",
  "/onesync",
}

escrow_ignore {
  'config/*.lua',
  'bridge/*.lua',
}