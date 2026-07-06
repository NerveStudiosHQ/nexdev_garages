--[[
  NEX Garages — impound
  Impound locations live in config/garages.lua
]]

Nex.Config.Impound = {
  command = "iv",           -- police impound command
  societyFund = "police",   -- job society fund that receives impound fees (optional)
  showBlips = true,
  uniqueBlips = false,
  timeOptions = { 0, 1, 4, 12, 24, 72, 168 }, -- hold durations, in hours
}
