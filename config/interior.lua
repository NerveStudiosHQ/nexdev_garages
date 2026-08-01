--[[
  NEX.dev Garages — walk-in garage interior (showroom IPL)
]]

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
