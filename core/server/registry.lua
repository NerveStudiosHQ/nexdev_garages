--
-- NEX Garages — garage registry: merges config locations, DB private garages
-- and garages registered at runtime by third-party resources (housing scripts etc).
--

Nex.Garages = {} -- garageId -> definition

local function registryVehicleClasses(garage, section)
  return ResolveGarageVehicleClasses(garage, section)
end

local function registerConfigGarages()
  local public = Nex.Config.PublicGarages
  for garageId, garage in pairs(public.locations or {}) do
    Nex.Garages[garageId] = {
      coords = garage.coords,
      spawn = garage.spawn,
      distance = garage.distance or 15,
      type = garage.type or "car",
      garageType = "personal",
      hideBlip = garage.hideBlip or not public.showBlips,
      blip = garage.blip,
      hideMarkers = garage.hideMarkers,
      markers = garage.markers,
      uniqueBlips = public.uniqueBlips,
      uniqueLocations = public.uniqueLocations,
      vehicleClasses = registryVehicleClasses(garage, public),
      maxVehicles = garage.maxVehicles,
      storeFee = garage.storeFee,
      registered = true
    }
  end

  local jobs = Nex.Config.JobGarages
  for garageId, garage in pairs(jobs.locations or {}) do
    Nex.Garages[garageId] = {
      coords = garage.coords,
      spawn = garage.spawn,
      distance = garage.distance or 15,
      type = garage.type or "car",
      garageType = "job",
      job = garage.job or {},
      vehiclesType = garage.vehiclesType or "owned",
      showLiveriesExtrasMenu = garage.showLiveriesExtrasMenu or false,
      vehicles = garage.vehicles or {},
      hideBlip = garage.hideBlip or not jobs.showBlips,
      blip = garage.blip,
      hideMarkers = garage.hideMarkers,
      markers = garage.markers,
      uniqueBlips = jobs.uniqueBlips,
      uniqueLocations = jobs.uniqueLocations,
      vehicleClasses = registryVehicleClasses(garage, jobs),
      maxVehicles = garage.maxVehicles,
      storeFee = garage.storeFee,
      registered = true
    }
  end

  local gangs = Nex.Config.GangGarages
  for garageId, garage in pairs(gangs.locations or {}) do
    Nex.Garages[garageId] = {
      coords = garage.coords,
      spawn = garage.spawn,
      distance = garage.distance or 15,
      type = garage.type or "car",
      garageType = "gang",
      gang = garage.gang or {},
      vehiclesType = garage.vehiclesType or "personal",
      hideBlip = garage.hideBlip or not gangs.showBlips,
      blip = garage.blip,
      hideMarkers = garage.hideMarkers,
      markers = garage.markers,
      uniqueBlips = gangs.uniqueBlips,
      uniqueLocations = gangs.uniqueLocations,
      vehicleClasses = registryVehicleClasses(garage, gangs),
      maxVehicles = garage.maxVehicles,
      storeFee = garage.storeFee,
      registered = true
    }
  end

  local impound = Nex.Config.Impound
  for garageId, garage in pairs(impound.locations or {}) do
    Nex.Garages[garageId] = {
      coords = garage.coords,
      spawn = garage.spawn,
      distance = garage.distance or 15,
      type = garage.type or "car",
      garageType = "impound",
      job = garage.job or {},
      hideBlip = garage.hideBlip or not impound.showBlips,
      blip = garage.blip,
      hideMarkers = garage.hideMarkers,
      markers = garage.markers,
      uniqueBlips = impound.uniqueBlips,
      uniqueLocations = true,
      vehicleClasses = registryVehicleClasses(garage, impound),
      registered = true
    }
  end
end

--
-- Private garages (player_priv_garages)
--

Nex.PrivateGarages = {} -- id -> { id, name, type, coords, distance, owners }

---@param row table DB row
local function privGarageFromRow(row)
  local ok, owners = pcall(json.decode, row.owners or "[]")
  if not ok or type(owners) ~= "table" then owners = {} end

  return {
    id = row.id,
    name = row.name,
    type = row.type or "car",
    coords = { x = row.x + 0.0, y = row.y + 0.0, z = row.z + 0.0, h = row.h + 0.0 },
    distance = row.distance or 10,
    owners = owners
  }
end

function LoadPrivateGarages()
  Nex.PrivateGarages = {}
  local rows = MySQL.query.await("SELECT * FROM player_priv_garages") or {}
  for _, row in ipairs(rows) do
    Nex.PrivateGarages[row.id] = privGarageFromRow(row)
  end
end

---@param identifier string
---@return table[] garages owned by this player
function GetPrivateGaragesForPlayer(identifier)
  local owned = {}
  for _, garage in pairs(Nex.PrivateGarages) do
    for _, owner in ipairs(garage.owners) do
      if owner.identifier == identifier then
        owned[#owned + 1] = garage
        break
      end
    end
  end
  return owned
end

--
-- Registry access
--

---@param garageId string
---@return table|nil
function GetGarage(garageId)
  local garage = Nex.Garages[garageId]
  if garage then return garage end

  -- Private garages are addressed by name
  for _, priv in pairs(Nex.PrivateGarages) do
    if priv.name == garageId then
      return {
        coords = vector3(priv.coords.x, priv.coords.y, priv.coords.z),
        spawn = vector4(priv.coords.x, priv.coords.y, priv.coords.z, priv.coords.h),
        distance = priv.distance,
        type = priv.type,
        garageType = "private",
        owners = priv.owners,
        hideBlip = Nex.Config.PrivateGarages.hideBlips,
        blip = Nex.Config.PrivateGarages.blip,
        hideMarkers = true,
        uniqueBlips = false,
        uniqueLocations = true,
        vehicleClasses = registryVehicleClasses(priv, Nex.Config.PrivateGarages),
        registered = true,
        privId = priv.id
      }
    end
  end

  return nil
end

-- Can this player use this garage (job/gang/ownership gates)?
---@param src integer
---@param garageId string
---@return boolean allowed, table|nil garage
function IsGarageAccessibleToPlayer(src, garageId)
  local garage = GetGarage(garageId)
  if not garage then return false, nil end

  if garage.garageType == "job" then
    local job = Nex.Bridge.Server.GetPlayerJob(src)
    if not job or not tableContains(garage.job, job.name) then return false, garage end
  elseif garage.garageType == "gang" then
    local okGang, gang = pcall(Nex.Bridge.Server.GetPlayerGang, src)
    if not okGang or not gang or not gang.name or not tableContains(garage.gang, gang.name) then return false, garage end
  elseif garage.garageType == "private" then
    local identifier = Nex.Bridge.Server.GetPlayerIdentifier(src)
    local isOwner = false
    for _, owner in ipairs(garage.owners or {}) do
      if owner.identifier == identifier then isOwner = true break end
    end
    if not isOwner then return false, garage end
  end

  return true, garage
end

-- Is this player job-whitelisted at this impound lot?
---@param src integer
---@param garage table
---@return boolean
function IsImpoundWhitelisted(src, garage)
  if not garage or garage.garageType ~= "impound" then return false end
  local job = Nex.Bridge.Server.GetPlayerJob(src)
  return job and tableContains(garage.job or {}, job.name) or false
end

--
-- Available locations callback (drives client blips/zones)
--

lib.callback.register("nexdev_garages:server:get-available-garage-locations", function(src)
  local available = {}

  for garageId, garage in pairs(Nex.Garages) do
    local include = true

    if garage.garageType == "job" then
      local job = Nex.Bridge.Server.GetPlayerJob(src)
      include = job and tableContains(garage.job, job.name) or false
    elseif garage.garageType == "gang" then
      local okGang, gang = pcall(Nex.Bridge.Server.GetPlayerGang, src)
      include = (okGang and gang and gang.name and tableContains(garage.gang, gang.name)) or false
    end

    if include then
      available[garageId] = {
        coords = garage.coords,
        spawn = garage.spawn,
        distance = garage.distance,
        type = garage.type,
        garageType = garage.garageType,
        vehiclesType = garage.vehiclesType,
        vehicleClasses = garage.vehicleClasses,
        hideBlip = garage.hideBlip,
        blip = garage.blip,
        hideMarkers = garage.hideMarkers,
        markers = garage.markers,
        uniqueBlips = garage.uniqueBlips
      }
    end
  end

  -- Player's own private garages
  local identifier = Nex.Bridge.Server.GetPlayerIdentifier(src)
  if identifier then
    for _, priv in ipairs(GetPrivateGaragesForPlayer(identifier)) do
      local full = GetGarage(priv.name)
      available[priv.name] = {
        coords = vector3(priv.coords.x, priv.coords.y, priv.coords.z),
        spawn = vector4(priv.coords.x, priv.coords.y, priv.coords.z, priv.coords.h),
        distance = priv.distance,
        type = priv.type,
        garageType = "private",
        vehicleClasses = full and full.vehicleClasses or nil,
        hideBlip = Nex.Config.PrivateGarages.hideBlips,
        blip = Nex.Config.PrivateGarages.blip,
        hideMarkers = true,
        uniqueBlips = false
      }
    end
  end

  return available
end)

--
-- Third-party integration (housing scripts etc.)
--

---@param garageId string
---@param data table { coords, spawn, distance?, type?, garageType? }
local function addExternalGarage(garageId, data)
  if not garageId or not data or not data.coords then return false end

  Nex.Garages[garageId] = {
    coords = data.coords,
    spawn = data.spawn or data.coords,
    distance = data.distance or 15,
    type = data.type or "car",
    garageType = data.garageType or "personal",
    job = data.job,
    gang = data.gang,
    hideBlip = data.hideBlip ~= false,
    blip = data.blip or { id = 357, color = 0, scale = 0.7 },
    hideMarkers = data.hideMarkers ~= false,
    markers = data.markers,
    uniqueBlips = false,
    uniqueLocations = true,
    registered = false -- see Nex.Config.Transfers.blockUnregisteredGarages
  }

  Nex.Garages[garageId].vehicleClasses = registryVehicleClasses(data, nil)

  TriggerClientEvent("nexdev_garages:client:update-blips-text-uis", -1)
  return true
end

RegisterNetEvent("nexdev_garages:server:add-garage", function(garageId, data)
  -- Server-side resources only; block players triggering this over the network
  if source and source > 0 then return end
  addExternalGarage(garageId, data)
end)

RegisterNetEvent("nexdev_garages:server:remove-garage", function(garageId)
  if source and source > 0 then return end
  if Nex.Garages[garageId] and not Nex.Garages[garageId].registered then
    Nex.Garages[garageId] = nil
    TriggerClientEvent("nexdev_garages:client:update-blips-text-uis", -1)
  end
end)

exports("AddGarage", addExternalGarage)
exports("RemoveGarage", function(garageId)
  if Nex.Garages[garageId] then
    Nex.Garages[garageId] = nil
    TriggerClientEvent("nexdev_garages:client:update-blips-text-uis", -1)
    return true
  end
  return false
end)

--
-- Init
--

function ReloadGarageRegistry()
  Nex.Garages = {}
  registerConfigGarages()
  RegisterCustomGarages()
end

CreateThread(function()
  registerConfigGarages()
  Wait(1000) -- let core/server/setup.lua create tables first on fresh installs
  LoadPrivateGarages()
  LoadCustomGarages()
  RegisterCustomGarages()
end)
