--
-- NEX.dev Garages — job & gang vehicle admin commands:
--   /setjobvehicle <job> <minRank>     /removejobvehicle <playerId>
--   /setgangvehicle <gang> <minRank>   /removegangvehicle <playerId>
--

---@param src integer
---@return string|false plate
local function getCurrentVehiclePlate(src)
  local ped = GetPlayerPed(src)
  if not ped or ped == 0 then return false end

  local vehicle = GetVehiclePedIsIn(ped, false)
  if not vehicle or vehicle == 0 then
    Nex.Bridge.Server.Notify(src, Locale.notInsideVehicleError, "error")
    return false
  end

  local plate = Nex.Bridge.Server.GetPlate(vehicle)
  if not plate then return false end
  return trimPlate(plate)
end

---@param src integer
---@param plate string
---@return table|false row
local function getOwnedRow(src, plate)
  local row = Nex.DB.GetVehicleByPlate(plate)
  if not row then
    Nex.Bridge.Server.Notify(src, Locale.vehicleNotOwnedByPlayerError, "error")
    return false
  end
  return row
end

-- Move the vehicle's stored garage to the first society garage matching the name
---@param societyName string
---@param garageType "job"|"gang"
---@param plate string
local function relocateToSocietyGarage(societyName, garageType, plate)
  local field = garageType == "job" and "job" or "gang"
  local sorted = {}
  for garageId in pairs(Nex.Garages) do sorted[#sorted + 1] = garageId end
  table.sort(sorted)

  for _, garageId in ipairs(sorted) do
    local garage = Nex.Garages[garageId]
    if garage.garageType == garageType and tableContains(garage[field] or {}, societyName) then
      MySQL.update.await(
        ("UPDATE %s SET garage_id = ?, in_garage = 1 WHERE plate = ?"):format(Nex.Bridge.VehiclesTable),
        { garageId, plate }
      )
      return
    end
  end
end

RegisterCommand(Nex.Config.Commands.setJobVehicle or "setjobvehicle", function(source, args)
  local src = source
  if src <= 0 then return end
  if not Nex.Bridge.Server.IsAdmin(src) then
    return Nex.Bridge.Server.Notify(src, Locale.commandPermissionsError, "error")
  end

  local jobName = args[1]
  local minRank = tonumber(args[2]) or 0

  local jobs = Nex.Bridge.Server.GetJobs()
  if not jobName or not jobs or not jobs[jobName] then
    return Nex.Bridge.Server.Notify(src, Locale.invalidJobError, "error")
  end

  local plate = getCurrentVehiclePlate(src)
  if not plate then return end
  if not getOwnedRow(src, plate) then return end

  Nex.DB.SetJobVehicle(jobName, minRank, plate)
  relocateToSocietyGarage(jobName, "job", plate)

  Nex.Bridge.Server.Notify(src, localeFormat(Locale.vehicleAddedToJobGarageSuccess, jobName), "success")
end, false)

RegisterCommand(Nex.Config.Commands.removeJobVehicle or "removejobvehicle", function(source, args)
  local src = source
  if src <= 0 then return end
  if not Nex.Bridge.Server.IsAdmin(src) then
    return Nex.Bridge.Server.Notify(src, Locale.commandPermissionsError, "error")
  end

  local targetId = tonumber(args[1])
  local identifier = targetId and Nex.Bridge.Server.GetPlayerIdentifier(targetId)
  if not identifier then
    return Nex.Bridge.Server.Notify(src, Locale.playerNotOnlineError, "error")
  end

  local plate = getCurrentVehiclePlate(src)
  if not plate then return end

  local row = Nex.DB.GetVehicleByPlate(plate)
  if not row or row.job_vehicle ~= 1 then
    return Nex.Bridge.Server.Notify(src, localeFormat(Locale.notJobOrGangVehicle, Locale.jobGarage), "error")
  end

  Nex.DB.SetSocietyVehicleAsPlayerOwned(identifier, plate)
  Nex.Bridge.Server.Notify(src, localeFormat(Locale.vehicleTransferSuccess, targetId), "success")
end, false)

RegisterCommand(Nex.Config.Commands.setGangVehicle or "setgangvehicle", function(source, args)
  local src = source
  if src <= 0 then return end
  if not Nex.Bridge.Server.IsAdmin(src) then
    return Nex.Bridge.Server.Notify(src, Locale.commandPermissionsError, "error")
  end

  local gangName = args[1]
  local minRank = tonumber(args[2]) or 0

  local okGangs, gangs = pcall(Nex.Bridge.Server.GetGangs)
  local valid = false
  if okGangs and gangs then
    -- QB shared gangs are keyed by name; rcore returns an array of { name } rows
    if gangs[gangName] then
      valid = true
    else
      for _, gang in pairs(gangs) do
        if gang == gangName or (type(gang) == "table" and gang.name == gangName) then
          valid = true
          break
        end
      end
    end
  end

  if not gangName or not valid then
    return Nex.Bridge.Server.Notify(src, Locale.invalidGangError, "error")
  end

  local plate = getCurrentVehiclePlate(src)
  if not plate then return end
  if not getOwnedRow(src, plate) then return end

  Nex.DB.SetGangVehicle(gangName, minRank, plate)
  relocateToSocietyGarage(gangName, "gang", plate)

  Nex.Bridge.Server.Notify(src, localeFormat(Locale.vehicleAddedToGangGarageSuccess, gangName), "success")
end, false)

RegisterCommand(Nex.Config.Commands.removeGangVehicle or "removegangvehicle", function(source, args)
  local src = source
  if src <= 0 then return end
  if not Nex.Bridge.Server.IsAdmin(src) then
    return Nex.Bridge.Server.Notify(src, Locale.commandPermissionsError, "error")
  end

  local targetId = tonumber(args[1])
  local identifier = targetId and Nex.Bridge.Server.GetPlayerIdentifier(targetId)
  if not identifier then
    return Nex.Bridge.Server.Notify(src, Locale.playerNotOnlineError, "error")
  end

  local plate = getCurrentVehiclePlate(src)
  if not plate then return end

  local row = Nex.DB.GetVehicleByPlate(plate)
  if not row or row.gang_vehicle ~= 1 then
    return Nex.Bridge.Server.Notify(src, localeFormat(Locale.notJobOrGangVehicle, Locale.gangGarage), "error")
  end

  Nex.DB.SetSocietyVehicleAsPlayerOwned(identifier, plate)
  Nex.Bridge.Server.Notify(src, localeFormat(Locale.vehicleTransferSuccess, targetId), "success")
end, false)
