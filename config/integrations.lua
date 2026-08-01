--[[
  NEX.dev Garages — third-party integrations
]]

Nex.Config.Integrations = {
  fuel = "auto",          -- "auto", "none", "LegacyFuel", "ps-fuel", "lj-fuel", "ox_fuel", "cdn-fuel", "hyon_gas_station",
                          -- "okokGasStation", "nd_fuel", "myFuel", "ti_fuel", "Renewed-Fuel", "rcore_fuel", "none"
  vehicleKeys = "none",   -- "qb-vehiclekeys", "MrNewbVehicleKeys", "jaksam-vehicles-keys", "qs-vehiclekeys",
                          -- "mk_vehiclekeys", "wasabi_carlock", "cd_garage", "okokGarage", "t1ger_keys",
                          -- "Renewed", "tgiann-hotwire", "none"
  notifications = "auto", -- "auto", "default", "okokNotify", "ox_lib", "ps-ui"
  banking = "auto",       -- "auto", "qb-banking", "qb-management", "esx_addonaccount", "Renewed-Banking", "okokBanking", "fd_banking"
  gangs = "auto",         -- "auto", "qb-gangs", "rcore_gangs"
  drawText = "auto",      -- "auto", "qb-DrawText", "okokTextUI", "ox_lib", "ps-ui"
  hud = "auto",           -- "auto", "none", "qb-hud", "qbx_hud", "ps-hud", "jg-hud"

  target = {
    enabled = false,
    resource = "ox_target", -- "ox_target" | "qb-target"
    ped = "s_m_y_valet_01",
  },

  radial = {
    enabled = false, -- deprecated: use Nex.Config.ParkVehicle.method = "radial"
    resource = "ox_lib",
  },
}
