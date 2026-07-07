--
-- NEX Garages — speed-class lookup via fInitialDriveMaxFlatVel handling field.
--

local maxFlatCache = {}

---@param hash number
---@return number|nil
local function readMaxFlatFromProbe(hash)
  if not IsModelInCdimage(hash) then return nil end

  RequestModel(hash)
  local timeout = GetGameTimer() + 10000
  while not HasModelLoaded(hash) and GetGameTimer() < timeout do
    Wait(10)
  end
  if not HasModelLoaded(hash) then return nil end

  local probe = CreateVehicle(hash, 0.0, 0.0, -200.0, 0.0, false, false)
  if not DoesEntityExist(probe) then
    SetModelAsNoLongerNeeded(hash)
    return nil
  end

  FreezeEntityPosition(probe, true)
  SetEntityVisible(probe, false, false)
  SetEntityCollision(probe, false, false)

  local field = (GetVehicleClassConfig().handlingField or "fInitialDriveMaxFlatVel")
  local value = GetVehicleHandlingFloat(probe, "CHandlingData", field)

  DeleteVehicleEntity(probe)
  SetModelAsNoLongerNeeded(hash)

  return value
end

---@param model string|number
---@return number|nil
function GetVehicleMaxFlatVel(model)
  local hash = convertModelToHash(model)
  if maxFlatCache[hash] ~= nil then return maxFlatCache[hash] end

  local value = readMaxFlatFromProbe(hash)
  maxFlatCache[hash] = value
  return value
end

---@param modelOrVehicle string|number
---@return string|nil classId
function GetVehicleSpeedClass(modelOrVehicle)
  if not GetVehicleClassConfig().enabled then return nil end

  local modelName
  local maxFlat

  if type(modelOrVehicle) == "number" and DoesEntityExist(modelOrVehicle) then
    local field = (GetVehicleClassConfig().handlingField or "fInitialDriveMaxFlatVel")
    maxFlat = GetVehicleHandlingFloat(modelOrVehicle, "CHandlingData", field)
    modelName = GetEntityArchetypeName(modelOrVehicle)
  else
    modelName = type(modelOrVehicle) == "string" and modelOrVehicle or nil
    maxFlat = GetVehicleMaxFlatVel(modelOrVehicle)
  end

  return ResolveVehicleSpeedClass(modelName, maxFlat)
end

lib.callback.register("nex_garages:client:get-speed-class", function(model)
  return GetVehicleSpeedClass(model)
end)

lib.callback.register("nex_garages:client:get-speed-classes", function(models)
  local out = {}
  for _, model in ipairs(models or {}) do
    out[model] = GetVehicleSpeedClass(model)
  end
  return out
end)
