--[[
  NEX.dev Garages — job garage locations
]]

local blips = Nex.Config.GarageDefaults.blips
local marker = Nex.Config.GarageDefaults.marker

Nex.Config.JobGarages = {
  showBlips = true,
  uniqueBlips = false,
  uniqueLocations = true,
  interiors = true,

  locations = {
    ["Mechanic"] = {
      coords = vector3(157.86, -3005.9, 7.03),
      spawn = vector4(165.26, -3014.94, 5.9, 268.8),
      distance = 15,
      job = { "mechanic" },
      type = "car",
      blip = blips.garage,
      hideMarkers = true,
      markers = marker,
      vehiclesType = "owned", -- members store & retrieve their own vehicles here
    },
    ["Police"] = {
      coords = vector3(434.48, -1016.97, 28.83),
      spawn = vector4(434.55, -1014.54, 28.49, 91.56),
      distance = 15,
      job = { "police" },
      type = "car",
      blip = blips.garage,
      hideMarkers = true,
      markers = marker,
      vehiclesType = "spawner",       -- spawn fresh fleet vehicles from the list below
      showLiveriesExtrasMenu = true,  -- let players pick livery & extras before spawning
      vehicles = {
        [1] = {
          model = "police",     -- spawn code
          plate = "PD",         -- plate prefix; false = random (never reuse a plate already in the DB!)
          minJobGrade = 0,
          nickname = "Police car",
          livery = 1,
          extras = { 1, 2 },
          maxMods = true,
        },
        [2] = {
          model = "police2",
          plate = false,
          minJobGrade = 3,
          livery = 2,
          extras = {},
          maxMods = true,
        },
      },
    },
  },
}
