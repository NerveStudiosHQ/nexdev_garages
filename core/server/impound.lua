--
-- NEX Garages — impound: lot views, police impound command, release/return handling.
--

lib.callback.register("nexdev_garages:server:get-impound-vehicles", function(src, garageId)
  local garage = GetGarage(garageId)
  if not garage or garage.garageType ~= "impound" then
    return { vehicles = {}, whitelisted = false }
  end

  if not Nex.Security.IsPlayerNearGarage(src, garage) then
    return { vehicles = {}, whitelisted = false }
  end

  local whitelisted = IsImpoundWhitelisted(src, garage)
  local rows

  if whitelisted then
    rows = Nex.DB.GetImpoundVehiclesWhitelist(garageId)
  else
    local _, identifier, jobName, gangName = Nex.DB.PlayerIdentifiers(src)
    rows = Nex.DB.GetImpoundVehiclesPublic(garageId, identifier, jobName, gangName)
  end

  for _, row in ipairs(rows) do
    row.state = "impounded"
    row.location = garageId
    row.canRename = Nex.CanPlayerRenameVehicle(src, row)
  end

  return { vehicles = rows, whitelisted = whitelisted }
end)

--
-- Police impound command
--

RegisterCommand(Nex.Config.Impound.command or "impound", function(source)
  local src = source
  if src <= 0 then return end

  local job = Nex.Bridge.Server.GetPlayerJob(src)
  local lots = {}

  for garageId, garage in pairs(Nex.Garages) do
    if garage.garageType == "impound" and job and tableContains(garage.job or {}, job.name) then
      lots[#lots + 1] = garageId
    end
  end

  if #lots == 0 then
    return Nex.Bridge.Server.Notify(src, Locale.commandPermissionsError, "error")
  end

  table.sort(lots)
  TriggerClientEvent("nexdev_garages:client:open-impound-modal", src, lots)
end, false)

---@param timeHours number
---@return number
local function clampImpoundHours(timeHours)
  timeHours = math.max(0, math.floor(tonumber(timeHours) or 0))
  local options = Nex.Config.Impound.timeOptions or { 0 }
  local allowed = {}
  for _, h in ipairs(options) do allowed[tonumber(h) or 0] = true end
  if allowed[timeHours] then return timeHours end
  return 0
end

lib.callback.register("nexdev_garages:server:impound-vehicle", function(src, data)
  if type(data) ~= "table" then
    return { ok = false, notice = Locale.actionNotAllowedError }
  end

  local garage = GetGarage(data.lot)
  if not garage or garage.garageType ~= "impound" or not IsImpoundWhitelisted(src, garage) then
    return { ok = false, notice = Locale.commandPermissionsError }
  end

  local plate = trimPlate(data.plate or "")
  local cfg = Nex.Config.Impound or {}

  -- Prefer the closest matching vehicle near the officer
  if cfg.requireNearbyVehicle ~= false then
    local nearby = Nex.Security.FindNearbyVehicleByPlate(src, plate, tonumber(cfg.nearbyDistance) or 8.0)
    if not nearby then
      return { ok = false, notice = Locale.actionNotAllowedError }
    end
    plate = trimPlate(GetVehicleNumberPlateText(nearby) or plate)
  end

  local row = Nex.DB.GetVehicleByPlate(plate)

  local reason = tostring(data.reason or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if reason ~= "" and Nex.ContainsBlacklistedWord(reason) then
    return { ok = false, notice = Locale.blacklistedWordError }
  end

  -- Vehicles that aren't in the database just get despawned by the client
  if not row then
    return { ok = true, unowned = true }
  end

  local playerInfo = Nex.Bridge.Server.GetPlayerInfo(src)
  local timeHours = clampImpoundHours(data.timeHours)
  local maxFee = tonumber(cfg.maxFee) or 50000
  local fee = math.max(0, math.min(maxFee, math.floor(tonumber(data.fee) or 0)))

  local impoundData = {
    by = playerInfo and playerInfo.name or "Unknown",
    byIdentifier = Nex.Bridge.Server.GetPlayerIdentifier(src),
    reason = reason ~= "" and reason or nil,
    fee = fee,
    availableAt = timeHours > 0 and (os.time() + timeHours * 3600) or 0,
    prevGarage = row.garage_id,
    lot = data.lot
  }

  local stats = data.stats or {}
  Nex.DB.ImpoundVehicle(plate, data.retrievable and true or false, json.encode(impoundData), data.lot, {
    fuel = NormalizeFuelPercent(stats.fuel),
    body = math.max(0, math.min(1000, HealthToGameValue(stats.body))),
    engine = math.max(0, math.min(1000, HealthToGameValue(stats.engine))),
    damage = stats.damage and json.encode(stats.damage) or ""
  })

  if Nex.Config.Spawning.savePropsOnStore and stats.props and type(stats.props) == "table" then
    local nearby = Nex.Security.FindNearbyVehicleByPlate(src, plate, tonumber(cfg.nearbyDistance) or 8.0)
    if nearby then
      Nex.DB.UpdateProps(plate, json.encode(stats.props))
    end
  end

  sendWebhook(src, Nex.Webhooks.Impound, "Vehicle Impounded", "danger", {
    { key = "Plate", value = plate },
    { key = "Impound", value = data.lot },
    { key = "Reason", value = impoundData.reason or "-" },
    { key = "Fee", value = impoundData.fee }
  })

  return { ok = true }
end)

-- Police action at an impound lot: send the vehicle back to its owner's garage
lib.callback.register("nexdev_garages:server:impound-return-to-owner", function(src, plate, garageId)
  local garage = GetGarage(garageId)
  if not garage or garage.garageType ~= "impound" or not IsImpoundWhitelisted(src, garage) then
    return { ok = false, notice = Locale.commandPermissionsError }
  end

  if not Nex.Security.IsPlayerNearGarage(src, garage) then
    return { ok = false, notice = Locale.actionNotAllowedError }
  end

  plate = trimPlate(plate)
  local row = Nex.DB.GetVehicleByPlate(plate)
  if not row or row.impound ~= 1 then
    return { ok = false, notice = Locale.vehicleNotOwnedError }
  end

  local impoundData = Nex.DB.RowImpoundData(row)
  local destination = impoundData.prevGarage

  if not destination or not GetGarage(destination) then
    -- Fall back to the first public garage of a matching type
    for candidateId, candidate in pairs(Nex.Garages) do
      if candidate.garageType == "personal" then
        destination = candidateId
        break
      end
    end
  end

  Nex.DB.ImpoundReturnToGarage(plate, destination or row.garage_id, true)
  Nex.Bridge.Server.Notify(src, Locale.vehicleImpoundReturnedToOwnerSuccess, "success")

  sendWebhook(src, Nex.Webhooks.Impound, "Vehicle Returned to Owner", "success", {
    { key = "Plate", value = plate },
    { key = "Garage", value = destination or "?" }
  })

  return { ok = true }
end)
