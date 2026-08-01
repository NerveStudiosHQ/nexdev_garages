--[[
  NEX.dev Garages — show stored performance mods in the garage UI
  Values are read from saved vehicle props (mods column / ESX vehicle column).
]]

Nex.Config.VehicleMods = {
  enabled = true,

  -- Toggle each mod row in the garage UI
  mods = {
    engine = true,
    brakes = true,
    transmission = true,
    suspension = true,
    armor = true,
    turbo = true,
  },
}
