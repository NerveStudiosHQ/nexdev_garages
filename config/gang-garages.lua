--[[
  NEX.dev Garages — gang garage locations (QBCore/Qbox by default)
]]

local blips = Nex.Config.GarageDefaults.blips
local marker = Nex.Config.GarageDefaults.marker

Nex.Config.GangGarages = {
  customESXIntegration = false, -- set true after wiring a gang system into bridge/client.lua + bridge/server.lua
  showBlips = true,
  uniqueBlips = false,
  uniqueLocations = true,
  interiors = true,

  locations = {
    ["The Lost MC"] = {
      coords = vector3(439.18, -1518.48, 29.28),
      spawn = vector4(439.18, -1518.48, 29.28, 139.06),
      distance = 15,
      gang = { "lostmc" },
      type = "car",
      blip = blips.garage,
      hideMarkers = true,
      markers = marker,
      vehiclesType = "personal", -- members can also use their personal vehicles here
    },
  },
}
