--
-- NEX.dev Garages — vehicle helpers: stats capture/apply, class checks, closest vehicle.
--

-- Garage type of a live entity: config override first, then the game class
---@param vehicle integer
---@return "car"|"air"|"sea"
function GetGarageTypeOfVehicle(vehicle)
  local override = VehicleTypeOverride(GetEntityArchetypeName(vehicle))
  if override then return override end

  return VehicleTypeFromClass(GetVehicleClass(vehicle))
end

-- Same answer from a spawn name or model hash. GetVehicleClassFromName reads the
-- archetype straight out of the cdimage, so nothing has to be loaded or spawned.
-- Unknown models fall back to "car" — a vehicle must never become invisible in
-- every garage just because its class could not be read.
---@param model string|number|nil|false
---@return "car"|"air"|"sea"
function GetGarageTypeOfModel(model)
  local override = VehicleTypeOverride(model)
  if override then return override end

  local key = VehicleModelKey(model)
  if key == nil then return "car" end

  local hash = convertModelToHash(key)
  if not IsModelInCdimage(hash) then return "car" end

  return VehicleTypeFromClass(GetVehicleClassFromName(hash))
end

-- The vehicle class natives are client-only, so the server resolves models it
-- has never seen by asking a client once and caching the answer.
--
-- Answers positionally: out[i] is the type of models[i]. Matching on the model
-- itself would be fragile, since ESX rows carry the model as a number.
lib.callback.register("nexdev_garages:client:vehicle-types-resolve", function(models)
  local out = {}
  for index = 1, #(models or {}) do
    out[index] = GetGarageTypeOfModel(models[index])
  end
  return out
end)

-- Admin /givevehicle: captures the vehicle the admin is driving so the row
-- written for the receiving player carries its real model, mods and condition.
-- The class comes off the live entity, which is more reliable than a model
-- lookup for addons.
lib.callback.register("nexdev_garages:client:vehicle-capture", function()
  local vehicle = cache.vehicle
  if not vehicle or vehicle == 0 then return false end
  if GetPedInVehicleSeat(vehicle, -1) ~= cache.ped then return false end

  -- Spawn name where the archetype exposes one, model hash otherwise — never
  -- nil, which the label lookup would choke on
  local model = GetEntityArchetypeName(vehicle)
  if not model or model == "" then model = GetEntityModel(vehicle) end

  return {
    model = model,
    plate = trimPlate(Nex.Bridge.Client.GetPlate(vehicle) or ""),
    label = Nex.Bridge.Client.GetVehicleLabel(model),
    type = GetGarageTypeOfVehicle(vehicle),
    stats = GetVehicleStatsForSave(vehicle),
  }
end)

-- Collect everything we persist about a vehicle when storing/impounding it
---@param vehicle integer
---@return table stats { props, fuel, engine, body, damage }
function GetVehicleStatsForSave(vehicle)
  local props = false
  if Nex.Config.Spawning.savePropsOnStore then
    props = Nex.Bridge.Client.GetVehicleProperties(vehicle)
  end

  local fuel = round(Nex.Bridge.Client.VehicleGetFuel(vehicle) or 100, 1)
  local engine = round(GetVehicleEngineHealth(vehicle), 1)
  local body = round(GetVehicleBodyHealth(vehicle), 1)

  local damage = false
  if Nex.Config.Spawning.saveDamage and Nex.Config.Spawning.advancedDamage then
    damage = getVehicleDeformation(vehicle)
  end

  local mileage = nil
  if Nex.Config.Features and Nex.Config.Features.mileage and Nex.Config.Features.mileage.enabled then
    if Nex.Mileage and Nex.Mileage.GetForVehicle then
      mileage = Nex.Mileage.GetForVehicle(vehicle)
    end
    if mileage == nil and GetVehicleOdometerReading then
      mileage = GetVehicleOdometerReading(vehicle) / 1000.0
    end
  end

  return {
    props = props,
    fuel = fuel,
    engine = engine,
    body = body,
    damage = damage,
    mileage = mileage,
  }
end

-- Apply persisted stats onto a freshly spawned vehicle
---@param vehicle integer
---@param row table DB row
---@param props table|false
function ApplyVehicleStats(vehicle, row, props)
  if props then
    -- Corrupt/unexpected props must never abort the takeout — a thrown error
    -- here would skip the plate/fuel/damage application below and strand the
    -- calling flow entirely
    local ok, err = pcall(Nex.Bridge.Client.SetVehicleProperties, vehicle, props)
    if not ok then
      debugPrint("ApplyVehicleStats: SetVehicleProperties failed:", err)
    end
  end

  if row.plate then
    SetVehicleNumberPlateText(vehicle, row.plate)
  end

  local fuel = GetRowFuelPercent(row)
  Nex.Bridge.Client.VehicleSetFuel(vehicle, fuel)

  if Nex.Config.Spawning.saveDamage then
    -- The engine/body columns are authoritative — the UI shows them and the
    -- repair feature resets them. Health baked into the stored props is only
    -- a fallback for rows where the columns were never written.
    local propsData = props or decodeRowProps(row)
    local engine = tonumber(row.engine)
    local body = tonumber(row.body)
    if engine == nil and propsData and propsData.engineHealth ~= nil then engine = propsData.engineHealth end
    if body == nil and propsData and propsData.bodyHealth ~= nil then body = propsData.bodyHealth end

    if engine then SetVehicleEngineHealth(vehicle, HealthToGameValue(engine) + 0.0) end
    if body then
      SetVehicleBodyHealth(vehicle, HealthToGameValue(body) + 0.0)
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

-- Scale a DB health value to UI percent (0-100)
---@param value number|string|nil
---@return integer
function HealthToPercent(value)
  return NormalizeHealthPercent(value)
end

---@param row table
---@return table|nil props
local function decodeRowProps(row)
  return Nex.DecodeRowVehicleProps(row)
end

---@param row table
---@return integer
function GetRowFuelPercent(row)
  local props = decodeRowProps(row)
  if props and props.fuelLevel ~= nil then
    return NormalizeFuelPercent(props.fuelLevel)
  end
  return NormalizeFuelPercent(row.fuel)
end

---@param row table
---@return integer
function GetRowEnginePercent(row)
  local props = decodeRowProps(row)
  if props and props.engineHealth ~= nil then
    return NormalizeHealthPercent(props.engineHealth)
  end
  return NormalizeHealthPercent(row.engine)
end

---@param row table
---@return integer
function GetRowBodyPercent(row)
  local props = decodeRowProps(row)
  if props and props.bodyHealth ~= nil then
    return NormalizeHealthPercent(props.bodyHealth)
  end
  return NormalizeHealthPercent(row.body)
end

-- Best display name for a vehicle row (nickname > configured label > GTA label)
---@param row table
---@return string
function GetRowDefaultName(row)
  local model = Nex.Bridge.Client.GetModelColumn(row)
  if not model then return "Unknown" end
  return Nex.Bridge.Client.GetVehicleLabel(model)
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

-- Build lookup keys for a model column value (spawn name and/or hash).
---@param model string|number|false
---@return string[]
function BuildVehicleImageKeys(model)
  local keys = {}

  local function add(key)
    if key == nil or key == false then return end
    local text = tostring(key)
    if text == "" then return end
    local lower = text:lower()
    if not tableContains(keys, lower) then
      keys[#keys + 1] = lower
    end
  end

  if not model then return keys end

  if type(model) == "string" then
    add(model)
    local hash = joaat(model)
    if IsModelInCdimage(hash) then
      local display = GetDisplayNameFromVehicleModel(hash)
      if display and display ~= "CARNOTFOUND" then add(display) end
    end
  elseif type(model) == "number" then
    add(model)
    if IsModelInCdimage(model) then
      local display = GetDisplayNameFromVehicleModel(model)
      if display and display ~= "CARNOTFOUND" then add(display) end
    end
  end

  return keys
end

-- Resolve a remote thumbnail URL for a vehicle model.
---@param model string|number|false
---@return string|false url
---@return string|false primaryKey
function GetVehicleImageUrl(model)
  local keys = BuildVehicleImageKeys(model)
  if #keys == 0 then return false, false end

  local links = Nex.Config.VehicleImageLinks or {}
  local images = Nex.Config.VehicleImages or {}

  for _, key in ipairs(keys) do
    local url = Nex.LookupConfigTableEntry(links, key)
    if url then return url, keys[1] end
  end

  for _, key in ipairs(keys) do
    local url = Nex.LookupConfigTableEntry(images.overrides, key)
    if url then return url, keys[1] end
  end

  if images.url then
    return images.url:format(keys[1]), keys[1]
  end

  return false, keys[1]
end
