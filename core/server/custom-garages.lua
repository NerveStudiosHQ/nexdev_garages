--
-- NEX Garages — in-game garage creator: admin command + CRUD callbacks.
--

Nex.CustomGarages = {} -- id -> definition

local findConfigGarageByName

---@param value any
---@param default? boolean
---@return boolean
local function dbBool(value, default)
  if value == nil then return default == true end
  if value == true or value == 1 or value == "1" then return true end
  if value == false or value == 0 or value == "0" then return false end
  return default == true
end

---@param row table DB row
local function customGarageFromRow(row)
  local ok, restrictions = pcall(json.decode, row.restrictions or "[]")
  if not ok or type(restrictions) ~= "table" then restrictions = {} end

  local okClasses, vehicleClasses = pcall(json.decode, row.vehicle_classes or "[]")
  if not okClasses or type(vehicleClasses) ~= "table" then vehicleClasses = {} end

  return {
    id = row.id,
    name = row.name,
    garageType = row.garage_type or "personal",
    type = row.vehicle_type or "car",
    coords = { x = row.cx + 0.0, y = row.cy + 0.0, z = row.cz + 0.0 },
    spawn = { x = row.sx + 0.0, y = row.sy + 0.0, z = row.sz + 0.0, h = row.sh + 0.0 },
    distance = row.distance or 15,
    restrictions = restrictions,
    vehicleClasses = NormalizeVehicleClassList(vehicleClasses),
    showBlip = dbBool(row.show_blip, true),
    hideMarkers = dbBool(row.hide_markers, true),
    disabled = dbBool(row.disabled, false),
    blip = {
      id = tonumber(row.blip_id) or 357,
      color = tonumber(row.blip_color) or 0,
      scale = tonumber(row.blip_scale) or 0.7,
    },
    maxVehicles = tonumber(row.max_vehicles) or 0,
    storeFee = tonumber(row.store_fee) or 0,
  }
end

function LoadCustomGarages()
  Nex.CustomGarages = {}
  local rows = MySQL.query.await("SELECT * FROM nexdev_custom_garages") or {}
  for _, row in ipairs(rows) do
    Nex.CustomGarages[row.id] = customGarageFromRow(row)
  end
end

---@param garage table
---@return table registry entry
function CustomGarageToRegistry(garage)
  local cfg = Nex.Config.CustomGarages
  local garageType = garage.garageType or "personal"
  local vehicleType = garage.type or "car"
  local blip = garage.blip
  if not blip then
    blip = (cfg.blips and cfg.blips[vehicleType]) or { id = 357, color = 0, scale = 0.7 }
  end

  local entry = {
    coords = vector3(garage.coords.x, garage.coords.y, garage.coords.z),
    spawn = vector4(garage.spawn.x, garage.spawn.y, garage.spawn.z, garage.spawn.h or 0.0),
    distance = garage.distance or 15,
    type = vehicleType,
    garageType = garageType,
    hideBlip = not garage.showBlip or cfg.showBlips == false,
    blip = blip,
    hideMarkers = garage.hideMarkers ~= false and cfg.hideMarkers ~= false,
    uniqueBlips = false,
    uniqueLocations = true,
    registered = true,
    customId = garage.id,
    maxVehicles = garage.maxVehicles or 0,
    storeFee = garage.storeFee or 0,
    vehicleClasses = (function()
      local explicit = NormalizeVehicleClassList(garage.vehicleClasses or {})
      if #explicit > 0 then return explicit end

      local configSource = findConfigGarageByName(garage.name)
      if configSource and configSource.vehicleClasses and #configSource.vehicleClasses > 0 then
        return configSource.vehicleClasses
      end

      return ResolveGarageVehicleClassesByType(garage, garageType)
    end)(),
  }

  if garageType == "job" then
    entry.job = garage.restrictions or {}
    local configSource = findConfigGarageByName(garage.name)
    if configSource and configSource.vehiclesType == "spawner" then
      entry.vehiclesType = "spawner"
      entry.vehicles = configSource.vehicles or {}
      entry.showLiveriesExtrasMenu = configSource.showLiveriesExtrasMenu or false
    else
      entry.vehiclesType = garage.vehiclesType or "owned"
      if garage.vehicles then entry.vehicles = garage.vehicles end
      if garage.showLiveriesExtrasMenu ~= nil then entry.showLiveriesExtrasMenu = garage.showLiveriesExtrasMenu end
    end
  elseif garageType == "gang" then
    entry.gang = garage.restrictions or {}
    entry.vehiclesType = "personal"
  elseif garageType == "impound" then
    entry.job = garage.restrictions or {}
  end

  return entry
end

function RegisterCustomGarages()
  for _, garage in pairs(Nex.CustomGarages) do
    if garage.disabled then
      Nex.Garages[garage.name] = nil
    else
      Nex.Garages[garage.name] = CustomGarageToRegistry(garage)
    end
  end
end

---@param src integer
---@return boolean
local function canManageCustomGarages(src)
  local cfg = Nex.Config.CustomGarages or {}

  if Nex.Bridge.Server.IsInGroup(src, cfg.allowedGroups or {}) then return true end

  local job = Nex.Bridge.Server.GetPlayerJob(src)
  return job and tableContains(cfg.jobRestriction or {}, job.name) or false
end

local function namedListFromTable(tbl, nameKey)
  local list = {}
  if type(tbl) ~= "table" then return list end

  for key, value in pairs(tbl) do
    local name = nameKey and value[nameKey] or key
    if type(name) == "string" and name ~= "" then
      list[#list + 1] = {
        name = name,
        label = (type(value) == "table" and value.label) or name
      }
    end
  end

  table.sort(list, function(a, b) return a.name < b.name end)
  return list
end

local function jobsPayload()
  return namedListFromTable(Nex.Bridge.Server.GetJobs())
end

local function gangsPayload()
  local ok, gangs = pcall(Nex.Bridge.Server.GetGangs)
  if not ok or not gangs then return {} end
  if gangs[1] and gangs[1].name then
    return namedListFromTable(gangs, "name")
  end
  return namedListFromTable(gangs)
end

local function vehicleClassesPayload()
  local cfg = Nex.Config.VehicleClasses or {}
  if not cfg.enabled then
    return { enabled = false, tiers = {} }
  end

  local tiers = {}
  for _, tier in ipairs(cfg.tiers or {}) do
    tiers[#tiers + 1] = {
      id = tier.id,
      label = tier.label or tier.id,
      min = tier.min,
      max = tier.max,
    }
  end

  return { enabled = true, tiers = tiers }
end

---@param name string
---@param excludeId? number
---@return boolean
local function garageNameTaken(name, excludeId)
  for _, garage in pairs(Nex.PrivateGarages) do
    if garage.name == name then return true end
  end

  for _, garage in pairs(Nex.CustomGarages) do
    if garage.name == name and garage.id ~= excludeId then return true end
  end

  return false
end

local function defaultBlipForType(vehicleType)
  local blips = Nex.Config.CustomGarages.blips or {}
  return blips[vehicleType] or blips.car or { id = 357, color = 0, scale = 0.7 }
end

local function spawnFromConfig(spawn)
  if not spawn then return { x = 0.0, y = 0.0, z = 0.0, h = 0.0 } end

  if spawn.x then
    return {
      x = spawn.x + 0.0,
      y = spawn.y + 0.0,
      z = spawn.z + 0.0,
      h = (spawn.w or spawn.h or 0.0) + 0.0,
    }
  end

  local first = spawn[1]
  if first and first.x then
    return {
      x = first.x + 0.0,
      y = first.y + 0.0,
      z = first.z + 0.0,
      h = (first.w or first.h or 0.0) + 0.0,
    }
  end

  return { x = 0.0, y = 0.0, z = 0.0, h = 0.0 }
end

local function configGarageEntry(name, garage, garageType, section)
  local restrictions = {}
  if garageType == "job" or garageType == "impound" then
    restrictions = garage.job or {}
  elseif garageType == "gang" then
    restrictions = garage.gang or {}
  end

  local hideBlip = garage.hideBlip or not section.showBlips
  local blip = garage.blip or defaultBlipForType(garage.type or "car")

  return {
    name = name,
    garageType = garageType,
    type = garage.type or "car",
    coords = { x = garage.coords.x + 0.0, y = garage.coords.y + 0.0, z = garage.coords.z + 0.0 },
    spawn = spawnFromConfig(garage.spawn),
    distance = garage.distance or 15,
    restrictions = restrictions,
    vehicleClasses = ResolveGarageVehicleClasses(garage, section) or {},
    showBlip = not hideBlip,
    hideMarkers = garage.hideMarkers ~= false,
    vehiclesType = garage.vehiclesType,
    vehicles = garage.vehicles,
    showLiveriesExtrasMenu = garage.showLiveriesExtrasMenu,
    blip = {
      id = tonumber(blip.id) or 357,
      color = tonumber(blip.color) or 0,
      scale = tonumber(blip.scale) or 0.7,
    },
    source = "config",
  }
end

local function configGaragesForAdmin()
  local list = {}
  local sections = {
    { cfg = Nex.Config.PublicGarages, garageType = "personal" },
    { cfg = Nex.Config.JobGarages, garageType = "job" },
    { cfg = Nex.Config.GangGarages, garageType = "gang" },
    { cfg = Nex.Config.Impound, garageType = "impound" },
  }

  for _, section in ipairs(sections) do
    if section.cfg and section.cfg.locations then
      for name, garage in pairs(section.cfg.locations) do
        list[#list + 1] = configGarageEntry(name, garage, section.garageType, section.cfg)
      end
    end
  end

  table.sort(list, function(a, b) return a.name < b.name end)
  return list
end

function findConfigGarageByName(name)
  for _, garage in ipairs(configGaragesForAdmin()) do
    if garage.name == name then return garage end
  end
end

local function allGaragesForAdmin()
  local byName = {}

  for _, garage in ipairs(configGaragesForAdmin()) do
    byName[garage.name] = garage
  end

  for _, garage in pairs(Nex.CustomGarages) do
    local entry = {}
    for key, value in pairs(garage) do entry[key] = value end

    if garage.disabled then
      entry.source = "hidden"
      entry.hidden = true
      byName[garage.name] = entry
    else
      entry.source = byName[garage.name] and "override" or "custom"
      byName[garage.name] = entry
    end
  end

  local list = {}
  for _, garage in pairs(byName) do
    if not garage.vehicleClasses or #garage.vehicleClasses == 0 then
      garage.vehicleClasses = ResolveGarageVehicleClassesByType(garage, garage.garageType) or {}
    end
    list[#list + 1] = garage
  end

  table.sort(list, function(a, b) return a.name < b.name end)
  return list
end

RegisterCommand(Nex.Config.CustomGarages.command or Nex.Config.Commands.manageGarages or "garagesadmin", function(source)
  local src = source
  if src <= 0 then return end

  if not canManageCustomGarages(src) then
    return Nex.Bridge.Server.Notify(src, Locale.commandPermissionsError, "error")
  end

  TriggerClientEvent("nexdev_garages:client:open-custom-garages", src, allGaragesForAdmin(), jobsPayload(), gangsPayload(), vehicleClassesPayload())
end, false)

lib.callback.register("nexdev_garages:server:custom-garage-save", function(src, data)
  if not canManageCustomGarages(src) then
    return { ok = false, notice = Locale.commandPermissionsError }
  end

  local name = tostring(data.name or ""):sub(1, 100)
  if name == "" then return { ok = false } end

  if Nex.ContainsBlacklistedWord(name) then
    return { ok = false, notice = Locale.blacklistedWordError }
  end

  local existingId = data.id and tonumber(data.id)
  local configName = data.configName and tostring(data.configName) or nil

  if configName and configName ~= name then
    return { ok = false, notice = Locale.configGarageRenameError }
  end

  if garageNameTaken(name, existingId) then
    return { ok = false, notice = Locale.garageNameExistsError }
  end

  local coords = data.coords or {}
  local spawn = data.spawn or coords
  if not coords.x or not spawn.x then return { ok = false } end

  local garageType = data.garageType
  if garageType ~= "job" and garageType ~= "gang" and garageType ~= "impound" then garageType = "personal" end

  local vehicleType = data.type
  if vehicleType ~= "car" and vehicleType ~= "air" and vehicleType ~= "sea" then vehicleType = "car" end

  local restrictions = {}
  for _, entry in ipairs(data.restrictions or {}) do
    local restriction = type(entry) == "table" and entry.name or entry
    if type(restriction) == "string" and restriction ~= "" then
      restrictions[#restrictions + 1] = restriction
    end
  end

  if (garageType == "job" or garageType == "gang" or garageType == "impound") and #restrictions == 0 then
    return { ok = false, notice = Locale.customGarageRestrictionRequired }
  end

  local distance = math.max(5, tonumber(data.distance) or 15)
  local showBlip = data.showBlip ~= false
  local hideMarkers = data.hideMarkers ~= false
  local vehicleClasses = NormalizeVehicleClassList(data.vehicleClasses or {})
  local maxVehicles = math.max(0, tonumber(data.maxVehicles) or 0)
  local storeFee = math.max(0, tonumber(data.storeFee) or 0)
  local blip = defaultBlipForType(vehicleType)
  local oldName

  if existingId then
    local existing = Nex.CustomGarages[existingId]
    if not existing then return { ok = false } end
    oldName = existing.name

    MySQL.update.await(
      [[UPDATE nexdev_custom_garages
        SET name = ?, garage_type = ?, vehicle_type = ?, cx = ?, cy = ?, cz = ?,
            sx = ?, sy = ?, sz = ?, sh = ?, distance = ?, restrictions = ?, vehicle_classes = ?,
            show_blip = ?, hide_markers = ?, blip_id = ?, blip_color = ?, blip_scale = ?,
            max_vehicles = ?, store_fee = ?, disabled = 0
        WHERE id = ?]],
      {
        name, garageType, vehicleType,
        coords.x, coords.y, coords.z,
        spawn.x, spawn.y, spawn.z, spawn.h or 0.0,
        distance, json.encode(restrictions), json.encode(vehicleClasses),
        showBlip and 1 or 0, hideMarkers and 1 or 0,
        blip.id, blip.color, blip.scale,
        maxVehicles, storeFee,
        existing.id
      }
    )
  else
    MySQL.insert.await(
      [[INSERT INTO nexdev_custom_garages
        (name, garage_type, vehicle_type, cx, cy, cz, sx, sy, sz, sh, distance, restrictions, vehicle_classes, show_blip, hide_markers, blip_id, blip_color, blip_scale, max_vehicles, store_fee, disabled)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0)]],
      {
        name, garageType, vehicleType,
        coords.x, coords.y, coords.z,
        spawn.x, spawn.y, spawn.z, spawn.h or 0.0,
        distance, json.encode(restrictions), json.encode(vehicleClasses),
        showBlip and 1 or 0, hideMarkers and 1 or 0,
        blip.id, blip.color, blip.scale,
        maxVehicles, storeFee
      }
    )
  end

  if oldName and oldName ~= name then
    MySQL.update.await(
      ("UPDATE %s SET garage_id = ? WHERE garage_id = ?"):format(Nex.Bridge.VehiclesTable),
      { name, oldName }
    )
    if Nex.Garages[oldName] and Nex.Garages[oldName].customId then
      Nex.Garages[oldName] = nil
    end
  end

  LoadCustomGarages()
  ReloadGarageRegistry()
  TriggerClientEvent("nexdev_garages:client:update-blips-text-uis", -1)

  sendWebhook(src, Nex.Webhooks.CustomGarages, existingId and "Garage Updated" or "Garage Created", "success", {
    { key = "Name", value = name },
    { key = "Type", value = garageType },
    { key = "Vehicle Type", value = vehicleType }
  })

  return { ok = true, garages = allGaragesForAdmin() }
end)

lib.callback.register("nexdev_garages:server:custom-garage-delete", function(src, data)
  if not canManageCustomGarages(src) then
    return { ok = false, notice = Locale.commandPermissionsError }
  end

  data = data or {}

  if data.hideConfig and data.name then
    local configEntry = findConfigGarageByName(tostring(data.name))
    if not configEntry then return { ok = false } end

    local existing
    for _, garage in pairs(Nex.CustomGarages) do
      if garage.name == configEntry.name then existing = garage break end
    end

    if existing then
      MySQL.update.await("UPDATE nexdev_custom_garages SET disabled = 1 WHERE id = ?", { existing.id })
    else
      MySQL.insert.await(
        [[INSERT INTO nexdev_custom_garages
          (name, garage_type, vehicle_type, cx, cy, cz, sx, sy, sz, sh, distance, restrictions, show_blip, hide_markers, blip_id, blip_color, blip_scale, disabled)
          VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 1)]],
        {
          configEntry.name, configEntry.garageType, configEntry.type,
          configEntry.coords.x, configEntry.coords.y, configEntry.coords.z,
          configEntry.spawn.x, configEntry.spawn.y, configEntry.spawn.z, configEntry.spawn.h or 0.0,
          configEntry.distance, json.encode(configEntry.restrictions or {}),
          configEntry.showBlip and 1 or 0, configEntry.hideMarkers and 1 or 0,
          configEntry.blip.id, configEntry.blip.color, configEntry.blip.scale
        }
      )
    end

    LoadCustomGarages()
    ReloadGarageRegistry()
    TriggerClientEvent("nexdev_garages:client:update-blips-text-uis", -1)

    sendWebhook(src, Nex.Webhooks.CustomGarages, "Config Garage Hidden", "danger", {
      { key = "Name", value = configEntry.name }
    })

    return { ok = true, garages = allGaragesForAdmin() }
  end

  local garage = data.id and Nex.CustomGarages[tonumber(data.id)]
  if not garage then return { ok = false } end

  MySQL.update.await("DELETE FROM nexdev_custom_garages WHERE id = ?", { garage.id })

  LoadCustomGarages()
  ReloadGarageRegistry()
  TriggerClientEvent("nexdev_garages:client:update-blips-text-uis", -1)

  sendWebhook(src, Nex.Webhooks.CustomGarages, data.restore and "Garage Restored" or "Garage Deleted", "danger", {
    { key = "Name", value = garage.name }
  })

  return { ok = true, garages = allGaragesForAdmin() }
end)

---@param exportList table[]
---@return boolean ok, string path
local function writeCustomGarageExportFile(exportList)
  local cfg = Nex.Config.CustomGarages or {}
  local relPath = tostring(cfg.exportPath or "data/custom-garages-export.json")
  if relPath == "" then relPath = "data/custom-garages-export.json" end

  local payload = {
    exportedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
    count = #exportList,
    garages = exportList,
  }

  local encoded = json.encode(payload)
  local okIndented, indented = pcall(json.encode, payload, { indent = true })
  if okIndented and type(indented) == "string" then
    encoded = indented
  end

  if type(encoded) ~= "string" or encoded == "" then
    debugPrint("custom-garage-export: failed to encode JSON")
    return false, relPath
  end

  local resource = GetCurrentResourceName()
  local saved = SaveResourceFile(resource, relPath, encoded, #encoded)

  -- Native returns a bool in docs but Lua often gets 1/0 — never compare with == true
  if saved then
    return true, relPath
  end

  debugPrint("custom-garage-export: SaveResourceFile failed for", relPath, "resource", resource)
  return false, relPath
end

lib.callback.register("nexdev_garages:server:custom-garage-export", function(src)
  if not canManageCustomGarages(src) then
    return { ok = false, notice = Locale.commandPermissionsError }
  end

  local exportList = {}
  for _, garage in pairs(Nex.CustomGarages) do
    if not garage.disabled then
      exportList[#exportList + 1] = {
        name = garage.name,
        garageType = garage.garageType,
        type = garage.type,
        coords = garage.coords,
        spawn = garage.spawn,
        distance = garage.distance,
        restrictions = garage.restrictions,
        vehicleClasses = garage.vehicleClasses,
        showBlip = garage.showBlip,
        hideMarkers = garage.hideMarkers,
        blip = garage.blip,
        maxVehicles = garage.maxVehicles or 0,
        storeFee = garage.storeFee or 0,
      }
    end
  end

  table.sort(exportList, function(a, b) return a.name < b.name end)

  local saved, relPath = writeCustomGarageExportFile(exportList)
  if not saved then
    return { ok = false, notice = Locale.customGarageExportFailed }
  end

  return {
    ok = true,
    garages = exportList,
    path = relPath,
    notice = localeFormat(Locale.customGarageExportSuccess, relPath),
  }
end)

lib.callback.register("nexdev_garages:server:custom-garage-import", function(src, payload)
  if not canManageCustomGarages(src) then
    return { ok = false, notice = Locale.commandPermissionsError }
  end

  if type(payload) ~= "table" or type(payload.garages) ~= "table" then
    return { ok = false, notice = Locale.customGarageImportInvalid }
  end

  local imported = 0
  for _, entry in ipairs(payload.garages) do
    local name = tostring(entry.name or "")
    if name ~= "" and not garageNameTaken(name, nil) and not Nex.ContainsBlacklistedWord(name) then
      local coords = entry.coords or {}
      local spawn = entry.spawn or coords
      if coords.x and spawn.x then
        local garageType = entry.garageType or "personal"
        local vehicleType = entry.type or "car"
        local blip = entry.blip or defaultBlipForType(vehicleType)

        MySQL.insert.await(
          [[INSERT INTO nexdev_custom_garages
            (name, garage_type, vehicle_type, cx, cy, cz, sx, sy, sz, sh, distance, restrictions, vehicle_classes,
             show_blip, hide_markers, blip_id, blip_color, blip_scale, max_vehicles, store_fee, disabled)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0)]],
          {
            name, garageType, vehicleType,
            coords.x, coords.y, coords.z,
            spawn.x, spawn.y, spawn.z, spawn.h or 0.0,
            math.max(5, tonumber(entry.distance) or 15),
            json.encode(entry.restrictions or {}),
            json.encode(NormalizeVehicleClassList(entry.vehicleClasses or {})),
            entry.showBlip ~= false and 1 or 0,
            entry.hideMarkers ~= false and 1 or 0,
            blip.id or 357, blip.color or 0, blip.scale or 0.7,
            math.max(0, tonumber(entry.maxVehicles) or 0),
            math.max(0, tonumber(entry.storeFee) or 0),
          }
        )
        imported = imported + 1
      end
    end
  end

  LoadCustomGarages()
  ReloadGarageRegistry()
  TriggerClientEvent("nexdev_garages:client:update-blips-text-uis", -1)

  Nex.Audit.Log(src, "import_garages", "", nil, { count = imported })

  return {
    ok = true,
    notice = localeFormat(Locale.customGarageImportSuccess, imported),
    garages = allGaragesForAdmin(),
  }
end)
