--[[
  NEX.dev Garages — store / park presentation (progress, fade, exit animation)
]]

Nex.Config.StoreAnimation = {
  enabled = true,

  -- ox_lib progress circle shown while the server saves the vehicle
  showProgress = true,
  progressDuration = 1200, -- ms; set 0 or showProgress = false to skip

  -- Screen fade (blackout) during store — must be explicitly true to enable
  useFade = false,         -- true = black screen; false = walk-out animation
  fadeDuration = 500,      -- ms; only when useFade = true

  -- Max wait for the walk-out animation when useFade = false
  exitDuration = 4500,

  -- When enabled = false: still play the regular get-out animation before deleting
  exitAnimationWhenDisabled = true,
}
