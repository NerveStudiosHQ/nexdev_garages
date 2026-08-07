--
-- NEX.dev Garages — DB layer.
-- SQL is written once with @table / @id / @props placeholders which are
-- substituted at load time for the active framework (QB: player_vehicles /
-- citizenid / mods — ESX: owned_vehicles / owner / vehicle).
--

Nex.DB = {}

local function q(sql)
  sql = sql:gsub("@table", Nex.Bridge.VehiclesTable)
  sql = sql:gsub("@props", Nex.Bridge.VehProps)
  sql = sql:gsub("@id", Nex.Bridge.PlayerIdentifier)
  return sql
end

-- QBCore / Qbox also track garaged vs out in a legacy `state` column (0 = out, 1 = garaged, 2 = impound)
local function syncsLegacyStateColumn()
  return Nex.Config.Framework == "QBCore" or Nex.Config.Framework == "Qbox"
end

--
-- Reads
--

---@param identifier string
function Nex.DB.GetPlayerVehicles(identifier)
  return MySQL.query.await(
    q("SELECT * FROM @table WHERE @id = ? AND job_vehicle = 0 AND gang_vehicle = 0"),
    { identifier }
  ) or {}
end

---@param identifier string
function Nex.DB.GetSharedVehicles(identifier)
  local rows = MySQL.query.await(
    q("SELECT * FROM @table WHERE job_vehicle = 0 AND gang_vehicle = 0 AND garage_shared IS NOT NULL AND garage_shared != '' AND garage_shared != '[]'")
  ) or {}

  local shared = {}
  for _, row in ipairs(rows) do
    if row[Nex.Bridge.PlayerIdentifier] ~= identifier and Nex.Features and Nex.Features.GetSharedList then
      for _, sharedId in ipairs(Nex.Features.GetSharedList(row)) do
        if sharedId == identifier then
          shared[#shared + 1] = row
          break
        end
      end
    end
  end

  return shared
end

---@param jobName string
---@param grade number
function Nex.DB.GetJobVehicles(jobName, grade)
  return MySQL.query.await(
    q("SELECT * FROM @table WHERE @id = ? AND job_vehicle = 1 AND job_vehicle_rank <= ?"),
    { jobName, grade }
  ) or {}
end

---@param gangName string
---@param grade number
function Nex.DB.GetGangVehicles(gangName, grade)
  return MySQL.query.await(
    q("SELECT * FROM @table WHERE @id = ? AND gang_vehicle = 1 AND gang_vehicle_rank <= ?"),
    { gangName, grade }
  ) or {}
end

---@param garageId string
function Nex.DB.GetImpoundVehiclesWhitelist(garageId)
  return MySQL.query.await(
    q("SELECT * FROM @table WHERE garage_id = ? AND impound = 1"),
    { garageId }
  ) or {}
end

-- Public impound view: own vehicles + job/gang vehicles the player can access
---@param garageId string
---@param identifier string
---@param jobName string
---@param gangName string
function Nex.DB.GetImpoundVehiclesPublic(garageId, identifier, jobName, gangName)
  return MySQL.query.await(
    q("SELECT * FROM @table WHERE garage_id = ? AND impound = 1 AND impound_retrievable = 1 AND @id IN (?, ?, ?)"),
    { garageId, identifier, jobName or "", gangName or "" }
  ) or {}
end

---@param identifier string
---@param plate string
function Nex.DB.GetVehicle(identifier, plate)
  local rows = MySQL.query.await(
    q("SELECT * FROM @table WHERE @id = ? AND plate = ?"),
    { identifier, plate }
  )
  return rows and rows[1] or nil
end

---@param plate string
function Nex.DB.GetVehicleByPlate(plate)
  local rows = MySQL.query.await(q("SELECT * FROM @table WHERE plate = ?"), { plate })
  return rows and rows[1] or nil
end

---@param plate string
---@return boolean
function Nex.DB.PlateExists(plate)
  local found = MySQL.scalar.await(q("SELECT plate FROM @table WHERE plate = ?"), { plate })
  return found ~= nil
end

--
-- Writes
--

-- Store: matches against any of the identifiers the player can store under
-- (own identifier, job name, gang name — job/gang vehicles use those in the id column)
---@param plate string
---@param garageId string
---@param stats { fuel: number, body: number, engine: number, damage: string, mileage?: number }
---@param identifiers string[]
function Nex.DB.StoreVehicle(plate, garageId, stats, identifiers)
  local sql = "UPDATE @table SET in_garage = 1, garage_id = ?, fuel = ?, body = ?, engine = ?, damage = ?, left_out_at = 0"
  if stats.mileage ~= nil then sql = sql .. ", garage_mileage = ?" end
  if syncsLegacyStateColumn() then sql = sql .. ", state = 1" end
  sql = sql .. " WHERE @id IN (?) AND plate = ?"

  local params = { garageId, stats.fuel, stats.body, stats.engine, stats.damage or "" }
  if stats.mileage ~= nil then params[#params + 1] = stats.mileage end
  params[#params + 1] = identifiers
  params[#params + 1] = plate

  return MySQL.update.await(q(sql), params)
end

---@param plate string
function Nex.DB.SetInGarage(plate)
  local sql = "UPDATE @table SET in_garage = 1, left_out_at = 0"
  if syncsLegacyStateColumn() then sql = sql .. ", state = 1" end
  sql = sql .. " WHERE plate = ?"

  return MySQL.update.await(q(sql), { plate })
end

---@param plate string
---@param propsJson string
function Nex.DB.UpdateProps(plate, propsJson)
  return MySQL.update.await(q("UPDATE @table SET @props = ? WHERE plate = ?"), { propsJson, plate })
end

---@param plate string
---@param nickname string
---@return integer|false
function Nex.DB.UpdateNickname(plate, nickname)
  if nickname and nickname ~= "" and Nex.ContainsBlacklistedWord(nickname) then
    return false
  end

  return MySQL.update.await(q("UPDATE @table SET nickname = ? WHERE plate = ?"), { nickname, plate })
end

---@param plate string
---@return table[]
function Nex.DB.GetGarageVehiclesByPlate(plate)
  local col = Nex.Bridge.GetPlayerIdentColumn()
  return dbSelect(
    "SELECT *, " .. col .. " AS player_ident FROM player_vehicles WHERE plate = ? ORDER BY id ASC",
    { plate }
  ) or {}
end

---@param identifier string
---@param plate string
---@return integer affectedRows
function Nex.DB.DriveOut(identifier, plate)
  local sql = "UPDATE @table SET in_garage = 0, left_out_at = ?"
  if syncsLegacyStateColumn() then sql = sql .. ", state = 0" end
  -- Atomic: only one concurrent takeout can claim a stored vehicle
  sql = sql .. " WHERE @id = ? AND plate = ? AND in_garage = 1 AND impound = 0"

  return MySQL.update.await(q(sql), { os.time(), identifier, plate }) or 0
end

--- Claim a left-out vehicle for return & drive without requiring in_garage = 1.
---@param identifier string
---@param plate string
---@return integer affectedRows
function Nex.DB.ClaimLeftOutVehicle(identifier, plate)
  local sql = "UPDATE @table SET in_garage = 0, left_out_at = ?"
  if syncsLegacyStateColumn() then sql = sql .. ", state = 0" end
  sql = sql .. " WHERE @id = ? AND plate = ? AND impound = 0"

  return MySQL.update.await(q(sql), { os.time(), identifier, plate }) or 0
end

---@param garageId string
---@param identifier string
---@param plate string
function Nex.DB.UpdateGarageId(garageId, identifier, plate)
  return MySQL.update.await(
    q("UPDATE @table SET garage_id = ? WHERE @id = ? AND plate = ?"),
    { garageId, identifier, plate }
  )
end

---@param newIdentifier string
---@param oldIdentifier string
---@param plate string
function Nex.DB.UpdateOwner(newIdentifier, oldIdentifier, plate)
  return MySQL.update.await(
    q("UPDATE @table SET @id = ? WHERE @id = ? AND plate = ?"),
    { newIdentifier, oldIdentifier, plate }
  )
end

---@param oldPlate string
---@param newPlate string
---@param propsJson string props with updated plate
function Nex.DB.UpdatePlate(oldPlate, newPlate, propsJson)
  return MySQL.update.await(
    q("UPDATE @table SET plate = ?, @props = ? WHERE plate = ?"),
    { newPlate, propsJson, oldPlate }
  )
end

---@param plate string
---@param retrievable boolean
---@param dataJson string
---@param lot string impound garage id
---@param stats { fuel: number, body: number, engine: number, damage: string }
function Nex.DB.ImpoundVehicle(plate, retrievable, dataJson, lot, stats)
  local sql = "UPDATE @table SET impound = 1, impound_retrievable = ?, impound_data = ?, garage_id = ?, fuel = ?, body = ?, engine = ?, damage = ?"
  if syncsLegacyStateColumn() then sql = sql .. ", state = 2" end
  sql = sql .. " WHERE plate = ?"

  return MySQL.update.await(
    q(sql),
    { retrievable and 1 or 0, dataJson, lot, stats.fuel, stats.body, stats.engine, stats.damage or "", plate }
  )
end

---@param plate string
---@param garageId string destination garage
---@param inGarage boolean
function Nex.DB.ImpoundReturnToGarage(plate, garageId, inGarage)
  local sql = "UPDATE @table SET impound = 0, impound_data = '', garage_id = ?, in_garage = ?"
  if syncsLegacyStateColumn() then
    sql = sql .. (inGarage and ", state = 1" or ", state = 0")
  end
  sql = sql .. " WHERE plate = ?"

  return MySQL.update.await(q(sql), { garageId, inGarage and 1 or 0, plate })
end

---@param jobName string
---@param rank number
---@param plate string
function Nex.DB.SetJobVehicle(jobName, rank, plate)
  return MySQL.update.await(
    q("UPDATE @table SET @id = ?, job_vehicle = 1, job_vehicle_rank = ? WHERE plate = ?"),
    { jobName, rank, plate }
  )
end

---@param gangName string
---@param rank number
---@param plate string
function Nex.DB.SetGangVehicle(gangName, rank, plate)
  return MySQL.update.await(
    q("UPDATE @table SET @id = ?, gang_vehicle = 1, gang_vehicle_rank = ? WHERE plate = ?"),
    { gangName, rank, plate }
  )
end

---@param identifier string new owner
---@param plate string
function Nex.DB.SetSocietyVehicleAsPlayerOwned(identifier, plate)
  return MySQL.update.await(
    q("UPDATE @table SET @id = ?, job_vehicle = 0, gang_vehicle = 0 WHERE plate = ?"),
    { identifier, plate }
  )
end

---@param plate string
function Nex.DB.DeleteVehicle(plate)
  return MySQL.update.await(q("DELETE FROM @table WHERE plate = ?"), { plate })
end

local vehicleColumns

-- The vehicles table differs between frameworks and between forks of the same
-- framework (Qbox has `garage` and `hash`, ESX has `type` and `stored`, and
-- several columns are added by this resource's install SQL). Reading the real
-- column list once lets CreateVehicle write whatever this server actually has.
---@return table<string, boolean> lowercase column names
local function getVehicleColumns()
  if vehicleColumns then return vehicleColumns end

  vehicleColumns = {}
  local rows = MySQL.query.await(
    "SELECT COLUMN_NAME AS name FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ?",
    { Nex.Bridge.VehiclesTable }
  ) or {}

  for _, row in ipairs(rows) do
    local name = row.name or row.COLUMN_NAME
    if name then vehicleColumns[tostring(name):lower()] = true end
  end

  return vehicleColumns
end

-- Insert a brand new vehicle row, silently dropping columns this table lacks
---@param values table<string, any> column -> value
---@return integer|nil insertId
function Nex.DB.CreateVehicle(values)
  local columns = getVehicleColumns()
  local names, placeholders, params = {}, {}, {}

  for column, value in pairs(values) do
    if columns[column:lower()] then
      names[#names + 1] = ("`%s`"):format(column)
      placeholders[#placeholders + 1] = "?"
      params[#params + 1] = value
    end
  end

  if #names == 0 then return nil end

  return MySQL.insert.await(
    ("INSERT INTO %s (%s) VALUES (%s)"):format(
      Nex.Bridge.VehiclesTable, table.concat(names, ", "), table.concat(placeholders, ", ")
    ),
    params
  )
end

--
-- Row helpers
--

---@param row table
---@return string
function Nex.DB.RowGarageId(row)
  if not row then return "" end
  return row.garage_id or row.garage or ""
end

---@param row table
---@return boolean
function Nex.DB.IsVehicleStored(row)
  if not row then return false end
  if row.impound == 1 or row.impound == true then return false end

  -- nexdev_garages uses in_garage; it wins over the legacy QB/Qbox state column
  if row.in_garage == 1 or row.in_garage == true then return true end
  if row.in_garage == 0 or row.in_garage == false then return false end

  -- Legacy `state` column when in_garage is unset (ignore UI strings like "here"/"out")
  local state = row.state
  if type(state) == "number" then
    return state == 1
  end
  if type(state) == "string" then
    local numeric = tonumber(state)
    if numeric then return numeric == 1 end
    if state == "garaged" then return true end
  end

  return false
end

---@param row table
---@param garageId string
---@param uniqueLocations boolean
---@return boolean
function Nex.DB.IsVehicleParkedAtGarage(row, garageId, uniqueLocations)
  if not Nex.DB.IsVehicleStored(row) then return false end
  if uniqueLocations == false then return true end
  return Nex.DB.RowGarageId(row) == garageId
end

-- UI state for a row viewed from a given garage
---@param row table
---@param garageId string
---@param uniqueLocations boolean
---@return "here"|"elsewhere"|"out"|"impounded"
function Nex.DB.RowState(row, garageId, uniqueLocations)
  if row.impound == 1 or row.impound == true then return "impounded" end
  if not Nex.DB.IsVehicleStored(row) then return "out" end
  if Nex.DB.RowGarageId(row) == garageId or uniqueLocations == false then return "here" end
  return "elsewhere"
end

---@param row table
---@return table decoded impound_data or {}
function Nex.DB.RowImpoundData(row)
  if not row.impound_data or row.impound_data == "" then return {} end
  local ok, data = pcall(json.decode, row.impound_data)
  if ok and type(data) == "table" then return data end
  return {}
end

-- Identifiers a player may act on vehicles under: own id + job + gang names
---@param src integer
---@return string[] identifiers, string identifier, string jobName, string gangName
function Nex.DB.PlayerIdentifiers(src)
  local identifier = Nex.Bridge.Server.GetPlayerIdentifier(src) or ""
  local job = Nex.Bridge.Server.GetPlayerJob(src)
  local jobName = job and job.name or ""

  local gangName = ""
  local okGang, gang = pcall(Nex.Bridge.Server.GetPlayerGang, src)
  if okGang and gang and gang.name then gangName = gang.name end

  return { identifier, jobName, gangName }, identifier, jobName, gangName
end
