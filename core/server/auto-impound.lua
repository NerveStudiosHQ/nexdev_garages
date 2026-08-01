--
-- NEX.dev Garages — auto-impound abandoned left-out vehicles
--

local function autoImpoundRow(row, lot, fee, retrievable)
  local impoundData = {
    by = "City",
    byIdentifier = "system",
    reason = Locale.autoImpoundReason or "Abandoned vehicle",
    fee = fee or 0,
    availableAt = 0,
    prevGarage = row.garage_id,
    lot = lot,
    auto = true,
  }

  Nex.DB.ImpoundVehicle(row.plate, retrievable and true or false, json.encode(impoundData), lot, {
    fuel = NormalizeFuelPercent(row.fuel),
    body = tonumber(row.body) or 1000,
    engine = tonumber(row.engine) or 1000,
    damage = row.damage or "",
  })

  Nex.Audit.Log(0, "auto_impound", row.plate, lot, impoundData)
end

CreateThread(function()
  Wait(15000)

  while true do
    local cfg = Nex.Config.Features and Nex.Config.Features.autoImpound
    if cfg and cfg.enabled then
      local hours = math.max(1, tonumber(cfg.hoursOut) or 72)
      local cutoff = os.time() - (hours * 3600)
      local lot = cfg.defaultLot or "Impound A"
      local fee = tonumber(cfg.fee) or 0
      local retrievable = cfg.retrievable ~= false

      local rows = MySQL.query.await(
        ([[SELECT * FROM %s
           WHERE impound = 0 AND in_garage = 0 AND left_out_at > 0 AND left_out_at < ?]]):format(Nex.Bridge.VehiclesTable),
        { cutoff }
      ) or {}

      for _, row in ipairs(rows) do
        autoImpoundRow(row, lot, fee, retrievable)
      end
    end

    Wait(600000)
  end
end)
