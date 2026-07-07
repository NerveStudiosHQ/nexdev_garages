--[[
  ███╗   ██╗███████╗██╗  ██╗     ██████╗  █████╗ ██████╗  █████╗  ██████╗ ███████╗███████╗
  ████╗  ██║██╔════╝╚██╗██╔╝    ██╔════╝ ██╔══██╗██╔══██╗██╔══██╗██╔════╝ ██╔════╝██╔════╝
  ██╔██╗ ██║█████╗   ╚███╔╝     ██║  ███╗███████║██████╔╝███████║██║  ███╗█████╗  ███████╗
  ██║╚██╗██║██╔══╝   ██╔██╗     ██║   ██║██╔══██║██╔══██╗██╔══██║██║   ██║██╔══╝  ╚════██║
  ██║ ╚████║███████╗██╔╝ ██╗    ╚██████╔╝██║  ██║██║  ██║██║  ██║╚██████╔╝███████╗███████║
  ╚═╝  ╚═══╝╚══════╝╚═╝  ╚═╝     ╚═════╝ ╚═╝  ╚═╝╚═╝  ╚═╝╚═╝  ╚═╝ ╚═════╝ ╚══════╝╚══════╝

  NEX Garages — general configuration

  The config is split per domain:
    config/main.lua             this file — locale, framework, misc toggles
    config/word-filter.lua      blocked words for nicknames, impound reasons, etc.
    config/integrations.lua     fuel / keys / notify / target / banking hooks
    config/controls.lua         key binds & interaction prompts
    config/vehicles.lua         spawning, retrieval fees, transfers, labels
    config/vehicle-images.lua   thumbnail image sources (CDN / Fivemanage)
    config/impound.lua          impound behaviour
    config/private-garages.lua  player-owned private garages
    config/commands.lua         staff / admin commands
    config/garages.lua          garage, impound & interior locations
    config/hooks-client.lua     custom client event hooks
    config/hooks-server.lua     custom server event hooks
]]

Nex = {}

Nex.Config = {

  -- ── Localisation ────────────────────────────────────────────────────────────
  Locale = "en",
  Format = {
    dateNumber = "en-US", -- number & date formatting locale for the UI
    currency = "USD",
  },

  -- ── Framework ───────────────────────────────────────────────────────────────
  Framework = "auto", -- "auto" | "QBCore" | "Qbox" | "ESX"

  -- ── Misc ────────────────────────────────────────────────────────────────────
  AutoRunSQL = true,                     -- run install/*.sql automatically on start
  ReturnToPreviousRoutingBucket = false, -- restore the player's bucket when leaving interiors
  Debug = false,
}
