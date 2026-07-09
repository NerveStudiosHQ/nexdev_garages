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
  data.ui = {
    accent = Nex.Config.UI and Nex.Config.UI.accentColor or nil,
    accentText = Nex.Config.UI and Nex.Config.UI.accentTextColor or nil,
  }

  uiOpen = true
  SetNuiFocus(true, true)
  SendNUIMessage({ action = action, data = data })
end

function CloseNui()
  uiOpen = false
  SetNuiFocus(false, false)
  SendNUIMessage({ action = "nex:close" })
end

function HideNui()
  SetNuiFocus(false, false)
  SendNUIMessage({ action = "nex:hide" })
end

function ShowNui()
  if not uiOpen then return end
  SetNuiFocus(true, true)
  SendNUIMessage({ action = "nex:show" })
end

function IsNuiOpen()
  return uiOpen
end

--
-- Vehicle row -> UI payload mapping
--

-- Rows arrive from the server with { row..., state, location } precomputed
---@param rows table[]
---@return table[]
function MapVehiclesForUi(rows)
  local vehicles = {}

  for _, row in ipairs(rows) do
    local model = Nex.Bridge.Client.GetModelColumn(row)
    local imageUrl, imageKey = GetVehicleImageUrl(model)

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

    local speedClass = nil
    local speedClassLabel = nil
    if GetVehicleClassConfig().enabled and model then
      speedClass = GetVehicleSpeedClass(model)
      if speedClass then
        speedClassLabel = VehicleClassLabel(speedClass)
      end
    end

    local engineMod = nil
    local engineModLabel = nil
    local turbo = nil
    local turboLabel = nil
    local modsCfg = Nex.Config.VehicleMods or {}
    if modsCfg.enabled ~= false then
      local props = Nex.DecodeRowVehicleProps(row)
      if props then
        if modsCfg.showEngine ~= false then
          local level = Nex.ParseVehicleEngineMod(props)
          if level ~= nil then
            engineMod = level
            engineModLabel = Nex.FormatEngineModLabel(level)
          end
        end
        if modsCfg.showTurbo ~= false then
          local hasTurbo = Nex.ParseVehicleTurbo(props)
          if hasTurbo ~= nil then
            turbo = hasTurbo
            turboLabel = hasTurbo and Locale.vehicleTurboInstalled or Locale.vehicleTurboNone
          end
        end
      end
    end

    vehicles[#vehicles + 1] = {
      plate = trimPlate(row.plate),
      name = GetRowDisplayName(row),
      defaultName = GetRowDefaultName(row),
      nickname = row.nickname and row.nickname ~= "" and row.nickname or nil,
      canRename = row.canRename == true,
      model = imageKey or tostring(model),
      fuel = GetRowFuelPercent(row),
      engine = GetRowEnginePercent(row),
      body = GetRowBodyPercent(row),
      state = row.state or "here",
      location = row.location or row.garage_id or "",
      impound = impound,
      financed = (tonumber(row.balance) or 0) > 0,
      financeBlocked = row.financeBlocked == true,
      canTransfer = row.job_vehicle ~= 1 and row.gang_vehicle ~= 1 and row.isOwner == true,
      canRename = row.canRename == true,
      isOwner = row.isOwner == true,
      sharedAccess = row.sharedAccess == true,
      pinned = row.pinned == true,
      canPin = row.canPin == true,
      mileage = tonumber(row.mileage) or 0,
      needsService = row.needsService == true,
      repairCost = tonumber(row.repairCost) or 0,
      canRepair = row.canRepair == true,
      canShare = row.canShare == true,
      canSell = row.canSell == true,
      image = imageUrl,
      speedClass = speedClass,
      speedClassLabel = speedClassLabel,
      engineMod = engineMod,
      engineModLabel = engineModLabel,
      turbo = turbo,
      turboLabel = turboLabel,
    }
  end

  return vehicles
end

local function buildGarageClassUiPayload(garage)
  local cfg = GetVehicleClassConfig()
  if not cfg.enabled or not garage or garage.type ~= "car" then
    return { vehicleClassesEnabled = false, garageVehicleClasses = {}, garageVehicleClassLabels = {} }
  end

  local classes = garage.vehicleClasses or {}
  local labels = {}
  for _, classId in ipairs(classes) do
    labels[#labels + 1] = VehicleClassLabel(classId)
  end

  return {
    vehicleClassesEnabled = true,
    garageVehicleClasses = classes,
    garageVehicleClassLabels = labels,
  }
end

local function buildFeaturesUiPayload()
  local cfg = Nex.Config.Features or {}
  local modsCfg = Nex.Config.VehicleMods or {}
  return {
    pins = cfg.pins and cfg.pins.enabled ~= false,
    repair = cfg.repair and cfg.repair.enabled ~= false,
    share = cfg.sharedAccess and cfg.sharedAccess.enabled ~= false,
    sell = cfg.sellVehicle and cfg.sellVehicle.enabled ~= false,
    track = cfg.trackBlip and cfg.trackBlip.enabled ~= false,
    mileage = cfg.mileage and cfg.mileage.enabled ~= false,
    vehicleMods = modsCfg.enabled ~= false,
    showEngineMod = modsCfg.showEngine ~= false,
    showTurbo = modsCfg.showTurbo ~= false,
  }
end

--
-- Open garage entrypoint (zones, targets, radial menu, other resources)
--

RegisterNetEvent("nex_garages:client:open-garage", function(garageId, vehicleType, forceClassic)
  if uiOpen or IsCinematicGarageOpen() then return end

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

    local payload = {
      garageId = garageId,
      garageLabel = garageId,
      garageType = "impound",
      vehicleType = CurrentGarage.type,
      canGoInside = false,
      isImpoundWhitelisted = result.whitelisted or false,
      vehicles = MapVehiclesForUi(result.vehicles or {}),
      transfers = { betweenGarages = false, betweenPlayers = false, cost = 0 },
      returnCost = 0,
    }
    for key, value in pairs(buildGarageClassUiPayload(garage)) do payload[key] = value end
    OpenNui("nex:openGarage", payload)
    return
  end

  if garage.garageType == "job" and garage.vehiclesType == "spawner" then
    local result = lib.callback.await("nex_garages:server:get-job-spawner-vehicles", false, garageId)
    if not result then return end

    local vehicles = {}
    for _, entry in ipairs(result.vehicles or {}) do
      local imageUrl = GetVehicleImageUrl(entry.model)
      vehicles[#vehicles + 1] = {
        index = entry.index,
        model = entry.model,
        name = entry.nickname or Nex.Bridge.Client.GetVehicleLabel(entry.model),
        plate = entry.plate,
        minJobGrade = entry.minJobGrade or 0,
        locked = entry.locked or false,
        livery = entry.livery,
        extras = entry.extras or {},
        hasSetupMenu = entry.hasSetupMenu or false,
        image = imageUrl,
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

  -- Falls back to the classic panel when nothing is browsable (empty garage,
  -- or only vehicles parked elsewhere / impounded). forceClassic is how the
  -- cinematic's Manage key requests the full panel.
  if Nex.Config.CinematicGarage and Nex.Config.CinematicGarage.enabled and not forceClassic then
    local opened = OpenCinematicGarage(garageId, garage, result.vehicles or {}, {
      locale = getUiLocale(),
      format = getUiFormat(),
      features = buildFeaturesUiPayload(),
      ui = {
        accent = Nex.Config.UI and Nex.Config.UI.accentColor or nil,
        accentText = Nex.Config.UI and Nex.Config.UI.accentTextColor or nil,
      },
    })
    if opened then return end
  end

  local canGoInside = false
  if garage.garageType == "personal" and Nex.Config.PublicGarages.interiors then canGoInside = true end
  if garage.garageType == "private" and Nex.Config.PrivateGarages.interiors then canGoInside = true end
  if garage.garageType == "job" and Nex.Config.JobGarages.interiors then canGoInside = true end
  if garage.garageType == "gang" and Nex.Config.GangGarages.interiors then canGoInside = true end
  if CurrentGarage.type ~= "car" then canGoInside = false end

  local payload = {
    garageId = garageId,
    garageLabel = garageId,
    garageType = garage.garageType,
    vehicleType = CurrentGarage.type,
    canGoInside = canGoInside,
    isImpoundWhitelisted = false,
    vehicles = MapVehiclesForUi(result.vehicles or {}),
    capacity = result.capacity or { max = 0, used = 0, storeFee = 0 },
    features = buildFeaturesUiPayload(),
    transfers = {
      betweenGarages = Nex.Config.Transfers.betweenGarages and (garage.garageType == "personal" or garage.garageType == "private"),
      betweenPlayers = Nex.Config.Transfers.betweenPlayers and (garage.garageType == "personal" or garage.garageType == "private"),
      cost = Nex.Config.Transfers.garageCost or 0
    },
    returnCost = Nex.Config.Retrieval.returnCost or 0
  }
  for key, value in pairs(buildGarageClassUiPayload(garage)) do payload[key] = value end
  OpenNui("nex:openGarage", payload)
end)

--
-- Incoming vehicle sell offer (buyer side): pop the confirmation UI
--

local sellOfferActive = false

RegisterNetEvent("nex_garages:client:sell-offer", function(data)
  -- Never steal NUI focus while the cinematic browser owns the screen —
  -- auto-decline so the seller isn't left waiting for the timeout
  if IsCinematicGarageOpen() then
    lib.callback.await("nex_garages:server:sell-offer-respond", false, false)
    return
  end

  sellOfferActive = true
  OpenNui("nex:openSellOffer", data)
end)

RegisterNetEvent("nex_garages:client:sell-offer-ended", function()
  if not sellOfferActive then return end
  sellOfferActive = false
  CloseNui()
end)

RegisterNUICallback("nex:sellOfferRespond", function(body, cb)
  sellOfferActive = false
  local resp = lib.callback.await(
    "nex_garages:server:sell-offer-respond",
    false,
    body.accept == true,
    body.paymentMethod
  )
  cb(resp or { ok = false })
end)

--
-- Audit log UI (/garagelog)
--

RegisterNetEvent("nex_garages:client:open-audit-log", function(payload)
  if uiOpen or IsCinematicGarageOpen() then return end
  if type(payload) ~= "table" then return end
  OpenNui("nex:openAuditLog", payload)
end)

RegisterNUICallback("nex:auditLog:refresh", function(body, cb)
  local plate = body and body.plate or nil
  local action = body and body.action or nil
  local resp = lib.callback.await("nex_garages:server:get-audit-log", false, plate, action)
  cb(resp or { ok = false })
end)

--
-- NUI callbacks (delegate to functions defined in the other client files)
--

RegisterNUICallback("nex:close", function(_, cb)
  uiOpen = false
  sellOfferActive = false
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

RegisterNUICallback("nex:customGarage:create", function(body, cb)
  CustomGarageSave(body, false, cb)
end)

RegisterNUICallback("nex:customGarage:update", function(body, cb)
  CustomGarageSave(body, true, cb)
end)

RegisterNUICallback("nex:customGarage:delete", function(body, cb)
  CustomGarageDelete(body, cb)
end)

RegisterNUICallback("nex:customGarage:teleport", function(body, cb)
  local ok = TeleportToGarageLocation(body and body.coords, body and body.name)
  cb({ ok = ok })
end)

RegisterNUICallback("nex:customGarage:getCoords", function(body, cb)
  body = body or {}

  if body.kind == "spawn" then
    CreateThread(function()
      HideNui()
      local result = PlaceCustomGarageSpawn(body.vehicleType or "car", body.existingSpawn)
      ShowNui()
      if result == false then
        cb(nil)
      else
        cb(result)
      end
    end)
    return
  end

  local coords = GetEntityCoords(cache.ped)
  cb({
    x = round(coords.x, 2),
    y = round(coords.y, 2),
    z = round(coords.z, 2)
  })
end)

RegisterNUICallback("nex:pinVehicle", function(body, cb)
  local resp = lib.callback.await("nex_garages:server:pin-vehicle", false, body.plate, body.pinned)
  cb(resp or { ok = false })
end)

RegisterNUICallback("nex:repairVehicle", function(body, cb)
  local resp = lib.callback.await("nex_garages:server:repair-vehicle", false, body.plate)
  cb(resp or { ok = false })
end)

RegisterNUICallback("nex:getShareOptions", function(body, cb)
  local options = lib.callback.await("nex_garages:server:get-share-options", false, body.plate)
  cb(options or { players = {}, shared = {} })
end)

RegisterNUICallback("nex:updateVehicleShare", function(body, cb)
  local resp = lib.callback.await(
    "nex_garages:server:update-vehicle-share",
    false,
    body.plate,
    body.identifier,
    body.add == true
  )
  cb(resp or { ok = false })
end)

RegisterNUICallback("nex:sellVehicle", function(body, cb)
  local resp = lib.callback.await("nex_garages:server:sell-vehicle", false, body.plate, body.targetId, body.price)
  cb(resp or { ok = false })
end)

RegisterNUICallback("nex:customGarage:export", function(_, cb)
  local resp = lib.callback.await("nex_garages:server:custom-garage-export", false)
  cb(resp or { ok = false })
end)

RegisterNUICallback("nex:customGarage:import", function(body, cb)
  local resp = lib.callback.await("nex_garages:server:custom-garage-import", false, body)
  cb(resp or { ok = false })
end)

RegisterNUICallback("nex:renameVehicle", function(body, cb)
  local nickname = tostring(body.nickname or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if not Nex.Bridge.Client.RejectFilteredText(nickname ~= "" and nickname or nil, cb) then
    return
  end

  local resp = lib.callback.await("nex_garages:server:rename-vehicle", false, body.plate, body.nickname)
  if Nex.Bridge.Client.FinishNuiIfFiltered(resp, cb) then return end
  cb(resp or { ok = false })
end)

RegisterNUICallback("nex:plateConfirm", function(body, cb)
  local newPlate = trimPlate(tostring(body.newPlate or "")):upper()
  if not Nex.Bridge.Client.RejectFilteredText(newPlate ~= "" and newPlate or nil, cb) then
    return
  end

  local resp = lib.callback.await("nex_garages:server:change-plate", false, body.plate, body.newPlate)
  if Nex.Bridge.Client.FinishNuiIfFiltered(resp, cb) then return end
  if resp and resp.ok then
    -- Update the physical vehicle too, if it's still nearby
    local vehicle = GetClosestVehicleToPed(10.0)
    if vehicle and trimPlate(GetVehicleNumberPlateText(vehicle)) == trimPlate(body.plate) then
      SetVehicleNumberPlateText(vehicle, body.newPlate)
    end

    Nex.Bridge.Client.Notify(localeFormat(Locale.vehiclePlateUpdateSuccess, body.newPlate), "success")
    CloseNui()
  elseif resp and resp.notice then
    Nex.Bridge.Client.Notify(resp.notice, "error")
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
