--
-- NEX Garages — garage core: storing, taking out, tracking, job spawner.
--

--
-- Store vehicle
--

RegisterNetEvent("nex_garages:client:store-vehicle", function(garageId, _, _)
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

  -- Vehicle class must match the garage type (car/air/sea)
  local vehicleGarageType = GetGarageTypeOfVehicle(vehicle)
  if garage.type and vehicleGarageType ~= garage.type then
    return Nex.Bridge.Client.Notify(localeFormat(Locale.insertVehicleTypeError, Locale[garage.type] or garage.type), "error")
  end

  local plate = Nex.Bridge.Client.GetPlate(vehicle)
  if not plate then
    return Nex.Bridge.Client.Notify(Locale.vehicleNotOwnedError, "error")
  end

  local model = GetEntityArchetypeName(vehicle) or GetEntityModel(vehicle)

  -- Server decides whether this vehicle may be stored here (ownership, job/gang, type)
  local check = lib.callback.await("nex_garages:server:can-store-vehicle", false, plate, garageId, model)
  if not check or not check.ok then
    return Nex.Bridge.Client.Notify(check and check.notice or Locale.vehicleStoreError, "error")
  end

  local row = check.row
  local origin = check.origin or "personal"
  local stats = GetVehicleStatsForSave(vehicle)

  -- Optional server-owner customisation hook (config/hooks-client.lua): may veto the insert
  local allowed = true
  TriggerEvent(
    "nex_garages:client:insert-vehicle-verification",
    vehicle, plate, garageId, row, stats.props, stats.fuel, stats.body, stats.engine, stats.damage,
    function(result) allowed = result end
  )
  if not allowed then
    return Nex.Bridge.Client.Notify(Locale.vehicleStoreError, "error")
  end

  TriggerEvent("nex_garages:client:InsertVehicle:config", vehicle, row, origin)

  local success = lib.callback.await("nex_garages:server:store-vehicle", false, plate, garageId, {
    props = stats.props,
    fuel = stats.fuel,
    engine = stats.engine,
    body = stats.body,
    damage = stats.damage
  })

  if not success then
    return Nex.Bridge.Client.Notify(Locale.vehicleStoreError, "error")
  end

  -- Everyone out before the entity disappears
  for seat = -1, GetVehicleMaxNumberOfPassengers(vehicle) - 1 do
    local occupant = GetPedInVehicleSeat(vehicle, seat)
    if occupant and occupant ~= 0 then
      TaskLeaveVehicle(occupant, vehicle, 4160) -- warp out instantly
    end
  end
  Wait(250)

  Nex.Bridge.Client.VehicleRemoveKeys(plate, vehicle, origin)
  DeleteVehicleEntity(vehicle)
  Nex.Bridge.Client.Notify(Locale.vehicleParkedSuccess, "success")
end)

--
-- Take out vehicle (from the UI)
--

---@param plate string
---@param cb function NUI response callback
function TakeOutVehicleFromUi(plate, cb)
  if not CurrentGarage then return cb({ ok = false }) end

  local garageId = CurrentGarage.id
  local resp = lib.callback.await("nex_garages:server:takeout-vehicle", false, plate, garageId)

  if not resp or not resp.ok then
    return cb({ ok = false, notice = resp and resp.notice or nil })
  end

  cb({ ok = true })
  CloseNui()

  local spawned = SpawnOwnedVehicle(resp.row, CurrentGarage.spawn, resp.origin or "personal")
  if not spawned then
    -- Roll the takeout back so the vehicle isn't stranded "out" in the DB
    TriggerServerEvent("nex_garages:server:takeout-failed", plate, garageId, resp.charged or 0)
    return Nex.Bridge.Client.Notify(Locale.vehicleStoreError, "error")
  end

  TriggerEvent("nex_garages:client:TakeOutVehicle:config", spawned, resp.row, resp.origin or "personal")
end

--
-- Track a left-out vehicle
--

---@param plate string
function TrackVehicle(plate)
  local coords = lib.callback.await("nex_garages:server:get-vehicle-coords", false, plate)
  if not coords then
    return Nex.Bridge.Client.Notify(Locale.vehicleNotInGarage, "error")
  end

  SetNewWaypoint(coords.x, coords.y)
  CloseNui()
end

--
-- Job garage spawner
--

---@param index number config vehicle index
---@param livery? number
---@param extras? number[]
---@param cb function
function SpawnJobVehicleFromUi(index, livery, extras, cb)
  if not CurrentGarage then return cb({ ok = false }) end

  local entry = lib.callback.await("nex_garages:server:get-job-spawner-entry", false, CurrentGarage.id, index)
  if not entry then
    return cb({ ok = false, notice = Locale.actionNotAllowedError })
  end

  cb({ ok = true })
  CloseNui()

  local vehicle = SpawnJobVehicle(entry, CurrentGarage.spawn, livery, extras)
  if not vehicle then
    return Nex.Bridge.Client.Notify(Locale.vehicleStoreError, "error")
  end

  TriggerEvent("nex_garages:client:TakeOutVehicle:config", vehicle, entry, "job")
end
