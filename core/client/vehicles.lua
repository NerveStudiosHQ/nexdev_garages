--
-- NEX Garages — vehicle helpers: stats capture/apply, class checks, closest vehicle.
--

-- GTA vehicle classes: 14 = boats, 15 = helicopters, 16 = planes
---@param vehicle integer
---@return "car"|"air"|"sea"
function GetGarageTypeOfVehicle(vehicle)
  local class = GetVehicleClass(vehicle)
  if class == 14 then return "sea" end
  if class == 15 or class == 16 then return "air" end
  return "car"
end

-- Collect everything we persist about a vehicle when storing/impounding it
---@param vehicle integer
---@return table stats { props, fuel, engine, body, damage }
function GetVehicleStatsForSave(vehicle)
  local props = false
  if Nex.Config.Spawning.savePropsOnStore then
    props = Nex.Bridge.Client.GetVehicleProperties(vehicle)
  end

  local fuel = round(Nex.Bridge.Client.VehicleGetFuel(vehicle) or 65, 1)
  local engine = round(GetVehicleEngineHealth(vehicle), 1)
  local body = round(GetVehicleBodyHealth(vehicle), 1)

  local damage = false
  if Nex.Config.Spawning.saveDamage and Nex.Config.Spawning.advancedDamage then
    damage = getVehicleDeformation(vehicle)
  end

  return {
    props = props,
    fuel = fuel,
    engine = engine,
    body = body,
    damage = damage
  }
end

-- Apply persisted stats onto a freshly spawned vehicle
---@param vehicle integer
---@param row table DB row
---@param props table|false
function ApplyVehicleStats(vehicle, row, props)
  if props then
    Nex.Bridge.Client.SetVehicleProperties(vehicle, props)
  end

  if row.plate then
    SetVehicleNumberPlateText(vehicle, row.plate)
  end

  local fuel = tonumber(row.fuel) or 65
  Nex.Bridge.Client.VehicleSetFuel(vehicle, fuel)

  if Nex.Config.Spawning.saveDamage then
    local engine = tonumber(row.engine)
    local body = tonumber(row.body)
    if engine then SetVehicleEngineHealth(vehicle, engine + 0.0) end
    if body then
      SetVehicleBodyHealth(vehicle, body + 0.0)
      SetVehicleDeformationFixed(vehicle)
    end

    if Nex.Config.Spawning.advancedDamage and row.damage and row.damage ~= "" then
      local ok, damageModel = pcall(json.decode, row.damage)
      if ok and type(damageModel) == "table" and damageModel.deformation then
        setVehicleDeformation(vehicle, damageModel)
      end
    end
  end
end

---@param maxDistance? number
---@return integer|false vehicle, number distance
function GetClosestVehicleToPed(maxDistance)
  maxDistance = maxDistance or 10.0
  local pedCoords = GetEntityCoords(cache.ped)

  if cache.vehicle then return cache.vehicle, 0.0 end

  local closest, closestDist = false, maxDistance + 1
  for _, vehicle in ipairs(GetGamePool("CVehicle")) do
    local dist = #(GetEntityCoords(vehicle) - pedCoords)
    if dist < closestDist then
      closest = vehicle
      closestDist = dist
    end
  end

  if not closest or closestDist > maxDistance then return false, closestDist end
  return closest, closestDist
end

-- Fully remove a vehicle entity (requesting control first for networked entities)
---@param vehicle integer
function DeleteVehicleEntity(vehicle)
  if not vehicle or not DoesEntityExist(vehicle) then return end

  NetworkRequestControlOfEntity(vehicle)
  local timeout = GetGameTimer() + 2000
  while not NetworkHasControlOfEntity(vehicle) and GetGameTimer() < timeout do
    Wait(25)
  end

  SetEntityAsMissionEntity(vehicle, true, true)
  DeleteVehicle(vehicle)
  if DoesEntityExist(vehicle) then DeleteEntity(vehicle) end
end

-- Scale a DB health value (0-1000) to UI percent (0-100)
---@param value number|string|nil
---@return integer
function HealthToPercent(value)
  local num = tonumber(value)
  if not num then return 100 end
  return math.max(0, math.min(100, round(num / 10)))
end

-- Best display name for a vehicle row (nickname > configured label > GTA label)
---@param row table
---@return string
function GetRowDisplayName(row)
  if row.nickname and row.nickname ~= "" then return row.nickname end
  local model = Nex.Bridge.Client.GetModelColumn(row)
  if not model then return "Unknown" end
  return Nex.Bridge.Client.GetVehicleLabel(model)
end
