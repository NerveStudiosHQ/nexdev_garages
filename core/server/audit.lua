--
-- NEX Garages — audit log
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
  if plate == "" then return end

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
    [[INSERT INTO nex_garage_logs (created_at, action, plate, actor_identifier, actor_name, garage_id, detail)
      VALUES (?, ?, ?, ?, ?, ?, ?)]],
    { os.time(), action, plate, actorId, actorName, garageId or "", detailText or "" }
  )
end

---@param src integer
---@param plate? string
---@return table
function Nex.Audit.FetchRecent(src, plate)
  local cfg = Nex.Config.Features and Nex.Config.Features.audit
  local limit = cfg and tonumber(cfg.maxRows) or 100

  if plate and plate ~= "" then
    return MySQL.query.await(
      "SELECT * FROM nex_garage_logs WHERE plate = ? ORDER BY id DESC LIMIT ?",
      { trimPlate(plate), limit }
    ) or {}
  end

  return MySQL.query.await(
    "SELECT * FROM nex_garage_logs ORDER BY id DESC LIMIT ?",
    { limit }
  ) or {}
end

RegisterCommand((Nex.Config.Features and Nex.Config.Features.audit and Nex.Config.Features.audit.command) or "garagelog", function(source, args)
  local src = source
  if src <= 0 then return end
  if not Nex.Bridge.Server.IsAdmin(src) then
    return Nex.Bridge.Server.Notify(src, Locale.commandPermissionsError, "error")
  end

  local plate = args[1] and trimPlate(table.concat(args, " "))
  local rows = Nex.Audit.FetchRecent(src, plate)

  if #rows == 0 then
    return Nex.Bridge.Server.Notify(src, Locale.garageLogEmpty, "error")
  end

  for _, row in ipairs(rows) do
    local line = ("[%s] %s | %s | %s | %s"):format(
      os.date("%Y-%m-%d %H:%M", row.created_at or 0),
      row.action or "?",
      row.plate or "?",
      row.actor_name or "?",
      row.garage_id or ""
    )
    Nex.Bridge.Server.Notify(src, line, "inform")
  end
end, false)
