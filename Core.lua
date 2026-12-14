local addonName, RH = ...
RH.name = addonName
RH.version = "0.1.0"
RH.class = select(2, UnitClass("player"))
RH.isRogue = RH.class == "ROGUE"
RH.isMage = RH.class == "MAGE"
RH.isDruid = RH.class == "DRUID"
RH.isWarrior = RH.class == "WARRIOR"
RH.isPaladin = RH.class == "PALADIN"
RH.supported = RH.isRogue or RH.isMage or RH.isDruid or RH.isWarrior or RH.isPaladin
if not RH.supported then return end
RH.previewIcon = RH.isRogue and "Interface\\Icons\\Ability_Rogue_Eviscerate"
  or RH.isMage and "Interface\\Icons\\Spell_Frost_FrostBolt02"
  or RH.isWarrior and "Interface\\Icons\\Ability_Warrior_OffensiveStance"
  or RH.isPaladin and "Interface\\Icons\\Spell_Holy_DevotionAura"
  or "Interface\\Icons\\Ability_Druid_CatForm"

local auraBorderColors = {target = {0, 0, 0, 1}, focus = {0, 0, 0, 1},
  player = {0, 0, 0, 1}, pet = {0, 0, 0, 1}}

RH.defaults = {
  styleVersion = 2,
  enabled = true,
  locked = true,
  x = 0, y = -250, width = 240, scale = 1,
  theme = "default", alpha = 1, stackGap = 2,
  style = {
    barTexture = "smooth", font = "Inter SemiBold", fontSize = 12, fontOutline = "",
    borderSize = 1, borderColor = {0, 0, 0, 1}, backdropColor = {0.06, 0.05, 0.05, 0.8},
    iconZoom = 0.08, iconShape = "square", iconOverlay = "none",
    ownIconBorder = false, iconBorderSize = 1, iconBorderColor = {0, 0, 0, 1},
    swipeAlpha = 0.7, shadow = false,
  },
  colors = {
    energy = {0.95, 0.72, 0.15, 1}, health = {0.23, 0.75, 0.35, 1},
    combo1 = {1, 0.83, 0.19, 1}, combo2 = {1, 0.74, 0.19, 1},
    combo3 = {1, 0.65, 0.19, 1}, combo4 = {1, 0.56, 0.19, 1},
    combo5 = {1, 0.47, 0.19, 1},
    swingMain = {0.96, 0.58, 0.16, 1}, swingOff = {0.46, 0.62, 0.91, 1},
    text = {1, 1, 1, 1}, accent = {1, 0.61, 0.12, 1},
  },
  darkColors = {
    energy = {0.55, 0.55, 0.55, 1}, health = {0.23, 0.75, 0.35, 1},
    combo1 = {1, 0.83, 0.19, 1}, combo2 = {1, 0.74, 0.19, 1},
    combo3 = {1, 0.65, 0.19, 1}, combo4 = {1, 0.56, 0.19, 1},
    combo5 = {1, 0.47, 0.19, 1},
    swingMain = {0.96, 0.58, 0.16, 1}, swingOff = {0.46, 0.62, 0.91, 1},
    text = {1, 1, 1, 1}, accent = {0.83, 0.83, 0.83, 1},
  },
  barOrder = {"essential", "combo", "health", "energy", "swing", "utility"},
  energy = {enabled = true, height = 20, text = true, fontSize = 12},
  combo = {enabled = true, height = 9, gap = 2},
  health = {
    enabled = true, height = 20, text = true, mode = "percent", fontSize = 12,
    combatIndicator = true, combatBottom = {1, 0, 0, 0.7}, combatTop = {1, 0, 0, 0},
  },
  swing = {enabled = true, height = 3, hideBlizzardRanged = true},
  gcd = {enabled = true, color = {0.35, 0.9, 1, 1}},
  cast = {
    enabled = true, side = "ABOVE", offset = 10, height = 26,
    color = {1, 0.96078431372549, 0.41176470588235, 1},
    texture = "details", fontSize = 12, textAlign = "CENTER", textOffset = 10,
    icon = true, iconSize = 26, iconZoom = 0.08, iconGap = 2, latency = true,
  },
  poison = {
    enabled = true, size = 28, gap = 2, side = "LEFT", x = 0, y = 0,
    showWeapon = true, order = {"instant", "deadly", "crippling", "wound", "mind"},
    visible = {instant = true, deadly = true, crippling = true, wound = true, mind = true},
  },
  cooldown = {
    essentialSize = 36, essentialGap = 2, utilitySize = 28, utilityGap = 2,
    auraBorderColors = auraBorderColors,
    essential = true, utility = true,
    showSwipe = true, showNumbers = true, desaturate = true,
    dimUnusable = true, outOfRange = true, hideReady = false,
    readyAlpha = 1, cooldownAlpha = 1,
    entries = {}, nativeOverrides = {}, nextEntryID = 1, hideNativeDisplay = true,
  },
  hints = {enabled = true, slice = true, rupture = true, energy = true, sliceExpiry = 5, ruptureExpiry = 5},
  sounds = {enabled = false, rules = {}},
  ellesmere = {enabled = true},
  profile = "Default",
}


local mageDefaults = {
  enabled = true,
  locked = true,
  x = 0, y = -250, width = 240, scale = 1,
  theme = "default", alpha = 1, stackGap = 2,
  style = {
    barTexture = "smooth", font = "Inter SemiBold", fontSize = 12, fontOutline = "",
    borderSize = 1, borderColor = {0, 0, 0, 1}, backdropColor = {0.06, 0.05, 0.05, 0.8},
    iconZoom = 0.08, iconShape = "square", iconOverlay = "none",
    ownIconBorder = false, iconBorderSize = 1, iconBorderColor = {0, 0, 0, 1},
    swipeAlpha = 0.7, shadow = false,
  },
  colors = {
    mana = {0.12, 0.48, 0.94, 1}, health = {0.23, 0.75, 0.35, 1},
    text = {1, 1, 1, 1}, accent = {0.29, 0.67, 1, 1},
  },
  darkColors = {
    mana = {0.27, 0.39, 0.59, 1}, health = {0.23, 0.75, 0.35, 1},
    text = {1, 1, 1, 1}, accent = {0.62, 0.74, 0.9, 1},
  },
  barOrder = {"essential", "health", "mana", "utility"},
  mana = {enabled = true, height = 20, text = true, fontSize = 12},
  health = {
    enabled = true, height = 20, text = true, mode = "percent", fontSize = 12,
    combatIndicator = true, combatBottom = {1, 0, 0, 0.7}, combatTop = {1, 0, 0, 0},
  },
  gcd = {enabled = true, color = {0.35, 0.9, 1, 1}},
  omen = {enabled = true},
  missileBarrage = {enabled = true},
  cast = {
    enabled = true, side = "ABOVE", offset = 10, height = 26,
    color = {0.29, 0.67, 1, 1},
    texture = "details", fontSize = 12, textAlign = "CENTER", textOffset = 10,
    icon = true, iconSize = 26, iconZoom = 0.08, iconGap = 2, latency = true,
  },
  cooldown = {
    essentialSize = 36, essentialGap = 2, utilitySize = 28, utilityGap = 2,
    auraBorderColors = auraBorderColors,
    essential = true, utility = true,
    showSwipe = true, showNumbers = true, desaturate = true,
    dimUnusable = true, outOfRange = true, hideReady = false,
    readyAlpha = 1, cooldownAlpha = 1,
    entries = {}, nativeOverrides = {}, nextEntryID = 1, hideNativeDisplay = true,
  },
  sounds = {enabled = false, rules = {}},
  ellesmere = {enabled = true},
  profile = "Default",
}


if RH.isMage then RH.defaults = mageDefaults end
if RH.isDruid then
  RH.defaults = {
    styleVersion = 2, enabled = true, locked = true,
    x = 0, y = -250, width = 240, scale = 1,
    theme = "default", alpha = 1, stackGap = 2,
    style = {}, colors = {}, darkColors = {},
    barOrder = {"essential", "combo", "health", "primary", "secondary", "swing", "utility"},
    primary = {enabled = true, height = 20, text = true, fontSize = 12},
    secondary = {enabled = true, height = 6},
    mana = {},
    combo = {enabled = true, height = 9, gap = 2},
    health = {enabled = true, height = 20, text = true, mode = "percent", fontSize = 12,
      combatIndicator = true, combatBottom = {1,0,0,0.7}, combatTop = {1,0,0,0}},
    swing = {enabled = true, height = 3, hideBlizzardRanged = true},
    gcd = {enabled = true, color = {0.35,0.9,1,1}},
    cast = {}, cooldown = {}, hints = {enabled = true}, shift = {enabled = true, maxCount = 9},
    shiftingPower = {enabled = true, catOnly = true},
    omen = {enabled = true},
    sounds = {enabled = false, rules = {}}, ellesmere = {enabled = true}, profile = "Default",
  }
  for _, key in ipairs({"style", "cast", "cooldown"}) do RH.defaults[key] = mageDefaults[key] end
  RH.defaults.colors = {
    mana = {0.22,0.48,0.95,1}, energy = {1,0.76,0.16,1}, rage = {0.86,0.14,0.12,1},
    health = {0.23,0.75,0.35,1}, text = {1,1,1,1}, accent = {0.48,0.83,0.53,1},
    combo1 = {0.92,0.12,0.1,1}, combo2 = {0.92,0.12,0.1,1},
    combo3 = {0.92,0.12,0.1,1}, combo4 = {0.92,0.12,0.1,1},
    combo5 = {1,0.5,0.08,1}, swingMain = {1,1,1,0.9}, swingOff = {0.46,0.62,0.91,1},
  }
  RH.defaults.darkColors = RH.defaults.colors
end

local function Copy(value)
  if type(value) ~= "table" then return value end
  local result = {}
  for key, child in pairs(value) do result[key] = Copy(child) end
  return result
end
RH.Copy = Copy

if RH.isPaladin then
  RH.defaults = Copy(mageDefaults)
  RH.defaults.barOrder = {"essential", "health", "mana", "seal", "utility"}
  RH.defaults.omen, RH.defaults.missileBarrage = nil, nil
  RH.defaults.paladinAura = {enabled = true}
  local accent = {0.96, 0.55, 0.73, 1}
  RH.defaults.colors.accent = accent
  RH.defaults.darkColors.accent = Copy(accent)
  RH.defaults.cast.color = Copy(accent)
end

if RH.isWarrior then
  RH.defaults = {
    enabled = true, locked = true,
    x = 0, y = -250, width = 240, scale = 1,
    theme = "default", alpha = 1, stackGap = 2,
    style = mageDefaults.style,
    barOrder = {"essential", "health", "rage", "swing", "utility"},
    rage = {enabled = true, height = 20, text = true, fontSize = 12},
    health = {enabled = true, height = 20, text = true, mode = "percent", fontSize = 12},
    swing = {enabled = true, height = 3},
    gcd = mageDefaults.gcd, cast = Copy(mageDefaults.cast), cooldown = mageDefaults.cooldown,
    sounds = {enabled = false, rules = {}}, ellesmere = {enabled = true}, profile = "Default",
    colors = {
      rage = {0.86, 0.14, 0.12, 1}, health = {0.23, 0.75, 0.35, 1}, text = {1, 1, 1, 1},
      swingMain = {0.96, 0.58, 0.16, 1}, swingOff = {0.46, 0.62, 0.91, 1},
    },
  }
  RH.defaults.cast.color = {0.78, 0.61, 0.43, 1}
  RH.defaults.darkColors = Copy(RH.defaults.colors)
  RH.defaults.darkColors.rage = {0.60, 0.19, 0.18, 1}
end

RH.defaults.health.prediction = true
RH.defaults.health.predictionColor = {0.55, 1, 0.65, 0.8}
if RH.defaults.mana then
  RH.defaults.mana.prediction = true
  RH.defaults.mana.predictionColor = {0.03, 0.11, 0.23, 0.7}
end

local function Fill(tableValue, defaults)
  for key, value in pairs(defaults) do
    if tableValue[key] == nil then tableValue[key] = Copy(value)
    elseif type(value) == "table" and type(tableValue[key]) == "table" then Fill(tableValue[key], value) end
  end
end
RH.Fill = Fill

local function MigrateSharedDefaults(classStore)
  if classStore.sharedDefaultsVersion == 1 then return end
  for _, profile in pairs(classStore.profiles) do
    if type(profile) == "table" then
      profile.y = -250
      local resource = RH.isRogue and "energy" or (RH.isMage or RH.isPaladin) and "mana"
        or RH.isWarrior and "rage" or "primary"
      profile[resource] = type(profile[resource]) == "table" and profile[resource] or {}
      profile[resource].height = 20
      profile.health = type(profile.health) == "table" and profile.health or {}
      profile.health.enabled, profile.health.height = true, 20
      profile.cast = type(profile.cast) == "table" and profile.cast or {}
      profile.cast.side = "ABOVE"
    end
  end
  classStore.sharedDefaultsVersion = 1
end

function RH.MigrateStyle(db)
  if type(db) ~= "table" then return end
  if type(db.hints) == "table" and db.hints.expiry ~= nil then
    if db.hints.sliceExpiry == nil then db.hints.sliceExpiry = db.hints.expiry end
    if db.hints.ruptureExpiry == nil then db.hints.ruptureExpiry = db.hints.expiry end
    db.hints.expiry = nil
  end
  local version = tonumber(db.styleVersion) or 0
  if version < 1 then
    db.width, db.alpha, db.stackGap = 240, 1, 2
    db.style = Copy(RH.defaults.style)
    db.colors = Copy(RH.defaults.colors)
    db.darkColors = Copy(RH.defaults.darkColors)
    for key, values in pairs({
      energy = {height = 18, fontSize = 12}, combo = {height = 9, gap = 2},
      health = {height = 18, fontSize = 12}, swing = {height = 3},
      poison = {size = 28, gap = 2},
    }) do
      db[key] = type(db[key]) == "table" and db[key] or {}
      for field, value in pairs(values) do db[key][field] = value end
    end
    db.cooldown = type(db.cooldown) == "table" and db.cooldown or {}
    db.cooldown.size, db.cooldown.gap = nil, nil
    db.cooldown.essentialSize, db.cooldown.essentialGap = 36, 2
    db.cooldown.utilitySize, db.cooldown.utilityGap = 28, 2
  end
  if version < 2 then
    db.style = type(db.style) == "table" and db.style or {}
    db.style.font = "Inter SemiBold"
    db.health = type(db.health) == "table" and db.health or {}
    db.health.mode = "percent"
  end
  db.styleVersion = 2
end

function RH.MigrateCast(db)
  if type(db) ~= "table" then return end
  db.cast = type(db.cast) == "table" and db.cast or {}
  if db.cast.side == nil then
    local enabled = db.cast.enabled
    db.cast = Copy(RH.defaults.cast)
    if enabled ~= nil then db.cast.enabled = enabled end
  end
  db.cast.mode = nil
end

function RH.MigrateTheme(db)
  if type(db) == "table" and db.theme == "rogue" then db.theme = "default" end
end

function RH.NormalizeBarOrder(db)
  if RH.isRogue then db.stealth = nil end
  local normalized, seen = {}, {}
  if type(db.barOrder) == "table" then
    for _, key in ipairs(db.barOrder) do
      for _, allowed in ipairs(RH.defaults.barOrder) do
        if key == allowed and not seen[key] then
          normalized[#normalized + 1] = key
          seen[key] = true
          break
        end
      end
    end
  end
  local addPaladinSeal = RH.isPaladin and not seen.seal
  for _, key in ipairs(RH.defaults.barOrder) do
    if not seen[key] and not (addPaladinSeal and key == "seal") then normalized[#normalized + 1] = key end
  end
  if addPaladinSeal then
    for index, key in ipairs(normalized) do
      if key == "mana" then
        table.insert(normalized, index + 1, "seal")
        break
      end
    end
  end
  db.barOrder = normalized
end

function RH.IsSecret(value)
  return issecretvalue and issecretvalue(value) or false
end

function RH.Plain(value)
  if RH.IsSecret(value) then return nil end
  return value
end

function RH.Safe(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, a, b, c, d, e, f, g, h = pcall(fn, ...)
  if ok then return a, b, c, d, e, f, g, h end
  return nil
end

function RH.BestKnownForID(id)
  return RH.Knows(id) and id or nil
end

local reported = {}
local function Run(label, fn, ...)
  local ok, err = pcall(fn, ...)
  if not ok then
    RH.lastError = label .. ": " .. tostring(err)
    if not reported[label] then
      reported[label] = true
      RH.Message(RH.lastError)
    end
  end
end

local function SpellInfo(id)
  if C_Spell and C_Spell.GetSpellInfo then return RH.Safe(C_Spell.GetSpellInfo, id) end
  if GetSpellInfo then
    local name, _, icon = RH.Safe(GetSpellInfo, id)
    return name and {name = name, iconID = icon, spellID = id} or nil
  end
end
RH.SpellInfo = SpellInfo

function RH.Knows(id)
  if IsPlayerSpell and RH.Plain(RH.Safe(IsPlayerSpell, id)) == true then return true end
  if IsSpellKnown and RH.Plain(RH.Safe(IsSpellKnown, id)) == true then return true end
  if C_SpellBook and C_SpellBook.IsSpellKnown then
    local playerBank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
    if RH.Plain(RH.Safe(C_SpellBook.IsSpellKnown, id, playerBank)) == true then return true end
  end
  return false
end

function RH.KnownRank(ids)
  if type(ids) == "number" then ids = {ids} end
  if type(ids) ~= "table" then return nil end
  for i = #ids, 1, -1 do if RH.Knows(ids[i]) then return ids[i] end end
  return nil
end

function RH.SpellIcon(id)
  local info = SpellInfo(id)
  if info and not RH.IsSecret(info) then return RH.Plain(info.iconID or info.icon) end
  if C_Spell and C_Spell.GetSpellTexture then return RH.Plain(RH.Safe(C_Spell.GetSpellTexture, id)) end
end

function RH.ItemIcon(id)
  if C_Item and C_Item.GetItemIconByID then return RH.Plain(RH.Safe(C_Item.GetItemIconByID, id)) end
  if GetItemIcon then return RH.Plain(RH.Safe(GetItemIcon, id)) end
end

function RH.ItemCount(id)
  if C_Item and C_Item.GetItemCount then
    local n = RH.Plain(RH.Safe(C_Item.GetItemCount, id, false, false))
    if type(n) == "number" then return n end
  end
  if GetItemCount then
    local n = RH.Plain(RH.Safe(GetItemCount, id, false, false))
    if type(n) == "number" then return n end
  end
  return 0
end

function RH.Message(value)
  if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cffffc040Vigil|r: " .. tostring(value)) end
end

local listeners = {}
function RH.On(event, fn)
  if not listeners[event] then
    listeners[event] = {}
    if not pcall(RH.events.RegisterEvent, RH.events, event) then return false end
  end
  table.insert(listeners[event], fn)
  return true
end

local refreshers = {}
function RH.AddRefresh(fn) table.insert(refreshers, fn) end
function RH.Refresh()
  if not RH.db then return end
  for index, fn in ipairs(refreshers) do Run("refresh " .. index, fn) end
end

RH.events = CreateFrame("Frame")
RH.events:SetScript("OnEvent", function(_, event, ...)
  if event == "PLAYER_LOGIN" then
    VigilDB = type(VigilDB) == "table" and VigilDB or {}
    VigilDB.globalSettings = type(VigilDB.globalSettings) == "table" and VigilDB.globalSettings or {}
    RH.globalSettings = VigilDB.globalSettings
    if type(RH.globalSettings.pvpIndicator) ~= "boolean" then RH.globalSettings.pvpIndicator = true end
    if type(RH.globalSettings.combatIcon) ~= "boolean" then RH.globalSettings.combatIcon = true end
    VigilCharacterDB = type(VigilCharacterDB) == "table" and VigilCharacterDB or {}
    RH.characterDB = VigilCharacterDB
    VigilDB.classes = type(VigilDB.classes) == "table" and VigilDB.classes or {}
    local classStore = VigilDB.classes[RH.class]
    if type(classStore) ~= "table" then classStore = {}; VigilDB.classes[RH.class] = classStore end
    RH.store = classStore
    if RH.isRogue then
      local build = GetBuildInfo and select(2, GetBuildInfo())
      if build and classStore.enchantBuild ~= build then
        classStore.enchants = {}
        classStore.enchantBuild = build
      end
    end
    classStore.profiles = type(classStore.profiles) == "table" and classStore.profiles or {}
    if RH.isRogue then
      for _, profile in pairs(classStore.profiles) do
        RH.MigrateStyle(profile)
        RH.MigrateCast(profile)
        RH.MigrateTheme(profile)
      end
    elseif RH.isMage and classStore.defaultsVersion ~= 1 then
      for _, profile in pairs(classStore.profiles) do
        if type(profile) == "table" then
          if type(profile.health) == "table" and profile.health.height == 8 then profile.health.height = 18 end
          if type(profile.style) == "table" and profile.style.fontOutline == "OUTLINE" then profile.style.fontOutline = "" end
        end
      end
      classStore.defaultsVersion = 1
    end
    MigrateSharedDefaults(classStore)
    RH.HUDProfiles.LoadActive()
  end
  local list = listeners[event]
  if list then for index, fn in ipairs(list) do Run(event .. " " .. index, fn, event, ...) end end
  if event == "PLAYER_LOGIN" then RH.Refresh() end
end)
RH.events:RegisterEvent("PLAYER_LOGIN")
