--[[
  NEX.dev Garages — in-game garage creator (replaces editing the location config files)
]]

Nex.Config.CustomGarages = {
  command = "garagesadmin",
  allowedGroups = { "god", "admin", "mod" }, -- ACE permission names (Qbox: add_ace group.admin admin allow)
  -- Staff ACE used by IsAdmin for /garagelog, /vplate, /dvdb, etc.
  -- Prefer dedicated `nexdev_garages.admin`; `command` remains a fallback.
  adminAce = "nexdev_garages.admin",
  jobRestriction = {}, -- optional: jobs that can also use the command
  showBlips = true,
  hideMarkers = true,
  blips = {
    car = { id = 357, color = 0, scale = 0.7 },
    sea = { id = 356, color = 0, scale = 0.7 },
    air = { id = 359, color = 0, scale = 0.7 },
  },
  placementVehicles = {
    car = "sultan",
    air = "frogger",
    sea = "seashark",
  },
  -- Custom garage export button writes JSON here (relative to this resource)
  exportPath = "data/custom-garages-export.json",
}
