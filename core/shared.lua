--
-- NEX Garages — shared runtime (locale resolution + helpers)
-- The Nex namespace itself is created in config/main.lua, which loads first.
--

Nex.PlayerData = {}

IsServer = IsDuplicityVersion()

--
-- Locale (JSON files in locales/, e.g. locales/en.json)
--

Locales = {}

---@param code string locale code, e.g. "en"
---@return table|nil
local function loadLocaleFile(code)
  local raw = LoadResourceFile(GetCurrentResourceName(), ("locales/%s.json"):format(code))
  if not raw then return nil end

  local ok, data = pcall(json.decode, raw)
  if not ok or type(data) ~= "table" then
    print(("^1[nex_garages] locales/%s.json is not valid JSON^0"):format(code))
    return nil
  end

  return data
end

Locales["en"] = loadLocaleFile("en") or {}
if Nex.Config.Locale ~= "en" then
  Locales[Nex.Config.Locale] = loadLocaleFile(Nex.Config.Locale)
  if not Locales[Nex.Config.Locale] then
    print(("^3[nex_garages] locale '%s' not found — falling back to English^0"):format(Nex.Config.Locale))
  end
end

local fallback = Locales["en"]
local selected = Locales[Nex.Config.Locale] or fallback

-- Any key missing from the selected locale falls back to English so partial
-- translations never produce nil strings in the UI.
Locale = setmetatable(selected, {
  __index = function(_, key)
    return fallback[key] or key
  end
})

-- Replace %{value} style placeholders, e.g. localeFormat(Locale.vehicleReceived, plate)
---@param str string
---@param value string|number
---@return string
function localeFormat(str, value)
  if type(str) ~= "string" then return tostring(str) end
  return (str:gsub("%%{value}", tostring(value)))
end

--
-- Generic helpers
--

---@param num number
---@param decimals? integer
---@return number
function round(num, decimals)
  if type(num) ~= "number" then return 0 end
  local mult = 10 ^ (decimals or 0)
  return math.floor(num * mult + 0.5) / mult
end

-- Accepts a spawn name or a hash (number / numeric string) and returns the model hash
---@param model string|number
---@return number
function convertModelToHash(model)
  if type(model) == "number" then return model end
  local asNumber = tonumber(model)
  if asNumber then return asNumber end
  return joaat(model)
end

---@param plate string|false
---@return string
function trimPlate(plate)
  if not plate then return "" end
  return (string.gsub(plate, "^%s*(.-)%s*$", "%1"))
end

---@param tbl table
---@param value any
---@return boolean
function tableContains(tbl, value)
  if type(tbl) ~= "table" then return false end
  for _, v in pairs(tbl) do
    if v == value then return true end
  end
  return false
end

---@param tbl table
---@return integer
function tableCount(tbl)
  local count = 0
  if type(tbl) ~= "table" then return count end
  for _ in pairs(tbl) do count = count + 1 end
  return count
end

function debugPrint(...)
  if not Nex.Config.Debug then return end
  local args = { ... }
  for i, arg in ipairs(args) do
    if type(arg) == "table" then args[i] = json.encode(arg) end
    args[i] = tostring(args[i])
  end
  print(("^5[nex_garages debug]^0 %s"):format(table.concat(args, " ")))
end

--
-- Client-only helpers
--

if not IsServer then
  -- Spawns a frozen, invincible ped used as a target entity at garage locations
  ---@param coords vector3|vector4
  ---@return integer ped
  function createPedForTarget(coords)
    local model = joaat(Nex.Config.Integrations.target.ped or "s_m_y_valet_01")

    RequestModel(model)
    local timeout = GetGameTimer() + 10000
    while not HasModelLoaded(model) and GetGameTimer() < timeout do
      Wait(10)
    end

    local ped = CreatePed(0, model, coords.x, coords.y, coords.z - 1.0, coords.w or 0.0, false, false)
    SetEntityAsMissionEntity(ped, true, true)
    SetPedFleeAttributes(ped, 0, false)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetEntityInvincible(ped, true)
    FreezeEntityPosition(ped, true)
    SetModelAsNoLongerNeeded(model)

    return ped
  end
end
