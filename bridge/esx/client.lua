--
-- NEX Garages — ESX client adapter
--

if (Nex.Config.Framework == "auto" and GetResourceState("es_extended") == "started") or Nex.Config.Framework == "ESX" then
  Nex.PlayerData = ESX.GetPlayerData()

  RegisterNetEvent("esx:playerLoaded", function(xPlayer)
    Nex.PlayerData = xPlayer
    TriggerEvent("nexdev_garages:client:update-blips-text-uis")
  end)

  RegisterNetEvent("esx:setJob", function(job)
    Nex.PlayerData.job = job
    TriggerEvent("nexdev_garages:client:update-blips-text-uis")
  end)

  -- ESX /admincar replacement
  RegisterNetEvent("nexdev_garages:client:set-vehicle-owned", function()
    local vehicle = cache.vehicle
    local vehicleProps = Nex.Bridge.Client.GetVehicleProperties(vehicle)
    if not vehicleProps then return end

    if not vehicle or vehicle == 0 then
      return Nex.Bridge.Client.Notify(Locale.notInsideVehicleError, "error")
    end

    local plate = vehicleProps.plate

    local vehicleModel = GetEntityArchetypeName(vehicle)
    local veh = lib.callback.await("nexdev_garages:server:get-vehicle", false, vehicleModel, plate)
    if veh then
      return Nex.Bridge.Client.Notify(Locale.vehiclePlateExistsError, "error")
    end

    TriggerServerEvent("nexdev_garages:server:set-vehicle-owned", vehicleProps)
  end)
end
