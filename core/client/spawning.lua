--
-- NEX Garages — vehicle spawning: spawn point selection + client/server-setter paths.
--

local SPAWN_CLEAR_RADIUS = 2.5

---@param spawn vector4|vector4[] single point or list of candidate points
---@return vector4 point
function FindFreeSpawnPoint(spawn)
  local points = spawn
  if type(spawn) ~= "table" or spawn.x then points = { spawn } end

  for _, point in ipairs(points) do
    if not IsAnyVehicleNearPoint(point.x, point.y, point.z, SPAWN_CLEAR_RADIUS) then
      return point
    end
  end

  return points[1]
end

---@param model string|number
---@return number|false hash
local function loadModel(model)
  local hash = convertModelToHash(model)
  if not IsModelInCdimage(hash) then return false end

  RequestModel(hash)
  local timeout = GetGameTimer() + 15000
  while not HasModelLoaded(hash) and GetGameTimer() < timeout do
    Wait(10)
  end

  if not HasModelLoaded(hash) then return false end
  return hash
end

-- Rough vehicle type for CreateVehicleServerSetter, derived from the class
---@param hash number
---@return string
local function serverSetterType(hash)
  local class = GetVehicleClassFromName(hash)
  if class == 8 or class == 13 then return "bike" end
  if class == 14 then return "boat" end
  if class == 15 then return "heli" end
  if class == 16 then return "plane" end
  return "automobile"
end

-- Spawn a vehicle at a point. Handles both the client CreateVehicle path and
-- Nex.Config.Spawning.useServerSetter (entity owned by the server from creation).
---@param model string|number
---@param point vector4
---@return integer|false vehicle
function SpawnVehicleAtPoint(model, point)
  if Nex.Config.Spawning.useServerSetter then
    local hash = convertModelToHash(model)
    local netId = lib.callback.await("nexdev_garages:server:spawn-vehicle", false, model, point, serverSetterType(hash))
    if not netId then return false end

    local timeout = GetGameTimer() + 10000
    while not NetworkDoesEntityExistWithNetworkId(netId) and GetGameTimer() < timeout do
      Wait(25)
    end

    local vehicle = NetworkGetEntityFromNetworkId(netId)
    if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) then return false end

    NetworkRequestControlOfEntity(vehicle)
    local ctrlTimeout = GetGameTimer() + 3000
    while not NetworkHasControlOfEntity(vehicle) and GetGameTimer() < ctrlTimeout do
      Wait(25)
    end

    return vehicle
  end

  local hash = loadModel(model)
  if not hash then return false end

  local vehicle = CreateVehicle(hash, point.x, point.y, point.z, point.w, true, false)
  local timeout = GetGameTimer() + 5000
  while not DoesEntityExist(vehicle) and GetGameTimer() < timeout do
    Wait(10)
  end
  if not DoesEntityExist(vehicle) then return false end

  SetModelAsNoLongerNeeded(hash)
  return vehicle
end

-- Full takeout spawn: point selection, props/damage application, keys, seating.
---@param row table vehicle DB row
---@param spawn vector4|vector4[]
---@param origin "personal"|"job"|"gang"
---@return integer|false vehicle
function SpawnOwnedVehicle(row, spawn, origin)
  local model = Nex.Bridge.Client.GetModelColumn(row)
  if not model then return false end

  local point = FindFreeSpawnPoint(spawn)
  local vehicle = SpawnVehicleAtPoint(model, point)
  if not vehicle then return false end

  SetEntityHeading(vehicle, point.w or 0.0)
  SetVehicleOnGroundProperly(vehicle)

  local props = Nex.Bridge.Client.GetModsColumn(row)
  ApplyVehicleStats(vehicle, row, props)

  local plate = row.plate and trimPlate(row.plate) or Nex.Bridge.Client.GetPlate(vehicle)
  Nex.Bridge.Client.VehicleGiveKeys(plate, vehicle, origin or "personal")

  if Nex.Mileage and Nex.Mileage.Start then
    Nex.Mileage.Start(plate, tonumber(row.garage_mileage) or tonumber(row.mileage) or 0)
  end

  if not Nex.Config.Spawning.dontPutPlayerInVehicle then
    TaskWarpPedIntoVehicle(cache.ped, vehicle, -1)
  end

  SetVehicleEngineOn(vehicle, true, true, false)

  return vehicle
end

-- Job garage spawner vehicles (fresh vehicle from config, no DB row)
---@param entry table config entry { model, plate, livery, extras, maxMods, nickname }
---@param spawn vector4|vector4[]
---@param livery? number
---@param extras? number[]
---@return integer|false vehicle
function SpawnJobVehicle(entry, spawn, livery, extras)
  local point = FindFreeSpawnPoint(spawn)
  local vehicle = SpawnVehicleAtPoint(entry.model, point)
  if not vehicle then return false end

  SetEntityHeading(vehicle, point.w or 0.0)
  SetVehicleOnGroundProperly(vehicle)

  -- Plate: configured prefix + random characters, or fully random
  local plate = lib.callback.await("nexdev_garages:server:generate-spawner-plate", false, entry.plate or false)
  if plate then SetVehicleNumberPlateText(vehicle, plate) end

  if entry.maxMods then
    SetVehicleModKit(vehicle, 0)
    for _, modType in ipairs({ 11, 12, 13, 15, 16 }) do -- engine, brakes, transmission, suspension, armor
      SetVehicleMod(vehicle, modType, GetNumVehicleMods(vehicle, modType) - 1, false)
    end
    ToggleVehicleMod(vehicle, 18, true) -- turbo
  end

  local appliedLivery = livery
  if appliedLivery == nil then appliedLivery = entry.livery end
  if appliedLivery ~= nil and appliedLivery ~= false then
    SetVehicleModKit(vehicle, 0)
    SetVehicleLivery(vehicle, appliedLivery)
    SetVehicleMod(vehicle, 48, appliedLivery, false)
  end

  local appliedExtras = extras or entry.extras or {}
  for extraId = 0, 20 do
    if DoesExtraExist(vehicle, extraId) then
      SetVehicleExtra(vehicle, extraId, tableContains(appliedExtras, extraId) and 0 or 1)
    end
  end

  Nex.Bridge.Client.VehicleSetFuel(vehicle, 100.0)
  Nex.Bridge.Client.VehicleGiveKeys(GetVehicleNumberPlateText(vehicle), vehicle, "job")

  if not Nex.Config.Spawning.dontPutPlayerInVehicle then
    TaskWarpPedIntoVehicle(cache.ped, vehicle, -1)
  end

  SetVehicleEngineOn(vehicle, true, true, false)

  return vehicle
end

-- Probe a model for its livery count + valid extras (used by the Vehicle Setup menu).
-- The vehicle is created far under the map, read, and deleted within a few frames.
---@param model string|number
---@return { liveries: number, extras: number[] }
function ProbeVehicleSetupOptions(model)
  local result = { liveries = 0, extras = {} }

  local hash = loadModel(model)
  if not hash then return result end

  local probe = CreateVehicle(hash, 0.0, 0.0, -200.0, 0.0, false, false)
  if not DoesEntityExist(probe) then return result end

  FreezeEntityPosition(probe, true)
  SetEntityVisible(probe, false, false)
  SetEntityCollision(probe, false, false)

  local liveries = GetVehicleLiveryCount(probe)
  if liveries and liveries > 0 then result.liveries = liveries end

  for extraId = 0, 20 do
    if DoesExtraExist(probe, extraId) then
      result.extras[#result.extras + 1] = extraId
    end
  end

  DeleteVehicleEntity(probe)
  SetModelAsNoLongerNeeded(hash)

  return result
end
