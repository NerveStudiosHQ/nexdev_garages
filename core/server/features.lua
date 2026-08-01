--
-- NEX.dev Garages — feature helpers (capacity, finance, shared access, pins, mileage, repair)
--

Nex.Features = {}

---@param garage table|nil
---@return number maxVehicles (0 = unlimited)
function Nex.Features.GarageMaxVehicles(garage)
  local cfg = Nex.Config.Features and Nex.Config.Features.capacity
  if not cfg or cfg.enabled == false then return 0 end

  garage = garage or {}
  local max = tonumber(garage.maxVehicles)
  if max and max > 0 then return max end

  return tonumber(cfg.defaultMax) or 0
end

---@param garage table|nil
---@return number fee
function Nex.Features.GarageStoreFee(garage)
  local cfg = Nex.Config.Features and Nex.Config.Features.storeFee
  if not cfg or cfg.enabled == false then return 0 end

  garage = garage or {}
  local fee = tonumber(garage.storeFee)
  if fee and fee > 0 then return fee end

  return tonumber(cfg.defaultFee) or 0
end

---@param garageId string
---@return integer
function Nex.Features.CountStoredAtGarage(garageId)
  local count = MySQL.scalar.await(
    ([[SELECT COUNT(*) FROM %s WHERE garage_id = ? AND in_garage = 1 AND impound = 0]]):format(Nex.Bridge.VehiclesTable),
    { garageId }
  )
  return tonumber(count) or 0
end

---@param garageId string
---@param garage table|nil
---@return boolean ok, string|nil notice
function Nex.Features.CanStoreAtGarage(garageId, garage)
  local max = Nex.Features.GarageMaxVehicles(garage)
  if max <= 0 then return true end

  local count = Nex.Features.CountStoredAtGarage(garageId)
  if count >= max then
    return false, localeFormat(Locale.garageCapacityFull, max)
  end

  return true
end

---@param row table
---@return boolean
function Nex.Features.IsFinanced(row)
  return (tonumber(row.balance) or 0) > 0
end

---@param row table
---@param action "takeout"|"transfer"
---@return boolean blocked, string|nil notice
function Nex.Features.FinanceBlocks(row, action)
  local cfg = Nex.Config.Features and Nex.Config.Features.finance
  if not cfg or not Nex.Features.IsFinanced(row) then return false end

  if action == "takeout" and cfg.blockTakeout ~= false then
    return true, Locale.vehicleFinancedBlocked
  end

  if action == "transfer" and cfg.blockTransfer ~= false then
    return true, Locale.vehicleFinancedBlocked
  end

  return false
end

---@param row table
---@return table
function Nex.Features.GetSharedList(row)
  if not row.garage_shared or row.garage_shared == "" then return {} end
  local ok, list = pcall(json.decode, row.garage_shared)
  if ok and type(list) == "table" then return list end
  return {}
end

---@param src integer
---@param row table
---@return boolean
function Nex.Features.HasSharedAccess(src, row)
  local cfg = Nex.Config.Features and Nex.Config.Features.sharedAccess
  if not cfg or cfg.enabled == false then return false end
  if row.job_vehicle == 1 or row.gang_vehicle == 1 then return false end

  local _, identifier = Nex.DB.PlayerIdentifiers(src)
  for _, sharedId in ipairs(Nex.Features.GetSharedList(row)) do
    if sharedId == identifier then return true end
  end

  return false
end

---@param row table
---@return boolean
function Nex.Features.NeedsService(row)
  local cfg = Nex.Config.Features and Nex.Config.Features.mileage
  if not cfg or cfg.enabled == false then return false end

  local mileage = tonumber(row.garage_mileage) or 0
  local interval = tonumber(cfg.serviceIntervalKm) or 500
  if mileage > 0 and interval > 0 and (mileage % interval) < 50 and mileage >= interval then
    return true
  end

  local enginePct = NormalizeHealthPercent(row.engine)
  local bodyPct = NormalizeHealthPercent(row.body)
  if enginePct < (tonumber(cfg.serviceEngineThreshold) or 70) then return true end
  if bodyPct < (tonumber(cfg.serviceBodyThreshold) or 70) then return true end

  return false
end

---@param row table
---@return integer cost
function Nex.Features.RepairCost(row)
  local cfg = Nex.Config.Features and Nex.Config.Features.repair
  if not cfg or cfg.enabled == false then return 0 end

  local enginePct = NormalizeHealthPercent(row.engine)
  local bodyPct = NormalizeHealthPercent(row.body)
  local missing = (100 - enginePct) + (100 - bodyPct)
  local cost = math.floor(missing * (tonumber(cfg.costPerPercent) or 25))
  local minCost = tonumber(cfg.minCost) or 100

  if missing <= 0 then return 0 end
  return math.max(minCost, cost)
end

---@param identifier string
---@param plate string
---@return boolean
function Nex.Features.IsPinned(identifier, plate)
  local cfg = Nex.Config.Features and Nex.Config.Features.pins
  if not cfg or cfg.enabled == false then return false end

  local found = MySQL.scalar.await(
    "SELECT 1 FROM nexdev_vehicle_pins WHERE identifier = ? AND plate = ? LIMIT 1",
    { identifier, trimPlate(plate) }
  )
  return found ~= nil
end

---@param identifier string
---@param plate string
---@param pinned boolean
function Nex.Features.SetPinned(identifier, plate, pinned)
  plate = trimPlate(plate)
  if pinned then
    MySQL.insert.await(
      "INSERT IGNORE INTO nexdev_vehicle_pins (identifier, plate) VALUES (?, ?)",
      { identifier, plate }
    )
  else
    MySQL.update.await(
      "DELETE FROM nexdev_vehicle_pins WHERE identifier = ? AND plate = ?",
      { identifier, plate }
    )
  end
end

---@param plate string
---@param mileage number
function Nex.Features.UpdateMileage(plate, mileage)
  if not mileage or mileage < 0 then return end
  MySQL.update.await(
    ([[UPDATE %s SET garage_mileage = ? WHERE plate = ?]]):format(Nex.Bridge.VehiclesTable),
    { mileage, trimPlate(plate) }
  )
end

---@param plate string
---@param sharedList table
function Nex.Features.UpdateShared(plate, sharedList)
  MySQL.update.await(
    ([[UPDATE %s SET garage_shared = ? WHERE plate = ?]]):format(Nex.Bridge.VehiclesTable),
    { json.encode(sharedList or {}), trimPlate(plate) }
  )
end

---@param plate string
---@param timestamp? integer
function Nex.Features.SetLeftOutAt(plate, timestamp)
  MySQL.update.await(
    ([[UPDATE %s SET left_out_at = ? WHERE plate = ?]]):format(Nex.Bridge.VehiclesTable),
    { timestamp or 0, trimPlate(plate) }
  )
end

---@param plate string
function Nex.Features.RepairVehicleRow(plate)
  plate = trimPlate(plate)

  MySQL.update.await(
    ([[UPDATE %s SET engine = 1000, body = 1000, damage = '' WHERE plate = ?]]):format(Nex.Bridge.VehiclesTable),
    { plate }
  )

  -- The stored properties JSON bakes the damage in too (health values plus
  -- smashed windows / burst tyres / broken doors) and is re-applied wholesale
  -- on takeout — reset it as well or the vehicle spawns damaged anyway.
  local row = Nex.DB.GetVehicleByPlate(plate)
  local props = row and row[Nex.Bridge.VehProps]
  if type(props) == "string" and props ~= "" then
    local ok, decoded = pcall(json.decode, props)
    if ok and type(decoded) == "table" then
      decoded.engineHealth = 1000.0
      decoded.bodyHealth = 1000.0
      decoded.tankHealth = 1000.0
      -- damage lists across the QB / ox_lib / ESX property formats
      decoded.doorStatus = nil
      decoded.windowStatus = nil
      decoded.tireHealth = nil
      decoded.tireBurstState = nil
      decoded.tireBurstCompletely = nil
      decoded.doors = nil
      decoded.windows = nil
      decoded.tyres = nil
      decoded.doorsBroken = nil
      decoded.windowsBroken = nil
      decoded.tyreBurstState = nil
      decoded.tyreBurstCompletely = nil
      Nex.DB.UpdateProps(plate, json.encode(decoded))
    end
  end
end
