--
-- NEX Garages — Qbox client adapter
--

if (Nex.Config.Framework == "auto" and GetResourceState("qbx_core") == "started") or Nex.Config.Framework == "Qbox" then
  Nex.PlayerData = exports.qbx_core:GetPlayerData()

  RegisterNetEvent("QBCore:Client:OnPlayerLoaded", function()
    Nex.PlayerData = exports.qbx_core:GetPlayerData()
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
