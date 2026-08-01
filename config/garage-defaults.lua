--[[
  NEX.dev Garages — shared blip & marker defaults for location config files.
]]

Nex.Config.GarageDefaults = {
  blips = {
    garage = { id = 357, color = 0, scale = 0.7 },
    boat = { id = 356, color = 0, scale = 0.7 },
    air = { id = 359, color = 0, scale = 0.7 },
    impound = { id = 68, color = 0, scale = 0.7 },
  },

  marker = {
    id = 21,
    size = { x = 0.3, y = 0.3, z = 0.3 },
    color = { r = 255, g = 255, b = 255, a = 120 },
    bobUpAndDown = 0,
    faceCamera = 0,
    rotate = 1,
    drawOnEnts = 0,
  },
}
