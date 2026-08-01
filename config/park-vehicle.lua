--[[
  NEX.dev Garages
]]

Nex.Config.ParkVehicle = {
  -- "textUi"    — [E] prompt while driving inside the garage zone (default)
  -- "radial"    — ox_lib radial menu item while inside the zone
  -- "ox_target" — third-eye on your vehicle while inside the zone
  method = "textUi",

  -- ox_target options (only when method = "ox_target")
  target = {
    resource = "ox_target", -- "ox_target" | "qb-target"
    icon = "warehouse",
    label = nil,            -- nil = Nex.Config.Controls.storeVehicle.prompt
    distance = 3.0,
  },
}

-- Integrations.target.enabled (config/integrations.lua) replaces zone interactions
-- with a valet ped that uses target for BOTH open garage and store vehicle.
-- ParkVehicle.method only applies when Integrations.target.enabled is false.
