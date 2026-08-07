--
-- NEX.dev Garages — garage core: storing, taking out, tracking, job spawner.
--

local storingVehicle = false

local function awaitScreenFadeOut(duration)
  DoScreenFadeOut(duration)
  local deadline = GetGameTimer() + duration + 2500
  while not IsScreenFadedOut() and GetGameTimer() < deadline do
    Wait(10)
  end
end

local function screenFadeIn(duration)
  DoScreenFadeIn(duration)
end

---@param ped integer
---@param vehicle integer
---@param flags integer TaskLeaveVehicle flags (0 = walk out, 4160 = instant)
local function taskLeaveVehicle(ped, vehicle, flags)
  if not ped or ped == 0 or not DoesEntityExist(vehicle) then return end
  if GetPedInVehicleSeat(vehicle, -1) ~= ped and not IsPedInVehicle(ped, vehicle, false) then return end
  TaskLeaveVehicle(ped, vehicle, flags)
end

---@param vehicle integer
---@param animated? boolean
---@param timeoutMs? number
local function ejectVehicleOccupants(vehicle, animated, timeoutMs)
  local leaveFlags = animated and 0 or 4160

  for seat = -1, GetVehicleMaxNumberOfPassengers(vehicle) - 1 do
    local occupant = GetPedInVehicleSeat(vehicle, seat)
    if occupant and occupant ~= 0 then
      taskLeaveVehicle(occupant, vehicle, leaveFlags)
    end
  end

  if not animated then return end

  timeoutMs = tonumber(timeoutMs) or 4500
  local deadline = GetGameTimer() + timeoutMs
  while GetGameTimer() < deadline do
    if not DoesEntityExist(vehicle) then return end

    local occupied = false
    for seat = -1, GetVehicleMaxNumberOfPassengers(vehicle) - 1 do
      local occupant = GetPedInVehicleSeat(vehicle, seat)
      if occupant and occupant ~= 0 then
        occupied = true
        break
      end
    end

    -- Wait until everyone is out and the local player's door-close anim finishes
    if not occupied
      and not IsPedInVehicle(cache.ped, vehicle, true)
      and not GetIsTaskActive(cache.ped, 2)
    then
      return
    end

    Wait(50)
  end
end

---@return table
local function getStoreAnimationConfig()
  return Nex.Config.StoreAnimation or Nex.Config.Spawning.storeAnimation or {}
end

---@param vehicle integer
---@return boolean continue
local function runStorePresentation(vehicle)
  local anim = getStoreAnimationConfig()
  if anim.enabled == false then return true end

  Nex.Bridge.Client.HideTextUI()

  local progressMs = 0
  if anim.showProgress ~= false then
    progressMs = tonumber(anim.progressDuration) or 0
  end
  if progressMs > 0 then
    if not DoesEntityExist(vehicle) then return false end

    local ok = lib.progressCircle({
      duration = progressMs,
      label = Locale.vehicleStoring or "Parking vehicle...",
      position = "bottom",
      useWhileDead = false,
      canCancel = true,
      disable = { move = true, car = true, combat = true },
    })
    if not ok then return false end
  end

  if not DoesEntityExist(vehicle) then return false end

  if anim.useFade == true then
    awaitScreenFadeOut(tonumber(anim.fadeDuration) or 500)
  end

  return true
end

--
-- Store vehicle
--

RegisterNetEvent("nexdev_garages:client:menu-store-request", function(garageId, _, _)
  if storingVehicle then return end

  if Nex.Bridge.Client.IsPlayerDead() then
    return Nex.Bridge.Client.Notify(Locale.playerIsDead, "error")
  end

  local vehicle = cache.vehicle
  if not vehicle or vehicle == 0 then
    return Nex.Bridge.Client.Notify(Locale.notInsideVehicleError, "error")
  end

  if GetPedInVehicleSeat(vehicle, -1) ~= cache.ped then
    return Nex.Bridge.Client.Notify(Locale.actionNotAllowedError, "error")
  end

  local garages = getAvailableGarageLocations()
  local garage = garages[garageId]
  if not garage then return end

  -- Vehicle class must match the garage type (car/air/sea); the server checks
  -- this again in validateStore
  if not GarageAllowsVehicleType(garage, GetGarageTypeOfVehicle(vehicle)) then
    local garageType = GarageVehicleType(garage)
    return Nex.Bridge.Client.Notify(localeFormat(Locale.insertVehicleTypeError, Locale[garageType] or garageType), "error")
  end

  if GarageUsesVehicleClasses(garage) then
    local classId = GetVehicleSpeedClass(vehicle, true)
    if not GarageAllowsVehicleClass(garage, classId) then
      return Nex.Bridge.Client.Notify(
        localeFormat(Locale.vehicleClassNotAllowedError, VehicleClassLabel(classId)),
        "error"
      )
    end
  end

  local plate = Nex.Bridge.Client.GetPlate(vehicle)
  if not plate then
    return Nex.Bridge.Client.Notify(Locale.vehicleNotOwnedError, "error")
  end

  local model = GetEntityArchetypeName(vehicle) or GetEntityModel(vehicle)

  -- Server decides whether this vehicle may be stored here (ownership, job/gang, type)
  local check = lib.callback.await("nexdev_garages:server:vehicle-can-store", false, plate, garageId, model)
  if not check or not check.ok then
    return Nex.Bridge.Client.Notify(check and check.notice or Locale.vehicleStoreError, "error")
  end

  if check.storeFee and check.storeFee > 0 then
    local confirmed = lib.alertDialog({
      header = Locale.garageStoreFeeTitle or "Parking fee",
      content = localeFormat(Locale.garageStoreFeeConfirm, check.storeFee),
      centered = true,
      cancel = true,
    })
    if confirmed ~= "confirm" then return end
  end

  local row = check.row
  local origin = check.origin or "personal"
  local stats = GetVehicleStatsForSave(vehicle)

  -- Optional server-owner customisation hook (config/hooks-client.lua): may veto the insert
  local allowed = true
  TriggerEvent(
    "nexdev_garages:client:insert-vehicle-verification",
    vehicle, plate, garageId, row, stats.props, stats.fuel, stats.body, stats.engine, stats.damage,
    function(result) allowed = result end
  )
  if not allowed then
    return Nex.Bridge.Client.Notify(Locale.vehicleStoreError, "error")
  end

  storingVehicle = true

  CreateThread(function()
    local anim = getStoreAnimationConfig()
    local fadeMs = tonumber(anim.fadeDuration) or 500
    local useAnimation = anim.enabled ~= false
    local useFade = anim.useFade == true
    local useExitAnimation = (useAnimation and not useFade)
      or (not useAnimation and anim.exitAnimationWhenDisabled ~= false)

    TriggerEvent("nexdev_garages:client:InsertVehicle:config", vehicle, row, origin)

    if useAnimation and not runStorePresentation(vehicle) then
      storingVehicle = false
      return
    end

    if not DoesEntityExist(vehicle) then
      if useAnimation and useFade then screenFadeIn(fadeMs) end
      storingVehicle = false
      return Nex.Bridge.Client.Notify(Locale.vehicleStoreError, "error")
    end

    local success = lib.callback.await("nexdev_garages:server:vehicle-store", false, plate, garageId, {
      props = stats.props,
      fuel = stats.fuel,
      engine = stats.engine,
      body = stats.body,
      damage = stats.damage,
      mileage = stats.mileage,
    })

    if not success then
      if useAnimation and useFade then screenFadeIn(fadeMs) end
      storingVehicle = false
      return Nex.Bridge.Client.Notify(Locale.vehicleStoreError, "error")
    end

    if Nex.Mileage and Nex.Mileage.Stop then
      Nex.Mileage.Stop()
    end

    if useExitAnimation then
      ejectVehicleOccupants(vehicle, true, anim.exitDuration)
    else
      ejectVehicleOccupants(vehicle, false)
      Wait(useAnimation and 100 or 250)
    end

    Nex.Bridge.Client.VehicleRemoveKeys(plate, vehicle, origin)
    DeleteVehicleEntity(vehicle)

    if useAnimation and useFade then
      Wait(150)
      screenFadeIn(fadeMs)
    end

    storingVehicle = false
    Nex.Bridge.Client.Notify(Locale.vehicleParkedSuccess, "success")
  end)
end)

--
-- Take out vehicle (from the UI)
--

---@param plate string
---@param cb function NUI response callback
function TakeOutVehicleFromUi(plate, cb)
  if not CurrentGarage then return cb({ ok = false }) end

  local garageId = CurrentGarage.id
  local resp = lib.callback.await("nexdev_garages:server:vehicle-takeout", false, plate, garageId)

  if not resp or not resp.ok then
    return cb({ ok = false, notice = resp and resp.notice or nil })
  end

  cb({ ok = true })
  CloseNui()

  local anim = Nex.Config.Features and Nex.Config.Features.takeoutAnimation or {}
  local fadeMs = tonumber(anim.fadeDuration) or 500
  local useAnim = anim.enabled ~= false
  local useFade = anim.useFade == true

  if useAnim and useFade then
    awaitScreenFadeOut(fadeMs)
  end

  local spawned = SpawnOwnedVehicle(resp.row, CurrentGarage.spawn, resp.origin or "personal")
  if not spawned then
    if useAnim and useFade then screenFadeIn(fadeMs) end
    TriggerServerEvent("nexdev_garages:server:vehicle-takeout-failed", plate, garageId)
    return Nex.Bridge.Client.Notify(Locale.vehicleStoreError, "error")
  end

  TriggerServerEvent("nexdev_garages:server:vehicle-takeout-done", plate)

  if useAnim and useFade then
    Wait(150)
    screenFadeIn(fadeMs)
  end

  TriggerEvent("nexdev_garages:client:TakeOutVehicle:config", spawned, resp.row, resp.origin or "personal")
end

--
-- Track a left-out vehicle
--

local activeTrackBlip
local trackToken = 0 -- bumping this cancels any running live-track loop

local function clearTrackBlip()
  trackToken = trackToken + 1
  if activeTrackBlip and DoesBlipExist(activeTrackBlip) then
    RemoveBlip(activeTrackBlip)
  end
  activeTrackBlip = nil
end

-- Waypoint + blip only — reused by the cinematic actions drawer, which must
-- not close the UI afterwards
---@param plate string
---@return boolean tracked
function TrackVehicleBlip(plate)
  local coords = lib.callback.await("nexdev_garages:server:vehicle-coords", false, plate)
  if not coords then
    Nex.Bridge.Client.Notify(Locale.vehicleNotInGarage, "error")
    return false
  end

  local cfg = Nex.Config.Features and Nex.Config.Features.trackBlip
  local blipEnabled = cfg and cfg.enabled ~= false
  local live = blipEnabled and cfg.live == true

  -- Live mode draws its own GPS route on the moving blip instead
  if not live then
    SetNewWaypoint(coords.x, coords.y)
  end

  if blipEnabled then
    clearTrackBlip()
    local token = trackToken

    activeTrackBlip = AddBlipForCoord(coords.x + 0.0, coords.y + 0.0, coords.z + 0.0)
    SetBlipSprite(activeTrackBlip, cfg.sprite or 225)
    SetBlipColour(activeTrackBlip, cfg.color or 3)
    SetBlipAsShortRange(activeTrackBlip, false)
    BeginTextCommandSetBlipName("STRING")
    AddTextComponentSubstringPlayerName(plate)
    EndTextCommandSetBlipName(activeTrackBlip)

    if live then
      if cfg.liveRoute ~= false then
        SetBlipRoute(activeTrackBlip, true)
        SetBlipRouteColour(activeTrackBlip, cfg.color or 3)
      end

      local interval = math.max(1, tonumber(cfg.liveUpdateSeconds) or 3) * 1000
      local endsAt = GetGameTimer() + (tonumber(cfg.durationSeconds) or 120) * 1000

      CreateThread(function()
        while token == trackToken and GetGameTimer() < endsAt do
          Wait(interval)
          if token ~= trackToken then return end

          -- Same ownership-validated lookup as the initial fix; the server
          -- resolves the entity no matter who is driving or how far away
          local c = lib.callback.await("nexdev_garages:server:vehicle-coords", false, plate)
          if token ~= trackToken then return end

          if not c then
            -- Stored, impounded or despawned mid-track
            clearTrackBlip()
            Nex.Bridge.Client.Notify(Locale.vehicleTrackLost or "The tracker lost the vehicle", "error")
            return
          end

          if activeTrackBlip and DoesBlipExist(activeTrackBlip) then
            SetBlipCoords(activeTrackBlip, c.x + 0.0, c.y + 0.0, c.z + 0.0)
          end
        end

        if token == trackToken then clearTrackBlip() end
      end)
    else
      SetTimeout((tonumber(cfg.durationSeconds) or 120) * 1000, function()
        if token == trackToken then clearTrackBlip() end
      end)
    end

    Nex.Bridge.Client.Notify(Locale.vehicleTrackBlipSet or "Vehicle marked on your map", "success")
  end

  return true
end

---@param plate string
function TrackVehicle(plate)
  if TrackVehicleBlip(plate) then
    CloseNui()
  end
end

RegisterNetEvent("nexdev_garages:client:vehicle-track", function(plate)
  TrackVehicle(plate)
end)

--
-- Job garage spawner
--

---@param index number config vehicle index
---@param livery? number
---@param extras? number[]
---@param cb function
function SpawnJobVehicleFromUi(index, livery, extras, cb)
  if not CurrentGarage then return cb({ ok = false }) end

  local entry = lib.callback.await("nexdev_garages:server:spawner-entry", false, CurrentGarage.id, index)
  if not entry then
    return cb({ ok = false, notice = Locale.actionNotAllowedError })
  end

  cb({ ok = true })
  CloseNui()

  local vehicle = SpawnJobVehicle(entry, CurrentGarage.spawn, livery, extras)
  if not vehicle then
    return Nex.Bridge.Client.Notify(Locale.vehicleStoreError, "error")
  end

  TriggerEvent("nexdev_garages:client:TakeOutVehicle:config", vehicle, entry, "job")
end
