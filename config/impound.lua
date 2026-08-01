--[[
  NEX.dev Garages — impound behaviour (locations in config/impound-locations.lua)
]]

Nex.Config.Impound = {
  command = "impound",      -- police impound command
  societyFund = "police",   -- job society fund that receives impound fees (optional)
  showBlips = true,
  uniqueBlips = false,
  timeOptions = { 0, 1, 4, 12, 24, 72, 168 }, -- hold durations, in hours
  maxFee = 50000,           -- hard cap even if UI is bypassed
  requireNearbyVehicle = true,
  nearbyDistance = 8.0,
}
