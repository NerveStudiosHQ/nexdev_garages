--
-- NEX.dev Garages — spawning support: server-setter creation, spawner plates, job spawner lists.
--

-- Server-setter spawn path (Nex.Config.Spawning.useServerSetter)
-- Requires a short-lived spawn authorization created by takeout / job spawner.
lib.callback.register("nexdev_garages:server:spawner-spawn", function(src, model, point, vehicleType)
  if type(point) ~= "table" and type(point) ~= "vector3" and type(point) ~= "vector4" then
    return false
  end

  if not Nex.Security.ConsumeSpawnAuth(src, model, point) then
    return false
  end

  local hash = type(model) == "number" and model or joaat(model)
  local vehicle = CreateVehicleServerSetter(hash, vehicleType or "automobile", point.x, point.y, point.z, point.w or 0.0)

  local timeout = os.clock() + 5.0
  while not DoesEntityExist(vehicle) and os.clock() < timeout do
    Wait(25)
  end

  if not DoesEntityExist(vehicle) then return false end
  return NetworkGetNetworkIdFromEntity(vehicle)
end)

--
-- Spawner plates (job garage "spawner" vehicles)
--

local PLATE_CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"

local function randomPlateChars(length)
  local out = {}
  for i = 1, length do
    local idx = math.random(1, #PLATE_CHARS)
    out[i] = PLATE_CHARS:sub(idx, idx)
  end
  return table.concat(out)
end

-- Builds a plate no vehicle row is using yet. Falls back to the last attempt
-- after 25 tries — callers that must not collide re-check with PlateExists.
---@param prefix? string up to 6 leading characters
---@return string plate
function Nex.GeneratePlate(prefix)
  local plate

  for _ = 1, 25 do
    if prefix and type(prefix) == "string" and prefix ~= "" then
      local prefixUpper = prefix:upper():sub(1, 6)
      plate = prefixUpper .. randomPlateChars(8 - #prefixUpper)
    else
      plate = randomPlateChars(8)
    end

    if not Nex.DB.PlateExists(plate) then
      return plate
    end
  end

  return plate
end

lib.callback.register("nexdev_garages:server:spawner-plate", function(src, prefix)
  -- Only for players currently at a job spawner they can access
  local allowed = false
  for garageId, garage in pairs(Nex.Garages or {}) do
    if garage.garageType == "job" and garage.vehiclesType == "spawner" then
      local ok = IsGarageAccessibleToPlayer(src, garageId)
      if ok and Nex.Security.IsPlayerNearGarage(src, garage) then
        allowed = true
        break
      end
    end
  end
  if not allowed then return false end

  return Nex.GeneratePlate(prefix)
end)

--
-- Job spawner lists
--

---@param src integer
---@param garageId string
---@return table|nil garage, number grade
local function getSpawnerGarage(src, garageId)
  local allowed, garage = IsGarageAccessibleToPlayer(src, garageId)
  if not allowed or not garage then return nil, 0 end
  if garage.garageType ~= "job" or garage.vehiclesType ~= "spawner" then return nil, 0 end
  if not Nex.Security.IsPlayerNearGarage(src, garage) then return nil, 0 end

  local job = Nex.Bridge.Server.GetPlayerJob(src)
  return garage, job and job.grade or 0
end

lib.callback.register("nexdev_garages:server:spawner-fetch", function(src, garageId)
  local garage, grade = getSpawnerGarage(src, garageId)
  if not garage then return false end

  local vehicles = {}
  for index, entry in ipairs(garage.vehicles or {}) do
    vehicles[#vehicles + 1] = {
      index = index,
      model = entry.model,
      nickname = entry.nickname,
      plate = entry.plate,
      minJobGrade = entry.minJobGrade or 0,
      locked = (entry.minJobGrade or 0) > grade,
      livery = entry.livery,
      extras = entry.extras or {},
      hasSetupMenu = garage.showLiveriesExtrasMenu or false
    }
  end

  return { vehicles = vehicles }
end)

lib.callback.register("nexdev_garages:server:spawner-entry", function(src, garageId, index)
  local garage, grade = getSpawnerGarage(src, garageId)
  if not garage then return false end

  local entry = (garage.vehicles or {})[tonumber(index)]
  if not entry then return false end
  if (entry.minJobGrade or 0) > grade then return false end

  Nex.Security.AuthorizeSpawn(src, {
    model = entry.model,
    garageId = garageId,
    kind = "spawner",
  })

  return entry
end)
