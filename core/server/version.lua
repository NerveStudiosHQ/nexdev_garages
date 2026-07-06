--
-- NEX Garages — startup banner.
--

CreateThread(function()
  local version = GetResourceMetadata(GetCurrentResourceName(), "version", 0) or "?"
  print(("^2[nex_garages]^0 NEX Garages started — version %s"):format(version))
end)
