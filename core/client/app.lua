--
-- NEX Garages — NUI hub: focus management, payload building, NUI callbacks
-- and the top-level open-garage entrypoint used by zones/targets/other scripts.
--

CurrentGarage = nil -- { id, label, type (car/air/sea), garageType, spawn, isImpoundWhitelisted }
local uiOpen = false

-- Locale table merged (selected over English) so the UI never receives holes
local mergedLocale
local function getUiLocale()
  if mergedLocale then return mergedLocale end

  mergedLocale = {}
  for k, v in pairs(Locales["en"] or {}) do mergedLocale[k] = v end
  if Nex.Config.Locale ~= "en" and Locales[Nex.Config.Locale] then
    for k, v in pairs(Locales[Nex.Config.Locale]) do mergedLocale[k] = v end
  end

  return mergedLocale
end

local function getUiFormat()
  return {
    locale = Nex.Config.Format.dateNumber or "en-US",
    currency = Nex.Config.Format.currency or "USD"
  }
end

---@param action string
---@param data? table
function OpenNui(action, data)
  data = data or {}
  data.locale = getUiLocale()
  data.format = getUiFormat()

  uiOpen = true
  SetNuiFocus(true, true)
  SendNUIMessage({ action = action, data = data })
end

function CloseNui()
  uiOpen = false
  SetNuiFocus(false, false)
  SendNUIMessage({ action = "nex:close" })
end

function IsNuiOpen()
  return uiOpen
end

--
-- Vehicle row -> UI payload mapping
--

---@param model string|number|false
---@return string|false imageName
local function getModelImageName(model)
  if not model then return false end
  if type(model) == "string" then return model:lower() end

  local displayName = GetDisplayNameFromVehicleModel(model)
  if displayName and displayName ~= "CARNOTFOUND" then return displayName:lower() end
  return false
end

-- Remote thumbnail URL from Nex.Config.VehicleImages (Fivemanage / any CDN)
---@param imageName string|false
---@return string|false
local function getVehicleImageUrl(imageName)
  local images = Nex.Config.VehicleImages
  if not imageName or not images then return false end

  if images.overrides and images.overrides[imageName] then
    return images.overrides[imageName]
  end

  if images.url then return images.url:format(imageName) end
  return false
end

-- Rows arrive from the server with { row..., state, location } precomputed
---@param rows table[]
---@return table[]
function MapVehiclesForUi(rows)
  local vehicles = {}

  for _, row in ipairs(rows) do
    local model = Nex.Bridge.Client.GetModelColumn(row)
    local imageName = getModelImageName(model)

    local impound = false
    if row.impound == 1 and row.impound_data and row.impound_data ~= "" then
      local ok, data = pcall(json.decode, row.impound_data)
      if ok and type(data) == "table" then
        impound = {
          by = data.by or false,
          reason = data.reason or "",
          fee = tonumber(data.fee) or 0,
          retrievable = row.impound_retrievable == 1,
          availableAt = (tonumber(data.availableAt) or 0) * 1000,
          canRelease = row.impound_retrievable == 1
        }
      end
    elseif row.impound == 1 then
      impound = { by = false, reason = "", fee = 0, retrievable = row.impound_retrievable == 1, availableAt = 0, canRelease = row.impound_retrievable == 1 }
    end

    vehicles[#vehicles + 1] = {
      plate = trimPlate(row.plate),
      name = GetRowDisplayName(row),
      model = imageName or tostring(model),
      fuel = math.max(0, math.min(100, round(tonumber(row.fuel) or 100))),
      engine = HealthToPercent(row.engine),
      body = HealthToPercent(row.body),
      state = row.state or "here",
      location = row.location or row.garage_id or "",
      impound = impound,
      financed = (tonumber(row.balance) or 0) > 0,
      canTransfer = row.job_vehicle ~= 1 and row.gang_vehicle ~= 1,
      image = getVehicleImageUrl(imageName)
    }
  end

  return vehicles
end

--
-- Open garage entrypoint (zones, targets, radial menu, other resources)
--

RegisterNetEvent("nex_garages:client:open-garage", function(garageId, vehicleType, _)
  if uiOpen then return end

  if Nex.Bridge.Client.IsPlayerDead() then
    return Nex.Bridge.Client.Notify(Locale.playerIsDead, "error")
  end

  local garages = getAvailableGarageLocations()
  local garage = garages[garageId]
  if not garage then
    return debugPrint("open-garage: unknown garage", garageId)
  end

  CurrentGarage = {
    id = garageId,
    label = garageId,
    type = garage.type or vehicleType or "car",
    garageType = garage.garageType or "personal",
    spawn = garage.spawn,
    isImpoundWhitelisted = false
  }

  if garage.garageType == "impound" then
    local result = lib.callback.await("nex_garages:server:get-impound-vehicles", false, garageId)
    if not result then return end

    CurrentGarage.isImpoundWhitelisted = result.whitelisted or false

    OpenNui("nex:openGarage", {
      garageId = garageId,
      garageLabel = garageId,
      garageType = "impound",
      vehicleType = CurrentGarage.type,
      canGoInside = false,
      isImpoundWhitelisted = result.whitelisted or false,
      vehicles = MapVehiclesForUi(result.vehicles or {}),
      transfers = { betweenGarages = false, betweenPlayers = false, cost = 0 },
      returnCost = 0
    })
    return
  end

  if garage.garageType == "job" and garage.vehiclesType == "spawner" then
    local result = lib.callback.await("nex_garages:server:get-job-spawner-vehicles", false, garageId)
    if not result then return end

    local vehicles = {}
    for _, entry in ipairs(result.vehicles or {}) do
      vehicles[#vehicles + 1] = {
        index = entry.index,
        model = entry.model,
        name = entry.nickname or Nex.Bridge.Client.GetVehicleLabel(entry.model),
        plate = entry.plate,
        minJobGrade = entry.minJobGrade or 0,
        locked = entry.locked or false,
        livery = entry.livery,
        extras = entry.extras or {},
        hasSetupMenu = entry.hasSetupMenu or false
      }
    end

    OpenNui("nex:openSpawner", {
      garageId = garageId,
      garageLabel = garageId,
      vehicleType = CurrentGarage.type,
      vehicles = vehicles
    })
    return
  end

  local result = lib.callback.await("nex_garages:server:get-garage-vehicles", false, garageId)
  if not result then return end

  local canGoInside = false
  if garage.garageType == "personal" and Nex.Config.PublicGarages.interiors then canGoInside = true end
  if garage.garageType == "private" and Nex.Config.PrivateGarages.interiors then canGoInside = true end
  if garage.garageType == "job" and Nex.Config.JobGarages.interiors then canGoInside = true end
  if garage.garageType == "gang" and Nex.Config.GangGarages.interiors then canGoInside = true end
  if CurrentGarage.type ~= "car" then canGoInside = false end

  OpenNui("nex:openGarage", {
    garageId = garageId,
    garageLabel = garageId,
    garageType = garage.garageType,
    vehicleType = CurrentGarage.type,
    canGoInside = canGoInside,
    isImpoundWhitelisted = false,
    vehicles = MapVehiclesForUi(result.vehicles or {}),
    transfers = {
      betweenGarages = Nex.Config.Transfers.betweenGarages and (garage.garageType == "personal" or garage.garageType == "private"),
      betweenPlayers = Nex.Config.Transfers.betweenPlayers and (garage.garageType == "personal" or garage.garageType == "private"),
      cost = Nex.Config.Transfers.garageCost or 0
    },
    returnCost = Nex.Config.Retrieval.returnCost or 0
  })
end)

--
-- NUI callbacks (delegate to functions defined in the other client files)
--

RegisterNUICallback("nex:close", function(_, cb)
  uiOpen = false
  SetNuiFocus(false, false)
  cb({})
end)

RegisterNUICallback("nex:takeOut", function(body, cb)
  TakeOutVehicleFromUi(body.plate, cb)
end)

RegisterNUICallback("nex:track", function(body, cb)
  TrackVehicle(body.plate)
  cb({ ok = true })
end)

RegisterNUICallback("nex:goInside", function(_, cb)
  cb({ ok = true })
  CloseNui()
  if CurrentGarage then
    EnterGarageInterior(CurrentGarage.id)
  end
end)

RegisterNUICallback("nex:getTransferOptions", function(body, cb)
  local options = lib.callback.await("nex_garages:server:get-transfer-options", false, body.plate, CurrentGarage and CurrentGarage.id)
  cb(options or { garages = {}, players = {} })
end)

RegisterNUICallback("nex:transferGarage", function(body, cb)
  local resp = lib.callback.await("nex_garages:server:transfer-garage", false, body.plate, body.toGarageId, CurrentGarage and CurrentGarage.id)
  cb(resp or { ok = false })
end)

RegisterNUICallback("nex:transferPlayer", function(body, cb)
  local resp = lib.callback.await("nex_garages:server:transfer-player", false, body.plate, body.targetId)
  cb(resp or { ok = false })
end)

RegisterNUICallback("nex:spawnJobVehicle", function(body, cb)
  SpawnJobVehicleFromUi(body.index, body.livery, body.extras, cb)
end)

RegisterNUICallback("nex:getVehicleSetup", function(body, cb)
  local entry = lib.callback.await("nex_garages:server:get-job-spawner-entry", false, CurrentGarage and CurrentGarage.id, body.index)
  if not entry then return cb({ liveries = 0, extras = {} }) end
  cb(ProbeVehicleSetupOptions(entry.model))
end)

RegisterNUICallback("nex:impoundConfirm", function(body, cb)
  ImpoundConfirmFromUi(body, cb)
end)

RegisterNUICallback("nex:impoundReturnToOwner", function(body, cb)
  local resp = lib.callback.await("nex_garages:server:impound-return-to-owner", false, body.plate, CurrentGarage and CurrentGarage.id)
  cb(resp or { ok = false })
end)

RegisterNUICallback("nex:privGarage:create", function(body, cb)
  PrivGarageSave(body, false, cb)
end)

RegisterNUICallback("nex:privGarage:update", function(body, cb)
  PrivGarageSave(body, true, cb)
end)

RegisterNUICallback("nex:privGarage:delete", function(body, cb)
  PrivGarageDelete(body.id, cb)
end)

RegisterNUICallback("nex:privGarage:getCoords", function(_, cb)
  local coords = GetEntityCoords(cache.ped)
  cb({
    x = round(coords.x, 2),
    y = round(coords.y, 2),
    z = round(coords.z, 2),
    h = round(GetEntityHeading(cache.ped), 1)
  })
end)

RegisterNUICallback("nex:plateConfirm", function(body, cb)
  local resp = lib.callback.await("nex_garages:server:change-plate", false, body.plate, body.newPlate)
  if resp and resp.ok then
    -- Update the physical vehicle too, if it's still nearby
    local vehicle = GetClosestVehicleToPed(10.0)
    if vehicle and trimPlate(GetVehicleNumberPlateText(vehicle)) == trimPlate(body.plate) then
      SetVehicleNumberPlateText(vehicle, body.newPlate)
    end

    Nex.Bridge.Client.Notify(localeFormat(Locale.vehiclePlateUpdateSuccess, body.newPlate), "success")
    CloseNui()
  end
  cb(resp or { ok = false })
end)

-- Third-party scripts / other resources can force-close the UI
RegisterNetEvent("nex_garages:client:close-ui", function()
  CloseNui()
end)

-- Admin plate modal trigger (from the change-plate command)
RegisterNetEvent("nex_garages:client:open-plate-modal", function()
  local vehicle = GetClosestVehicleToPed(5.0)
  if not vehicle then
    return Nex.Bridge.Client.Notify(Locale.noVehiclesNearbyError, "error")
  end

  local plate = Nex.Bridge.Client.GetPlate(vehicle)
  if not plate then return end

  OpenNui("nex:openPlateModal", { plate = plate })
end)
