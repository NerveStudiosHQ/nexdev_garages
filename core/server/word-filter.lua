--
-- NEX.dev Garages — word filter startup diagnostics.
--

CreateThread(function()
  local cfg = Nex.Config.WordFilter or {}
  local count = #(cfg.words or {})

  if cfg.enabled == false then
    print("^3[nexdev_garages] Word filter is disabled^0")
    return
  end

  print(("^2[nexdev_garages] Word filter active (%d blocked words)^0"):format(count))

  if count == 0 then
    print("^3[nexdev_garages] Word filter has no words — add entries to config/word-filter.lua^0")
  end
end)
