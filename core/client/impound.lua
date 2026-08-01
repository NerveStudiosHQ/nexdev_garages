--
-- NEX.dev Garages — impound: police command flow + confirm callback from the UI.
--

local pendingImpoundVehicle = nil

-- Server verified job permissions and asks us to open the impound modal
RegisterNetEvent("nexdev_garages:client:impound-show-modal", function(lots)
  if Nex.Bridge.Client.IsPlayerDead() then
    return Nex.Bridge.Client.Notify(Locale.playerIsDead, "error")
  end

  local vehicle, dist = GetClosestVehicleToPed(10.0)
  if not vehicle then
    return Nex.Bridge.Client.Notify(Locale.noVehiclesNearbyError, "error")
  end
  if dist > 6.0 then
    return Nex.Bridge.Client.Notify(Locale.moveCloserToVehicleError, "error")
  end

  local plate = Nex.Bridge.Client.GetPlate(vehicle)
  if not plate then
    return Nex.Bridge.Client.Notify(Locale.vehicleNotOwnedByPlayerError, "error")
  end

  pendingImpoundVehicle = vehicle

  local model = Nex.Bridge.Client.GetModelColumn({ vehicle = GetEntityArchetypeName(vehicle), hash = GetEntityModel(vehicle) })

  OpenNui("nexdev_garages:nui:open-impound-lot", {
    plate = plate,
    model = model,
    name = Nex.Bridge.Client.GetVehicleLabel(GetEntityModel(vehicle)),
    lots = lots or {},
    timeOptions = Nex.Config.Impound.timeOptions or { 0 }
  })
end)

---@param body { plate: string, lot: string, reason: string, retrievable: boolean, timeHours: number, fee: number }
---@param cb function
function ImpoundConfirmFromUi(body, cb)
  local vehicle = pendingImpoundVehicle
  if not vehicle or not DoesEntityExist(vehicle) then
    return cb({ ok = false, notice = Locale.noVehiclesNearbyError })
  end

  local reason = tostring(body.reason or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if not Nex.Bridge.Client.RejectFilteredText(reason ~= "" and reason or nil, cb) then
    return
  end

  -- Optional customisation hook, runs before the entity is deleted
  TriggerEvent("nexdev_garages:client:ImpoundVehicle:config", vehicle)

  local stats = GetVehicleStatsForSave(vehicle)

  local resp = lib.callback.await("nexdev_garages:server:impound-add", false, {
    plate = body.plate,
    lot = body.lot,
    reason = body.reason or "",
    retrievable = body.retrievable and true or false,
    timeHours = tonumber(body.timeHours) or 0,
    fee = tonumber(body.fee) or 0,
    stats = {
      props = stats.props,
      fuel = stats.fuel,
      engine = stats.engine,
      body = stats.body,
      damage = stats.damage
    }
  })

  if not resp or not resp.ok then
    if Nex.Bridge.Client.FinishNuiIfFiltered(resp, cb) then return end
    return cb({ ok = false, notice = resp and resp.notice or nil })
  end

  cb({ ok = true })
  CloseNui()

  DeleteVehicleEntity(vehicle)
  pendingImpoundVehicle = nil
  Nex.Bridge.Client.Notify(Locale.vehicleImpoundSuccess, "success")
end
