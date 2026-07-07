--
-- NEX Garages — in-game garage creator: admin UI flows.
--

local placementVehicle = nil
local placementActive = false

local function previewModelForType(vehicleType)
  local cfg = Nex.Config.CustomGarages.placementVehicles or {}
  if vehicleType == "air" then return cfg.air or "frogger" end
  if vehicleType == "sea" then return cfg.sea or "seashark" end
  return cfg.car or "sultan"
end

local function cleanupSpawnPlacement()
  placementActive = false
  lib.hideTextUI()

  if placementVehicle and DoesEntityExist(placementVehicle) then
    if cache.vehicle == placementVehicle then
      TaskLeaveVehicle(cache.ped, placementVehicle, 16)
      Wait(500)
    end
    SetEntityAsMissionEntity(placementVehicle, true, true)
    DeleteVehicle(placementVehicle)
  end

  placementVehicle = nil
end

---@param vehicleType string
---@param existingSpawn? table
---@return table|false|nil coords on success, false on cancel, nil on failure
function PlaceCustomGarageSpawn(vehicleType, existingSpawn)
  if placementActive then return nil end

  placementActive = true

  local modelName = previewModelForType(vehicleType)
  local hash = joaat(modelName)
  RequestModel(hash)

  local loadTimeout = GetGameTimer() + 10000
  while not HasModelLoaded(hash) and GetGameTimer() < loadTimeout do
    Wait(10)
  end

  if not HasModelLoaded(hash) then
    cleanupSpawnPlacement()
    Nex.Bridge.Client.Notify(Locale.spawnPlacementFailed or "Could not load preview vehicle", "error")
    return nil
  end

  local x, y, z, heading
  if existingSpawn and existingSpawn.x then
    x, y, z, heading = existingSpawn.x, existingSpawn.y, existingSpawn.z, existingSpawn.h or 0.0
  else
    local pedCoords = GetEntityCoords(cache.ped)
    heading = GetEntityHeading(cache.ped)
    local rad = math.rad(heading)
    x = pedCoords.x - math.sin(rad) * 5.0
    y = pedCoords.y + math.cos(rad) * 5.0
    z = pedCoords.z
  end

  placementVehicle = CreateVehicle(hash, x, y, z, heading, false, false)
  SetModelAsNoLongerNeeded(hash)

  if not placementVehicle or placementVehicle == 0 or not DoesEntityExist(placementVehicle) then
    cleanupSpawnPlacement()
    return nil
  end

  SetEntityAsMissionEntity(placementVehicle, true, true)
  SetVehicleOnGroundProperly(placementVehicle)
  SetEntityAlpha(placementVehicle, 220, false)
  SetVehicleEngineOn(placementVehicle, true, true, false)
  SetVehicleUndriveable(placementVehicle, false)
  SetVehicleNumberPlateText(placementVehicle, "NEX DEV")
  TaskWarpPedIntoVehicle(cache.ped, placementVehicle, -1)

  lib.showTextUI(Locale.spawnPlacementHint or "[E] Confirm  |  [← →] Rotate  |  [BACKSPACE] Cancel", {
    position = "left-center"
  })

  local result = nil

  while placementActive do
    Wait(0)

    if not DoesEntityExist(placementVehicle) then
      result = nil
      break
    end

    if IsControlPressed(0, 174) then
      SetEntityHeading(placementVehicle, GetEntityHeading(placementVehicle) + 0.8)
    elseif IsControlPressed(0, 175) then
      SetEntityHeading(placementVehicle, GetEntityHeading(placementVehicle) - 0.8)
    end

    if IsControlJustPressed(0, 38) then
      local coords = GetEntityCoords(placementVehicle)
      result = {
        x = round(coords.x, 2),
        y = round(coords.y, 2),
        z = round(coords.z, 2),
        h = round(GetEntityHeading(placementVehicle), 1)
      }
      break
    elseif IsControlJustPressed(0, 177) or IsControlJustPressed(0, 322) then
      result = false
      break
    end
  end

  cleanupSpawnPlacement()
  return result
end

AddEventHandler("onResourceStop", function(resourceName)
  if GetCurrentResourceName() ~= resourceName then return end
  cleanupSpawnPlacement()
end)

RegisterNetEvent("nex_garages:client:open-custom-garages", function(garages, jobs, gangs, vehicleClasses)
  OpenNui("nex:openCustomGarages", {
    garages = garages or {},
    jobs = jobs or {},
    gangs = gangs or {},
    vehicleClasses = vehicleClasses or { enabled = false, tiers = {} },
  })
end)

---@param body table
---@param isUpdate boolean
---@param cb function
function CustomGarageSave(body, isUpdate, cb)
  local name = tostring(body.name or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if not Nex.Bridge.Client.RejectFilteredText(name ~= "" and name or nil, cb) then
    return
  end

  local coords = body.coords
  if coords == "current" or not coords then
    local pedCoords = GetEntityCoords(cache.ped)
    coords = {
      x = round(pedCoords.x, 2),
      y = round(pedCoords.y, 2),
      z = round(pedCoords.z, 2)
    }
  end

  local spawn = body.spawn
  if spawn == "current" or not spawn then
    local pedCoords = GetEntityCoords(cache.ped)
    spawn = {
      x = round(pedCoords.x, 2),
      y = round(pedCoords.y, 2),
      z = round(pedCoords.z, 2),
      h = round(GetEntityHeading(cache.ped), 1)
    }
  end

  local resp = lib.callback.await("nex_garages:server:custom-garage-save", false, {
    id = isUpdate and body.id or nil,
    configName = body.configName,
    name = body.name,
    garageType = body.garageType or "personal",
    type = body.type or "car",
    distance = tonumber(body.distance) or 15,
    coords = coords,
    spawn = spawn,
    restrictions = body.restrictions or {},
    vehicleClasses = body.vehicleClasses or {},
    showBlip = body.showBlip ~= false,
    hideMarkers = body.hideMarkers ~= false
  })

  if Nex.Bridge.Client.FinishNuiIfFiltered(resp, cb) then return end

  cb(resp or { ok = false })
end

---@param body table
---@param cb function
function CustomGarageDelete(body, cb)
  local resp = lib.callback.await("nex_garages:server:custom-garage-delete", false, body)
  cb(resp or { ok = false })
end

---@param coords table
---@param label? string
---@return boolean
function TeleportToGarageLocation(coords, label)
  if not coords or not coords.x or not coords.y or not coords.z then
    return false
  end

  CreateThread(function()
    HideNui()

    DoScreenFadeOut(400)
    while not IsScreenFadedOut() do Wait(10) end

    local ped = cache.ped
    local entity = ped
    if cache.vehicle and cache.vehicle ~= 0 then
      entity = cache.vehicle
    end

    local x, y, z = coords.x + 0.0, coords.y + 0.0, coords.z + 0.0
    RequestCollisionAtCoord(x, y, z)

    SetEntityCoords(entity, x, y, z, false, false, false, false)

    local timeout = GetGameTimer() + 3000
    while not HasCollisionLoadedAroundEntity(ped) and GetGameTimer() < timeout do
      RequestCollisionAtCoord(x, y, z)
      Wait(10)
    end

    SetEntityCoords(entity, x, y, z, false, false, false, false)

    if entity ~= ped then
      SetPedIntoVehicle(ped, entity, -1)
    end

    Wait(300)
    DoScreenFadeIn(400)
    ShowNui()

    if label and label ~= "" then
      SendNUIMessage({
        action = "nex:toast",
        data = { text = localeFormat(Locale.teleportToGarageSuccess, label) }
      })
    end
  end)

  return true
end
