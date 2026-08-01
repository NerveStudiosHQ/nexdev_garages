--
-- NEX.dev Garages — auto-runs the install SQL on resource start (Nex.Config.AutoRunSQL).
-- All statements are idempotent (IF NOT EXISTS) so re-running is safe.
--

CreateThread(function()
  if not Nex.Config.AutoRunSQL then return end

  local file = Nex.Config.Framework == "ESX" and "install/esx/schema-esx.sql" or "install/qb/schema-qb.sql"
  local sql = LoadResourceFile(GetCurrentResourceName(), file)
  local featuresSql = LoadResourceFile(GetCurrentResourceName(), "install/schema-features.sql") or ""

  if not sql then
    print(("^1[nexdev_garages] Could not load %s — run the SQL manually.^0"):format(file))
    return
  end

  sql = sql .. "\n" .. featuresSql

  -- Strip comments, then run statement by statement. schema-features.sql
  -- covers both frameworks' vehicle tables — skip the one this server lacks.
  sql = sql:gsub("%-%-[^\n]*", "")
  local skipTable = Nex.Config.Framework == "ESX" and "player_vehicles" or "owned_vehicles"

  local ran, failed = 0, 0
  for statement in sql:gmatch("[^;]+") do
    statement = statement:gsub("^%s+", ""):gsub("%s+$", "")
    if statement:find(skipTable, 1, true) then statement = "" end
    if statement ~= "" then
      local ok, err = pcall(function()
        MySQL.query.await(statement)
      end)
      if ok then
        ran = ran + 1
      else
        failed = failed + 1
        debugPrint("setup sql failed:", statement, tostring(err))
      end
    end
  end

  if failed > 0 then
    print(("^3[nexdev_garages] SQL setup: %d statements ok, %d failed (may already exist — enable Nex.Config.Debug for details)^0"):format(ran, failed))
  else
    print(("^2[nexdev_garages] SQL setup complete (%d statements)^0"):format(ran))
  end
end)
