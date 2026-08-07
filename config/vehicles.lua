--[[
--[[
  ███╗   ██╗███████╗██╗  ██╗     ██████╗  █████╗ ██████╗  █████╗  ██████╗ ███████╗███████╗
  ████╗  ██║██╔════╝╚██╗██╔╝    ██╔════╝ ██╔══██╗██╔══██╗██╔══██╗██╔════╝ ██╔════╝██╔════╝
  ██╔██╗ ██║█████╗   ╚███╔╝     ██║  ███╗███████║██████╔╝███████║██║  ███╗█████╗  ███████╗
  ██║╚██╗██║██╔══╝   ██╔██╗     ██║   ██║██╔══██║██╔══██╗██╔══██║██║   ██║██╔══╝  ╚════██║
  ██║ ╚████║███████╗██╔╝ ██╗    ╚██████╔╝██║  ██║██║  ██║██║  ██║╚██████╔╝███████╗███████║
  ╚═╝  ╚═══╝╚══════╝╚═╝  ╚═╝     ╚═════╝ ╚═╝  ╚═╝╚═╝  ╚═╝╚═╝  ╚═╝ ╚═════╝ ╚══════╝╚══════╝
  NEX.dev Garages — vehicle spawning, retrieval, transfers & labels
]]

-- ── Vehicle spawning & persistence ────────────────────────────────────────────
Nex.Config.Spawning = {
  dontPutPlayerInVehicle = false, -- spawn the vehicle without warping the player into it
  saveDamage = true,              -- persist & restore body/engine damage
  advancedDamage = true,          -- per-panel deformation (Kiminaze's VehicleDeformation)
  savePropsOnStore = true,        -- persist mods/props when a vehicle is stored
  checkVehicleModel = true,       -- extra security: entity model must match the DB row
  useServerSetter = false,        -- create vehicles with CreateVehicleServerSetter
}

-- ── Retrieval fees & duplicates ───────────────────────────────────────────────
Nex.Config.Retrieval = {
  returnCost = 2500,              -- "towing" fee when the vehicle was left out / destroyed
  returnCostSocietyFund = false,  -- job name of a society fund to pay return fees into (optional)
  infiniteSpawns = {
    public = false, -- public & private garages
    job = false,
    gang = false,
  },
}

-- ── Vehicle transfers ─────────────────────────────────────────────────────────
Nex.Config.Transfers = {
  betweenGarages = true,
  betweenPlayers = true,
  garageCost = 1250,                 -- cost to move a vehicle to a different garage
  hidePlayerNames = true,           -- show "ID 3" instead of character names
  nearbyPlayerRadius = 10.0,         -- player transfers / shares / sales only list & allow
                                     -- players within this many meters (false = whole server)
  blockUnregisteredGarages = false,  -- disallow transfers into garages added at runtime by other scripts
  playerBlacklist = {                -- spawn names that can never be transferred between players
    "spawnName",
  },
}

-- ── Pretty vehicle names ──────────────────────────────────────────────────────
-- Mainly for ESX imports; QBCore reads labels from shared vehicles.
Nex.Config.VehicleLabels = {
  ["spawnName"] = "Pretty Vehicle Label",
}

-- ── Custom vehicle thumbnails (full image URLs) ───────────────────────────────
-- Use the vehicle spawn code as the key and any public image link as the value.
-- Works for addon / custom cars that are not on the default FiveM CDN.
--
-- Example:
--   ["mycustomcar"] = "https://r2.fivemanage.com/your-bucket/mycustomcar.png",
--   ["polsentinel"] = "https://cdn.example.com/garage/polsentinel.webp",
--
-- You can also set a global CDN template in config/vehicle-images.lua and/or
-- per-vehicle overrides there. Lookup order:
--   1. VehicleImageLinks (this table)
--   2. VehicleImages.overrides
--   3. VehicleImages.url template (%s = spawn name)
Nex.Config.VehicleImageLinks = {
  -- ["spawnName"] = "https://example.com/vehicle.png",
}

-- ── Vehicle types (car / air / sea) ───────────────────────────────────────────
-- Every garage has a `type` and only lists, accepts and hands back vehicles of
-- that type: boat garages hold boats, hangars hold helicopters and planes, car
-- garages hold everything else.
--
-- The type is read from the game's own vehicle class (14 = boats, 15 = helis,
-- 16 = planes). Only add entries here for addon vehicles that ship with the
-- wrong class — for example a jetski built on a car chassis. Entries listed
-- here are authoritative: the server uses them without asking a client.
Nex.Config.VehicleTypes = {
  -- ["mycustomboat"] = "sea",
  -- ["mycustomheli"] = "air",
}

-- ── Speed-based vehicle classes (fInitialDriveMaxFlatVel from handling) ───────
-- Garages can set vehicleClasses = { "C", "D" } to restrict which tiers may park there.
-- Leave vehicleClasses empty / omit it to allow every class.
Nex.Config.VehicleClasses = {
  enabled = true,
  handlingField = "fInitialDriveMaxFlatVel",
  -- When true, every car garage without its own rules allows all configured tiers.
  applyToAllCarGarages = true,
  -- Optional global default (applied after per-location and section rules).
  -- Example: defaultGarageClasses = { "C", "D" },
  defaultGarageClasses = nil,
  tiers = {
    { id = "D", label = "D Class", min = 0,   max = 119.99 },
    { id = "C", label = "C Class", min = 120, max = 134.99 },
    { id = "B", label = "B Class", min = 135, max = 149.99 },
    { id = "A", label = "A Class", min = 150, max = 164.99 },
    { id = "S", label = "S Class", min = 165, max = 99999 },
  },
  -- Force specific spawn names into a tier (overrides handling lookup)
  overrides = {
    -- ["adder"] = "S",
  },
  -- Used when handling cannot be read; nil = skip class checks for that vehicle
  fallbackClass = "C",
}
