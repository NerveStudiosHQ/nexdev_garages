--
-- NEX.dev Garages — ESX server adapter (/admincar replacement)
--

if (Nex.Config.Framework == "auto" and GetResourceState("es_extended") == "started") or Nex.Config.Framework == "ESX" then
  RegisterNetEvent("nexdev_garages:server:bridge-mark-owned", function(vehicleProps)
    local src = source

    if not Nex.Bridge.Server.IsAdmin(src) then
      return Nex.Bridge.Server.Notify(src, "INSUFFICIENT_PERMISSIONS", "error")
    end

    local player = ESX.GetPlayerFromId(src)

    MySQL.insert.await("INSERT INTO owned_vehicles (owner, plate, vehicle) VALUES (?, ?, ?)", {
      player.identifier, vehicleProps.plate, json.encode(vehicleProps)
    })

    Nex.Bridge.Server.Notify(src, localeFormat(Locale.vehicleReceived, vehicleProps.plate))
  end)

  ESX.RegisterCommand("admincar", "admin", function(xPlayer)
    TriggerClientEvent("nexdev_garages:client:bridge-mark-owned", xPlayer.source)
  end, false)
end
