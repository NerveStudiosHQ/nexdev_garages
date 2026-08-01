--
-- NEX.dev Garages — exports for phone apps & external scripts
--

local function mapPhoneVehicle(row, identifier)
  local garageId = Nex.DB.RowGarageId(row)
  local state = Nex.DB.RowState(row, garageId, true)

  return {
    plate = trimPlate(row.plate),
    name = row.nickname and row.nickname ~= "" and row.nickname or Nex.Bridge.Server.GetModelColumn(row),
    model = Nex.Bridge.Server.GetModelColumn(row),
    garage = garageId,
    state = state,
    fuel = NormalizeFuelPercent(row.fuel),
    engine = NormalizeHealthPercent(row.engine),
    body = NormalizeHealthPercent(row.body),
    impounded = row.impound == 1,
    financed = Nex.Features.IsFinanced(row),
    mileage = tonumber(row.garage_mileage) or 0,
    owned = row[Nex.Bridge.PlayerIdentifier] == identifier,
  }
end

---@param src integer
---@return table[]
local function getPlayerVehiclesExport(src)
  local cfg = Nex.Config.Features and Nex.Config.Features.phone
  if cfg and cfg.enabled == false then return {} end

  local _, identifier = Nex.DB.PlayerIdentifiers(src)
  local rows = Nex.DB.GetPlayerVehicles(identifier)
  local out = {}

  for _, row in ipairs(rows) do
    out[#out + 1] = mapPhoneVehicle(row, identifier)
  end

  return out
end

---@param src integer
---@param plate string
---@return table|false
local function getVehicleExport(src, plate)
  local row = Nex.DB.GetVehicleByPlate(trimPlate(plate))
  if not row then return false end

  local _, identifier = Nex.DB.PlayerIdentifiers(src)
  if row[Nex.Bridge.PlayerIdentifier] ~= identifier and not Nex.Features.HasSharedAccess(src, row) then
    return false
  end

  return mapPhoneVehicle(row, identifier)
end

exports("GetPlayerVehicles", getPlayerVehiclesExport)
exports("GetVehicle", getVehicleExport)

exports("TrackVehicle", function(src, plate)
  plate = trimPlate(plate)
  local row = Nex.DB.GetVehicleByPlate(plate)
  if not row then return false end

  local _, identifier = Nex.DB.PlayerIdentifiers(src)
  if row[Nex.Bridge.PlayerIdentifier] ~= identifier and not Nex.Features.HasSharedAccess(src, row) then
    return false
  end

  TriggerClientEvent("nexdev_garages:client:vehicle-track", src, plate)
  return true
end)

AddEventHandler("nexdev_garages:phone:getVehicles", function(src, cb)
  if cb then cb(getPlayerVehiclesExport(src)) end
end)

AddEventHandler("nexdev_garages:phone:getVehicle", function(src, plate, cb)
  if cb then cb(getVehicleExport(src, plate)) end
end)
