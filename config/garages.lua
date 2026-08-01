--[[
  NEX.dev Garages — locations
  Every garage / impound name must be UNIQUE across all sections.

  Entry fields:
    coords       vector3   interaction point
    spawn        vector4 or { vector4, ... }   vehicle spawn point(s)
    distance     number    interaction radius
    type         "car" | "air" | "sea"
    vehicleClasses { "D", "C" }   optional speed tiers (fInitialDriveMaxFlatVel); omit for all classes
    job / gang   { "name", ... }   (job, gang and impound garages)
    blip         { id, color, scale } — omit to use the section default
    hideBlip     boolean
    markers      marker table — omit to use the shared default
    hideMarkers  boolean
]]

local blips = {
  garage = { id = 357, color = 0, scale = 0.7 },
  boat = { id = 356, color = 0, scale = 0.7 },
  air = { id = 359, color = 0, scale = 0.7 },
  impound = { id = 68, color = 0, scale = 0.7 },
}

local marker = {
  id = 21,
  size = { x = 0.3, y = 0.3, z = 0.3 },
  color = { r = 255, g = 255, b = 255, a = 120 },
  bobUpAndDown = 0,
  faceCamera = 0,
  rotate = 1,
  drawOnEnts = 0,
}

-- ── Public garages ────────────────────────────────────────────────────────────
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

-- ── Job garages ───────────────────────────────────────────────────────────────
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

-- ── Gang garages (QBCore/Qbox by default) ────────────────────────────────────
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

-- ── Impound lots ─────────────────────────────────────────────────────────────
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

-- ── Garage interior (the walk-in showroom) ───────────────────────────────────
Nex.Config.Interior = {
  -- IPL for the 10-car import garage shell (required for vehicles to appear inside)
  ipl = "imp_impexp_interior_placement_interior_1_impexp_intwaremed_milo_",
  interiorProps = { "branded_style_set", "car_floor_hatch" },
  entrance = vector4(227.96, -1003.06, -99.0, 0.0),
  cutscene = {
    from = vector4(227.96, -977.81, -98.99, 0.0),
    to = vector4(227.96, -1006.96, -98.99, 0.0), -- the entrance, or slightly behind it
  },
  vehiclePositions = {
    vector4(233.000000, -984.000000, -99.410004, 118.000000),
    vector4(233.000000, -988.500000, -99.410004, 118.000000),
    vector4(233.000000, -993.000000, -99.410004, 118.000000),
    vector4(233.000000, -997.500000, -99.410004, 118.000000),
    vector4(233.000000, -1002.000000, -99.410004, 118.000000),
    vector4(223.600006, -979.000000, -99.410004, 235.199997),
    vector4(223.600006, -983.599976, -99.410004, 235.199997),
    vector4(223.600006, -988.200012, -99.410004, 235.199997),
    vector4(223.600006, -992.799988, -99.410004, 235.199997),
    vector4(223.600006, -997.400024, -99.410004, 235.199997),
    vector4(223.600006, -1002.000000, -99.410004, 235.199997),
  },
}
