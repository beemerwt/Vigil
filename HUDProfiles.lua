local _, RH = ...
if not RH.supported then return end

local Profiles = {}
RH.HUDProfiles = Profiles
local prefix = "VIG1:" .. RH.class .. ":"
local legacyPrefix = RH.isMage and "MHUD1:" or RH.isRogue and "RHUD1:"

local function Hex(text)
  return tostring(text):gsub(".", function(char) return string.format("%02X", char:byte()) end)
end

function RH.ExportProfile()
  local entries = {}
  local function Visit(value, path)
    if type(value) == "table" then
      for key, child in pairs(value) do Visit(child, path == "" and tostring(key) or path .. "." .. tostring(key)) end
    else
      local kind = type(value) == "boolean" and "b" or type(value) == "number" and "n" or "s"
      entries[#entries + 1] = Hex(path) .. ":" .. kind .. ":" .. Hex(value)
    end
  end
  Visit(RH.db, "")
  table.sort(entries)
  return prefix .. table.concat(entries, ";")
end

local function Activate(name, profile)
  -- Discard retired per-profile settings from saved profiles and old imports.
  if type(profile.health) == "table" then
    profile.health.pvpIndicator = nil
    profile.health.combatIcon = nil
  end
  if RH.isPaladin and type(profile.paladinSeal) == "table" then
    profile.paladinSeal.color = nil
  end
  RH.store.profiles[name] = profile
  RH.store.active = name
  RH.db = profile
  profile.profile = name
end

local function SavedOrCopy(name, source)
  local profile = RH.store.profiles[name]
  if type(profile) == "table" then return profile end
  return RH.Copy(source)
end

local function Prepare(profile)
  -- A saved Paladin order needs its new bars inserted before defaults fill array positions.
  if RH.isPaladin then RH.NormalizeBarOrder(profile) end
  RH.Fill(profile, RH.defaults)
  if not RH.isPaladin then RH.NormalizeBarOrder(profile) end
end

function Profiles.LoadActive()
  local name = RH.store.active or "Default"
  local profile = SavedOrCopy(name, RH.defaults)
  Prepare(profile)
  Activate(name, profile)
end

function Profiles.Switch(name)
  if name == "" then return false end
  local profile = SavedOrCopy(name, RH.db)
  Prepare(profile)
  Activate(name, profile)
  RH.Refresh()
  return true
end

function Profiles.Reset()
  Activate(RH.store.active, RH.Copy(RH.defaults))
  RH.Refresh()
end

function Profiles.Delete()
  local active = RH.store.active
  if active == "Default" then return false end
  local profile = SavedOrCopy("Default", RH.defaults)
  Prepare(profile)
  Activate("Default", profile)
  RH.store.profiles[active] = nil
  RH.Refresh()
  return true
end

local function Unhex(text)
  if #text % 2 ~= 0 then return nil end
  return text:gsub("..", function(pair) return string.char(tonumber(pair, 16)) end)
end

local function ApplyEntry(data, entry)
  local rawPath, kind, rawValue = entry:match("^([0-9A-F]+):([bns]):([0-9A-F]*)$")
  if not rawPath then return false end
  local path, text = Unhex(rawPath), Unhex(rawValue)
  if not path or not text or not path:match("^[%w_.]+$") then return false end
  local value = text
  if kind == "b" then value = text == "true"
  elseif kind == "n" then value = tonumber(text) end
  if value == nil then return false end

  local keys = {}
  for part in path:gmatch("[^.]+") do keys[#keys + 1] = tonumber(part) or part end
  if RH.isRogue and keys[1] == "stealth" then return true end
  if RH.defaults[keys[1]] == nil then return false end

  local target, defaults = data, RH.defaults
  for i = 1, #keys - 1 do
    local key = keys[i]
    defaults = defaults and defaults[key]
    if defaults ~= nil and type(defaults) ~= "table" then return false end
    if type(target[key]) ~= "table" then target[key] = {} end
    target = target[key]
  end
  local key = keys[#keys]
  if defaults and type(defaults[key]) == "table" then return false end
  target[key] = value
  return true
end

local function PrepareImport(code)
  if type(code) ~= "string" then return end
  if legacyPrefix and code:sub(1, #legacyPrefix) == legacyPrefix then
    code = prefix .. code:sub(#legacyPrefix + 1)
  end
  if #code > 100000 or code:sub(1, #prefix) ~= prefix then return end

  local data = RH.Copy(RH.defaults)
  if RH.isRogue then
    data.cast = {}
    data.styleVersion = 0
  end
  for entry in code:sub(#prefix + 1):gmatch("[^;]+") do
    if not ApplyEntry(data, entry) then return end
  end
  if RH.isMage then
    if data.health.height == 8 then data.health.height = 18 end
    if data.style.fontOutline == "OUTLINE" then data.style.fontOutline = "" end
  elseif RH.isRogue then
    RH.MigrateStyle(data)
    RH.MigrateCast(data)
    RH.MigrateTheme(data)
  end
  Prepare(data)
  return data
end

function RH.ImportProfile(code)
  local profile = PrepareImport(code)
  if not profile then return false end

  local baseName = "Imported " .. date("%Y%m%d-%H%M%S")
  local name = baseName
  local suffix = 2
  while RH.store.profiles[name] do
    name = baseName .. " " .. suffix
    suffix = suffix + 1
  end
  Activate(name, profile)
  RH.Refresh()
  return true
end
