--
-- NEX.dev Garages — audit log
--

Nex.Audit = {}

---@param src integer
---@param action string
---@param plate string
---@param garageId? string
---@param detail? table|string
function Nex.Audit.Log(src, action, plate, garageId, detail)
  local cfg = Nex.Config.Features and Nex.Config.Features.audit
  if not cfg or cfg.enabled == false then return end

  plate = trimPlate(plate or "")
  if plate == "" and action ~= "import_garages" then return end

  local actorId = ""
  local actorName = "System"
  if src and src > 0 then
    actorId = Nex.Bridge.Server.GetPlayerIdentifier(src) or ""
    local info = Nex.Bridge.Server.GetPlayerInfo(src)
    actorName = info and info.name or ("ID " .. src)
  end

  local detailText = detail
  if type(detail) == "table" then detailText = json.encode(detail) end

  MySQL.insert.await(
    [[INSERT INTO nexdev_garage_logs (created_at, action, plate, actor_identifier, actor_name, garage_id, detail)
      VALUES (?, ?, ?, ?, ?, ?, ?)]],
    { os.time(), action, plate, actorId, actorName, garageId or "", detailText or "" }
  )
end

---@param plate? string
---@param action? string
---@return table
function Nex.Audit.FetchRecent(plate, action)
  local cfg = Nex.Config.Features and Nex.Config.Features.audit
  local limit = cfg and tonumber(cfg.maxRows) or 100
  plate = plate and plate ~= "" and trimPlate(plate) or nil
  action = action and action ~= "" and action or nil

  if plate and action then
    return MySQL.query.await(
      "SELECT * FROM nexdev_garage_logs WHERE plate = ? AND action = ? ORDER BY id DESC LIMIT ?",
      { plate, action, limit }
    ) or {}
  end

  if plate then
    return MySQL.query.await(
      "SELECT * FROM nexdev_garage_logs WHERE plate = ? ORDER BY id DESC LIMIT ?",
      { plate, limit }
    ) or {}
  end

  if action then
    return MySQL.query.await(
      "SELECT * FROM nexdev_garage_logs WHERE action = ? ORDER BY id DESC LIMIT ?",
      { action, limit }
    ) or {}
  end

  return MySQL.query.await(
    "SELECT * FROM nexdev_garage_logs ORDER BY id DESC LIMIT ?",
    { limit }
  ) or {}
end

---@param detail any
---@return table|nil
local function decodeDetail(detail)
  if type(detail) ~= "string" or detail == "" then return nil end
  local ok, parsed = pcall(json.decode, detail)
  if ok and type(parsed) == "table" then return parsed end
  return nil
end

--- Flatten a detail blob into short UI-friendly label/value rows.
---@param detail table|nil
---@return table[]
local function detailRows(detail)
  if type(detail) ~= "table" then return {} end

  local rows = {}
  local order = { "from", "to", "target", "origin", "fee", "cost", "charged", "count", "prevGarage" }
  local seen = {}

  local function push(key, value)
    if value == nil or value == "" or seen[key] then return end
    seen[key] = true
    rows[#rows + 1] = { key = tostring(key), value = tostring(value) }
  end

  for _, key in ipairs(order) do
    push(key, detail[key])
  end

  for key, value in pairs(detail) do
    if type(value) ~= "table" then
      push(key, value)
    end
  end

  return rows
end

---@param rows table[]
---@return table[]
function Nex.Audit.MapForUi(rows)
  local mapped = {}

  for _, row in ipairs(rows or {}) do
    local detail = decodeDetail(row.detail)
    mapped[#mapped + 1] = {
      id = tonumber(row.id) or 0,
      createdAt = (tonumber(row.created_at) or 0) * 1000,
      action = row.action or "unknown",
      plate = row.plate or "",
      actorName = row.actor_name or "System",
      actorIdentifier = row.actor_identifier or "",
      garageId = row.garage_id or "",
      detail = detail,
      detailRows = detailRows(detail),
      detailRaw = type(row.detail) == "string" and row.detail or "",
    }
  end

  return mapped
end

local ACTION_FILTERS = {
  "store",
  "takeout",
  "transfer_garage",
  "transfer_player",
  "repair",
  "share_add",
  "share_remove",
  "sell",
  "auto_impound",
  "give_vehicle",
  "import_garages",
}

---@param plate? string
---@param action? string
---@return table
function Nex.Audit.BuildUiPayload(plate, action)
  local cfg = Nex.Config.Features and Nex.Config.Features.audit
  local rows = Nex.Audit.FetchRecent(plate, action)

  return {
    title = "Garage Log",
    plateFilter = plate or "",
    actionFilter = action or "all",
    maxRows = cfg and tonumber(cfg.maxRows) or 100,
    actions = ACTION_FILTERS,
    entries = Nex.Audit.MapForUi(rows),
  }
end

lib.callback.register("nexdev_garages:server:audit-fetch", function(src, plate, action)
  if not Nex.Bridge.Server.IsAdmin(src) then
    return { ok = false, notice = Locale.commandPermissionsError }
  end

  local cfg = Nex.Config.Features and Nex.Config.Features.audit
  if not cfg or cfg.enabled == false then
    return { ok = false, notice = Locale.actionNotAllowedError }
  end

  if action == "all" or action == "" then action = nil end
  if plate == "" then plate = nil end

  return { ok = true, data = Nex.Audit.BuildUiPayload(plate, action) }
end)

RegisterCommand((Nex.Config.Features and Nex.Config.Features.audit and Nex.Config.Features.audit.command) or "garagelog", function(source, args)
  local src = source
  if src <= 0 then return end

  local cfg = Nex.Config.Features and Nex.Config.Features.audit
  if not cfg or cfg.enabled == false then
    return Nex.Bridge.Server.Notify(src, Locale.actionNotAllowedError, "error")
  end

  if not Nex.Bridge.Server.IsAdmin(src) then
    return Nex.Bridge.Server.Notify(src, Locale.commandPermissionsError, "error")
  end

  local plate = args[1] and trimPlate(table.concat(args, " ")) or nil
  TriggerClientEvent("nexdev_garages:client:audit-show", src, Nex.Audit.BuildUiPayload(plate, nil))
end, false)
