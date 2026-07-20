--
-- NEX Garages — server bridge
-- Every framework / third-party touchpoint on the server, organised as
-- handler tables: add a new integration by adding an entry, not an elseif.
--

local Integrations = Nex.Config.Integrations

--
-- Core
--

---@param src integer
---@param msg string
---@param type "success" | "warning" | "error"
function Nex.Bridge.Server.Notify(src, msg, type)
  TriggerClientEvent("nexdev_garages:client:notify", src, msg, type, 5000)
end

---@param src integer
---@return boolean
function Nex.Bridge.Server.IsAdmin(src)
  local srcStr = tostring(src)
  local cfg = Nex.Config.CustomGarages or {}
  local adminAce = cfg.adminAce or "nexdev_garages.admin"

  if IsPlayerAceAllowed(srcStr, adminAce) then return true end

  -- Fallback: group ACE used by the garage creator (god/admin/mod)
  if Nex.Bridge.Server.IsInGroup(src, cfg.allowedGroups or { "god", "admin", "mod" }) then
    return true
  end

  -- Last resort for servers that only use the broad `command` ACE
  return IsPlayerAceAllowed(srcStr, "command") or false
end

---@param src integer
---@return string|false
function Nex.Bridge.Server.GetPlayerGroup(src)
  local srcStr = tostring(src)

  if Nex.Config.Framework == "ESX" then
    local player = Nex.Bridge.Server.GetPlayer(src)
    return player and player.getGroup() or false
  end

  -- Qbox / QBCore: permissions live in ACE, not PlayerData.group
  if Nex.Config.Framework == "Qbox" or Nex.Config.Framework == "QBCore" then
    local permissions = { "god", "admin", "mod", "user" }
    local cfg = Nex.Config.CustomGarages
    if cfg and cfg.allowedGroups then
      permissions = cfg.allowedGroups
    end

    for _, perm in ipairs(permissions) do
      if IsPlayerAceAllowed(srcStr, perm) or IsPlayerAceAllowed(srcStr, "group." .. perm) then
        return perm
      end
    end

    if Nex.Config.Framework == "Qbox" then
      local ok, perms = pcall(exports.qbx_core.GetPermission, exports.qbx_core, src)
      if ok and type(perms) == "table" then
        for perm in pairs(perms) do
          if perms[perm] then return perm end
        end
      end
    elseif Nex.Config.Framework == "QBCore" then
      local ok, perms = pcall(QBCore.Functions.GetPermission, src)
      if ok and type(perms) == "table" then
        for perm in pairs(perms) do
          if perms[perm] then return perm end
        end
      end
    end
  end

  local player = Nex.Bridge.Server.GetPlayer(src)
  return player and player.PlayerData and player.PlayerData.group or "user"
end

---@param src integer
---@param groups string[]
---@return boolean
function Nex.Bridge.Server.IsInGroup(src, groups)
  if type(groups) ~= "table" or #groups == 0 then return false end

  local srcStr = tostring(src)

  for _, group in ipairs(groups) do
    -- Qbox: add_ace group.admin admin allow — check the permission name ("admin")
    if IsPlayerAceAllowed(srcStr, group) then return true end
    -- Also accept principal-style checks ("group.admin")
    if IsPlayerAceAllowed(srcStr, "group." .. group) then return true end

    if Nex.Config.Framework == "Qbox" then
      local ok, has = pcall(exports.qbx_core.HasPermission, exports.qbx_core, src, group)
      if ok and has then return true end
    elseif Nex.Config.Framework == "QBCore" then
      local ok, has = pcall(QBCore.Functions.HasPermission, src, group)
      if ok and has then return true end
    end
  end

  local playerGroup = Nex.Bridge.Server.GetPlayerGroup(src)
  return playerGroup and tableContains(groups, playerGroup) or false
end

--
-- Society funds
--

local societyPayers = {
  detect = { "Renewed-Banking", "okokBanking", "fd_banking" },

  ["Renewed-Banking"] = function(jobName, money) exports["Renewed-Banking"]:addAccountMoney(jobName, money) end,
  ["okokBanking"] = function(jobName, money) exports["okokBanking"]:AddMoney(jobName, money) end,
  ["fd_banking"] = function(jobName, money) exports.fd_banking:AddMoney(jobName, money) end,
  ["qb-banking"] = function(jobName, money) exports["qb-banking"]:AddMoney(jobName, money) end,
  ["qb-management"] = function(jobName, money) exports["qb-management"]:AddMoney(jobName, money) end,
  ["esx_addonaccount"] = function(jobName, money)
    TriggerEvent("esx_society:getSociety", jobName, function(society)
      TriggerEvent("esx_addonaccount:getSharedAccount", society.account, function(account)
        account.addMoney(money)
      end)
    end)
  end,
}

function Nex.Bridge.Server.PayIntoSocietyFund(jobName, money)
  local setting = Integrations.banking

  if setting ~= "auto" then
    local pay = societyPayers[setting]
    if pay then pay(jobName, money) end
    return
  end

  for _, name in ipairs(societyPayers.detect) do
    if GetResourceState(name) == "started" then
      return societyPayers[name](jobName, money)
    end
  end

  if Nex.Config.Framework == "ESX" then
    return societyPayers["esx_addonaccount"](jobName, money)
  end

  -- QB fallback: banking v2+ or legacy management
  local qbBankingVersion = GetResourceState("qb-banking") == "started"
    and tonumber(string.sub(GetResourceMetadata("qb-banking", "version", 0) or "0", 1, 3)) or 0

  if qbBankingVersion >= 2 then
    societyPayers["qb-banking"](jobName, money)
  else
    societyPayers["qb-management"](jobName, money)
  end
end

--
-- Player
--

local playerGetters = {
  QBCore = function(src) return QBCore.Functions.GetPlayer(src) end,
  Qbox = function(src) return exports.qbx_core:GetPlayer(src) end,
  ESX = function(src) return ESX.GetPlayerFromId(src) end,
}

---@param src integer
function Nex.Bridge.Server.GetPlayer(src)
  local getter = playerGetters[Nex.Config.Framework]
  return getter and getter(src) or nil
end

---@param src integer
---@return { name: string } | false
function Nex.Bridge.Server.GetPlayerInfo(src)
  local player = Nex.Bridge.Server.GetPlayer(src)
  if not player then return false end

  if Nex.Config.Framework == "ESX" then
    return { name = player.getName() }
  end

  local info = player.PlayerData.charinfo
  return { name = info.firstname .. " " .. info.lastname }
end

---@param src integer
---@return {name:string,label:string,grade:number} | false
function Nex.Bridge.Server.GetPlayerJob(src)
  local player = Nex.Bridge.Server.GetPlayer(src)
  if not player then return false end

  if Nex.Config.Framework == "ESX" then
    return {
      name = player.job.name,
      label = player.job.label,
      grade = player.job.grade
    }
  end

  if not player.PlayerData then return false end

  local job = player.PlayerData.job
  return {
    name = job.name,
    label = job.label,
    grade = job.grade and job.grade.level or 0,
  }
end

---@param src integer
---@return {name:string,label:string,grade:number} | false | table
function Nex.Bridge.Server.GetPlayerGang(src)
  if Integrations.gangs == "rcore_gangs" or (Integrations.gangs == "auto" and GetResourceState("rcore_gangs") == "started") then
    local gang = exports.rcore_gangs:GetPlayerGang(src)
    if not gang then return {} end
    return { name = gang.name, label = gang.name, grade = 0 } -- rcore grades are strings only
  end

  if Nex.Config.Framework == "QBCore" or Nex.Config.Framework == "Qbox" then
    local player = Nex.Bridge.Server.GetPlayer(src)
    if not player then return false end

    local gang = player.PlayerData.gang
    return {
      name = gang.name,
      label = gang.label,
      grade = gang.grade.level
    }
  end

  -- ESX has no native gangs: enable Nex.Config.GangGarages.customESXIntegration
  -- and wire your gang system here (and in bridge/client.lua).
  error("[nexdev_garages] ESX does not natively support gangs.")
end

---@param src integer
function Nex.Bridge.Server.GetPlayerIdentifier(src)
  local player = Nex.Bridge.Server.GetPlayer(src)
  if not player then return false end

  if Nex.Config.Framework == "ESX" then
    return player.getIdentifier()
  end

  return player.PlayerData.citizenid
end

---@param identifier string
function Nex.Bridge.Server.GetSrcFromIdentifier(identifier)
  if Nex.Config.Framework == "ESX" then
    local xPlayer = ESX.GetPlayerFromIdentifier(identifier)
    return xPlayer and xPlayer.source or false
  end

  local player
  if Nex.Config.Framework == "QBCore" then
    player = QBCore.Functions.GetPlayerByCitizenId(identifier)
  else
    player = exports.qbx_core:GetPlayerByCitizenId(identifier)
  end

  return player and player.PlayerData.source or false
end

---@param src integer
---@param type "cash" | "bank" | "money"
function Nex.Bridge.Server.GetPlayerBalance(src, type)
  local player = Nex.Bridge.Server.GetPlayer(src)
  if not player then return 0 end

  if Nex.Config.Framework == "ESX" then
    if type == "cash" then type = "money" end
    for _, account in pairs(player.getAccounts()) do
      if account.name == type then return account.money end
    end
    return 0
  end

  return player.PlayerData.money[type] or 0
end

---@param src integer
---@param amount number
---@param account "cash" | "bank" | "money"
---@return boolean success
function Nex.Bridge.Server.PlayerRemoveMoney(src, amount, account)
  account = account or "bank"

  if Nex.Bridge.Server.GetPlayerBalance(src, account) < amount then
    Nex.Bridge.Server.Notify(src, Locale.notEnoughMoneyError, "error")
    return false
  end

  local player = Nex.Bridge.Server.GetPlayer(src)
  if not player then return false end

  if Nex.Config.Framework == "ESX" then
    if account == "cash" then account = "money" end
    player.removeAccountMoney(account, round(amount, 0))
  else
    player.Functions.RemoveMoney(account, round(amount, 0))
  end

  return true
end

---@param src integer
---@param amount number
---@param account? "cash" | "bank" | "money"
function Nex.Bridge.Server.PlayerAddMoney(src, amount, account)
  if not amount or amount <= 0 then return end

  local player = Nex.Bridge.Server.GetPlayer(src)
  if not player then return end

  account = account or "bank"

  if Nex.Config.Framework == "ESX" then
    if account == "cash" then account = "money" end
    player.addAccountMoney(account, round(amount, 0))
  else
    player.Functions.AddMoney(account, round(amount, 0))
  end
end

---@return {id:number,identifier:string,name:string}[] players
function Nex.Bridge.Server.GetPlayers()
  local players = {}

  for _, playerId in ipairs(GetPlayers()) do
    local id = tonumber(playerId, 10)
    local info = Nex.Bridge.Server.GetPlayerInfo(id)
    players[#players + 1] = {
      id = id,
      identifier = Nex.Bridge.Server.GetPlayerIdentifier(id),
      name = info and info.name or nil
    }
  end

  return players
end

---@return table | false jobs
function Nex.Bridge.Server.GetJobs()
  if Nex.Config.Framework == "QBCore" then
    return QBCore.Shared.Jobs
  elseif Nex.Config.Framework == "Qbox" then
    return exports.qbx_core:GetJobs()
  elseif Nex.Config.Framework == "ESX" then
    return ESX.GetJobs()
  end

  return false
end

---@return table | false gangs
function Nex.Bridge.Server.GetGangs()
  if Integrations.gangs == "rcore_gangs" or (Integrations.gangs == "auto" and GetResourceState("rcore_gangs") == "started") then
    return MySQL.query.await("SELECT name FROM gangs") or {}
  end

  if Nex.Config.Framework == "QBCore" then
    return QBCore.Shared.Gangs
  elseif Nex.Config.Framework == "Qbox" then
    return exports.qbx_core:GetGangs()
  end

  error("[nexdev_garages] ESX does not natively support gangs.")
end

--
-- Vehicles
--

---@param vehicle integer
---@return string | false plate
function Nex.Bridge.Server.GetPlate(vehicle)
  local plate = GetVehicleNumberPlateText(vehicle)
  if not plate or plate == "" then return false end

  if GetResourceState("brazzers-fakeplates") == "started" then
    local originalPlate = MySQL.scalar.await(
      ("SELECT plate FROM %s WHERE fakeplate = ?"):format(Nex.Bridge.VehiclesTable), { plate }
    )
    if originalPlate then plate = originalPlate end
  end

  return trimPlate(plate)
end

---@param vehicle table DB row
---@return string | number | false model
function Nex.Bridge.Server.GetModelColumn(vehicle)
  if not vehicle then return false end

  if Nex.Config.Framework == "ESX" then
    local props = vehicle.vehicle
    if type(props) == "string" then props = json.decode(props) end
    return type(props) == "table" and props.model or false
  end

  return vehicle.vehicle or tonumber(vehicle.hash) or false
end

--
-- ti_fuel persistence
--

local tiFuelColumnEnsured = false
local function ensureTiFuelColumn()
  if tiFuelColumnEnsured then return end
  MySQL.query.await(
    ("ALTER TABLE %s ADD COLUMN IF NOT EXISTS `ti_fuel_type` VARCHAR(100) DEFAULT '';"):format(Nex.Bridge.VehiclesTable)
  )
  tiFuelColumnEnsured = true
end

RegisterNetEvent("nexdev_garages:server:save-ti-fuel-type", function(plate, fuelType)
  local src = source
  plate = trimPlate(plate or "")
  if plate == "" then return end

  local row = Nex.DB.GetVehicleByPlate(plate)
  if not row then return end

  local _, identifier = Nex.DB.PlayerIdentifiers(src)
  local owns = row[Nex.Bridge.PlayerIdentifier] == identifier
  local shared = Nex.Features and Nex.Features.HasSharedAccess and Nex.Features.HasSharedAccess(src, row)
  if not owns and not shared then return end

  -- Require the vehicle entity to be near the player when writing fuel type
  if not Nex.Security.FindNearbyVehicleByPlate(src, plate, 15.0) then return end

  ensureTiFuelColumn()
  MySQL.update.await(
    ("UPDATE %s SET ti_fuel_type = ? WHERE plate = ?"):format(Nex.Bridge.VehiclesTable),
    { tostring(fuelType or ""), plate }
  )
end)

lib.callback.register("nexdev_garages:server:get-ti-fuel-type", function(src, plate)
  plate = trimPlate(plate or "")
  if plate == "" then return false end

  local row = Nex.DB.GetVehicleByPlate(plate)
  if not row then return false end

  local _, identifier = Nex.DB.PlayerIdentifiers(src)
  local owns = row[Nex.Bridge.PlayerIdentifier] == identifier
  local shared = Nex.Features and Nex.Features.HasSharedAccess and Nex.Features.HasSharedAccess(src, row)
  if not owns and not shared and not Nex.Bridge.Server.IsAdmin(src) then
    return false
  end

  ensureTiFuelColumn()
  return MySQL.scalar.await(
    ("SELECT ti_fuel_type FROM %s WHERE plate = ?"):format(Nex.Bridge.VehiclesTable),
    { plate }
  ) or false
end)

--
-- brazzers-fakeplates lookups
--

if GetResourceState("brazzers-fakeplates") == "started" then
  lib.callback.register("nexdev_garages:server:brazzers-get-plate-from-fakeplate", function(src, fakeplate)
    if not Nex.Bridge.Server.IsAdmin(src) then return false end
    return MySQL.scalar.await(
      ("SELECT plate FROM %s WHERE fakeplate = ?"):format(Nex.Bridge.VehiclesTable), { fakeplate }
    ) or false
  end)

  lib.callback.register("nexdev_garages:server:brazzers-get-fakeplate-from-plate", function(src, plate)
    if not Nex.Bridge.Server.IsAdmin(src) then return false end
    return MySQL.scalar.await(
      ("SELECT fakeplate FROM %s WHERE plate = ?"):format(Nex.Bridge.VehiclesTable), { plate }
    ) or false
  end)
end
