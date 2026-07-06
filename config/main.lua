--[[
  ███╗   ██╗███████╗██╗  ██╗     ██████╗  █████╗ ██████╗  █████╗  ██████╗ ███████╗███████╗
  ████╗  ██║██╔════╝╚██╗██╔╝    ██╔════╝ ██╔══██╗██╔══██╗██╔══██╗██╔════╝ ██╔════╝██╔════╝
  ██╔██╗ ██║█████╗   ╚███╔╝     ██║  ███╗███████║██████╔╝███████║██║  ███╗█████╗  ███████╗
  ██║╚██╗██║██╔══╝   ██╔██╗     ██║   ██║██╔══██║██╔══██╗██╔══██║██║   ██║██╔══╝  ╚════██║
  ██║ ╚████║███████╗██╔╝ ██╗    ╚██████╔╝██║  ██║██║  ██║██║  ██║╚██████╔╝███████╗███████║
  ╚═╝  ╚═══╝╚══════╝╚═╝  ╚═╝     ╚═════╝ ╚═╝  ╚═╝╚═╝  ╚═╝╚═╝  ╚═╝ ╚═════╝ ╚══════╝╚══════╝

  NEX Garages — core configuration
  Garage / impound / interior locations live in config/garages.lua
  Custom event hooks live in config/hooks-client.lua & config/hooks-server.lua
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

  -- ── Third-party integrations ────────────────────────────────────────────────
  Integrations = {
    fuel = "none",          -- "LegacyFuel", "ps-fuel", "lj-fuel", "ox_fuel", "cdn-fuel", "hyon_gas_station",
                            -- "okokGasStation", "nd_fuel", "myFuel", "ti_fuel", "Renewed-Fuel", "rcore_fuel", "none"
    vehicleKeys = "none",   -- "qb-vehiclekeys", "MrNewbVehicleKeys", "jaksam-vehicles-keys", "qs-vehiclekeys",
                            -- "mk_vehiclekeys", "wasabi_carlock", "cd_garage", "okokGarage", "t1ger_keys",
                            -- "Renewed", "tgiann-hotwire", "none"
    notifications = "auto", -- "auto", "default", "okokNotify", "ox_lib", "ps-ui"
    banking = "auto",       -- "auto", "qb-banking", "qb-management", "esx_addonaccount", "Renewed-Banking", "okokBanking", "fd_banking"
    gangs = "auto",         -- "auto", "qb-gangs", "rcore_gangs"
    drawText = "auto",      -- "auto", "qb-DrawText", "okokTextUI", "ox_lib", "ps-ui"

    target = {
      enabled = false,
      resource = "ox_target", -- "ox_target" | "qb-target"
      ped = "s_m_y_valet_01",
    },

    radial = {
      enabled = false,
      resource = "ox_lib",
    },
  },

  -- ── Prompts & key binds ─────────────────────────────────────────────────────
  -- Control IDs: https://docs.fivem.net/docs/game-references/controls/
  Controls = {
    openGarage = { key = 38, prompt = "[E] Open Garage" },
    openImpound = { key = 38, prompt = "[E] Open Impound" },
    storeVehicle = { key = 38, prompt = "[E] Store Vehicle" },
    exitInterior = { key = 38, prompt = "[E] Exit Garage" },
  },

  -- ── Vehicle spawning & persistence ──────────────────────────────────────────
  Spawning = {
    dontPutPlayerInVehicle = false, -- spawn the vehicle without warping the player into it
    saveDamage = true,              -- persist & restore body/engine damage
    advancedDamage = true,          -- per-panel deformation (Kiminaze's VehicleDeformation)
    savePropsOnStore = true,        -- persist mods/props when a vehicle is stored
    checkVehicleModel = true,       -- extra security: entity model must match the DB row
    useServerSetter = false,        -- create vehicles with CreateVehicleServerSetter
  },

  -- ── Retrieval fees & duplicates ─────────────────────────────────────────────
  Retrieval = {
    returnCost = 2500,              -- "towing" fee when the vehicle was left out / destroyed
    returnCostSocietyFund = false,  -- job name of a society fund to pay return fees into (optional)
    infiniteSpawns = {
      public = false, -- public & private garages
      job = false,
      gang = false,
    },
  },

  -- ── Vehicle transfers ───────────────────────────────────────────────────────
  Transfers = {
    betweenGarages = true,
    betweenPlayers = true,
    garageCost = 2500,                 -- cost to move a vehicle to a different garage
    hidePlayerNames = false,           -- show "ID 3" instead of character names
    blockUnregisteredGarages = false,  -- disallow transfers into garages added at runtime by other scripts
    playerBlacklist = {                -- spawn names that can never be transferred between players
      "spawnName",
    },
  },

  -- ── Impound ─────────────────────────────────────────────────────────────────
  Impound = {
    command = "iv",           -- police impound command
    societyFund = "police",   -- job society fund that receives impound fees (optional)
    showBlips = true,
    uniqueBlips = false,
    timeOptions = { 0, 1, 4, 12, 24, 72, 168 }, -- hold durations, in hours
    -- locations: see config/garages.lua
  },

  -- ── Private garages ─────────────────────────────────────────────────────────
  PrivateGarages = {
    command = "privategarages",
    jobRestriction = { "realestate" }, -- jobs allowed to use the command (admins always can)
    interiors = true,
    hideBlips = false,
    blip = { id = 357, color = 0, scale = 0.7 },
  },

  -- ── Staff commands ──────────────────────────────────────────────────────────
  Commands = {
    changePlate = "vplate",              -- admin: change a vehicle's plate
    deleteVehicle = "dvdb",              -- admin: delete closest vehicle from the DB
    returnVehicle = "vreturn",           -- admin: force a vehicle back into its garage
    setJobVehicle = "setjobvehicle",     -- admin: convert current vehicle to a job vehicle
    removeJobVehicle = "removejobvehicle",
    setGangVehicle = "setgangvehicle",
    removeGangVehicle = "removegangvehicle",
  },

  -- ── Pretty vehicle names ────────────────────────────────────────────────────
  -- Mainly for ESX imports; QBCore reads labels from shared vehicles.
  VehicleLabels = {
    ["spawnName"] = "Pretty Vehicle Label",
  },

  -- ── Misc ────────────────────────────────────────────────────────────────────
  AutoRunSQL = true,                     -- run install/*.sql automatically on start
  ReturnToPreviousRoutingBucket = false, -- restore the player's bucket when leaving interiors
  Debug = false,
}
