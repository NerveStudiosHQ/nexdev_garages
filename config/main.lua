--[[
  ███╗   ██╗███████╗██╗  ██╗     ██████╗  █████╗ ██████╗  █████╗  ██████╗ ███████╗███████╗
  ████╗  ██║██╔════╝╚██╗██╔╝    ██╔════╝ ██╔══██╗██╔══██╗██╔══██╗██╔════╝ ██╔════╝██╔════╝
  ██╔██╗ ██║█████╗   ╚███╔╝     ██║  ███╗███████║██████╔╝███████║██║  ███╗█████╗  ███████╗
  ██║╚██╗██║██╔══╝   ██╔██╗     ██║   ██║██╔══██║██╔══██╗██╔══██║██║   ██║██╔══╝  ╚════██║
  ██║ ╚████║███████╗██╔╝ ██╗    ╚██████╔╝██║  ██║██║  ██║██║  ██║╚██████╔╝███████╗███████║
  ╚═╝  ╚═══╝╚══════╝╚═╝  ╚═╝     ╚═════╝ ╚═╝  ╚═╝╚═╝  ╚═╝╚═╝  ╚═╝ ╚═════╝ ╚══════╝╚══════╝

  NEX.dev Garages — general configuration

  The config is split per domain:
    config/main.lua             this file — locale, framework, misc toggles
    config/word-filter.lua      blocked words for nicknames, impound reasons, etc.
    config/integrations.lua     fuel / keys / notify / target / banking hooks
    config/controls.lua         key binds & interaction prompts
    config/vehicles.lua         spawning, retrieval fees, transfers, labels
    config/vehicle-images.lua   thumbnail image sources (CDN / Fivemanage)
    config/impound.lua          impound behaviour
    config/impound-locations.lua impound lot locations
    config/private-garages.lua  player-owned private garages
    config/commands.lua         staff / admin commands
    config/garage-defaults.lua  shared blip & marker defaults
    config/public-garages.lua  public garage locations
    config/job-garages.lua      job garage locations
    config/gang-garages.lua     gang garage locations
    config/interior.lua         walk-in showroom interior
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

  -- ── UI theme ────────────────────────────────────────────────────────────────
  UI = {
    accentColor = "#ffffff",     -- buttons, highlights, progress bars, active states
    accentTextColor = "#000000", -- text on accent-colored surfaces
  },

  -- ── Cinematic garage (in-world vehicle browser) — BETA ──────────────────────
  -- BETA: still being polished — report anything odd on our Discord.
  -- Replaces the garage list menu: browse stored vehicles with the arrow keys,
  -- E / ENTER drives, BACKSPACE / ESC exits. Impound lots and job spawner
  -- garages always keep the classic menu, and the classic panel still opens
  -- when nothing is parked here (so vehicles stored elsewhere stay manageable).
  CinematicGarage = {
    enabled = false,
    camera = {                            -- offsets relative to the previewed vehicle
      coords = vector3(3.0, 5.5, 0.3),    -- camera position offset
      focus = vector3(-0.75, 1.2, 0.0),   -- look-at offset
      fov = 35.0,
    },
    transitionMs = 650,   -- camera blend into / out of the cinematic
    switchMs = 350,       -- camera interp when changing vehicles
    screenEffects = true,   -- held vignette while browsing, bright pulse in/out
    vignetteStrength = 1.0, -- 0.0 - 1.0 intensity of the held vignette
    dof = {                 -- depth of field: vehicle in focus, background blurred
      enabled = true,
      strength = 0.75,      -- 0.0 - 1.0 background blur intensity
      nearOffset = 2.5,     -- focus starts this many metres in front of the vehicle
      farOffset = 7.0,      -- focus ends this many metres behind it; further = blur
    },
    showroom = {            -- darken the world, keep the car lit like a studio
      enabled = true,
      darkness = 0.7,       -- 0.0 - 1.0 how hard the environment is dimmed
      lights = true,        -- overhead fill + front/rear spotlights on the vehicle
      lightColor = { r = 255, g = 255, b = 255 },
    },
    wipeTransition = true,  -- accent-edged wipe panel sweeping across on enter & exit
    seatPlayer = true,      -- sit the player in the previewed vehicle's driver seat
    hideHud = true,         -- hide minimap, GTA HUD, and detected framework HUDs while browsing
    privateBucket = true,   -- browse in a private routing bucket: other players and their
                            -- vehicles never appear in the shot; always restored on exit
  },

  -- ── Misc ────────────────────────────────────────────────────────────────────
  AutoRunSQL = true,                     -- run install/*.sql automatically on start
  ReturnToPreviousRoutingBucket = false, -- restore the player's bucket when leaving interiors
  Debug = true,
}
