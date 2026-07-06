--
-- NEX Garages — DB layer.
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
---@param stats { fuel: number, body: number, engine: number, damage: string }
---@param identifiers string[]
function Nex.DB.StoreVehicle(plate, garageId, stats, identifiers)
  return MySQL.update.await(
    q("UPDATE @table SET in_garage = 1, garage_id = ?, fuel = ?, body = ?, engine = ?, damage = ? WHERE @id IN (?) AND plate = ?"),
    { garageId, stats.fuel, stats.body, stats.engine, stats.damage or "", identifiers, plate }
  )
end

---@param plate string
function Nex.DB.SetInGarage(plate)
  return MySQL.update.await(q("UPDATE @table SET in_garage = 1 WHERE plate = ?"), { plate })
end

---@param plate string
---@param propsJson string
function Nex.DB.UpdateProps(plate, propsJson)
  return MySQL.update.await(q("UPDATE @table SET @props = ? WHERE plate = ?"), { propsJson, plate })
end

---@param identifier string
---@param plate string
function Nex.DB.DriveOut(identifier, plate)
  return MySQL.update.await(
    q("UPDATE @table SET in_garage = 0 WHERE @id = ? AND plate = ?"),
    { identifier, plate }
  )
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
  return MySQL.update.await(
    q("UPDATE @table SET impound = 1, impound_retrievable = ?, impound_data = ?, garage_id = ?, fuel = ?, body = ?, engine = ?, damage = ? WHERE plate = ?"),
    { retrievable and 1 or 0, dataJson, lot, stats.fuel, stats.body, stats.engine, stats.damage or "", plate }
  )
end

---@param plate string
---@param garageId string destination garage
---@param inGarage boolean
function Nex.DB.ImpoundReturnToGarage(plate, garageId, inGarage)
  return MySQL.update.await(
    q("UPDATE @table SET impound = 0, impound_data = '', garage_id = ?, in_garage = ? WHERE plate = ?"),
    { garageId, inGarage and 1 or 0, plate }
  )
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

--
-- Row helpers
--

-- UI state for a row viewed from a given garage
---@param row table
---@param garageId string
---@param uniqueLocations boolean
---@return "here"|"elsewhere"|"out"|"impounded"
function Nex.DB.RowState(row, garageId, uniqueLocations)
  if row.impound == 1 then return "impounded" end
  if row.in_garage == 0 or row.in_garage == false then return "out" end
  if row.garage_id == garageId or uniqueLocations == false then return "here" end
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
