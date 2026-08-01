--[[
  NEX.dev Garages — public garage locations
  Every garage name must be UNIQUE across all garage / impound sections.

  Entry fields:
    coords       vector3   interaction point
    spawn        vector4 or { vector4, ... }   vehicle spawn point(s)
    distance     number    interaction radius
    type         "car" | "air" | "sea"
    vehicleClasses { "D", "C" }   optional speed tiers; omit for all classes
    blip         { id, color, scale } — omit to use the section default
    hideBlip     boolean
    markers      marker table — omit to use the shared default
    hideMarkers  boolean
]]

local blips = Nex.Config.GarageDefaults.blips
local marker = Nex.Config.GarageDefaults.marker

Nex.Config.PublicGarages = {
  showBlips = true,
  uniqueBlips = false,     -- append the garage name to each blip
  uniqueLocations = true,  -- vehicles are only retrievable from the garage they're parked at
  interiors = true,        -- walk-in showroom ("Go inside")
  -- Optional: default speed classes for every public car garage (individual locations can override)
  -- vehicleClasses = { "C", "D" },

  locations = {
    -- If you rename Legion Square, also change the `garage_id` default in your vehicles table
    ["Legion Square"] = {
      coords = vector3(215.09, -805.17, 30.81),
      spawn = {
        vector4(216.84, -802.02, 30.78, 69.82),
        vector4(218.09, -799.42, 30.76, 66.17),
        vector4(219.29, -797.23, 30.75, 65.4),
        vector4(219.59, -794.44, 30.75, 69.35),
        vector4(220.63, -792.03, 30.75, 63.76),
        vector4(206.81, -798.35, 30.99, 248.53),
      },
      distance = 15,
      type = "car",
      blip = blips.garage,
      hideMarkers = true,
      markers = marker,
    },
    ["Islington South"] = {
      coords = vector3(273.0, -343.85, 44.91),
      spawn = vector4(270.75, -340.51, 44.92, 342.03),
      distance = 15,
      type = "car",
      blip = blips.garage,
      hideMarkers = true,
      markers = marker,
    },
    ["Grove Street"] = {
      coords = vector3(14.66, -1728.52, 29.3),
      spawn = vector4(23.93, -1722.9, 29.3, 310.58),
      distance = 15,
      type = "car",
      blip = blips.garage,
      hideMarkers = true,
      markers = marker,
    },
    ["Mirror Park"] = {
      coords = vector3(1032.84, -765.1, 58.18),
      spawn = vector4(1023.2, -764.27, 57.96, 319.66),
      distance = 15,
      type = "car",
      blip = blips.garage,
      hideMarkers = true,
      markers = marker,
    },
    ["Beach"] = {
      coords = vector3(-1248.69, -1425.71, 4.32),
      spawn = vector4(-1244.27, -1422.08, 4.32, 37.12),
      distance = 15,
      type = "car",
      blip = blips.garage,
      hideMarkers = true,
      markers = marker,
    },
    ["Great Ocean Highway"] = {
      coords = vector3(-2961.58, 375.93, 15.02),
      spawn = vector4(-2964.96, 372.07, 14.78, 86.07),
      distance = 15,
      type = "car",
      blip = blips.garage,
      hideMarkers = true,
      markers = marker,
    },
    ["Sandy South"] = {
      coords = vector3(217.33, 2605.65, 46.04),
      spawn = vector4(216.94, 2608.44, 46.33, 14.07),
      distance = 15,
      type = "car",
      blip = blips.garage,
      hideMarkers = true,
      markers = marker,
    },
    ["Sandy North"] = {
      coords = vector3(1878.44, 3760.1, 32.94),
      spawn = vector4(1880.14, 3757.73, 32.93, 215.54),
      distance = 15,
      type = "car",
      blip = blips.garage,
      hideMarkers = true,
      markers = marker,
    },
    ["North Vinewood Blvd"] = {
      coords = vector3(365.21, 295.65, 103.46),
      spawn = vector4(364.84, 289.73, 103.42, 164.23),
      distance = 15,
      type = "car",
      blip = blips.garage,
      hideMarkers = true,
      markers = marker,
    },
    ["Grapeseed"] = {
      coords = vector3(1713.06, 4745.32, 41.96),
      spawn = vector4(1710.64, 4746.94, 41.95, 90.11),
      distance = 15,
      type = "car",
      blip = blips.garage,
      hideMarkers = true,
      markers = marker,
    },
    ["Paleto Bay"] = {
      coords = vector3(107.32, 6611.77, 31.98),
      spawn = vector4(110.84, 6607.82, 31.86, 265.28),
      distance = 15,
      type = "car",
      blip = blips.garage,
      hideMarkers = true,
      markers = marker,
    },
    ["Boats"] = {
      coords = vector3(-795.15, -1510.79, 1.6),
      spawn = vector4(-798.66, -1507.73, -0.47, 102.23),
      distance = 20,
      type = "sea",
      blip = blips.boat,
      hideMarkers = true,
      markers = marker,
    },
    ["Hangar"] = {
      coords = vector3(-1243.49, -3391.88, 13.94),
      spawn = vector4(-1258.4, -3394.56, 13.94, 328.23),
      distance = 20,
      type = "air",
      blip = blips.air,
      hideMarkers = true,
      markers = marker,
    },
  },
}
