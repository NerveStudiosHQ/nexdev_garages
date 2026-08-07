--
-- NEX.dev Garages — server core: vehicle lists, store/takeout validation + payment, transfers.
--

--
-- Money helpers
--

---@param src integer
---@param amount number
---@param societyJob? string|false job fund that receives the payment
---@return boolean paid
local function chargePlayer(src, amount, societyJob)
  if not amount or amount <= 0 then return true end

  if not Nex.Bridge.Server.PlayerRemoveMoney(src, amount, "bank") then
    return false
  end

  if societyJob and societyJob ~= "" and societyJob ~= false then
    Nex.Bridge.Server.PayIntoSocietyFund(societyJob, amount)
  end

  return true
end

--
-- Row ownership resolution
--

-- Which right does this player have over the row: personal / job / gang / shared ownership
---@param src integer
---@param row table
---@return "personal"|"job"|"gang"|"shared"|false origin, string matchedIdentifier
local function resolveOwnership(src, row)
  local _, identifier, jobName, gangName = Nex.DB.PlayerIdentifiers(src)
  local rowIdentifier = row[Nex.Bridge.PlayerIdentifier]

  if row.job_vehicle == 1 then
    if jobName ~= "" and rowIdentifier == jobName then
      local job = Nex.Bridge.Server.GetPlayerJob(src)
      if (row.job_vehicle_rank or 0) <= (job and job.grade or 0) then
        return "job", jobName
      end
    end
    return false, ""
  end

  if row.gang_vehicle == 1 then
    if gangName ~= "" and rowIdentifier == gangName then
      local gang = select(2, pcall(Nex.Bridge.Server.GetPlayerGang, src))
      local grade = gang and tonumber(gang.grade) or 0
      if (row.gang_vehicle_rank or 0) <= grade then
        return "gang", gangName
      end
    end
    return false, ""
  end

  if rowIdentifier == identifier then
    return "personal", identifier
  end

  if Nex.Features.HasSharedAccess(src, row) then
    return "shared", rowIdentifier
  end

  return false, ""
end

--
-- Vehicle types (car / air / sea)
--
-- The vehicle class natives only exist client-side, so models the server has
-- never seen are resolved by asking a client, then cached so repeat garage
-- views, stores and takeouts cost no round trip.
--
-- The cache is per player, not global: a modified client that lies about a
-- model then only misplaces its own vehicles, instead of hiding that model from
-- every other player's garages. Nex.Config.VehicleTypes is checked first and is
-- never overridden by a client, so server owners can pin any model themselves.
--

local vehicleTypeCache = {} -- src -> { [model key] = "car"|"air"|"sea" }

AddEventHandler("playerDropped", function()
  vehicleTypeCache[source] = nil
end)

---@param src integer
---@param models table<integer, string|number> model column values
---@return table<string|number, string> model key -> "car"|"air"|"sea"
local function resolveVehicleTypes(src, models)
  local cache = vehicleTypeCache[src]
  if not cache then
    cache = {}
    vehicleTypeCache[src] = cache
  end

  local pending, queued = {}, {}

  for _, model in ipairs(models) do
    local key = VehicleModelKey(model)
    if key ~= nil and not queued[key] and cache[key] == nil and not VehicleTypeOverride(model) then
      queued[key] = true
      pending[#pending + 1] = model
    end
  end

  if #pending > 0 then
    -- The client answers positionally, so nothing depends on how a model
    -- survives the round trip
    local resolved = lib.callback.await("nexdev_garages:client:vehicle-types-resolve", src, pending)
    if type(resolved) == "table" then
      for index, model in ipairs(pending) do
        local key = VehicleModelKey(model)
        local vehicleType = NormalizeVehicleType(resolved[index])
        if key ~= nil and vehicleType then
          cache[key] = vehicleType
        end
      end
    end
  end

  local out = {}
  for _, model in ipairs(models) do
    local key = VehicleModelKey(model)
    if key ~= nil then
      out[key] = VehicleTypeOverride(model) or cache[key] or "car"
    end
  end

  return out
end

-- Batch form: resolves a whole list in one round trip instead of one each
---@param src integer
---@param models table<integer, string|number> model column values
---@return table<string|number, string> model key -> "car"|"air"|"sea"
function Nex.ResolveVehicleTypes(src, models)
  return resolveVehicleTypes(src, models)
end

---@param src integer
---@param model string|number|nil|false
---@return string "car"|"air"|"sea"
function Nex.ResolveVehicleType(src, model)
  local key = VehicleModelKey(model)
  if key == nil then return "car" end

  return resolveVehicleTypes(src, { model })[key] or "car"
end

-- A vehicle parked in a garage that cannot hold its type — filed there before
-- types were enforced, or left behind when the garage was retyped — is
-- retrievable from any garage of the right type, so it can never strand. Taking
-- it out re-homes it there and the vehicle stops being misfiled.
---@param row table
---@param vehicleType string
---@return boolean
local function isMisfiledVehicle(row, vehicleType)
  local storedGarageId = Nex.DB.RowGarageId(row)
  if not storedGarageId or storedGarageId == "" then return false end

  local storedGarage = GetGarage(storedGarageId)
  if not storedGarage then return false end

  return not GarageAllowsVehicleType(storedGarage, vehicleType)
end

-- Boats belong in boat garages, aircraft in hangars, everything else in car
-- garages — used for list views, storing, takeout and transfers alike.
---@param src integer
---@param garage table|nil
---@param model string|number|nil|false
---@return boolean ok, string|nil notice
local function validateVehicleTypeForGarage(src, garage, model)
  local garageType = GarageVehicleType(garage)
  if Nex.ResolveVehicleType(src, model) == garageType then return true end

  return false, localeFormat(Locale.insertVehicleTypeError, Locale[garageType] or garageType)
end

---@param src integer
---@param row table
---@return boolean
function Nex.CanPlayerRenameVehicle(src, row)
  if row.job_vehicle == 1 or row.gang_vehicle == 1 then return false end
  return resolveOwnership(src, row) == "personal"
end

lib.callback.register("nexdev_garages:server:vehicle-mileage", function(src, plate)
  local cfg = Nex.Config.Features and Nex.Config.Features.mileage
  if not cfg or cfg.enabled == false then return nil end

  plate = trimPlate(plate or "")
  if plate == "" then return nil end

  local row = Nex.DB.GetVehicleByPlate(plate)
  if not row then return nil end
  if not resolveOwnership(src, row) then return nil end

  return tonumber(row.garage_mileage) or 0
end)

---@param row table
---@return string
local function defaultVehicleName(row)
  local model = Nex.Bridge.Server.GetModelColumn(row)
  if not model then return "Unknown" end

  local spawnName = type(model) == "string" and model:lower() or tostring(model)
  if Nex.Config.VehicleLabels and Nex.Config.VehicleLabels[spawnName] then
    return Nex.Config.VehicleLabels[spawnName]
  end

  return tostring(model)
end

--
-- Vehicle lists
--

local function attachStates(rows, garageId, uniqueLocations, src)
  local _, identifier = Nex.DB.PlayerIdentifiers(src)

  for _, row in ipairs(rows) do
    row.state = Nex.DB.RowState(row, garageId, uniqueLocations)
    -- Misfiled vehicles are handed back here instead of pointing the player at a
    -- garage that no longer lists them (see isMisfiledVehicle)
    if row.state == "elsewhere" and row.misfiled then
      row.state = "here"
    end
    if row.state == "impounded" or row.state == "elsewhere" then
      row.location = row.garage_id
    else
      row.location = garageId
    end

    local origin = resolveOwnership(src, row)
    row.canRename = Nex.CanPlayerRenameVehicle(src, row)
    row.isOwner = origin == "personal"
    row.sharedAccess = origin == "shared"
    row.pinned = Nex.Features.IsPinned(identifier, row.plate)
    row.mileage = tonumber(row.garage_mileage) or 0
    row.needsService = Nex.Features.NeedsService(row)
    row.repairCost = Nex.Features.RepairCost(row)
    row.canRepair = row.isOwner and row.state == "here" and row.repairCost > 0
    row.sharedWith = Nex.Features.GetSharedList(row)
    local shareFeatureOn = Nex.Config.Features and Nex.Config.Features.sharedAccess
      and Nex.Config.Features.sharedAccess.enabled ~= false
    local isPersonalOwned = row.isOwner and row.job_vehicle ~= 1 and row.gang_vehicle ~= 1
    local isImpounded = row.impound == 1 or row.state == "impounded"
    -- Owners can still open Share to revoke access while impounded; adding is blocked server-side
    row.canShare = isPersonalOwned and shareFeatureOn and (not isImpounded or #row.sharedWith > 0)
    row.canSell = isPersonalOwned
      and Nex.Config.Features and Nex.Config.Features.sellVehicle and Nex.Config.Features.sellVehicle.enabled
    row.canPin = Nex.Config.Features and Nex.Config.Features.pins and Nex.Config.Features.pins.enabled

    local blocked = select(1, Nex.Features.FinanceBlocks(row, "takeout"))
    row.financeBlocked = blocked
  end
  return rows
end

lib.callback.register("nexdev_garages:server:menu-fetch", function(src, garageId)
  local allowed, garage = IsGarageAccessibleToPlayer(src, garageId)
  if not allowed or not garage then return { vehicles = {} } end
  if not Nex.Security.IsPlayerNearGarage(src, garage) then return { vehicles = {} } end

  local _, identifier, jobName, gangName = Nex.DB.PlayerIdentifiers(src)
  local rows = {}

  if garage.garageType == "job" then
    local job = Nex.Bridge.Server.GetPlayerJob(src)
    rows = Nex.DB.GetJobVehicles(jobName, job and job.grade or 0)
    -- "owned" job garages also give access to your personal vehicles
    if garage.vehiclesType == "owned" then
      for _, row in ipairs(Nex.DB.GetPlayerVehicles(identifier)) do rows[#rows + 1] = row end
    end
  elseif garage.garageType == "gang" then
    local gang = select(2, pcall(Nex.Bridge.Server.GetPlayerGang, src))
    rows = Nex.DB.GetGangVehicles(gangName, gang and gang.grade or 0)
    if garage.vehiclesType == "personal" then
      for _, row in ipairs(Nex.DB.GetPlayerVehicles(identifier)) do rows[#rows + 1] = row end
    end
  else
    rows = Nex.DB.GetPlayerVehicles(identifier)
    if Nex.Config.Features and Nex.Config.Features.sharedAccess and Nex.Config.Features.sharedAccess.enabled then
      for _, row in ipairs(Nex.DB.GetSharedVehicles(identifier)) do
        rows[#rows + 1] = row
      end
    end
  end

  -- A garage only ever lists its own vehicle type: no boats in car garages, no
  -- cars in hangars. Resolved from the model, so it also covers rows that were
  -- parked in the wrong garage before this was enforced. Runs before the
  -- unique-location pass below, which has to know what is misfiled.
  do
    local garageVehicleType = GarageVehicleType(garage)
    local models = {}
    for _, row in ipairs(rows) do
      models[#models + 1] = Nex.Bridge.Server.GetModelColumn(row)
    end

    local types = resolveVehicleTypes(src, models)
    local filtered = {}
    for _, row in ipairs(rows) do
      local key = VehicleModelKey(Nex.Bridge.Server.GetModelColumn(row))
      local vehicleType = key ~= nil and types[key] or "car"
      if vehicleType == garageVehicleType then
        row.misfiled = isMisfiledVehicle(row, vehicleType)
        filtered[#filtered + 1] = row
      end
    end
    rows = filtered
  end

  -- In unique-location mode job/gang garages only show vehicles parked there or
  -- left out — plus misfiled ones, since this garage is now their right home
  if (garage.garageType == "job" or garage.garageType == "gang") and garage.uniqueLocations then
    local filtered = {}
    for _, row in ipairs(rows) do
      if row.garage_id == garageId or row.in_garage == 0 or row.impound == 1 or row.misfiled then
        filtered[#filtered + 1] = row
      end
    end
    rows = filtered
  end

  return {
    vehicles = attachStates(rows, garageId, garage.uniqueLocations, src),
    capacity = {
      max = Nex.Features.GarageMaxVehicles(garage),
      used = Nex.Features.CountStoredAtGarage(garageId),
      storeFee = Nex.Features.GarageStoreFee(garage),
    },
  }
end)

--
-- Store vehicle
--

---@param src integer
---@param garage table
---@param model string|number|nil
---@return boolean ok, string|nil notice
local function validateVehicleClassForGarage(src, garage, model)
  if not GarageUsesVehicleClasses(garage) or not model then return true end

  -- Prefer server-side overrides; otherwise ask the client only as a hint and
  -- never invent access — missing class means deny when classes are enforced.
  local cfg = GetVehicleClassConfig()
  local classId
  if type(model) == "string" and cfg.overrides and cfg.overrides[model:lower()] then
    classId = cfg.overrides[model:lower()]
  else
    classId = lib.callback.await("nexdev_garages:client:classes-resolve", src, model)
    -- Client may be cheated; if garage has a restrictive list, also compare
    -- against ResolveVehicleSpeedClass with nil maxFlat (fallback class).
    if not classId then
      classId = ResolveVehicleSpeedClass(model, nil)
    end
  end

  if GarageAllowsVehicleClass(garage, classId) then return true end
  return false, localeFormat(Locale.vehicleClassNotAllowedError, VehicleClassLabel(classId))
end

---@param src integer
---@param plate string
---@param garageId string
---@param model string|number|nil
---@param requireNearbyEntity? boolean
---@return table result { ok, row?, origin?, notice? }
local function validateStore(src, plate, garageId, model, requireNearbyEntity)
  local allowed, garage = IsGarageAccessibleToPlayer(src, garageId)
  if not allowed or not garage then
    return { ok = false, notice = Locale.actionNotAllowedError }
  end

  if not Nex.Security.IsPlayerNearGarage(src, garage) then
    return { ok = false, notice = Locale.actionNotAllowedError }
  end

  if garage.garageType == "impound" then
    debugPrint("store rejected: target is an impound lot", garageId)
    return { ok = false, notice = Locale.vehicleStoreError }
  end

  local row = Nex.DB.GetVehicleByPlate(plate)
  if not row then
    debugPrint("store rejected: no DB row for plate", plate)
    return { ok = false, notice = Locale.vehicleNotOwnedError }
  end

  if row.impound == 1 then
    debugPrint("store rejected: vehicle is flagged impounded", plate)
    return { ok = false, notice = Locale.vehicleStoreError }
  end

  local origin = resolveOwnership(src, row)
  if not origin then
    return { ok = false, notice = Locale.vehicleNotYoursError }
  end

  -- Job/gang vehicles only in matching society garages; no society vehicles in public garages
  if origin == "job" and garage.garageType ~= "job" then
    return { ok = false, notice = Locale.insertVehiclePublicError }
  end
  if origin == "gang" and garage.garageType ~= "gang" then
    return { ok = false, notice = Locale.insertVehiclePublicError }
  end
  if origin == "personal" and (garage.garageType == "job" or garage.garageType == "gang") then
    local personalOk = (garage.garageType == "job" and garage.vehiclesType == "owned")
      or (garage.garageType == "gang" and garage.vehiclesType == "personal")
    if not personalOk then
      debugPrint("store rejected: personal vehicle in society garage", garageId, garage.garageType)
      return { ok = false, notice = Locale.vehicleStoreError }
    end
  end

  local nearbyVehicle
  if requireNearbyEntity ~= false then
    nearbyVehicle = Nex.Security.FindNearbyVehicleByPlate(src, plate, (garage.distance or 15) + 8.0)
    if not nearbyVehicle then
      return { ok = false, notice = Locale.vehicleStoreError }
    end
    model = GetEntityModel(nearbyVehicle)
  end

  -- Extra security: entity model must match the DB row
  if Nex.Config.Spawning.checkVehicleModel and model then
    local rowModel = Nex.Bridge.Server.GetModelColumn(row)
    if rowModel then
      local rowHash = type(rowModel) == "number" and rowModel or joaat(rowModel)
      local entHash = type(model) == "number" and model or joaat(model)
      if rowHash ~= entHash then
        debugPrint(("store rejected: model mismatch — row '%s' (%s) vs entity '%s' (%s) for plate %s")
          :format(tostring(rowModel), tostring(rowHash), tostring(model), tostring(entHash), plate))
        return { ok = false, notice = Locale.vehicleStoreError }
      end
    end
  end

  local typeOk, typeNotice = validateVehicleTypeForGarage(src, garage, model or Nex.Bridge.Server.GetModelColumn(row))
  if not typeOk then
    debugPrint("store rejected: wrong vehicle type for garage", garageId, GarageVehicleType(garage))
    return { ok = false, notice = typeNotice }
  end

  local classOk, classNotice = validateVehicleClassForGarage(src, garage, model or Nex.Bridge.Server.GetModelColumn(row))
  if not classOk then
    return { ok = false, notice = classNotice }
  end

  local capacityOk, capacityNotice = Nex.Features.CanStoreAtGarage(garageId, garage)
  if not capacityOk then
    return { ok = false, notice = capacityNotice }
  end

  return {
    ok = true,
    row = row,
    origin = origin,
    storeFee = Nex.Features.GarageStoreFee(garage),
    model = model,
    nearbyVehicle = nearbyVehicle,
  }
end

lib.callback.register("nexdev_garages:server:vehicle-can-store", function(src, plate, garageId, model)
  return validateStore(src, plate, garageId, model, true)
end)

lib.callback.register("nexdev_garages:server:vehicle-store", function(src, plate, garageId, stats)
  local result = validateStore(src, plate, garageId, nil, true)
  if not result.ok then
    debugPrint("store-vehicle: validation failed", plate, result.notice)
    return false
  end

  local _, garage = IsGarageAccessibleToPlayer(src, garageId)
  local storeFee = Nex.Features.GarageStoreFee(garage)
  if storeFee > 0 then
    local feeCfg = Nex.Config.Features and Nex.Config.Features.storeFee or {}
    if not chargePlayer(src, storeFee, feeCfg.societyFund and garage and garage.job and garage.job[1]) then
      return false
    end
  end

  stats = stats or {}
  local dbStats = {
    fuel = NormalizeFuelPercent(stats.fuel),
    body = math.max(0, math.min(1000, HealthToGameValue(stats.body))),
    engine = math.max(0, math.min(1000, HealthToGameValue(stats.engine))),
    damage = stats.damage and json.encode(stats.damage) or ""
  }

  if stats.mileage ~= nil then
    dbStats.mileage = math.max(0, tonumber(stats.mileage) or 0)
  end

  -- Pin the write to the row validateStore just authorized. Using the storing
  -- player's own identifiers here broke borrowers: shared vehicles could be
  -- taken out but never parked back (the owner-scoped UPDATE matched nothing).
  local ownerId = result.row[Nex.Bridge.PlayerIdentifier]
  local updated = Nex.DB.StoreVehicle(plate, garageId, dbStats, { ownerId })
  if not updated or updated == 0 then
    if storeFee > 0 then
      Nex.Bridge.Server.PlayerAddMoney(src, storeFee, "bank")
    end
    debugPrint("store-vehicle: DB update matched no row (owner/plate mismatch)", plate, tostring(ownerId))
    return false
  end

  -- Only persist props when we verified a matching nearby entity
  if Nex.Config.Spawning.savePropsOnStore and result.nearbyVehicle
     and stats.props and type(stats.props) == "table" then
    Nex.DB.UpdateProps(plate, json.encode(stats.props))
  end

  Nex.Audit.Log(src, "store", plate, garageId, { fee = storeFee })

  sendWebhook(src, Nex.Webhooks.VehicleTakeOutAndInsert, "Vehicle Stored", "success", {
    { key = "Plate", value = plate },
    { key = "Garage", value = garageId }
  })

  return true
end)

--
-- Take out vehicle
--

lib.callback.register("nexdev_garages:server:vehicle-takeout", function(src, plate, garageId)
  local allowed, garage = IsGarageAccessibleToPlayer(src, garageId)
  if not allowed or not garage then
    return { ok = false, notice = Locale.actionNotAllowedError }
  end

  if not Nex.Security.IsPlayerNearGarage(src, garage, nil, garageId) then
    return { ok = false, notice = Locale.actionNotAllowedError }
  end

  plate = trimPlate(plate)
  local row = Nex.DB.GetVehicleByPlate(plate)
  if not row then
    return { ok = false, notice = Locale.vehicleNotOwnedError }
  end

  local origin, matchedIdentifier = resolveOwnership(src, row)
  local isImpoundLot = garage.garageType == "impound"
  local whitelisted = isImpoundLot and IsImpoundWhitelisted(src, garage)

  if not origin and not whitelisted then
    return { ok = false, notice = Locale.vehicleNotYoursError }
  end

  -- Owner-side script hook may veto (registered client-side in config/hooks-client.lua)
  local verified = lib.callback.await("nexdev_garages:client:takeout-vehicle-verification", src, plate, row, garageId)
  if verified == false then
    return { ok = false, notice = Locale.actionNotAllowedError }
  end

  local charged = 0
  local model = Nex.Bridge.Server.GetModelColumn(row)

  if row.impound == 1 then
    -- Impounded vehicles only leave through their impound lot
    if not isImpoundLot or row.garage_id ~= garageId then
      return { ok = false, notice = Locale.actionNotAllowedError }
    end

    local impoundData = Nex.DB.RowImpoundData(row)

    if not whitelisted then
      if row.impound_retrievable ~= 1 then
        return { ok = false, notice = Locale.actionNotAllowedError }
      end

      local availableAt = tonumber(impoundData.availableAt) or 0
      if availableAt > os.time() then
        return { ok = false, notice = Locale.actionNotAllowedError }
      end

      local fee = tonumber(impoundData.fee) or 0
      if fee > 0 then
        if not chargePlayer(src, fee, Nex.Config.Impound.societyFund) then
          return { ok = false, notice = Locale.notEnoughMoneyError }
        end
        charged = fee
      end
    end

    local destinationGarage = impoundData.prevGarage or garageId
    Nex.DB.ImpoundReturnToGarage(plate, destinationGarage, false)

    sendWebhook(src, Nex.Webhooks.Impound, "Vehicle Released from Impound", "success", {
      { key = "Plate", value = plate },
      { key = "Impound", value = garageId },
      { key = "Fee", value = charged }
    })

    Nex.Security.BeginTakeout(src, {
      plate = plate,
      garageId = garageId,
      charged = charged,
      model = model,
    })

    row = Nex.DB.GetVehicleByPlate(plate) or row
    return { ok = true, row = row, origin = origin or "personal", charged = charged }
  end

  -- Regular takeout: impound whitelist grants no rights over non-impounded vehicles
  if not origin then
    return { ok = false, notice = Locale.vehicleNotYoursError }
  end

  -- A garage only hands back its own vehicle type. The list is already filtered,
  -- so this only trips on stale UI or a spoofed plate — an impound release skips
  -- it above, because a lot has to return whatever the police put in it.
  local vehicleType = Nex.ResolveVehicleType(src, model)
  if not GarageAllowsVehicleType(garage, vehicleType) then
    local garageType = GarageVehicleType(garage)
    return { ok = false, notice = localeFormat(Locale.takeoutVehicleTypeError, Locale[garageType] or garageType) }
  end

  local financeBlocked, financeNotice = Nex.Features.FinanceBlocks(row, "takeout")
  if financeBlocked then
    return { ok = false, notice = financeNotice }
  end

  local wasStored = Nex.DB.IsVehicleStored(row)

  if not wasStored then
    -- Vehicle was left out: "Return & Drive" for a towing fee (unless infinite spawns)
    local infinite = Nex.Config.Retrieval.infiniteSpawns.public
    if origin == "job" then infinite = Nex.Config.Retrieval.infiniteSpawns.job end
    if origin == "gang" then infinite = Nex.Config.Retrieval.infiniteSpawns.gang end

    if not infinite then
      local fee = Nex.Config.Retrieval.returnCost or 0
      if fee > 0 then
        if not chargePlayer(src, fee, Nex.Config.Retrieval.returnCostSocietyFund) then
          return { ok = false, notice = Locale.notEnoughMoneyError }
        end
        charged = fee
      end
    end

    -- Despawn any existing entity with this plate so it can't be duplicated
    for _, vehicle in ipairs(GetAllVehicles()) do
      local vehPlate = GetVehicleNumberPlateText(vehicle)
      if vehPlate and trimPlate(vehPlate) == plate then
        DeleteEntity(vehicle)
        break
      end
    end

    local claimed = Nex.DB.ClaimLeftOutVehicle(matchedIdentifier, plate)
    if not claimed or claimed == 0 then
      if charged > 0 then
        Nex.Bridge.Server.PlayerAddMoney(src, charged, "bank")
      end
      return { ok = false, notice = Locale.actionNotAllowedError }
    end
  else
    -- Misfiled vehicles are the exception: this garage matches their type, the
    -- one they are filed under does not, so it hands them back and re-homes them
    if garage.uniqueLocations and row.garage_id ~= garageId and not isMisfiledVehicle(row, vehicleType) then
      return { ok = false, notice = Locale.actionNotAllowedError }
    end

    local driven = Nex.DB.DriveOut(matchedIdentifier, plate)
    if not driven or driven == 0 then
      return { ok = false, notice = Locale.actionNotAllowedError }
    end
  end

  Nex.DB.UpdateGarageId(garageId, matchedIdentifier, plate)

  Nex.Security.BeginTakeout(src, {
    plate = plate,
    garageId = garageId,
    charged = charged,
    model = model,
  })

  Nex.Audit.Log(src, "takeout", plate, garageId, { origin = origin, charged = charged })

  sendWebhook(src, Nex.Webhooks.VehicleTakeOutAndInsert, "Vehicle Taken Out", "success", {
    { key = "Plate", value = plate },
    { key = "Garage", value = garageId }
  })

  row = Nex.DB.GetVehicleByPlate(plate) or row
  return { ok = true, row = row, origin = origin, charged = charged }
end)

-- Client failed to spawn the vehicle: revert DB state + refund the server-tracked fee only
RegisterNetEvent("nexdev_garages:server:vehicle-takeout-failed", function(plate, garageId, _charged)
  local src = source
  plate = trimPlate(plate or "")
  local pending = Nex.Security.ConsumeTakeoutFailure(src, plate)
  if not pending then return end

  local row = Nex.DB.GetVehicleByPlate(plate)
  if not row then return end

  local origin = resolveOwnership(src, row)
  if not origin then return end

  Nex.DB.SetInGarage(plate)
  if pending.charged > 0 then
    Nex.Bridge.Server.PlayerAddMoney(src, pending.charged, "bank")
  end
end)

-- Client finished spawning successfully — clear the pending refund ledger
RegisterNetEvent("nexdev_garages:server:vehicle-takeout-done", function(plate)
  local src = source
  Nex.Security.CompleteTakeout(src, plate)
  Nex.Security.ClearSpawnAuth(src)
end)

--
-- Track left-out vehicle
--

lib.callback.register("nexdev_garages:server:vehicle-coords", function(src, plate)
  local row = Nex.DB.GetVehicleByPlate(plate)
  if not row then return false end
  if not resolveOwnership(src, row) then return false end

  for _, vehicle in ipairs(GetAllVehicles()) do
    local vehPlate = GetVehicleNumberPlateText(vehicle)
    if vehPlate and trimPlate(vehPlate) == plate then
      local coords = GetEntityCoords(vehicle)
      return { x = coords.x, y = coords.y, z = coords.z }
    end
  end

  return false
end)

--
-- Transfers
--

-- Player-to-player actions (transfer / share / sell) only work on nearby
-- players — both for the pickers and the server-side validation.
---@return number|false radius in meters, or false when disabled
local function nearbyPlayerRadius()
  local radius = Nex.Config.Transfers.nearbyPlayerRadius
  if radius == false then return false end
  return tonumber(radius) or 10.0
end

---@param src integer
---@param targetSrc integer
---@param radius number
---@return boolean
local function isPlayerNearby(src, targetSrc, radius)
  local ped = GetPlayerPed(src)
  local targetPed = GetPlayerPed(targetSrc)
  if not ped or ped == 0 or not targetPed or targetPed == 0 then return false end
  return #(GetEntityCoords(ped) - GetEntityCoords(targetPed)) <= radius
end

lib.callback.register("nexdev_garages:server:transfer-fetch", function(src, plate, _currentGarageId)
  local options = { garages = {}, players = {} }

  local row = Nex.DB.GetVehicleByPlate(plate)
  if not row then return options end

  local origin = resolveOwnership(src, row)
  if origin ~= "personal" then return options end

  if Nex.Config.Transfers.betweenGarages then
    local vehicleGarageId = Nex.DB.RowGarageId(row)
    local vehicleStored = Nex.DB.IsVehicleStored(row)
    -- Destinations follow the vehicle's own type, not the type of the garage
    -- being browsed, so a boat is only ever offered other boat garages.
    local vehicleType = Nex.ResolveVehicleType(src, Nex.Bridge.Server.GetModelColumn(row))

    for garageId, garage in pairs(Nex.Garages) do
      local include = garage.garageType == "personal"
        and GarageAllowsVehicleType(garage, vehicleType)

      if include and vehicleStored and garageId == vehicleGarageId then
        include = false
      end

      if include and Nex.Config.Transfers.blockUnregisteredGarages and not garage.registered then
        include = false
      end

      if include and GarageUsesVehicleClasses(garage) then
        local model = Nex.Bridge.Server.GetModelColumn(row)
        local classId = lib.callback.await("nexdev_garages:client:classes-resolve", src, model)
        include = GarageAllowsVehicleClass(garage, classId)
      end

      if include then
        options.garages[#options.garages + 1] = {
          id = garageId,
          label = garageId,
          current = vehicleStored and garageId == vehicleGarageId,
        }
      end
    end

    local identifier = Nex.Bridge.Server.GetPlayerIdentifier(src)
    if identifier then
      for _, priv in ipairs(GetPrivateGaragesForPlayer(identifier)) do
        if not (vehicleStored and priv.name == vehicleGarageId) then
          local target = GetGarage(priv.name)
          local include = target ~= nil and GarageAllowsVehicleType(target, vehicleType)

          if include and GarageUsesVehicleClasses(target) then
            local model = Nex.Bridge.Server.GetModelColumn(row)
            local classId = lib.callback.await("nexdev_garages:client:classes-resolve", src, model)
            include = GarageAllowsVehicleClass(target, classId)
          end

          if include then
            options.garages[#options.garages + 1] = {
              id = priv.name,
              label = priv.name,
              current = vehicleStored and priv.name == vehicleGarageId,
            }
          end
        end
      end
    end

    table.sort(options.garages, function(a, b) return a.label < b.label end)
  end

  if Nex.Config.Transfers.betweenPlayers then
    local radius = nearbyPlayerRadius()
    for _, player in ipairs(Nex.Bridge.Server.GetPlayers()) do
      if player.id ~= src and (not radius or isPlayerNearby(src, player.id, radius)) then
        options.players[#options.players + 1] = {
          id = player.id,
          name = Nex.Config.Transfers.hidePlayerNames and ("ID " .. player.id) or player.name
        }
      end
    end
  end

  return options
end)

lib.callback.register("nexdev_garages:server:transfer-to-garage", function(src, plate, toGarageId, currentGarageId)
  if not Nex.Config.Transfers.betweenGarages then
    return { ok = false, notice = Locale.actionNotAllowedError }
  end

  local currentGarage = GetGarage(currentGarageId)
  if currentGarage and not Nex.Security.IsPlayerNearGarage(src, currentGarage) then
    return { ok = false, notice = Locale.actionNotAllowedError }
  end

  local row = Nex.DB.GetVehicleByPlate(plate)
  if not row then return { ok = false, notice = Locale.vehicleNotOwnedError } end

  local origin, matchedIdentifier = resolveOwnership(src, row)
  if origin ~= "personal" then
    return { ok = false, notice = Locale.vehicleNotYoursError }
  end

  local target = GetGarage(toGarageId)
  if not target or (target.garageType ~= "personal" and target.garageType ~= "private") then
    return { ok = false, notice = Locale.noAvailableGarages }
  end

  if Nex.Config.Transfers.blockUnregisteredGarages and not target.registered then
    return { ok = false, notice = Locale.actionNotAllowedError }
  end

  if target.garageType == "private" then
    local privAllowed = IsGarageAccessibleToPlayer(src, toGarageId)
    if not privAllowed then
      return { ok = false, notice = Locale.actionNotAllowedError }
    end
  end

  local typeOk, typeNotice = validateVehicleTypeForGarage(src, target, Nex.Bridge.Server.GetModelColumn(row))
  if not typeOk then
    return { ok = false, notice = typeNotice }
  end

  local classOk, classNotice = validateVehicleClassForGarage(src, target, Nex.Bridge.Server.GetModelColumn(row))
  if not classOk then
    return { ok = false, notice = classNotice }
  end

  if Nex.DB.IsVehicleStored(row) and Nex.DB.RowGarageId(row) == toGarageId then
    return { ok = false, notice = Locale.currentGarage }
  end

  local financeBlocked, financeNotice = Nex.Features.FinanceBlocks(row, "transfer")
  if financeBlocked then
    return { ok = false, notice = financeNotice }
  end

  local capacityOk, capacityNotice = Nex.Features.CanStoreAtGarage(toGarageId, target)
  if not capacityOk and Nex.DB.IsVehicleStored(row) then
    return { ok = false, notice = capacityNotice }
  end

  -- Owner-side script hook may veto
  local verified = lib.callback.await("nexdev_garages:client:transfer-garage-verification", src, currentGarageId, row.garage_id, toGarageId, plate)
  if verified == false then
    return { ok = false, notice = Locale.actionNotAllowedError }
  end

  local cost = Nex.Config.Transfers.garageCost or 0
  if cost > 0 and not chargePlayer(src, cost, false) then
    return { ok = false, notice = Locale.notEnoughMoneyError }
  end

  Nex.DB.UpdateGarageId(toGarageId, matchedIdentifier, plate)
  Nex.DB.SetInGarage(plate)

  Nex.Audit.Log(src, "transfer_garage", plate, toGarageId, { from = row.garage_id })

  sendWebhook(src, Nex.Webhooks.VehicleGarageTransfer, "Vehicle Garage Transfer", "success", {
    { key = "Plate", value = plate },
    { key = "From", value = row.garage_id or "?" },
    { key = "To", value = toGarageId }
  })

  return { ok = true, notice = Locale.vehicleTransferSuccessGeneral }
end)

lib.callback.register("nexdev_garages:server:transfer-to-player", function(src, plate, targetId)
  if not Nex.Config.Transfers.betweenPlayers then
    return { ok = false, notice = Locale.actionNotAllowedError }
  end

  local row = Nex.DB.GetVehicleByPlate(plate)
  if not row then return { ok = false, notice = Locale.vehicleNotOwnedError } end

  local origin, matchedIdentifier = resolveOwnership(src, row)
  if origin ~= "personal" then
    return { ok = false, notice = Locale.vehicleNotYoursError }
  end

  -- Some vehicles are blocked from player transfers
  local model = Nex.Bridge.Server.GetModelColumn(row)
  if model and tableContains(Nex.Config.Transfers.playerBlacklist or {}, model) then
    return { ok = false, notice = Locale.actionNotAllowedError }
  end

  local targetSrc = tonumber(targetId)
  local targetIdentifier = targetSrc and Nex.Bridge.Server.GetPlayerIdentifier(targetSrc)
  if not targetIdentifier then
    return { ok = false, notice = Locale.playerNotOnlineError }
  end

  local radius = nearbyPlayerRadius()
  if radius and not isPlayerNearby(src, targetSrc, radius) then
    return { ok = false, notice = Locale.playerNotNearbyError }
  end

  -- Owner-side script hook may veto
  local verified = lib.callback.await("nexdev_garages:client:transfer-vehicle-verification", src, src, targetSrc, plate)
  if verified == false then
    return { ok = false, notice = Locale.actionNotAllowedError }
  end

  Nex.DB.UpdateOwner(targetIdentifier, matchedIdentifier, plate)
  Nex.Features.UpdateShared(plate, {})

  Nex.Audit.Log(src, "transfer_player", plate, nil, { target = targetIdentifier })

  TriggerClientEvent("nexdev_garages:client:TransferVehicle:config", src, plate, targetSrc)

  local targetInfo = Nex.Bridge.Server.GetPlayerInfo(targetSrc)
  Nex.Bridge.Server.Notify(targetSrc, localeFormat(Locale.vehicleReceived, plate), "success")

  sendWebhook(src, Nex.Webhooks.VehiclePlayerTransfer, "Vehicle Player Transfer", "success", {
    { key = "Plate", value = plate },
    { key = "New Owner", value = string.format("%s (%s)", targetInfo and targetInfo.name or "?", targetIdentifier) }
  })

  local targetName = Nex.Config.Transfers.hidePlayerNames and ("ID " .. targetSrc) or (targetInfo and targetInfo.name or targetSrc)
  return { ok = true, notice = localeFormat(Locale.vehicleTransferSuccess, targetName) }
end)

lib.callback.register("nexdev_garages:server:vehicle-rename", function(src, plate, nickname)
  plate = trimPlate(plate)
  if plate == "" then return { ok = false } end

  nickname = tostring(nickname or ""):gsub("^%s+", ""):gsub("%s+$", ""):sub(1, 32)

  if nickname ~= "" and Nex.ContainsBlacklistedWord(nickname) then
    return { ok = false, notice = Locale.blacklistedWordError }
  end

  local row = Nex.DB.GetVehicleByPlate(plate)
  if not row then
    return { ok = false, notice = Locale.vehicleNotOwnedError }
  end

  if row.job_vehicle == 1 or row.gang_vehicle == 1 then
    return { ok = false, notice = Locale.actionNotAllowedError }
  end

  local origin = resolveOwnership(src, row)
  if origin ~= "personal" then
    return { ok = false, notice = Locale.vehicleNotYoursError }
  end

  local updated = Nex.DB.UpdateNickname(plate, nickname)
  if not updated then
    return { ok = false, notice = Locale.blacklistedWordError }
  end

  local defaultName = defaultVehicleName(row)
  local displayName = nickname ~= "" and nickname or defaultName

  return {
    ok = true,
    name = displayName,
    nickname = nickname ~= "" and nickname or nil,
    defaultName = defaultName,
    notice = Locale.vehicleRenamedSuccess,
  }
end)

--
-- Feature actions: pin, repair, share, sell
--

lib.callback.register("nexdev_garages:server:vehicle-pin", function(src, plate, pinned)
  local cfg = Nex.Config.Features and Nex.Config.Features.pins
  if not cfg or cfg.enabled == false then
    return { ok = false, notice = Locale.actionNotAllowedError }
  end

  local row = Nex.DB.GetVehicleByPlate(plate)
  if not row then return { ok = false, notice = Locale.vehicleNotOwnedError } end
  if resolveOwnership(src, row) ~= "personal" then
    return { ok = false, notice = Locale.vehicleNotYoursError }
  end

  local _, identifier = Nex.DB.PlayerIdentifiers(src)
  Nex.Features.SetPinned(identifier, plate, pinned == true)

  return { ok = true, pinned = pinned == true }
end)

lib.callback.register("nexdev_garages:server:vehicle-repair", function(src, plate)
  local cfg = Nex.Config.Features and Nex.Config.Features.repair
  if not cfg or cfg.enabled == false then
    return { ok = false, notice = Locale.actionNotAllowedError }
  end

  local row = Nex.DB.GetVehicleByPlate(plate)
  if not row then return { ok = false, notice = Locale.vehicleNotOwnedError } end
  if resolveOwnership(src, row) ~= "personal" then
    return { ok = false, notice = Locale.vehicleNotYoursError }
  end
  if not Nex.DB.IsVehicleStored(row) then
    return { ok = false, notice = Locale.actionNotAllowedError }
  end

  local cost = Nex.Features.RepairCost(row)
  if cost <= 0 then
    return { ok = false, notice = Locale.vehicleRepairNotNeeded }
  end

  if not chargePlayer(src, cost, cfg.societyFund) then
    return { ok = false, notice = Locale.notEnoughMoneyError }
  end

  Nex.Features.RepairVehicleRow(plate)
  Nex.Audit.Log(src, "repair", plate, row.garage_id, { cost = cost })

  return {
    ok = true,
    notice = localeFormat(Locale.vehicleRepairedSuccess, cost),
    engine = 100,
    body = 100,
    repairCost = 0,
    needsService = false,
  }
end)

---@param identifier string
---@param src integer
---@return integer|nil playerSrc
---@return string|nil playerName
local function findOnlinePlayerByIdentifier(identifier)
  for _, player in ipairs(Nex.Bridge.Server.GetPlayers()) do
    if Nex.Bridge.Server.GetPlayerIdentifier(player.id) == identifier then
      return player.id, player.name
    end
  end
  return nil, nil
end

lib.callback.register("nexdev_garages:server:share-fetch", function(src, plate)
  local row = Nex.DB.GetVehicleByPlate(plate)
  if not row or resolveOwnership(src, row) ~= "personal" then
    return { players = {}, shared = {}, sharedPlayers = {}, canAdd = false }
  end

  local shared = Nex.Features.GetSharedList(row)
  local sharedSet = {}
  for _, id in ipairs(shared) do sharedSet[id] = true end

  local radius = nearbyPlayerRadius()
  local players = {}
  for _, player in ipairs(Nex.Bridge.Server.GetPlayers()) do
    if player.id ~= src and (not radius or isPlayerNearby(src, player.id, radius)) then
      local identifier = Nex.Bridge.Server.GetPlayerIdentifier(player.id)
      players[#players + 1] = {
        id = player.id,
        identifier = identifier,
        name = player.name,
        shared = sharedSet[identifier] == true,
      }
    end
  end

  -- Always surface existing shares so owners can revoke offline / far players
  local sharedPlayers = {}
  for _, identifier in ipairs(shared) do
    local playerSrc, playerName = findOnlinePlayerByIdentifier(identifier)
    sharedPlayers[#sharedPlayers + 1] = {
      identifier = identifier,
      name = playerName or identifier,
      online = playerSrc ~= nil,
      nearby = playerSrc ~= nil and (not radius or isPlayerNearby(src, playerSrc, radius)),
    }
  end

  local impounded = row.impound == 1
  local shareCfg = Nex.Config.Features and Nex.Config.Features.sharedAccess or {}
  local canAdd = not impounded and shareCfg.enabled ~= false

  return {
    players = players,
    shared = shared,
    sharedPlayers = sharedPlayers,
    canAdd = canAdd,
    impounded = impounded,
    maxShares = tonumber(shareCfg.maxShares) or 5,
  }
end)

lib.callback.register("nexdev_garages:server:share-update", function(src, plate, targetIdentifier, add)
  local cfg = Nex.Config.Features and Nex.Config.Features.sharedAccess
  if not cfg or cfg.enabled == false then
    return { ok = false, notice = Locale.actionNotAllowedError }
  end

  local row = Nex.DB.GetVehicleByPlate(plate)
  if not row then return { ok = false, notice = Locale.vehicleNotOwnedError } end
  if resolveOwnership(src, row) ~= "personal" then
    return { ok = false, notice = Locale.vehicleNotYoursError }
  end

  targetIdentifier = tostring(targetIdentifier or "")
  if targetIdentifier == "" then return { ok = false } end

  local list = Nex.Features.GetSharedList(row)
  if add then
    -- Impounded vehicles cannot receive new shared access (revoke still allowed)
    if row.impound == 1 then
      return { ok = false, notice = Locale.vehicleShareImpounded or Locale.actionNotAllowedError }
    end

    if tableContains(list, targetIdentifier) then
      return { ok = true, shared = list }
    end

    -- Granting access requires the target to be nearby; removals always work
    local radius = nearbyPlayerRadius()
    if radius then
      local targetSrc = findOnlinePlayerByIdentifier(targetIdentifier)
      if not targetSrc or not isPlayerNearby(src, targetSrc, radius) then
        return { ok = false, notice = Locale.playerNotNearbyError }
      end
    end

    local maxShares = tonumber(cfg.maxShares) or 5
    if #list >= maxShares then
      return { ok = false, notice = localeFormat(Locale.vehicleShareLimit, maxShares) }
    end

    list[#list + 1] = targetIdentifier
  else
    local nextList = {}
    for _, id in ipairs(list) do
      if id ~= targetIdentifier then nextList[#nextList + 1] = id end
    end
    list = nextList
  end

  Nex.Features.UpdateShared(plate, list)
  Nex.Audit.Log(src, add and "share_add" or "share_remove", plate, nil, { target = targetIdentifier })

  return { ok = true, shared = list }
end)

--
-- Selling requires buyer consent: the seller's request only creates a pending
-- offer; money and ownership move when the buyer accepts it in their UI.
--

local pendingSellOffers = {} -- buyerSrc -> { sellerSrc, plate, price, expiresAt }

---@param src integer
---@param price number
---@param method "cash"|"bank"|"split"|"auto"
---@return boolean ok, string|nil paidWith, table paid { cash: number, bank: number }
local function chargeBuyerForSale(src, price, method)
  method = method or "auto"
  local cash = Nex.Bridge.Server.GetPlayerBalance(src, "cash")
  local bank = Nex.Bridge.Server.GetPlayerBalance(src, "bank")

  if method == "cash" then
    if cash < price then return false end
    if not Nex.Bridge.Server.PlayerRemoveMoney(src, price, "cash") then return false end
    return true, "cash", { cash = price, bank = 0 }
  end

  if method == "bank" then
    if bank < price then return false end
    if not Nex.Bridge.Server.PlayerRemoveMoney(src, price, "bank") then return false end
    return true, "bank", { cash = 0, bank = price }
  end

  if method == "split" then
    if cash + bank < price then return false end
    local fromCash = math.min(cash, price)
    local fromBank = price - fromCash
    if fromCash > 0 and not Nex.Bridge.Server.PlayerRemoveMoney(src, fromCash, "cash") then return false end
    if fromBank > 0 and not Nex.Bridge.Server.PlayerRemoveMoney(src, fromBank, "bank") then
      if fromCash > 0 then Nex.Bridge.Server.PlayerAddMoney(src, fromCash, "cash") end
      return false
    end
    local paidWith = fromCash > 0 and fromBank > 0 and "split" or (fromCash > 0 and "cash" or "bank")
    return true, paidWith, { cash = fromCash, bank = fromBank }
  end

  if cash >= price and Nex.Bridge.Server.PlayerRemoveMoney(src, price, "cash") then
    return true, "cash", { cash = price, bank = 0 }
  end
  if bank >= price and Nex.Bridge.Server.PlayerRemoveMoney(src, price, "bank") then
    return true, "bank", { cash = 0, bank = price }
  end

  return false
end

---@param src integer
---@param paid table { cash: number, bank: number }
local function refundBuyerForSale(src, paid)
  if not paid then return end
  if (paid.cash or 0) > 0 then Nex.Bridge.Server.PlayerAddMoney(src, paid.cash, "cash") end
  if (paid.bank or 0) > 0 then Nex.Bridge.Server.PlayerAddMoney(src, paid.bank, "bank") end
end

lib.callback.register("nexdev_garages:server:sale-start", function(src, plate, targetId, price)
  local cfg = Nex.Config.Features and Nex.Config.Features.sellVehicle
  if not cfg or cfg.enabled == false then
    return { ok = false, notice = Locale.actionNotAllowedError }
  end

  local row = Nex.DB.GetVehicleByPlate(plate)
  if not row then return { ok = false, notice = Locale.vehicleNotOwnedError } end

  local origin = resolveOwnership(src, row)
  if origin ~= "personal" then
    return { ok = false, notice = Locale.vehicleNotYoursError }
  end

  local financeBlocked, financeNotice = Nex.Features.FinanceBlocks(row, "transfer")
  if financeBlocked then
    return { ok = false, notice = financeNotice }
  end

  price = math.floor(tonumber(price) or 0)
  local minPrice = tonumber(cfg.minPrice) or 0
  local maxPrice = tonumber(cfg.maxPrice) or 5000000
  if price < minPrice or price > maxPrice then
    return { ok = false, notice = Locale.vehicleSellInvalidPrice }
  end

  local targetSrc = tonumber(targetId)
  if targetSrc == src then
    return { ok = false, notice = Locale.actionNotAllowedError }
  end

  local targetIdentifier = targetSrc and Nex.Bridge.Server.GetPlayerIdentifier(targetSrc)
  if not targetIdentifier then
    return { ok = false, notice = Locale.playerNotOnlineError }
  end

  local radius = nearbyPlayerRadius()
  if radius and not isPlayerNearby(src, targetSrc, radius) then
    return { ok = false, notice = Locale.playerNotNearbyError }
  end

  -- One pending offer per buyer, one per vehicle
  if pendingSellOffers[targetSrc] then
    return { ok = false, notice = Locale.vehicleSellOfferBusy }
  end
  for _, offer in pairs(pendingSellOffers) do
    if offer.plate == plate then
      return { ok = false, notice = Locale.vehicleSellOfferBusy }
    end
  end

  local sellerInfo = Nex.Bridge.Server.GetPlayerInfo(src)
  local sellerName = Nex.Config.Transfers.hidePlayerNames and ("ID " .. src)
    or (sellerInfo and sellerInfo.name or ("ID " .. src))

  local timeoutSeconds = tonumber(cfg.offerTimeoutSeconds) or 30
  local offer = {
    sellerSrc = src,
    plate = plate,
    price = price,
    expiresAt = os.time() + timeoutSeconds,
  }
  pendingSellOffers[targetSrc] = offer

  TriggerClientEvent("nexdev_garages:client:sale-offer", targetSrc, {
    sellerName = sellerName,
    vehicleName = (row.nickname and row.nickname ~= "" and row.nickname)
      or Nex.Bridge.Server.GetModelColumn(row) or plate,
    plate = plate,
    price = price,
    timeoutSeconds = timeoutSeconds,
    buyerPayment = cfg.buyerPayment or "choice",
    allowSplitPayment = cfg.allowSplitPayment ~= false,
    balances = {
      cash = Nex.Bridge.Server.GetPlayerBalance(targetSrc, "cash"),
      bank = Nex.Bridge.Server.GetPlayerBalance(targetSrc, "bank"),
    },
  })

  SetTimeout(timeoutSeconds * 1000, function()
    if pendingSellOffers[targetSrc] ~= offer then return end
    pendingSellOffers[targetSrc] = nil
    TriggerClientEvent("nexdev_garages:client:sale-offer-ended", targetSrc)
    if Nex.Bridge.Server.GetPlayerIdentifier(src) then
      Nex.Bridge.Server.Notify(src, Locale.vehicleSellOfferExpired, "error")
    end
  end)

  local targetInfo = Nex.Bridge.Server.GetPlayerInfo(targetSrc)
  local targetName = Nex.Config.Transfers.hidePlayerNames and ("ID " .. targetSrc)
    or (targetInfo and targetInfo.name or tostring(targetSrc))
  return { ok = true, pending = true, notice = localeFormat(Locale.vehicleSellOfferSent, targetName) }
end)

lib.callback.register("nexdev_garages:server:sale-respond", function(src, accept, paymentMethod)
  local offer = pendingSellOffers[src]
  if not offer then return { ok = false } end
  pendingSellOffers[src] = nil

  local cfg = Nex.Config.Features and Nex.Config.Features.sellVehicle
  local sellerOnline = Nex.Bridge.Server.GetPlayerIdentifier(offer.sellerSrc) ~= nil

  if os.time() > offer.expiresAt then
    return { ok = false, notice = Locale.sellOfferUnavailable }
  end

  if accept ~= true then
    if sellerOnline then
      Nex.Bridge.Server.Notify(offer.sellerSrc, Locale.vehicleSellOfferDeclined, "error")
    end
    return { ok = true }
  end

  if not sellerOnline then
    return { ok = false, notice = Locale.sellOfferUnavailable }
  end

  if not Nex.Security.LockSellPlate(offer.plate) then
    return { ok = false, notice = Locale.vehicleSellOfferBusy }
  end

  local function unlock()
    Nex.Security.UnlockSellPlate(offer.plate)
  end

  -- Re-validate at accept time: ownership, nearby radius, buyer funds
  local row = Nex.DB.GetVehicleByPlate(offer.plate)
  if not row then
    unlock()
    return { ok = false, notice = Locale.sellOfferUnavailable }
  end

  local origin, sellerIdentifier = resolveOwnership(offer.sellerSrc, row)
  if origin ~= "personal" then
    unlock()
    return { ok = false, notice = Locale.sellOfferUnavailable }
  end

  if Nex.Features.FinanceBlocks(row, "transfer") then
    unlock()
    return { ok = false, notice = Locale.sellOfferUnavailable }
  end

  local radius = nearbyPlayerRadius()
  if radius and not isPlayerNearby(src, offer.sellerSrc, radius) then
    unlock()
    return { ok = false, notice = Locale.playerNotNearbyError }
  end

  local buyerIdentifier = Nex.Bridge.Server.GetPlayerIdentifier(src)
  if not buyerIdentifier then
    unlock()
    return { ok = false }
  end

  -- Charge the buyer using their chosen payment method (cash, bank, or split)
  local payMode = paymentMethod
  if cfg and cfg.buyerPayment == "auto" then
    payMode = "auto"
  elseif payMode ~= "cash" and payMode ~= "bank" and payMode ~= "split" then
    payMode = "auto"
  elseif payMode == "split" and cfg and cfg.allowSplitPayment == false then
    payMode = "auto"
  end

  local charged, paidWith, paid = chargeBuyerForSale(src, offer.price, payMode)
  if not charged then
    unlock()
    Nex.Bridge.Server.Notify(offer.sellerSrc, Locale.vehicleSellBuyerFunds, "error")
    return { ok = false, notice = Locale.notEnoughMoneyError }
  end

  local updated = Nex.DB.UpdateOwner(buyerIdentifier, sellerIdentifier, offer.plate)
  if not updated or updated == 0 then
    refundBuyerForSale(src, paid)
    unlock()
    return { ok = false, notice = Locale.sellOfferUnavailable }
  end

  Nex.Bridge.Server.PlayerAddMoney(offer.sellerSrc, offer.price, (cfg and cfg.sellerReceives) or "bank")
  Nex.Features.UpdateShared(offer.plate, {})
  unlock()

  local buyerInfo = Nex.Bridge.Server.GetPlayerInfo(src)
  local buyerName = buyerInfo and buyerInfo.name or tostring(src)
  Nex.Bridge.Server.Notify(offer.sellerSrc, localeFormat(Locale.vehicleSoldSuccess, buyerName), "success")

  Nex.Audit.Log(offer.sellerSrc, "sell", offer.plate, nil, {
    buyer = buyerIdentifier,
    price = offer.price,
    paidWith = paidWith,
    paidCash = paid and paid.cash or 0,
    paidBank = paid and paid.bank or 0,
  })
  sendWebhook(offer.sellerSrc, Nex.Webhooks.VehiclePlayerTransfer, "Vehicle Sold", "success", {
    { key = "Plate", value = offer.plate },
    { key = "Price", value = offer.price },
    { key = "Buyer", value = buyerName },
  })

  return { ok = true, notice = localeFormat(Locale.vehiclePurchased, offer.plate) }
end)

AddEventHandler("playerDropped", function()
  local src = source

  -- Buyer left: void their pending offer and tell the seller
  local offer = pendingSellOffers[src]
  if offer then
    pendingSellOffers[src] = nil
    if Nex.Bridge.Server.GetPlayerIdentifier(offer.sellerSrc) then
      Nex.Bridge.Server.Notify(offer.sellerSrc, Locale.vehicleSellOfferDeclined, "error")
    end
  end

  -- Seller left: void their outgoing offers and close the buyers' popups
  for buyerSrc, o in pairs(pendingSellOffers) do
    if o.sellerSrc == src then
      pendingSellOffers[buyerSrc] = nil
      TriggerClientEvent("nexdev_garages:client:sale-offer-ended", buyerSrc)
    end
  end
end)
