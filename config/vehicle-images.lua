--[[
--[[
  ███╗   ██╗███████╗██╗  ██╗     ██████╗  █████╗ ██████╗  █████╗  ██████╗ ███████╗███████╗
  ████╗  ██║██╔════╝╚██╗██╔╝    ██╔════╝ ██╔══██╗██╔══██╗██╔══██╗██╔════╝ ██╔════╝██╔════╝
  ██╔██╗ ██║█████╗   ╚███╔╝     ██║  ███╗███████║██████╔╝███████║██║  ███╗█████╗  ███████╗
  ██║╚██╗██║██╔══╝   ██╔██╗     ██║   ██║██╔══██║██╔══██╗██╔══██║██║   ██║██╔══╝  ╚════██║
  ██║ ╚████║███████╗██╔╝ ██╗    ╚██████╔╝██║  ██║██║  ██║██║  ██║╚██████╔╝███████╗███████║
  ╚═╝  ╚═══╝╚══════╝╚═╝  ╚═╝     ╚═════╝ ╚═╝  ╚═╝╚═╝  ╚═╝╚═╝  ╚═╝ ╚═════╝ ╚══════╝╚══════╝

  Thumbnails are loaded from a URL — no image files ship with the resource.
  "%s" in `url` is replaced with the vehicle's lowercase spawn name.

  Resolution order per vehicle:
    1. Nex.Config.VehicleImageLinks  — config/vehicles.lua (easiest for addon cars)
    2. `overrides` below             — exact spawn-name match, full URL
    3. `url`                         — the CDN template below

  The default CDN is the official FiveM vehicle database, which covers every
  base-game / GTA Online vehicle out of the box:
    https://docs-backend.fivem.net/vehicles/asbo.webp

  For custom vehicles, add a direct link in config/vehicles.lua:
    Nex.Config.VehicleImageLinks["mycustomcar"] = "https://your-cdn.com/mycustomcar.png"

  Or host a full image set yourself and point `url` at it, e.g.
  "https://r2.fivemanage.com/<your-id>/%s.png"

  Set url = false to disable thumbnails — the UI falls back to a monogram.
]]

Nex.Config.VehicleImages = {
  url = "https://docs-backend.fivem.net/vehicles/%s.webp",
  overrides = {
    -- spawn name -> full image URL
    -- ["mycustomcar"] = "https://r2.fivemanage.com/abc123/mycustomcar.png",
  },
}
