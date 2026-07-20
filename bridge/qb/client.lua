--
-- NEX Garages — QBCore client adapter
--

if (Nex.Config.Framework == "auto" and GetResourceState("qb-core") == "started") or Nex.Config.Framework == "QBCore" then
  Nex.PlayerData = QBCore.Functions.GetPlayerData()

  RegisterNetEvent("QBCore:Client:OnPlayerLoaded", function()
    Nex.PlayerData = QBCore.Functions.GetPlayerData()
    TriggerEvent("nexdev_garages:client:update-blips-text-uis")
  end)

  RegisterNetEvent("QBCore:Client:OnJobUpdate", function(job)
    Nex.PlayerData.job = job
    TriggerEvent("nexdev_garages:client:update-blips-text-uis")
  end)

  RegisterNetEvent("QBCore:Client:OnGangUpdate", function(gang)
    Nex.PlayerData.gang = gang
    TriggerEvent("nexdev_garages:client:update-blips-text-uis")
  end)
end
