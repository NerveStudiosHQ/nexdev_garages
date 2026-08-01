--
-- NEX.dev Garages — speed-class lookup via fInitialDriveMaxFlatVel handling field.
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

---@param modelOrVehicle string|number model name, model hash, or live entity handle
---@param isEntity? boolean set true only when passing a live vehicle entity handle
---@return string|nil classId
function GetVehicleSpeedClass(modelOrVehicle, isEntity)
  if not GetVehicleClassConfig().enabled then return nil end

  local modelName
  local maxFlat

  -- A joaat model hash is a full 32-bit number; passing it to DoesEntityExist
  -- makes the native index past the script-guid pool and hard-crash (access
  -- violation). Only probe the entity path when the caller confirms this is a
  -- real handle — model lookups must never touch the native.
  if isEntity and type(modelOrVehicle) == "number" and DoesEntityExist(modelOrVehicle) then
    local field = (GetVehicleClassConfig().handlingField or "fInitialDriveMaxFlatVel")
    maxFlat = GetVehicleHandlingFloat(modelOrVehicle, "CHandlingData", field)
    modelName = GetEntityArchetypeName(modelOrVehicle)
  else
    modelName = type(modelOrVehicle) == "string" and modelOrVehicle or nil
    maxFlat = GetVehicleMaxFlatVel(modelOrVehicle)
  end

  return ResolveVehicleSpeedClass(modelName, maxFlat)
end

lib.callback.register("nexdev_garages:client:classes-resolve", function(model)
  return GetVehicleSpeedClass(model)
end)

lib.callback.register("nexdev_garages:client:classes-resolve-many", function(models)
  local out = {}
  for _, model in ipairs(models or {}) do
    out[model] = GetVehicleSpeedClass(model)
  end
  return out
end)
