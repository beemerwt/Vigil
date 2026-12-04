-- Run from the Vigil directory with: luajit tests/hud.lua
local methods = {}
local function Frame(parent)
  return setmetatable({parent = parent, width = 0, height = 0, level = 0,
    scripts = {}, regions = {}, children = {}, shown = true}, {__index = methods})
end

for _, name in ipairs({
  "RegisterEvent", "SetFrameStrata", "SetMovable", "EnableMouse", "RegisterForDrag",
  "HookScript", "SetClipsChildren", "SetFont", "SetTextColor", "SetJustifyH",
  "SetMinMaxValues", "SetStatusBarColor", "SetScale", "SetTexCoord", "SetDesaturated",
  "SetBlendMode",
}) do
  methods[name] = function() end
end

function methods:SetVertexColor(...) self.tint = {...} end
function methods:SetAlpha(alpha) self.alpha = alpha end
function methods:SetCooldown(_, duration) self.duration = duration end
function methods:SetValue(value) self.value = value end
function methods:SetSize(width, height) self.width, self.height = width, height end
function methods:GetSize() return self.width, self.height end
function methods:GetWidth() return self.width end
function methods:GetHeight() return self.height end
function methods:SetWidth(width) self.width = width end
function methods:SetHeight(height) self.height = height end
function methods:SetFrameLevel(level) self.level = level end
function methods:GetFrameLevel() return self.level end
function methods:GetEffectiveScale() return 1 end
function methods:SetScript(event, handler) self.scripts[event] = handler end
function methods:SetShown(shown) self.shown = shown end
function methods:IsShown() return self.shown end
function methods:Show() self:SetShown(true) end
function methods:Hide() self:SetShown(false) end
function methods:SetAllPoints(target) self.allPoints = target end
function methods:SetPoint(...) self.point = {...} end
function methods:ClearAllPoints() self.point, self.allPoints = nil, nil end
function methods:SetTexture(texture) self.texture = texture end
function methods:SetAtlas() self:SetSize(16, 16) end
function methods:SetText(value) self.text = value end
function methods:CreateTexture()
  local texture = Frame(self)
  self.regions[#self.regions + 1] = texture
  return texture
end
function methods:CreateFontString() return Frame(self) end
function methods:GetStatusBarTexture()
  if not self.statusTexture then self.statusTexture = self:CreateTexture() end
  return self.statusTexture
end
function methods:SetStatusBarTexture(texture) self:GetStatusBarTexture():SetTexture(texture) end

CreateFrame = function(_, _, parent)
  local frame = Frame(parent)
  if parent then parent.children[#parent.children + 1] = frame end
  return frame
end
UIParent = Frame()
Enum = {PowerType = {Mana = 0, Rage = 1, Energy = 3, ComboPoints = 4}}
UnitAttackSpeed = function() return 2, 2 end
UnitPower = function() return 40 end
UnitPowerMax = function() return 100 end
UnitHealth = function() return 150000 end
UnitHealthMax = function() return 240000 end

local now, inCombat, gcdInfo
local secret = setmetatable({}, {
  __lt = function() error("cannot compare secret values") end,
  __div = function() error("cannot do arithmetic with secret values") end,
})
issecretvalue = function(value) return value == secret end
function methods:SetFormattedText(format, value)
  -- The native font widget can format a protected value.
  self.text = string.format(format, value == secret and 42 or value)
end
GetTime = function() return now end
InCombatLockdown = function() return inCombat end
C_Spell = {GetSpellCooldown = function(id)
  if id == 29515 then return gcdInfo end
  if id == 123 then return {isOnGCD = true} end
end}

-- Load the HUD and its dependencies in manifest order and dispatch real Core events.
local hudFiles = {
  ["Core.lua"] = true, ["HUDProfiles.lua"] = true, ["Style.lua"] = true, ["Rogue/Data.lua"] = true,
  ["Druid/Forms.lua"] = true, ["HUDGCD.lua"] = true, ["HUDHealth.lua"] = true,
  ["Warrior/Swings.lua"] = true, ["Warrior/HUD.lua"] = true, ["Mage/HUD.lua"] = true, ["Rogue/HUD.lua"] = true, ["Druid/HUD.lua"] = true,
}

local warriorCooldownFiles = {
  ["CooldownModel.lua"] = true, ["CooldownAura.lua"] = true, ["CooldownIcons.lua"] = true,
  ["Warrior/Stances.lua"] = true, ["Warrior/Cooldowns.lua"] = true,
}

local function LoadHUD(class, loadCooldowns)
  UnitClass = function() return class, class end
  VigilDB, VigilCharacterDB = nil, nil
  local addon = {}
  for path in io.lines("Vigil.toc") do
    if hudFiles[path] or loadCooldowns and warriorCooldownFiles[path] then
      assert(loadfile(path))("Vigil", addon)
    end
  end
  return addon
end

local function Dispatch(addon, event, ...)
  addon.events.scripts.OnEvent(addon.events, event, ...)
  assert(not addon.lastError, addon.lastError)
end

local function Refresh(addon)
  addon.Refresh()
  assert(not addon.lastError, addon.lastError)
end

local function Spark(border)
  for _, region in ipairs(border.regions) do
    if region.texture and region.texture:match("gcd_glow$") then return region end
  end
  error("GCD spark texture missing")
end

local function TestGCD(class, hostSetting, barKey, textKey)
  now, gcdInfo, inCombat = 10.25, {isActive = true, startTime = 10, duration = 1}, false
  local addon = LoadHUD(class)
  Dispatch(addon, "SPELL_UPDATE_COOLDOWN", 123)
  assert(not addon.gcd, "GCD should wait until the HUD is built")
  Dispatch(addon, "PLAYER_LOGIN")
  local border = addon.gcd
  local spark = Spark(border)
  assert(border.parent == addon[barKey] and border.allPoints == addon[barKey], "GCD must cover the class resource bar")
  assert(border.level == addon[textKey].parent.level + 1, "GCD must draw above the resource text overlay")
  assert(border:IsShown() and spark:IsShown(), "an active GCD at login should show progress")
  local earlyX = spark.point[4]
  now = 10.375
  border.scripts.OnUpdate()
  assert(spark.point[4] > earlyX, "the spark should advance from the exact start time")
  now = 11
  border.scripts.OnUpdate()
  assert(not border:IsShown() and not spark:IsShown() and not border.scripts.OnUpdate, "expiry must stop and hide the GCD")
  Dispatch(addon, "SPELL_UPDATE_COOLDOWN", 123)
  assert(not border:IsShown(), "a stale cooldown response should not restart an expired border")

  -- A named cooldown update can date the next estimated GCD before cast success.
  now, gcdInfo = 22, {isActive = true, startTime = secret, duration = secret}
  Dispatch(addon, "SPELL_UPDATE_COOLDOWN")
  assert(border:IsShown(), "unreadable timing should show an estimated GCD")
  now = 22.5
  Dispatch(addon, "SPELL_UPDATE_COOLDOWN", 123)
  now = 22.75
  Dispatch(addon, "UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 123)
  now = 23.25
  border.scripts.OnUpdate()
  assert(border:IsShown(), "cast success should restart the estimated GCD")
  now = 23.625
  border.scripts.OnUpdate()
  assert(not border:IsShown(), "the restarted GCD should expire one second after the named update")

  now, gcdInfo = 30.25, {isActive = true, startTime = 30, duration = 1}
  Dispatch(addon, "SPELL_UPDATE_COOLDOWN")
  gcdInfo = {isActive = secret}
  Dispatch(addon, "SPELL_UPDATE_COOLDOWN")
  assert(not border:IsShown(), "unreadable activity should stop the border")

  addon.preview = true
  Refresh(addon)
  assert(border:IsShown() and spark:IsShown() and not border.scripts.OnUpdate, "preview should show a static border")
  local activeProfile = addon.db
  local otherProfile = addon.Copy(activeProfile)
  otherProfile[hostSetting].enabled = false
  addon.db = otherProfile
  Refresh(addon)
  assert(not border:IsShown(), "a profile with the host bar disabled should hide the preview")
  addon.db = activeProfile
  Refresh(addon)
  assert(border:IsShown(), "switching back should restore the preview")

  activeProfile.gcd.enabled = false
  Refresh(addon)
  assert(not border:IsShown(), "disabling the GCD should hide the preview")
  activeProfile.gcd.enabled = true
  activeProfile.enabled = false
  Refresh(addon)
  assert(not border:IsShown(), "disabling the HUD should hide the preview")
  activeProfile.enabled = true
  activeProfile.style.borderSize = 0
  inCombat = true
  Refresh(addon)
  assert(not border:IsShown(), "a deferred combat layout should still hide a disabled border")
  activeProfile.style.borderSize = 1
  activeProfile.width = 0
  inCombat = false
  Dispatch(addon, "PLAYER_REGEN_ENABLED")
  assert(not spark:IsShown(), "a zero-sized host should have no visible border progress")
  activeProfile.width = 240
  addon.preview = false
  Refresh(addon)
  assert(not border:IsShown(), "exiting preview should respect the unavailable GCD")
end

local classes = {
  {"MAGE", "mana", "manaBar", "manaText"},
  {"ROGUE", "energy", "energyBar", "energyText"},
  {"DRUID", "primary", "energyBar", "energyText"},
  {"WARRIOR", "rage", "rageBar", "rageText"},
}

for _, class in ipairs(classes) do TestGCD(unpack(class)) end
print("PASS: GCD timing, preview, and profile changes across all four HUDs")

local function TestHealthText(class)
  now, gcdInfo, inCombat = 10, nil, false
  local health, maxHealth, percent = 150000, 230000, nil
  UnitHealth = function() return health end
  UnitHealthMax = function() return maxHealth end
  UnitHealthPercent = function() return percent end
  CurveConstants = {ScaleTo100 = {}}
  AbbreviateLargeNumbers = function(value)
    assert(value == secret)
    return "protected health"
  end

  local addon = LoadHUD(class)
  Dispatch(addon, "PLAYER_LOGIN")
  local currentText, percentText = addon.healthText, addon.healthPercentText
  addon.db.health.text, addon.db.health.mode = true, "both"
  Refresh(addon)
  assert(currentText.text == "150 K" and percentText.text == "65%", "both mode should format health and its computed percent")

  percent = 42.25
  Dispatch(addon, "UNIT_HEALTH", "player")
  assert(percentText.text == "42%", "readable API percent should take precedence over the numeric fallback")
  addon.db.health.mode = "percent"
  Refresh(addon)
  assert(currentText.text == "42%" and percentText.text == "" and not percentText:IsShown(),
    "percent mode should clear and hide the secondary label")

  health, maxHealth, percent = secret, secret, secret
  addon.db.health.mode = "both"
  Refresh(addon)
  assert(currentText.text == "protected health" and percentText.text == "", "protected health should use native abbreviation")
  AbbreviateLargeNumbers = nil
  percent = nil
  Dispatch(addon, "UNIT_HEALTH", "player")
  assert(currentText.text == "" and percentText.text == "", "unformattable protected values should leave blank labels")

  health, maxHealth = nil, nil
  Dispatch(addon, "UNIT_HEALTH", "player")
  assert(currentText.text == "" and percentText.text == "", "missing health should leave blank labels")

  addon.preview = true
  Refresh(addon)
  assert(currentText.text == "75" and percentText.text == "75%", "preview should supply both sample values")
  addon.db.health.mode = "current"
  Refresh(addon)
  assert(currentText.text == "75" and percentText.text == "" and not percentText:IsShown(),
    "current mode should clear and hide the secondary label")
end

for _, class in ipairs(classes) do TestHealthText(class[1]) end
print("PASS: live, protected, and preview health text across all four HUDs")

local function TestWarriorRage()
  local power = 0
  UnitPower = function(unit, powerType)
    assert(unit == "player" and powerType == 1, "the Warrior HUD must read rage from the player")
    return power
  end
  local addon = LoadHUD("WARRIOR")
  Dispatch(addon, "PLAYER_LOGIN")
  assert(addon.rageBar.value == 0 and addon.rageText.text == "0")
  power = 100
  Dispatch(addon, "UNIT_POWER_FREQUENT", "player", "RAGE")
  assert(addon.rageBar.value == 100 and addon.rageText.text == "100")
  power = secret
  Dispatch(addon, "UNIT_POWER_UPDATE", "player", "RAGE")
  assert(addon.rageText:IsShown() and addon.rageText.text == "42",
    "the enabled Rage number should display protected rage")
  addon.db.rage.text = false
  Refresh(addon)
  assert(not addon.rageText:IsShown(), "turning off Rage number should hide protected rage text")
  addon.db.rage.text = true
  addon.preview = true
  Refresh(addon)
  assert(addon.rageBar.value == 65 and addon.rageText.text == "65", "rage should use a preview sample")
  addon.preview, power = false, nil
  Refresh(addon)
  assert(addon.rageBar.value == 0 and addon.rageText.text == "", "exiting preview should clear missing rage")
  UnitPower = function() return 40 end
  local unsupported = LoadHUD("PRIEST", true)
  assert(not unsupported.supported and not unsupported.hud and not unsupported.events)
end

TestWarriorRage()
print("PASS: Warrior live and preview rage; unsupported classes stay inactive")

local function TestWarriorSwings()
  now, gcdInfo, inCombat = 100, nil, false
  local trained, weapon = false, true
  CanDualWield = function() return trained end
  C_PaperDollInfo = {OffhandHasWeapon = function() return weapon end}

  local addon = LoadHUD("WARRIOR")
  Dispatch(addon, "PLAYER_SWING", 2, 1)
  Dispatch(addon, "PLAYER_LOGIN")
  local main, off = addon.swingMain, addon.swingOff
  assert(main and main:IsShown() and off and not off:IsShown(),
    "an untrained Warrior should only show the main-hand timer even with a positive off-hand speed")
  local block = main.parent
  assert(block:GetHeight() == 3, "one visible swing timer should occupy three pixels")

  trained = true
  Dispatch(addon, "SPELLS_CHANGED")
  assert(off:IsShown() and block:GetHeight() == 7, "learning Dual Wield with a weapon should add the off-hand timer")
  Dispatch(addon, "PLAYER_SWING", 3, 0)
  now = 101
  Dispatch(addon, "PLAYER_SWING", 2, 1)
  assert(main.value == 1 and off.value == 0, "an off-hand attack should restart only its own timer")
  now = 101.5
  block.scripts.OnUpdate(block, 0.05)
  assert(main.value == 1.5 and off.value == 0.5, "both swing timers should advance independently")

  inCombat, weapon = true, false
  Dispatch(addon, "PLAYER_EQUIPMENT_CHANGED", 17, true)
  Dispatch(addon, "PLAYER_SWING", 2, 1)
  assert(not off:IsShown() and block:GetHeight() == 3, "a shield should remove the off-hand timer in combat")
  now, weapon = 102, true
  Dispatch(addon, "PLAYER_EQUIPMENT_CHANGED", 17, true)
  assert(off:IsShown() and off.value == 2, "equipping a weapon should discard the stale off-hand swing")
  inCombat, weapon, addon.preview = false, false, true
  Refresh(addon)
  assert(not off:IsShown(), "preview should respect a missing off-hand weapon")

  CanDualWield, C_PaperDollInfo = nil, nil
  IsPlayerSpell = function(id) return id == 674 end
  local item = 101
  GetInventoryItemID = function(_, slot) assert(slot == 17) return item end
  Enum.ItemClass = {Weapon = 2, Armor = 4}
  C_Item = {GetItemInfoInstant = function(id)
    return id, nil, nil, nil, nil, id == 102 and 2 or 4
  end}
  addon.preview = false
  Dispatch(addon, "PLAYER_EQUIPMENT_CHANGED", 17, true)
  assert(not off:IsShown(), "a held armor item must fail the weapon fallback")
  item = 102
  Dispatch(addon, "PLAYER_EQUIPMENT_CHANGED", 17, true)
  assert(off:IsShown(), "the learned skill and equipped weapon fallbacks should show the off-hand timer")
  item = nil
  Dispatch(addon, "PLAYER_EQUIPMENT_CHANGED", 17, false)
  assert(not off:IsShown(), "an empty slot must remove the off-hand timer")
  addon.db.swing.enabled = false
  Refresh(addon)
  assert(not block:IsShown(), "disabling swings should remove the entire swing block")
end

TestWarriorSwings()
print("PASS: Warrior swing timing and off-hand equipment eligibility")

local function VisibleSpells(frame, bySpell)
  local result = {}
  local function Visit(child)
    if not child:IsShown() or child.alpha == 0 then return end
    if type(child.texture) == "table" and type(child.texture.texture) == "number" then
      result[#result + 1] = child.texture.texture
      if bySpell then bySpell[child.texture.texture] = child end
    end
    for _, nested in ipairs(child.children) do Visit(nested) end
  end
  Visit(frame)
  return table.concat(result, ",")
end

local function TestWarriorStances()
  now, inCombat = 100, false
  local stance, activeSpell = nil, nil
  GetShapeshiftFormID = function() return stance end
  GetNumShapeshiftForms = function() return 2 end
  GetShapeshiftFormInfo = function(index)
    local spell = index == 1 and 2457 or 71
    return 1, spell == activeSpell, true, spell
  end
  local names = {[100] = "Charge", [6178] = "Charge", [355] = "Taunt",
    [20252] = "Intercept", [772] = "Rend", [2687] = "Bloodrage", [999] = "Configured aura"}
  C_Spell.GetSpellInfo = function(id)
    if id == "Charge" then return {spellID = 11578, name = "Charge", iconID = 11578} end
    if names[id] then return {spellID = id, name = names[id], iconID = id} end
  end
  IsPlayerSpell = function(id) return names[id] ~= nil and id ~= 100 and id ~= 999 end
  local vanguard = false
  local knows = IsPlayerSpell
  IsPlayerSpell = function(id) return id == 1310317 and vanguard or knows(id) end
  C_Spell.GetOverrideSpell = function(id)
    if vanguard and id == 6178 then return 1240288 end
    return id
  end
  names[1240288] = "Charge"
  C_Spell.IsSpellUsable = function(id) return id ~= 355 or stance == 18 or activeSpell == 71, false end
  local baseline = {100, 772, 355, 20252}
  Enum.CooldownViewerCategory = {Essential = 0, Utility = 1}
  C_CooldownViewer = {
    GetCooldownViewerCategorySet = function(category) return category == 0 and baseline or {2687, 355} end,
    GetCooldownViewerCooldownInfo = function(id) return {spellID = id} end,
  }

  local addon = LoadHUD("WARRIOR", true)
  Dispatch(addon, "PLAYER_LOGIN")
  local rows = addon.cooldownRows
  assert(rows and VisibleSpells(rows.essential) == "", "login must wait for a readable stance")
  stance = 17
  Dispatch(addon, "UPDATE_SHAPESHIFT_FORM")
  local visible = {}
  assert(VisibleSpells(rows.essential, visible) == "6178,772", "Battle must show ranked Charge and Rend in baseline order")
  local utility = {}
  assert(VisibleSpells(rows.utility, utility) == "2687,355", "Utility should be shared")
  assert(utility[355].texture.tint[1] == 0.4, "an off-stance Utility spell should use the reported usability")
  local originalCooldown = C_Spell.GetSpellCooldown
  C_Spell.GetSpellCooldown = function(id)
    if id == 6178 then return {isActive = true, startTime = 100, duration = 15} end
    return originalCooldown(id)
  end
  Dispatch(addon, "SPELL_UPDATE_COOLDOWN")
  assert(visible[6178].cooldown.duration == 15, "a stance icon must show the resolved spell's cooldown")
  C_Spell.GetSpellCooldown = originalCooldown

  inCombat, stance, activeSpell = true, nil, 71
  Dispatch(addon, "UPDATE_SHAPESHIFT_FORM")
  assert(VisibleSpells(rows.essential) == "772,355", "Defensive must switch in combat using the active stance spell")
  assert(VisibleSpells(rows.utility) == "2687,355", "a stance switch must preserve Utility")
  assert(utility[355].texture.tint[1] == 1, "Utility usability should update when its stance becomes active")
  activeSpell = nil
  Dispatch(addon, "UPDATE_SHAPESHIFT_FORM")
  assert(VisibleSpells(rows.essential) == "772,355", "a transient unreadable stance must preserve the last row")
  stance = 19
  Dispatch(addon, "UPDATE_SHAPESHIFT_FORM")
  assert(VisibleSpells(rows.essential) == "20252", "Berserker must switch in combat to its own row")
  assert(addon.CDM.ActivePresetID() == "baseline", "stance switches must preserve the active cooldown preset")

  inCombat, stance, vanguard = false, 18, true
  Dispatch(addon, "PLAYER_REGEN_ENABLED")
  Dispatch(addon, "PLAYER_TALENT_UPDATE")
  Dispatch(addon, "UPDATE_SHAPESHIFT_FORM")
  assert(VisibleSpells(rows.essential) == "1240288,772,355", "Vanguard should add its Charge override to Defensive")
  baseline = {}
  Dispatch(addon, "SPELLS_CHANGED")
  assert(addon.cooldownCategoryStatus.essential == "empty" and VisibleSpells(rows.essential) == "",
    "an available but empty Blizzard row should stay empty")
  assert(addon.CDM.BeginDraft())
  assert(addon.CDM.Add({spellID = 999, auraID = 999, row = "essential", mode = "aura", hideAbsent = false}))
  C_CooldownViewer = nil
  Dispatch(addon, "SPELLS_CHANGED")
  assert(addon.cooldownCategoryStatus.essential == "unavailable" and VisibleSpells(rows.essential) == "999",
    "an explicit aura for an unlearned spell must display when Blizzard rows are unavailable")
end

TestWarriorStances()
print("PASS: Warrior stance rows, shared Utility, and native/explicit cooldown entries")
