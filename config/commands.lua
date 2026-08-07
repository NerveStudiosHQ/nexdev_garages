--[[
  NEX.dev Garages — staff commands
]]

Nex.Config.Commands = {
  changePlate = "aplate",              -- admin: change a vehicle's plate
  deleteVehicle = "dbdv",              -- admin: delete closest vehicle from the DB
  giveVehicle = "givevehicle",         -- admin: /givevehicle [id] [garage]
                                       -- parks the vehicle you are driving in that
                                       -- player's garage, mods and condition included;
                                       -- the garage is optional and defaults to the
                                       -- first one matching the vehicle's type
  returnVehicle = "returnvehicle",           -- admin: force a vehicle back into its garage
  setJobVehicle = "setjobvehicle",     -- admin: convert current vehicle to a job vehicle
  removeJobVehicle = "deletejobvehicle",
  setGangVehicle = "addgangvehicle",
  removeGangVehicle = "deletegangvehicle",
  manageGarages = "garagesadmin",      -- admin: create/edit/delete public garages in-game
}
