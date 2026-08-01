--[[
  NEX.dev Garages — impound lot locations (behaviour/settings in config/impound.lua)
]]

local blips = Nex.Config.GarageDefaults.blips
local marker = Nex.Config.GarageDefaults.marker

Nex.Config.Impound.locations = {
  ["Impound A"] = {
    coords = vector3(410.8, -1626.26, 29.29),
    spawn = vector4(408.44, -1630.88, 29.29, 136.88),
    distance = 15,
    type = "car",
    job = { "police" }, -- jobs with full impound access at this lot
    blip = blips.impound,
    hideMarkers = true,
    markers = marker,
  },
  ["Impound B"] = {
    coords = vector3(1649.71, 3789.61, 34.79),
    spawn = vector4(1643.66, 3798.36, 34.49, 216.16),
    distance = 15,
    type = "car",
    job = { "police" },
    blip = blips.impound,
    hideMarkers = true,
    markers = marker,
  },
}
