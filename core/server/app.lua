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
-- Give a vehicle to a player (admin)
--

-- ESX records a coarse type of its own on owned_vehicles
local ESX_VEHICLE_TYPES = { car = "car", air = "aircraft", sea = "boat" }

-- Where a vehicle lands when no garage is named: the first personal garage that
-- can actually hold it, so a boat is never filed into a car garage
---@param vehicleType string
---@return string|nil garageId
local function defaultGarageForVehicleType(vehicleType)
  local candidates = {}

  for garageId, garage in pairs(Nex.Garages or {}) do
    if garage.garageType == "personal" and GarageAllowsVehicleType(garage, vehicleType) then
      candidates[#candidates + 1] = garageId
    end
  end

  table.sort(candidates)
  return candidates[1]
end

---@param targetId integer player receiving the vehicle
---@param vehicleType string
---@param garageId string|nil explicit garage argument
---@return string|nil garageId, string|nil notice
local function resolveGiveVehicleGarage(targetId, vehicleType, garageId)
  if not garageId or garageId == "" then
    local fallback = defaultGarageForVehicleType(vehicleType)
    if not fallback then return nil, Locale.noAvailableGarages end
    return fallback
  end

  local garage = GetGarage(garageId)
  if not garage or (garage.garageType ~= "personal" and garage.garageType ~= "private") then
    return nil, Locale.noAvailableGarages
  end

  if not GarageAllowsVehicleType(garage, vehicleType) then
    local garageType = GarageVehicleType(garage)
    return nil, localeFormat(Locale.insertVehicleTypeError, Locale[garageType] or garageType)
  end

  -- A private garage is only a valid home if the receiving player owns it
  if garage.garageType == "private" and not IsGarageAccessibleToPlayer(targetId, garageId) then
    return nil, Locale.actionNotAllowedError
  end

  return garageId
end

-- Takes the vehicle the admin is driving and parks it in the target's garage:
-- the row keeps the car's real model, mods and condition, and the entity is
-- removed afterwards so the same vehicle does not exist twice.
RegisterCommand(Nex.Config.Commands.giveVehicle or "givevehicle", function(source, args)
  local src = source
  if src <= 0 then return end
  if not Nex.Bridge.Server.IsAdmin(src) then
    return Nex.Bridge.Server.Notify(src, Locale.commandPermissionsError, "error")
  end

  local targetId = tonumber(args[1])
  if not targetId then
    return Nex.Bridge.Server.Notify(src, Locale.giveVehicleUsage, "error")
  end

  local identifier = Nex.Bridge.Server.GetPlayerIdentifier(targetId)
  if not identifier then
    return Nex.Bridge.Server.Notify(src, Locale.playerNotOnlineError, "error")
  end

  local entity = GetVehiclePedIsIn(GetPlayerPed(src), false)
  if not entity or entity == 0 then
    return Nex.Bridge.Server.Notify(src, Locale.notInsideVehicleError, "error")
  end

  -- Mods, condition and the vehicle class all live client-side
  local captured = lib.callback.await("nexdev_garages:client:vehicle-capture", src)
  if not captured or not captured.model then
    return Nex.Bridge.Server.Notify(src, Locale.notInsideVehicleError, "error")
  end

  local vehicleType = NormalizeVehicleType(captured.type) or "car"

  -- Garage names contain spaces ("Legion Square"), so take everything after the id
  local requested = args[2] and table.concat(args, " ", 2) or nil
  local garageId, notice = resolveGiveVehicleGarage(targetId, vehicleType, requested)
  if not garageId then
    return Nex.Bridge.Server.Notify(src, notice, "error")
  end

  -- The car keeps the plate it is wearing. A plate that already has a row means
  -- somebody owns this vehicle — handing it over would leave two owners.
  local plate = trimPlate(captured.plate or "")
  if plate == "" then
    plate = Nex.GeneratePlate()
  elseif Nex.DB.GetVehicleByPlate(plate) then
    return Nex.Bridge.Server.Notify(src, Locale.giveVehicleOwnedError, "error")
  end

  if not plate or plate == "" then
    return Nex.Bridge.Server.Notify(src, Locale.giveVehicleError, "error")
  end

  local modelName = type(captured.model) == "string" and captured.model:lower() or nil
  local hash = convertModelToHash(captured.model)

  local stats = captured.stats or {}
  local props = type(stats.props) == "table" and stats.props or {}
  props.plate = plate

  local values = {
    plate = plate,
    garage_id = garageId,
    garage = garageId, -- Qbox keeps its own column alongside ours
    in_garage = 1,
    state = 1,
    stored = 1,
    fuel = NormalizeFuelPercent(stats.fuel),
    engine = math.max(0, math.min(1000, HealthToGameValue(stats.engine))),
    body = math.max(0, math.min(1000, HealthToGameValue(stats.body))),
    damage = stats.damage and json.encode(stats.damage) or "",
    nickname = "",
    impound = 0,
    impound_retrievable = 0,
    impound_data = "",
    job_vehicle = 0,
    job_vehicle_rank = 0,
    gang_vehicle = 0,
    gang_vehicle_rank = 0,
    garage_mileage = math.max(0, tonumber(stats.mileage) or 0),
    garage_shared = "[]",
    left_out_at = 0,
  }

  values[Nex.Bridge.PlayerIdentifier] = identifier

  if Nex.Config.Framework == "ESX" then
    props.model = hash
    values.vehicle = json.encode(props)
    values.type = ESX_VEHICLE_TYPES[vehicleType]
  else
    values.vehicle = modelName or tostring(hash)
    values.hash = hash
    values.mods = json.encode(props)

    local player = Nex.Bridge.Server.GetPlayer(targetId)
    local license = player and player.PlayerData and player.PlayerData.license
    if license then values.license = license end
  end

  local inserted = Nex.DB.CreateVehicle(values)
  if not inserted then
    return Nex.Bridge.Server.Notify(src, Locale.giveVehicleError, "error")
  end

  -- Parked now, so the entity the admin was sitting in goes away
  if DoesEntityExist(entity) then
    DeleteEntity(entity)
  end

  Nex.Audit.Log(src, "give_vehicle", plate, garageId, {
    target = targetId,
    identifier = identifier,
    model = modelName or hash,
  })

  sendWebhook(src, Nex.Webhooks.VehicleTakeOutAndInsert, "Vehicle Given", "success", {
    { key = "Plate", value = plate },
    { key = "Model", value = captured.label or modelName or tostring(hash) },
    { key = "Garage", value = garageId },
    { key = "Player", value = ("ID %s (%s)"):format(targetId, identifier) }
  })

  Nex.Bridge.Server.Notify(targetId, localeFormat(Locale.vehicleReceived, plate), "success")
  Nex.Bridge.Server.Notify(src, localeFormat(Locale.giveVehicleSuccess, plate), "success")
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
