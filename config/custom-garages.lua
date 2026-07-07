--[[
  NEX Garages — in-game garage creator (replaces editing config/garages.lua)
]]

Nex.Config.CustomGarages = {
  command = "garagesadmin",
  allowedGroups = { "god", "admin", "mod" }, -- ACE permission names (Qbox: add_ace group.admin admin allow)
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
}
