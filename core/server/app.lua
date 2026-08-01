--
-- NEX.dev Garages — server entrypoint: misc callbacks + staff commands.
--

-- Used by the ESX /admincar replacement (bridge/esx) — admin only, existence check
lib.callback.register("nexdev_garages:server:vehicle-fetch", function(src, _model, plate)
  if not Nex.Bridge.Server.IsAdmin(src) then return false end
  if not plate then return false end
  return Nex.DB.GetVehicleByPlate(trimPlate(plate)) or false
end)

--
-- Change plate (admin)
--

RegisterCommand(Nex.Config.Commands.changePlate or "vplate", function(source)
  local src = source
  if src <= 0 then return end
  if not Nex.Bridge.Server.IsAdmin(src) then
    return Nex.Bridge.Server.Notify(src, Locale.commandPermissionsError, "error")
  end

  TriggerClientEvent("nexdev_garages:client:plate-show-modal", src)
end, false)

lib.callback.register("nexdev_garages:server:plate-change", function(src, oldPlate, newPlate)
  if not Nex.Bridge.Server.IsAdmin(src) then
    return { ok = false, notice = Locale.commandPermissionsError }
  end

  oldPlate = trimPlate(oldPlate)
  newPlate = trimPlate(tostring(newPlate or "")):upper():sub(1, 8)
  if newPlate == "" then return { ok = false } end

  if Nex.ContainsBlacklistedWord(newPlate) then
    return { ok = false, notice = Locale.blacklistedWordError }
  end

  local row = Nex.DB.GetVehicleByPlate(oldPlate)
  if not row then
    return { ok = false, notice = Locale.vehicleNotOwnedError }
  end

  if Nex.DB.PlateExists(newPlate) then
    return { ok = false, notice = Locale.vehiclePlateExistsError }
  end

  -- Keep the stored properties in sync with the new plate
  local propsRaw = row[Nex.Bridge.VehProps]
  local props = {}
  if propsRaw and propsRaw ~= "" then
    local ok, decoded = pcall(json.decode, propsRaw)
    if ok and type(decoded) == "table" then props = decoded end
  end
  props.plate = newPlate

  Nex.DB.UpdatePlate(oldPlate, newPlate, json.encode(props))

  return { ok = true }
end)

--
-- Delete closest vehicle from the database (admin)
--

RegisterCommand(Nex.Config.Commands.deleteVehicle or "dvdb", function(source)
  local src = source
  if src <= 0 then return end
  if not Nex.Bridge.Server.IsAdmin(src) then
    return Nex.Bridge.Server.Notify(src, Locale.commandPermissionsError, "error")
  end

  local ped = GetPlayerPed(src)
  local pedCoords = GetEntityCoords(ped)

  local closest, closestDist = nil, 6.0
  local inVehicle = GetVehiclePedIsIn(ped, false)
  if inVehicle and inVehicle ~= 0 then
    closest = inVehicle
  else
    for _, vehicle in ipairs(GetAllVehicles()) do
      local dist = #(GetEntityCoords(vehicle) - pedCoords)
      if dist < closestDist then
        closest = vehicle
        closestDist = dist
      end
    end
  end

  if not closest then
    return Nex.Bridge.Server.Notify(src, Locale.noVehiclesNearbyError, "error")
  end

  local plate = Nex.Bridge.Server.GetPlate(closest)
  if not plate then
    return Nex.Bridge.Server.Notify(src, Locale.vehicleNotOwnedError, "error")
  end

  plate = trimPlate(plate)
  Nex.DB.DeleteVehicle(plate)
  DeleteEntity(closest)

  Nex.Bridge.Server.Notify(src, localeFormat(Locale.vehicleDeletedSuccess, plate), "success")
end, false)

--
-- Force a vehicle back into its garage (admin)
--

RegisterCommand(Nex.Config.Commands.returnVehicle or "vreturn", function(source, args)
  local src = source
  if src <= 0 then return end
  if not Nex.Bridge.Server.IsAdmin(src) then
    return Nex.Bridge.Server.Notify(src, Locale.commandPermissionsError, "error")
  end

  local plate = args[1] and trimPlate(table.concat(args, " ")):upper()
  if not plate or plate == "" then return end

  local row = Nex.DB.GetVehicleByPlate(plate)
  if not row then
    return Nex.Bridge.Server.Notify(src, Locale.vehicleNotOwnedError, "error")
  end

  if row.impound == 1 then
    local impoundData = Nex.DB.RowImpoundData(row)
    Nex.DB.ImpoundReturnToGarage(plate, impoundData.prevGarage or row.garage_id, true)
  else
    Nex.DB.SetInGarage(plate)
  end

  Nex.Bridge.Server.Notify(src, Locale.vehicleImpoundReturnedToOwnerSuccess, "success")
end, false)
