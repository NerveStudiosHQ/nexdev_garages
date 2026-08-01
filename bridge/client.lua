--
-- NEX.dev Garages — client bridge
-- Every framework / third-party touchpoint on the client, organised as
-- handler tables: add a new integration by adding an entry, not an elseif.
--

local Integrations = Nex.Config.Integrations
local Controls = Nex.Config.Controls

-- Picks the handler for a setting: explicit value wins, otherwise the first
-- "auto"-detected running resource in the table's `detect` order.
local function pickHandler(handlers, setting)
  if setting ~= "auto" and handlers[setting] then
    return handlers[setting]
  end

  if setting == "auto" then
    for _, name in ipairs(handlers.detect or {}) do
      if GetResourceState(name) == "started" then
        return handlers[name]
      end
    end
  end

  return handlers.fallback
end

--
-- Text UI
--

local textUi = {
  detect = { "ox_lib", "okokTextUI", "ps-ui" },

  ["ox_lib"] = {
    show = function(text) exports["ox_lib"]:showTextUI(text, { position = "left-center" }) end,
    hide = function() exports["ox_lib"]:hideTextUI() end,
  },
  ["okokTextUI"] = {
    show = function(text) exports["okokTextUI"]:Open(text, "lightblue", "left") end,
    hide = function() exports["okokTextUI"]:Close() end,
  },
  ["ps-ui"] = {
    show = function(text) exports["ps-ui"]:DisplayText(text, "primary") end,
    hide = function() exports["ps-ui"]:HideText() end,
  },
  ["qb-DrawText"] = {
    show = function(text) exports["qb-core"]:DrawText(text) end,
    hide = function() exports["qb-core"]:HideText() end,
  },
}

local function textUiHandler()
  local handler = pickHandler(textUi, Integrations.drawText)
  if handler then return handler end

  if Nex.Config.Framework == "QBCore" then
    return textUi["qb-DrawText"]
  end

  error("[nexdev_garages] No text UI system available — set Nex.Config.Integrations.drawText")
end

---@param text string
function Nex.Bridge.Client.ShowTextUI(text)
  textUiHandler().show(text)
end

function Nex.Bridge.Client.HideTextUI()
  textUiHandler().hide()
end

--
-- Framework HUD (minimap etc. is handled in cinematic.lua — this toggles NUI HUDs)
--

local hudIntegrations = {
  detect = { "qbx_hud", "qb-hud", "ps-hud", "jg-hud", "izzy-hud", "0r-hud" },

  fallback = {
    hide = function() end,
    show = function() end,
  },

  none = {
    hide = function() end,
    show = function() end,
  },

  ["qb-hud"] = {
    hide = function()
      pcall(function() exports["qb-hud"]:hudToggle(false) end)
      pcall(function() TriggerEvent("hud:client:UpdateHudSettings", { showHud = false }) end)
    end,
    show = function()
      pcall(function() exports["qb-hud"]:hudToggle(true) end)
      pcall(function() TriggerEvent("hud:client:UpdateHudSettings", { showHud = true }) end)
    end,
  },

  ["qbx_hud"] = {
    hide = function()
      pcall(function() exports.qbx_hud:toggleHud(false) end)
      pcall(function() exports["qbx_hud"]:toggleHud(false) end)
    end,
    show = function()
      pcall(function() exports.qbx_hud:toggleHud(true) end)
      pcall(function() exports["qbx_hud"]:toggleHud(true) end)
    end,
  },

  ["ps-hud"] = {
    hide = function()
      pcall(function() exports["ps-hud"]:ToggleHud(false) end)
      pcall(function() TriggerEvent("ps-hud:client:ToggleHud", false) end)
    end,
    show = function()
      pcall(function() exports["ps-hud"]:ToggleHud(true) end)
      pcall(function() TriggerEvent("ps-hud:client:ToggleHud", true) end)
    end,
  },

  ["jg-hud"] = {
    hide = function() pcall(function() exports["jg-hud"]:toggleHud(false) end) end,
    show = function() pcall(function() exports["jg-hud"]:toggleHud(true) end) end,
  },

  ["izzy-hud"] = {
    hide = function() pcall(function() exports["izzy-hud"]:hideHud() end) end,
    show = function() pcall(function() exports["izzy-hud"]:showHud() end) end,
  },

  ["0r-hud"] = {
    hide = function() pcall(function() exports["0r-hud"]:ToggleHud(false) end) end,
    show = function() pcall(function() exports["0r-hud"]:ToggleHud(true) end) end,
  },
}

local function hudHandler()
  return pickHandler(hudIntegrations, Integrations.hud) or hudIntegrations.fallback
end

---@param visible boolean
function Nex.Bridge.Client.SetHudVisible(visible)
  local handler = hudHandler()
  if visible then
    handler.show()
  else
    handler.hide()
  end
end

--
-- Radial menu
--

---@param garageId string
---@param text string
---@param onSelect function
function Nex.Bridge.Client.RadialMenuAdd(garageId, text, onSelect)
  if not Integrations.radial.enabled then return end

  if Integrations.radial.resource ~= "ox_lib" then
    error("[nexdev_garages] Unsupported radial menu resource: " .. tostring(Integrations.radial.resource))
  end

  lib.addRadialItem({
    id = garageId,
    icon = "warehouse",
    label = text,
    onSelect = onSelect
  })
end

---@param garageId string
function Nex.Bridge.Client.RadialMenuRemove(garageId)
  if not Integrations.radial.enabled then return end
  lib.removeRadialItem(garageId)
end

--
-- Target
--

local function buildTargetOptions(garageId, vehicleType, garageType, qbStyle)
  local openLabel = garageType == "impound" and Controls.openImpound.prompt or Controls.openGarage.prompt

  local open = {
    label = openLabel,
    [qbStyle and "targeticon" or "icon"] = qbStyle and "fas fa-warehouse" or "warehouse",
    [qbStyle and "action" or "onSelect"] = function()
      TriggerEvent("nexdev_garages:client:menu-show", garageId, vehicleType, false)
    end
  }

  if garageType == "impound" then
    return { open }
  end

  local store = {
    label = Controls.storeVehicle.prompt,
    [qbStyle and "targeticon" or "icon"] = qbStyle and "fas fa-warehouse" or "warehouse",
    [qbStyle and "action" or "onSelect"] = function()
      TriggerEvent("nexdev_garages:client:menu-store-request", garageId, vehicleType, false)
    end
  }

  return { open, store }
end

---@param entity? integer|false
---@param coords vector4|vector3
---@param garageId string
---@param vehicleType "car"|"air"|"sea"
---@param garageType "personal"|"job"|"gang"|"impound"
---@return integer
function Nex.Bridge.Client.RegisterTarget(entity, coords, garageId, vehicleType, garageType)
  if not entity then
    entity = createPedForTarget(coords)
  end

  local resource = Integrations.target.resource

  if resource == "ox_target" or (resource == "auto" and GetResourceState("ox_target") == "started") then
    exports.ox_target:addLocalEntity(entity, buildTargetOptions(garageId, vehicleType, garageType, false))
  elseif resource == "qb-target" or (resource == "auto" and GetResourceState("qb-target") == "started") then
    exports["qb-target"]:AddTargetEntity(entity, {
      options = buildTargetOptions(garageId, vehicleType, garageType, true),
      distance = 10.0
    })
  else
    error("[nexdev_garages] No target system available — set Nex.Config.Integrations.target.resource")
  end

  return entity
end

---@param entity integer
function Nex.Bridge.Client.RemoveTarget(entity)
  if not entity then return end

  DeleteEntity(entity)

  local resource = Integrations.target.resource
  if resource == "ox_target" or (resource == "auto" and GetResourceState("ox_target") == "started") then
    exports.ox_target:removeLocalEntity(entity)
  elseif resource == "qb-target" or (resource == "auto" and GetResourceState("qb-target") == "started") then
    exports["qb-target"]:RemoveTargetEntity(entity)
  end
end

---@param vehicle integer
---@param garageId string
---@param vehicleType "car"|"air"|"sea"
function Nex.Bridge.Client.AddVehicleParkTarget(vehicle, garageId, vehicleType)
  if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) then return end

  local parkCfg = Nex.Config.ParkVehicle or {}
  local targetCfg = parkCfg.target or {}
  local resource = targetCfg.resource or Integrations.target.resource or "ox_target"
  local label = targetCfg.label or Controls.storeVehicle.prompt
  local distance = tonumber(targetCfg.distance) or 3.0
  local optionName = ("nexdev_garages_park_%s"):format(garageId)

  local onStore = function()
    TriggerEvent("nexdev_garages:client:menu-store-request", garageId, vehicleType, false)
  end

  if resource == "ox_target" or (resource == "auto" and GetResourceState("ox_target") == "started") then
    exports.ox_target:addLocalEntity(vehicle, {
      {
        name = optionName,
        icon = targetCfg.icon or "warehouse",
        label = label,
        distance = distance,
        canInteract = function(entity)
          return cache.vehicle == entity and GetPedInVehicleSeat(entity, -1) == cache.ped
        end,
        onSelect = onStore,
      },
    })
  elseif resource == "qb-target" or (resource == "auto" and GetResourceState("qb-target") == "started") then
    exports["qb-target"]:AddTargetEntity(vehicle, {
      options = {
        {
          label = label,
          icon = "fas fa-warehouse",
          action = onStore,
          canInteract = function()
            return cache.vehicle == vehicle and GetPedInVehicleSeat(vehicle, -1) == cache.ped
          end,
        },
      },
      distance = distance,
    })
  else
    error("[nexdev_garages] No target system available — set Nex.Config.ParkVehicle.target.resource")
  end
end

---@param vehicle integer
---@param garageId string
function Nex.Bridge.Client.RemoveVehicleParkTarget(vehicle, garageId)
  if not vehicle or vehicle == 0 then return end

  local parkCfg = Nex.Config.ParkVehicle or {}
  local targetCfg = parkCfg.target or {}
  local resource = targetCfg.resource or Integrations.target.resource or "ox_target"
  local optionName = ("nexdev_garages_park_%s"):format(garageId)

  if resource == "ox_target" or (resource == "auto" and GetResourceState("ox_target") == "started") then
    exports.ox_target:removeLocalEntity(vehicle, optionName)
  elseif resource == "qb-target" or (resource == "auto" and GetResourceState("qb-target") == "started") then
    exports["qb-target"]:RemoveTargetEntity(vehicle)
  end
end

--
-- Notifications
--

local notifiers = {
  detect = { "okokNotify", "ps-ui", "ox_lib" },

  ["okokNotify"] = function(msg, type, time) exports["okokNotify"]:Alert("Garages", msg, time, type) end,
  ["ps-ui"] = function(msg, type, time) exports["ps-ui"]:Notify(msg, type, time) end,
  ["ox_lib"] = function(msg, type)
    exports["ox_lib"]:notify({ title = "Garages", description = msg, type = type })
  end,

  fallback = function(msg, type, time)
    if Nex.Config.Framework == "QBCore" then
      QBCore.Functions.Notify(msg, type, time)
    elseif Nex.Config.Framework == "Qbox" then
      exports.qbx_core:Notify(msg, type, time)
    elseif Nex.Config.Framework == "ESX" then
      ESX.ShowNotification(msg, type)
    end
  end,
}

--- Framework notification only (QBCore / Qbox / ESX). Skips ox_lib and other integrations.
---@param msg string
---@param type? "success" | "warning" | "error"
---@param time? number
function Nex.Bridge.Client.NotifyDefault(msg, type, time)
  notifiers.fallback(msg, type or "success", time or 5000)
end

--- Blocked word: framework notify only (no UI toast duplicate).
---@param text string|nil
---@param cb function|nil
---@return boolean allowed
function Nex.Bridge.Client.RejectFilteredText(text, cb)
  if text == nil or tostring(text) == "" then return true end
  local ok, notice = Nex.ValidateTextInput(text)
  if ok then return true end
  Nex.Bridge.Client.NotifyDefault(notice, "error")
  if cb then cb({ ok = false }) end
  return false
end

--- Server rejected blocked text: notify once and omit notice from the NUI response.
---@param resp table|nil
---@param cb function
---@return boolean handled
function Nex.Bridge.Client.FinishNuiIfFiltered(resp, cb)
  resp = resp or { ok = false }
  if not resp.ok and resp.notice == Locale.blacklistedWordError then
    Nex.Bridge.Client.NotifyDefault(resp.notice, "error")
    cb({ ok = false })
    return true
  end
  return false
end

---@param msg string
---@param type? "success" | "warning" | "error"
---@param time? number
function Nex.Bridge.Client.Notify(msg, type, time)
  local notify = pickHandler(notifiers, Integrations.notifications) or notifiers.fallback
  notify(msg, type or "success", time or 5000)
end

RegisterNetEvent("nexdev_garages:client:bridge-notify", function(...)
  Nex.Bridge.Client.Notify(...)
end)

--
-- Player
--

local playerData = {
  QBCore = function() return QBCore.Functions.GetPlayerData() end,
  Qbox = function() return exports.qbx_core:GetPlayerData() end,
  ESX = function() return ESX.GetPlayerData() end,
}

---@return table | false
function Nex.Bridge.Client.GetPlayerData()
  local getter = playerData[Nex.Config.Framework]
  return getter and getter() or false
end

---@return string | false identifier
function Nex.Bridge.Client.GetPlayerIdentifier()
  local player = Nex.Bridge.Client.GetPlayerData()
  if not player then return false end
  return player.citizenid or player.identifier or false
end

---@param type "cash" | "bank" | "money"
function Nex.Bridge.Client.GetBalance(type)
  local player = Nex.Bridge.Client.GetPlayerData()
  if not player then return 0 end

  if Nex.Config.Framework == "ESX" then
    if type == "cash" then type = "money" end
    for _, account in pairs(player.accounts or {}) do
      if account.name == type then return account.money end
    end
    return 0
  end

  return player.money and player.money[type] or 0
end

---@return {name: string, label: string, grade: number} | table
function Nex.Bridge.Client.GetPlayerJob()
  local player = Nex.Bridge.Client.GetPlayerData()
  if not player or not player.job then return {} end

  -- QB grades are { level = n }, ESX grades are plain numbers
  local grade = type(player.job.grade) == "table" and player.job.grade.level or player.job.grade

  return {
    name = player.job.name,
    label = player.job.label,
    grade = grade or 0
  }
end

---@return {name: string, label: string, grade: number} | table
function Nex.Bridge.Client.GetPlayerGang()
  if Integrations.gangs == "rcore_gangs" or (Integrations.gangs == "auto" and GetResourceState("rcore_gangs") == "started") then
    local gang = exports.rcore_gangs:GetPlayerGang()
    if not gang then return {} end
    return { name = gang.name, label = gang.name, grade = 0 } -- rcore grades are strings only
  end

  if Nex.Config.Framework == "QBCore" or Nex.Config.Framework == "Qbox" then
    local player = Nex.Bridge.Client.GetPlayerData()
    if not player or not player.gang then return {} end
    return {
      name = player.gang.name,
      label = player.gang.label,
      grade = player.gang.grade.level
    }
  end

  -- ESX has no native gangs: enable Nex.Config.GangGarages.customESXIntegration
  -- and wire your gang system here (and in bridge/server.lua). Must return
  -- { name, label, grade }.
  error("[nexdev_garages] ESX does not natively support gangs.")
end

---@return boolean dead
function Nex.Bridge.Client.IsPlayerDead()
  if Nex.Config.Framework == "ESX" then
    return IsEntityDead(cache.ped)
  end

  local player = Nex.Bridge.Client.GetPlayerData()
  if not player or not player.metadata then return false end
  return (player.metadata.isdead or player.metadata.inlaststand) and true or false
end

--
-- Fuel
--

local EXPORT_FUEL_RESOURCES = {
  ["LegacyFuel"] = true, ["ps-fuel"] = true, ["lj-fuel"] = true, ["cdn-fuel"] = true,
  ["hyon_gas_station"] = true, ["okokGasStation"] = true, ["nd_fuel"] = true, ["myFuel"] = true,
  ["Renewed-Fuel"] = true,
}

local function readStateFuel(vehicle)
  local bag = Entity(vehicle).state
  if bag and bag.fuel ~= nil then
    return NormalizeFuelPercent(bag.fuel)
  end
  return nil
end

local function readNativeFuelPercent(vehicle)
  local level = GetVehicleFuelLevel(vehicle)
  if not level or level <= 0 then return 0 end
  -- Native fuel is ~0-65 on most vehicles; scale to a 0-100 display value
  return NormalizeFuelPercent((level / 65.0) * 100)
end

local fuelGetHandlers = {
  detect = {
    "ox_fuel", "LegacyFuel", "ps-fuel", "lj-fuel", "cdn-fuel", "hyon_gas_station",
    "okokGasStation", "nd_fuel", "myFuel", "ti_fuel", "Renewed-Fuel", "rcore_fuel",
  },

  ["ox_fuel"] = function(vehicle)
    return readStateFuel(vehicle) or readNativeFuelPercent(vehicle)
  end,

  ["ti_fuel"] = function(vehicle)
    local level, fuelType = exports["ti_fuel"]:getFuel(vehicle)
    TriggerServerEvent("nexdev_garages:server:bridge-fuel-type-save", Nex.Bridge.Client.GetPlate(vehicle), fuelType)
    return NormalizeFuelPercent(level)
  end,

  ["rcore_fuel"] = function(vehicle)
    return NormalizeFuelPercent(exports.rcore_fuel:GetVehicleFuelPercentage(vehicle))
  end,

  ["none"] = function(vehicle)
    return readStateFuel(vehicle) or readNativeFuelPercent(vehicle)
  end,

  fallback = function(vehicle)
    if EXPORT_FUEL_RESOURCES[Integrations.fuel] then
      return NormalizeFuelPercent(exports[Integrations.fuel]:GetFuel(vehicle))
    end
    return readStateFuel(vehicle) or readNativeFuelPercent(vehicle)
  end,
}

for resource, _ in pairs(EXPORT_FUEL_RESOURCES) do
  if resource ~= "Renewed-Fuel" then
    fuelGetHandlers[resource] = function(vehicle)
      return NormalizeFuelPercent(exports[resource]:GetFuel(vehicle))
    end
  end
end

fuelGetHandlers["Renewed-Fuel"] = function(vehicle)
  return NormalizeFuelPercent(exports["Renewed-Fuel"]:GetFuel(vehicle))
end

local function applyNativeFuelLevel(vehicle, fuelLevel)
  fuelLevel = NormalizeFuelPercent(fuelLevel)
  SetVehicleFuelLevel(vehicle, (fuelLevel / 100.0) * 65.0)
end

local fuelSetHandlers = {
  detect = fuelGetHandlers.detect,

  ["ox_fuel"] = function(vehicle, fuelLevel)
    Entity(vehicle).state.fuel = NormalizeFuelPercent(fuelLevel)
  end,

  ["ti_fuel"] = function(vehicle, fuelLevel)
    local fuelType = lib.callback.await("nexdev_garages:server:bridge-fuel-type-fetch", false, Nex.Bridge.Client.GetPlate(vehicle))
    exports["ti_fuel"]:setFuel(vehicle, NormalizeFuelPercent(fuelLevel), fuelType or nil)
  end,

  ["rcore_fuel"] = function(vehicle, fuelLevel)
    exports.rcore_fuel:SetVehicleFuel(vehicle, NormalizeFuelPercent(fuelLevel))
  end,

  ["none"] = function(vehicle, fuelLevel)
    fuelLevel = NormalizeFuelPercent(fuelLevel)
    if Entity(vehicle).state.fuel ~= nil then
      Entity(vehicle).state.fuel = fuelLevel
    else
      applyNativeFuelLevel(vehicle, fuelLevel)
    end
  end,

  fallback = function(vehicle, fuelLevel)
    local fuel = Integrations.fuel
    fuelLevel = NormalizeFuelPercent(fuelLevel)
    if EXPORT_FUEL_RESOURCES[fuel] then
      exports[fuel]:SetFuel(vehicle, fuelLevel)
    elseif Entity(vehicle).state.fuel ~= nil then
      Entity(vehicle).state.fuel = fuelLevel
    else
      applyNativeFuelLevel(vehicle, fuelLevel)
    end
  end,
}

for resource, _ in pairs(EXPORT_FUEL_RESOURCES) do
  fuelSetHandlers[resource] = function(vehicle, fuelLevel)
    exports[resource]:SetFuel(vehicle, NormalizeFuelPercent(fuelLevel))
  end
end

---@param vehicle integer
---@return number fuelLevel
function Nex.Bridge.Client.VehicleGetFuel(vehicle)
  if not DoesEntityExist(vehicle) then return 0 end
  local getter = pickHandler(fuelGetHandlers, Integrations.fuel) or fuelGetHandlers.fallback
  return getter(vehicle)
end

---@param vehicle integer
---@param fuelLevel number
function Nex.Bridge.Client.VehicleSetFuel(vehicle, fuelLevel)
  if not DoesEntityExist(vehicle) then return false end
  local setter = pickHandler(fuelSetHandlers, Integrations.fuel) or fuelSetHandlers.fallback
  setter(vehicle, fuelLevel)
end

--
-- Vehicle keys
--

local keyGivers = {
  ["qb-vehiclekeys"] = function(plate) TriggerEvent("vehiclekeys:client:SetOwner", plate) end,
  ["qbx_vehiclekeys"] = function(plate) TriggerEvent("vehiclekeys:client:SetOwner", plate) end,
  ["jaksam-vehicles-keys"] = function(plate) TriggerServerEvent("vehicles_keys:selfGiveVehicleKeys", plate) end,
  ["mk_vehiclekeys"] = function(_, vehicle) exports["mk_vehiclekeys"]:AddKey(vehicle) end,
  ["qs-vehiclekeys"] = function(plate, vehicle)
    exports["qs-vehiclekeys"]:GiveKeys(plate, GetDisplayNameFromVehicleModel(GetEntityModel(vehicle)))
  end,
  ["wasabi_carlock"] = function(plate) exports.wasabi_carlock:GiveKey(plate) end,
  ["cd_garage"] = function(plate) TriggerEvent("cd_garage:AddKeys", plate) end,
  ["okokGarage"] = function(plate) TriggerServerEvent("okokGarage:GiveKeys", plate) end,
  ["t1ger_keys"] = function(plate, vehicle, origin)
    if origin == "job" then
      exports["t1ger_keys"]:GiveJobKeys(plate, GetDisplayNameFromVehicleModel(GetEntityModel(vehicle)), true)
    else
      TriggerServerEvent("t1ger_keys:updateOwnedKeys", plate, true)
    end
  end,
  ["MrNewbVehicleKeys"] = function(_, vehicle) exports.MrNewbVehicleKeys:GiveKeys(vehicle) end,
  ["Renewed"] = function(plate) exports["Renewed-Vehiclekeys"]:addKey(plate) end,
  ["tgiann-hotwire"] = function(plate, vehicle) exports["tgiann-hotwire"]:CheckKeyInIgnitionWhenSpawn(vehicle, plate) end,
}

local keyRemovers = {
  ["qs-vehiclekeys"] = function(plate, vehicle)
    exports["qs-vehiclekeys"]:RemoveKeys(plate, GetDisplayNameFromVehicleModel(GetEntityModel(vehicle)))
  end,
  ["wasabi_carlock"] = function(plate) exports.wasabi_carlock:RemoveKey(plate) end,
  ["t1ger_keys"] = function(plate) TriggerServerEvent("t1ger_keys:updateOwnedKeys", plate, false) end,
  ["MrNewbVehicleKeys"] = function(_, vehicle) exports.MrNewbVehicleKeys:RemoveKeys(vehicle) end,
  ["Renewed"] = function(plate) exports["Renewed-Vehiclekeys"]:removeKey(plate) end,
}

---@param plate string
---@param vehicleEntity integer
---@param origin "personal" | "job" | "gang"
function Nex.Bridge.Client.VehicleGiveKeys(plate, vehicleEntity, origin)
  if not DoesEntityExist(vehicleEntity) then return false end
  if not plate or plate == "" then
    print("^1[nexdev_garages] No plate provided to VehicleGiveKeys^0")
    return false
  end

  local give = keyGivers[Integrations.vehicleKeys]
  if give then give(plate:upper(), vehicleEntity, origin) end
end

---@param plate string
---@param vehicleEntity integer
---@param origin "personal" | "job" | "gang"
function Nex.Bridge.Client.VehicleRemoveKeys(plate, vehicleEntity, origin)
  if not DoesEntityExist(vehicleEntity) then return false end
  if not plate or plate == "" then
    print("^1[nexdev_garages] No plate provided to VehicleRemoveKeys^0")
    return false
  end

  local remove = keyRemovers[Integrations.vehicleKeys]
  if remove then remove(plate:upper(), vehicleEntity, origin) end
end

--
-- Vehicle data
--

---@param vehicle table DB row
---@return string|number|false model
function Nex.Bridge.Client.GetModelColumn(vehicle)
  if not vehicle then return false end

  if Nex.Config.Framework == "ESX" then
    -- ESX stores full props in the `vehicle` column; model lives inside
    local props = vehicle.vehicle
    if type(props) == "string" then props = json.decode(props) end
    return type(props) == "table" and props.model or false
  end

  return vehicle.vehicle or tonumber(vehicle.hash) or false
end

---@param vehicle table DB row
---@return table | false props
function Nex.Bridge.Client.GetModsColumn(vehicle)
  local column = Nex.Config.Framework == "ESX" and vehicle.vehicle or vehicle.mods
  if type(column) == "string" then
    return json.decode(column)
  end
  return column or false
end

---@param vehicle integer
---@return table|false props
function Nex.Bridge.Client.GetVehicleProperties(vehicle)
  if Nex.Config.Framework == "QBCore" then
    return QBCore.Functions.GetVehicleProperties(vehicle)
  elseif Nex.Config.Framework == "Qbox" then
    return lib.getVehicleProperties(vehicle) or false
  elseif Nex.Config.Framework == "ESX" then
    return ESX.Game.GetVehicleProperties(vehicle)
  end

  return false
end

---@param vehicle integer
---@param props table
function Nex.Bridge.Client.SetVehicleProperties(vehicle, props)
  if Nex.Config.Framework == "QBCore" then
    return QBCore.Functions.SetVehicleProperties(vehicle, props)
  elseif Nex.Config.Framework == "Qbox" then
    return lib.setVehicleProperties(vehicle, props)
  elseif Nex.Config.Framework == "ESX" then
    return ESX.Game.SetVehicleProperties(vehicle, props)
  end
end

---@param vehicle integer
---@return string|false plate
function Nex.Bridge.Client.GetPlate(vehicle)
  local plate = GetVehicleNumberPlateText(vehicle)
  if not plate or plate == "" then return false end

  if GetResourceState("brazzers-fakeplates") == "started" then
    local originalPlate = lib.callback.await("nexdev_garages:server:plate-from-fake", false, plate)
    if originalPlate then plate = originalPlate end
  end

  return trimPlate(plate)
end

-- Pretty vehicle label: config override > framework shared data > GTA labels
---@param model string | number
function Nex.Bridge.Client.GetVehicleLabel(model)
  local hash = convertModelToHash(model)

  local override = Nex.Config.VehicleLabels[model] or Nex.Config.VehicleLabels[tostring(hash)]
  if override then return override end

  if Nex.Config.Framework == "QBCore" and type(model) == "string" then
    local shared = QBCore.Shared.Vehicles and QBCore.Shared.Vehicles[model]
    if shared then return shared.brand .. " " .. shared.name end
  elseif Nex.Config.Framework == "Qbox" then
    local byHash = exports.qbx_core:GetVehiclesByHash()
    local shared = byHash and byHash[hash]
    if shared then return shared.brand .. " " .. shared.name end
  end

  local makeName = GetMakeNameFromVehicleModel(hash)
  local modelName = GetDisplayNameFromVehicleModel(hash)

  if makeName == "CARNOTFOUND" or modelName == "CARNOTFOUND" then
    return tostring(model)
  end

  local makeLabel = GetLabelText(makeName)
  local modelLabel = GetLabelText(modelName)

  if makeLabel == "NULL" and modelLabel == "NULL" then
    return (makeName or "") .. " " .. (modelName or "")
  elseif makeLabel == "NULL" then
    return modelLabel
  end

  return makeLabel .. " " .. modelLabel
end
