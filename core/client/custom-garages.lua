--
-- NEX.dev Garages — in-game garage creator: admin UI flows.
--

local placementVehicle = nil
local placementActive = false

local RAYCAST_MAX          = 60.0  -- metres along the camera forward vector
local FAST_ROTATE_PER_TICK = 1.5   -- degrees while Q/E held
local FINE_ROTATE_STEP     = 5.0   -- degrees per LEFT / RIGHT tap
local HEIGHT_NUDGE         = 0.02  -- metres per UP / DOWN tick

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
    SetEntityAsMissionEntity(placementVehicle, true, true)
    DeleteVehicle(placementVehicle)
  end

  placementVehicle = nil
end

-- Casts a ray from the gameplay camera along its forward vector. Flag 1 hits
-- the world map only, so the ghost vehicle can't intercept its own placement
-- raycast. Falls back to the ground projection at maxDist when the ray misses
-- the map entirely (e.g. aiming at the sky).
local function raycastFromCamera(maxDist)
  local cam = GetGameplayCamCoord()
  local rot = GetGameplayCamRot(2)

  local rotZ = math.rad(rot.z)
  local rotX = math.rad(rot.x)
  local cosX = math.cos(rotX)

  local dx = -math.sin(rotZ) * cosX
  local dy =  math.cos(rotZ) * cosX
  local dz =  math.sin(rotX)

  local endX = cam.x + dx * maxDist
  local endY = cam.y + dy * maxDist
  local endZ = cam.z + dz * maxDist

  local handle = StartShapeTestRay(cam.x, cam.y, cam.z, endX, endY, endZ, 1, 0, 0)
  local _, hit, hitCoords = GetShapeTestResult(handle)

  if hit == 1 then
    return hitCoords, rot.z, true
  end

  local _, gz = GetGroundZFor_3dCoord(endX, endY, endZ + 5.0, false)
  return vector3(endX, endY, gz ~= 0.0 and gz or endZ), rot.z, false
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

  -- Seed the position from the camera raycast so the hologram appears where the
  -- admin is looking. Keep an existing spawn's heading as the starting angle
  -- when editing, otherwise face the front of the car toward the camera.
  local seedPos, seedYaw = raycastFromCamera(RAYCAST_MAX)
  local heading
  if existingSpawn and existingSpawn.h then
    heading = existingSpawn.h % 360
  else
    heading = (seedYaw + 180.0) % 360
  end

  placementVehicle = CreateVehicle(hash, seedPos.x, seedPos.y, seedPos.z, heading, false, false)
  SetModelAsNoLongerNeeded(hash)

  if not placementVehicle or placementVehicle == 0 or not DoesEntityExist(placementVehicle) then
    cleanupSpawnPlacement()
    return nil
  end

  -- Holographic ghost: no collision, frozen, semi-transparent. The player is
  -- never put inside it - they stay on foot and aim the camera to position it.
  SetEntityAsMissionEntity(placementVehicle, true, true)
  SetEntityCollision(placementVehicle, false, false)
  SetEntityInvincible(placementVehicle, true)
  FreezeEntityPosition(placementVehicle, true)
  SetEntityAlpha(placementVehicle, 130, false)
  SetVehicleDoorsLocked(placementVehicle, 2)
  SetVehicleDoorsLockedForAllPlayers(placementVehicle, true)
  SetVehicleEngineOn(placementVehicle, false, true, true)
  SetVehicleUndriveable(placementVehicle, true)
  SetVehicleDirtLevel(placementVehicle, 0.0)
  SetVehicleNumberPlateText(placementVehicle, "NEX DEV")

  lib.showTextUI(Locale.spawnPlacementHint or "[ENTER] Confirm  |  [Q E] Rotate  |  [← →] Fine  |  [↑ ↓] Height  |  [BACKSPACE] Cancel", {
    position = "left-center"
  })

  local heightOffset = 0.0
  local result = nil

  while placementActive do
    Wait(0)

    if not DoesEntityExist(placementVehicle) then
      result = nil
      break
    end

    -- Anchor the ghost to wherever the camera is pointing every tick.
    local pos = raycastFromCamera(RAYCAST_MAX)
    SetEntityCoords(placementVehicle, pos.x, pos.y, pos.z + heightOffset, false, false, false, false)
    SetEntityHeading(placementVehicle, heading)

    if IsControlPressed(0, 44) then heading = (heading - FAST_ROTATE_PER_TICK) % 360 end
    if IsControlPressed(0, 38) then heading = (heading + FAST_ROTATE_PER_TICK) % 360 end
    if IsControlJustReleased(0, 174) then heading = (heading - FINE_ROTATE_STEP) % 360 end
    if IsControlJustReleased(0, 175) then heading = (heading + FINE_ROTATE_STEP) % 360 end
    if IsControlPressed(0, 172) then heightOffset = heightOffset + HEIGHT_NUDGE end
    if IsControlPressed(0, 173) then heightOffset = heightOffset - HEIGHT_NUDGE end

    if IsControlJustReleased(0, 191) or IsControlJustReleased(0, 18) then
      local coords = GetEntityCoords(placementVehicle)
      result = {
        x = round(coords.x, 2),
        y = round(coords.y, 2),
        z = round(coords.z, 2),
        h = round(heading, 1)
      }
      break
    elseif IsControlJustReleased(0, 177) or IsControlJustReleased(0, 73) then
      result = false
      break
    end

    -- Suppress attack / aim so lining up the shot never fires or swings.
    DisableControlAction(0, 24, true)   -- LMB (attack)
    DisableControlAction(0, 25, true)   -- RMB (aim)
    DisableControlAction(0, 257, true)  -- attack2
    DisableControlAction(0, 263, true)  -- melee attack
  end

  cleanupSpawnPlacement()
  return result
end

AddEventHandler("onResourceStop", function(resourceName)
  if GetCurrentResourceName() ~= resourceName then return end
  cleanupSpawnPlacement()
end)

RegisterNetEvent("nexdev_garages:client:custom-show", function(garages, jobs, gangs, vehicleClasses)
  OpenNui("nexdev_garages:nui:open-custom-garages", {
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

  local resp = lib.callback.await("nexdev_garages:server:custom-save", false, {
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
  local resp = lib.callback.await("nexdev_garages:server:custom-delete", false, body)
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
        action = "nexdev_garages:nui:toast",
        data = { text = localeFormat(Locale.teleportToGarageSuccess, label) }
      })
    end
  end)

  return true
end
