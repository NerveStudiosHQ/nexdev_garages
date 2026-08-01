--
-- NEX.dev Garages — startup banner.
--

CreateThread(function()
  local version = GetResourceMetadata(GetCurrentResourceName(), "version", 0) or "?"
  print(("^2[nexdev_garages]^0 NEX.dev Garages started — version %s"):format(version))
end)
