--[[
  NEX Garages — vehicle spawning, retrieval, transfers & labels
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
  garageCost = 2500,                 -- cost to move a vehicle to a different garage
  hidePlayerNames = false,           -- show "ID 3" instead of character names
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
