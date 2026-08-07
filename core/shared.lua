--
-- NEX.dev Garages — shared runtime (locale resolution + helpers)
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
    print(("^1[nexdev_garages] locales/%s.json is not valid JSON^0"):format(code))
    return nil
  end

  return data
end

Locales["en"] = loadLocaleFile("en") or {}
if Nex.Config.Locale ~= "en" then
  Locales[Nex.Config.Locale] = loadLocaleFile(Nex.Config.Locale)
  if not Locales[Nex.Config.Locale] then
    print(("^3[nexdev_garages] locale '%s' not found — falling back to English^0"):format(Nex.Config.Locale))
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

---@param row table
---@return table|nil
function Nex.DecodeRowVehicleProps(row)
  if not row then return nil end

  local col = Nex.Config.Framework == "ESX" and row.vehicle or row.mods
  if type(col) == "string" and col ~= "" then
    local ok, props = pcall(json.decode, col)
    if ok and type(props) == "table" then return props end
  elseif type(col) == "table" then
    return col
  end

  return nil
end

---@param props table|nil
---@param propName string
---@param modIndex integer
---@return integer|nil level -1 = stock
function Nex.ParseVehicleModLevel(props, propName, modIndex)
  if not props or type(props) ~= "table" then return nil end

  local level = props[propName]
  if level == nil and type(props.mods) == "table" then
    level = props.mods[modIndex] or props.mods[tostring(modIndex)]
  end

  if level == nil then return -1 end
  return tonumber(level) or -1
end

---@param props table|nil
---@return integer|nil level -1 = stock
function Nex.ParseVehicleEngineMod(props)
  return Nex.ParseVehicleModLevel(props, "modEngine", 11)
end

---@param props table|nil
---@return boolean|nil
function Nex.ParseVehicleTurbo(props)
  if not props or type(props) ~= "table" then return nil end

  local turbo = props.modTurbo
  if turbo == nil then turbo = props.turbo end
  if turbo == nil then return false end

  return turbo == true or turbo == 1
end

---@param level integer
---@return string
function Nex.FormatPerformanceModLabel(level)
  if level < 0 then return Locale.vehicleModStock or "Stock" end
  return localeFormat(Locale.vehicleModLevel or "Level %{value}", level + 1)
end

---@param level integer
---@return string
function Nex.FormatEngineModLabel(level)
  return Nex.FormatPerformanceModLabel(level)
end

Nex.VehicleModDefinitions = {
  { id = "engine", prop = "modEngine", index = 11, localeKey = "vehicleEngineUpgrade", kind = "level" },
  { id = "brakes", prop = "modBrakes", index = 12, localeKey = "vehicleBrakesUpgrade", kind = "level" },
  { id = "transmission", prop = "modTransmission", index = 13, localeKey = "vehicleTransmissionUpgrade", kind = "level" },
  { id = "suspension", prop = "modSuspension", index = 15, localeKey = "vehicleSuspensionUpgrade", kind = "level" },
  { id = "armor", prop = "modArmor", index = 16, localeKey = "vehicleArmorUpgrade", kind = "level" },
  { id = "turbo", localeKey = "vehicleTurbo", kind = "toggle" },
}

---@param cfg table|nil
---@param modId string
---@return boolean
local function isVehicleModEnabled(cfg, modId)
  cfg = cfg or {}
  if cfg.enabled == false then return false end

  local mods = cfg.mods
  if type(mods) == "table" and mods[modId] ~= nil then
    return mods[modId] ~= false
  end

  -- Legacy keys from the first vehicle-mods release
  if modId == "engine" and cfg.showEngine ~= nil then return cfg.showEngine ~= false end
  if modId == "turbo" and cfg.showTurbo ~= nil then return cfg.showTurbo ~= false end

  return true
end

---@param props table|nil
---@param cfg table|nil
---@return table[] performanceMods { id, label, value }
function Nex.BuildVehiclePerformanceMods(props, cfg)
  if not props or cfg and cfg.enabled == false then return {} end

  local out = {}
  for _, def in ipairs(Nex.VehicleModDefinitions) do
    if isVehicleModEnabled(cfg, def.id) then
      if def.kind == "level" then
        local level = Nex.ParseVehicleModLevel(props, def.prop, def.index)
        if level ~= nil then
          out[#out + 1] = {
            id = def.id,
            label = Locale[def.localeKey] or def.id,
            value = Nex.FormatPerformanceModLabel(level),
          }
        end
      elseif def.kind == "toggle" then
        local installed = Nex.ParseVehicleTurbo(props)
        if installed ~= nil then
          out[#out + 1] = {
            id = def.id,
            label = Locale[def.localeKey] or def.id,
            value = installed and (Locale.vehicleTurboInstalled or "Installed") or (Locale.vehicleTurboNone or "None"),
          }
        end
      end
    end
  end

  return out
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

-- Fuel: normalize to 0-100 for UI / DB
---@param value number|string|nil
---@return integer
function NormalizeFuelPercent(value)
  local num = tonumber(value)
  if not num then return 100 end
  if num > 0 and num <= 1 then return math.max(0, math.min(100, round(num * 100))) end
  return math.max(0, math.min(100, round(num)))
end

-- Health: GTA uses 0-1000; some frameworks store 0-100 in DB columns
---@param value number|string|nil
---@return integer
function NormalizeHealthPercent(value)
  local num = tonumber(value)
  if not num then return 100 end
  if num <= 100 then return math.max(0, math.min(100, round(num))) end
  return math.max(0, math.min(100, round(num / 10)))
end

-- Convert DB / percent values to GTA engine/body health (0-1000)
---@param value number|string|nil
---@return number
function HealthToGameValue(value)
  local num = tonumber(value)
  if not num then return 1000.0 end
  if num <= 100 then return math.max(0.0, math.min(1000.0, num * 10.0)) end
  return math.max(0.0, math.min(1000.0, num))
end

--
-- Word filter (config/word-filter.lua)
--

local WORD_FILTER_LEET = {
  ["0"] = "o",
  ["1"] = "i",
  ["!"] = "i",
  ["|"] = "i",
  ["3"] = "e",
  ["4"] = "a",
  ["@"] = "a",
  ["5"] = "s",
  ["$"] = "s",
  ["7"] = "t",
  ["+"] = "t",
}

---@param text string|nil
---@return string
function Nex.NormalizeTextForWordFilter(text)
  local s = tostring(text or ""):lower()

  for from, to in pairs(WORD_FILTER_LEET) do
    s = s:gsub(from, to)
  end

  s = s:gsub("%s+", ""):gsub("[^%w]", "")
  s = s:gsub("(.)%1+", "%1")

  return s
end

---@param text string|nil
---@return boolean
function Nex.ContainsBlacklistedWord(text)
  local cfg = Nex.Config.WordFilter
  if not cfg or cfg.enabled == false then return false end
  if text == nil then return false end

  local raw = tostring(text)
  if raw == "" then return false end

  local lower = raw:lower()
  local compact = Nex.NormalizeTextForWordFilter(raw)

  for _, word in ipairs(cfg.words or {}) do
    local blocked = tostring(word)
    if blocked ~= "" then
      local blockedLower = blocked:lower()
      if lower:find(blockedLower, 1, true) then return true end

      local blockedCompact = Nex.NormalizeTextForWordFilter(blocked)
      if blockedCompact ~= "" and compact:find(blockedCompact, 1, true) then return true end
    end
  end

  return false
end

---@param text string|nil
---@return string|nil notice when blocked
function Nex.GetBlacklistedTextNotice(text)
  if Nex.ContainsBlacklistedWord(text) then
    return Locale.blacklistedWordError
  end
end

---@param text string|nil
---@return boolean ok
---@return string|nil notice
function Nex.ValidateTextInput(text)
  local notice = Nex.GetBlacklistedTextNotice(text)
  if notice then return false, notice end
  return true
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

--
-- Vehicle image lookup (config/vehicle-images.lua + config/vehicles.lua)
--

---@param value any
---@return boolean
function Nex.IsVehicleImageUrl(value)
  return type(value) == "string" and value:find("^https?://", 1) ~= nil
end

---@param tbl table|nil
---@param key string|number|nil
---@return string|nil
function Nex.LookupConfigTableEntry(tbl, key)
  if type(tbl) ~= "table" or key == nil then return nil end

  local raw = tostring(key)
  local lower = raw:lower()

  local direct = tbl[raw] or tbl[lower] or tbl[key]
  if Nex.IsVehicleImageUrl(direct) then return direct end

  for entryKey, entryValue in pairs(tbl) do
    if type(entryKey) == "string" and entryKey:lower() == lower and Nex.IsVehicleImageUrl(entryValue) then
      return entryValue
    end
  end

  return nil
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
  print(("^5[nexdev_garages debug]^0 %s"):format(table.concat(args, " ")))
end

--
-- Vehicle types (car / air / sea)
--
-- Every garage carries a `type` and only lists, accepts and hands back vehicles
-- of that type. The type comes from the game's vehicle class; config/vehicles.lua
-- Nex.Config.VehicleTypes overrides addons that ship with the wrong class.
--

local VEHICLE_TYPES = { car = true, air = true, sea = true }

---@param value any
---@return string|nil "car"|"air"|"sea"
function NormalizeVehicleType(value)
  if type(value) ~= "string" then return nil end
  local vehicleType = value:lower()
  if VEHICLE_TYPES[vehicleType] then return vehicleType end
  return nil
end

---@param garage table|nil
---@return string "car"|"air"|"sea" — untyped garages are car garages
function GarageVehicleType(garage)
  return NormalizeVehicleType(garage and garage.type) or "car"
end

-- GTA vehicle classes: 14 = boats, 15 = helicopters, 16 = planes
---@param class integer|nil
---@return string "car"|"air"|"sea"
function VehicleTypeFromClass(class)
  if class == 14 then return "sea" end
  if class == 15 or class == 16 then return "air" end
  return "car"
end

-- Normalized lookup key for a model column value (spawn name on QB, hash on ESX)
---@param model string|number|nil|false
---@return string|number|nil
function VehicleModelKey(model)
  if type(model) == "number" then return model end
  if type(model) ~= "string" or model == "" then return nil end
  return model:lower()
end

local vehicleTypeOverrides

-- Spawn names are indexed under both the lowercase name and its hash so the
-- lookup also resolves rows that store the model as a number.
local function buildVehicleTypeOverrides()
  local out = {}

  for model, value in pairs(Nex.Config.VehicleTypes or {}) do
    local vehicleType = NormalizeVehicleType(value)
    local key = VehicleModelKey(model)
    if vehicleType and key ~= nil then
      out[key] = vehicleType
      out[convertModelToHash(key)] = vehicleType
    end
  end

  return out
end

---@param model string|number|nil|false
---@return string|nil "car"|"air"|"sea" — nil when the model has no override
function VehicleTypeOverride(model)
  local key = VehicleModelKey(model)
  if key == nil then return nil end

  vehicleTypeOverrides = vehicleTypeOverrides or buildVehicleTypeOverrides()

  return vehicleTypeOverrides[key] or vehicleTypeOverrides[convertModelToHash(key)]
end

---@param garage table|nil
---@param vehicleType string|nil
---@return boolean
function GarageAllowsVehicleType(garage, vehicleType)
  if not garage then return true end
  return GarageVehicleType(garage) == (NormalizeVehicleType(vehicleType) or "car")
end

--
-- Speed-class helpers (fInitialDriveMaxFlatVel tiers from config/vehicles.lua)
--

---@return table
function GetVehicleClassConfig()
  return Nex.Config.VehicleClasses or {}
end

---@param model? string|number
---@param maxFlatVel? number
---@return string|nil classId
function ResolveVehicleSpeedClass(model, maxFlatVel)
  local cfg = GetVehicleClassConfig()
  if not cfg.enabled then return nil end

  if model then
    local name = type(model) == "string" and model:lower() or nil
    if name and cfg.overrides and cfg.overrides[name] then
      return cfg.overrides[name]
    end
  end

  if type(maxFlatVel) ~= "number" then
    return cfg.fallbackClass
  end

  for _, tier in ipairs(cfg.tiers or {}) do
    local minVal = tonumber(tier.min) or 0
    local maxVal = tonumber(tier.max) or 99999
    if maxFlatVel >= minVal and maxFlatVel <= maxVal then
      return tier.id
    end
  end

  return cfg.fallbackClass
end

---@param garage table|nil
---@return boolean
function GarageUsesVehicleClasses(garage)
  local cfg = GetVehicleClassConfig()
  if not cfg.enabled or not garage then return false end
  if garage.type and garage.type ~= "car" then return false end
  return type(garage.vehicleClasses) == "table" and #garage.vehicleClasses > 0
end

---@param garage table|nil
---@param classId string|nil
---@return boolean
function GarageAllowsVehicleClass(garage, classId)
  if not GarageUsesVehicleClasses(garage) then return true end
  if not classId then return false end
  return tableContains(garage.vehicleClasses, classId)
end

---@param classId string|nil
---@return string
function VehicleClassLabel(classId)
  if not classId then return "?" end
  for _, tier in ipairs(GetVehicleClassConfig().tiers or {}) do
    if tier.id == classId then return tier.label or tier.id end
  end
  return classId
end

---@param classes? table
---@return table
function NormalizeVehicleClassList(classes)
  if type(classes) ~= "table" then return {} end

  local valid = {}
  for _, tier in ipairs(GetVehicleClassConfig().tiers or {}) do
    valid[tier.id] = true
  end

  local out, seen = {}, {}
  for _, classId in ipairs(classes) do
    local id = type(classId) == "table" and classId.id or classId
    if type(id) == "string" and id ~= "" and valid[id] and not seen[id] then
      seen[id] = true
      out[#out + 1] = id
    end
  end

  return out
end

---@param garage table|nil
---@param section? table
---@return table|nil
function ResolveGarageVehicleClasses(garage, section)
  local cfg = GetVehicleClassConfig()
  if not cfg.enabled then return nil end

  garage = garage or {}

  if garage.vehicleClasses ~= nil then
    local explicit = NormalizeVehicleClassList(garage.vehicleClasses)
    if #explicit > 0 then return explicit end
  end

  if section and section.vehicleClasses ~= nil then
    local sectionClasses = NormalizeVehicleClassList(section.vehicleClasses)
    if #sectionClasses > 0 then return sectionClasses end
  end

  if cfg.defaultGarageClasses ~= nil then
    local defaults = NormalizeVehicleClassList(cfg.defaultGarageClasses)
    if #defaults > 0 then return defaults end
  end

  if cfg.applyToAllCarGarages ~= false then
    local all = {}
    for _, tier in ipairs(cfg.tiers or {}) do
      all[#all + 1] = tier.id
    end
    if #all > 0 then return all end
  end

  return nil
end

---@param garage table|nil
---@param garageType? string
---@return table|nil
function ResolveGarageVehicleClassesByType(garage, garageType)
  local section = Nex.Config.PublicGarages
  if garageType == "job" then
    section = Nex.Config.JobGarages
  elseif garageType == "gang" then
    section = Nex.Config.GangGarages
  elseif garageType == "impound" then
    section = Nex.Config.Impound
  elseif garageType == "private" then
    section = Nex.Config.PrivateGarages
  end

  return ResolveGarageVehicleClasses(garage, section)
end

---@param garage table|nil
---@return table|nil
function NormalizeGarageVehicleClasses(garage)
  return ResolveGarageVehicleClasses(garage, nil)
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
