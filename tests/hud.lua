-- Run from the Vigil directory with: luajit tests/hud.lua
local methods = {}
local function Frame(parent)
  return setmetatable({parent = parent, width = 0, height = 0, level = 0,
    scripts = {}, regions = {}, children = {}, shown = true}, {__index = methods})
end

for _, name in ipairs({
  "RegisterEvent", "SetFrameStrata", "SetMovable", "EnableMouse", "RegisterForDrag",
  "HookScript", "SetFont", "SetTextColor", "SetJustifyH",
  "SetScale", "SetTexCoord", "SetDesaturated",
  "SetBlendMode", "SetResizable", "SetClampedToScreen", "SetAutoFocus", "SetWordWrap", "ClearFocus",
  "EnableMouseWheel", "EnableKeyboard", "SetScrollChild", "SetVerticalScroll",
  "SetOrientation", "SetValueStep", "SetThumbTexture", "HasFocus", "GetVerticalScrollRange",
}) do
  methods[name] = function() end
end

function methods:SetVertexColor(...) self.tint = {...} end
function methods:SetStatusBarColor(...) self.barColor = {...} end
function methods:SetClipsChildren(value) self.clipsChildren = value end
function methods:SetAlpha(alpha) self.alpha = alpha end
function methods:SetCooldown(_, duration) self.duration = duration end
function methods:SetMinMaxValues(minimum, maximum) self.minimum, self.maximum = minimum, maximum end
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
function methods:SetColorTexture(...) self.tint = {...} end
function methods:CreateAnimationGroup()
  return {
    SetLooping = function() end,
    Play = function(self) self.playing = true end,
    Stop = function(self) self.playing = false end,
    CreateAnimation = function()
      return {SetOrder = function() end, SetDuration = function() end,
        SetFromAlpha = function() end, SetToAlpha = function() end}
    end,
  }
end
function methods:SetGradientAlpha(axis) self.gradient = axis end
function methods:SetAtlas(atlas)
  self.atlas = atlas
  if atlas == "combat_swords-icon" then
    self:SetSize(48, 48)
  elseif atlas == "UI-HUD-UnitFrame-SmallCircle-Horde" then
    self:SetSize(19, 21)
  else
    self:SetSize(16, 16)
  end
end
function methods:SetText(value) self.text = value end
function methods:GetText() return self.text end
function methods:GetStringWidth() return #(self.text or "") * 6 end
function methods:GetRegions() return unpack(self.regions) end
function methods:GetCenter() return 0, 0 end
function methods:GetVerticalScroll() return 0 end
function methods:SetFontString(label) self.label = label end
function methods:GetFontString() return self.label end
function methods:SetChecked(checked) self.checked = checked end
function methods:GetChecked() return self.checked end
function methods:SetEnabled(enabled) self.enabled = enabled end
function methods:IsEnabled() return self.enabled ~= false end
function methods:CreateTexture()
  local texture = Frame(self)
  self.regions[#self.regions + 1] = texture
  return texture
end
function methods:CreateFontString()
  local label = Frame(self)
  self.regions[#self.regions + 1] = label
  return label
end
function methods:GetStatusBarTexture()
  if not self.statusTexture then self.statusTexture = self:CreateTexture() end
  return self.statusTexture
end
function methods:SetStatusBarTexture(texture) self:GetStatusBarTexture():SetTexture(texture) end

CreateFrame = function(_, name, parent)
  local frame = Frame(parent)
  if parent then parent.children[#parent.children + 1] = frame end
  if name then _G[name] = frame end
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
  ["Druid/Forms.lua"] = true, ["Druid/Shift.lua"] = true, ["HUDGCD.lua"] = true, ["HUDHealth.lua"] = true, ["HUDPredictions.lua"] = true,
  ["Warrior/Swings.lua"] = true, ["Warrior/HUD.lua"] = true, ["Mage/HUD.lua"] = true, ["Rogue/HUD.lua"] = true, ["Druid/HUD.lua"] = true,
  ["Paladin/Aura.lua"] = true, ["Paladin/Seal.lua"] = true,
}

local cooldownFiles = {
  ["CooldownModel.lua"] = true, ["CooldownAura.lua"] = true, ["CooldownIcons.lua"] = true,
  ["Warrior/Stances.lua"] = true, ["Warrior/Cooldowns.lua"] = true,
  ["Mage/Cooldowns.lua"] = true,
}

local function LoadHUD(class, loadCooldowns, loadSettings)
  UnitClass = function() return class, class end
  VigilDB, VigilCharacterDB = nil, nil
  if loadSettings then SlashCmdList = {} end
  local addon = {}
  for path in io.lines("Vigil.toc") do
    if hudFiles[path] or loadCooldowns and cooldownFiles[path]
      or loadSettings and (path == "UIWidgets.lua" or path == "OptionsUI.lua" or path:match("/Options%.lua$")) then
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
  {"PALADIN", "mana", "manaBar", "manaText"},
  {"ROGUE", "energy", "energyBar", "energyText"},
  {"DRUID", "primary", "energyBar", "energyText"},
  {"WARRIOR", "rage", "rageBar", "rageText"},
}

for _, class in ipairs(classes) do TestGCD(unpack(class)) end
print("PASS: GCD timing, preview, and profile changes across all five HUDs")

local function VisibleTint(frame, red, green, blue)
  if not frame:IsShown() then return end
  for _, region in ipairs(frame.regions) do
    local color = region.tint
    if region:IsShown() and color and color[1] == red and color[2] == green and color[3] == blue then
      return region
    end
  end
  for _, child in ipairs(frame.children) do
    local region = VisibleTint(child, red, green, blue)
    if region then return region end
  end
end

local function TestHealingPrediction(class)
  now, gcdInfo, inCombat = 10, nil, false
  local health, incoming, absorbs = 50, 0, 0
  UnitHealth = function() return health end
  UnitHealthMax = function() return 100 end
  UnitGetIncomingHeals = function(unit, caster)
    assert(unit == "player" and caster == nil, "healing should include every source on the player")
    return incoming
  end
  UnitGetTotalHealAbsorbs = function() return absorbs end
  local addon = LoadHUD(class)
  Dispatch(addon, "UNIT_HEAL_PREDICTION", "player")
  Dispatch(addon, "PLAYER_LOGIN")
  local bar = addon.healthBar
  local function Overlay() return VisibleTint(bar, 0.55, 1, 0.65) end

  incoming, absorbs = 35, 10
  Dispatch(addon, "UNIT_HEAL_PREDICTION", "player")
  local overlay = Overlay()
  assert(overlay and overlay.point[4] == 120 and overlay.width == 59.5,
    class .. " should show incoming healing after absorbs, starting at current health")
  health = 90
  Dispatch(addon, "UNIT_HEALTH", "player")
  assert(math.abs(Overlay().width - 23.8) < 0.001, "incoming healing should cap at full health")
  absorbs = 40
  Dispatch(addon, "UNIT_HEAL_ABSORB_AMOUNT_CHANGED", "player")
  assert(not Overlay(), "fully absorbed healing should clear the overlay")
  incoming = secret
  Dispatch(addon, "UNIT_HEAL_PREDICTION", "player")
  assert(not Overlay(), "unreadable incoming healing should clear the overlay")

  addon.preview = true
  Refresh(addon)
  assert(Overlay(), "preview should show sample healing")
  addon.preview = false
  Refresh(addon)
  assert(not Overlay(), "leaving preview should return to live values")
  incoming, absorbs = 10, 0
  addon.db.health.prediction = false
  Refresh(addon)
  assert(not Overlay(), "disabling healing prediction should hide the overlay")
  UnitGetIncomingHeals, UnitGetTotalHealAbsorbs = nil, nil
end

for _, class in ipairs(classes) do TestHealingPrediction(class[1]) end
print("PASS: incoming healing prediction across all five HUDs")

local function TestProtectedHealingPrediction(class)
  now, gcdInfo, inCombat = 10, nil, false
  local health, incoming, absorbs = 50, 0, 10
  local nativeReadFails
  local protectHealth, protectHealing = true, true
  local values = {}
  local function Protect(value)
    local token = setmetatable({}, getmetatable(secret))
    values[token] = value
    return token
  end
  local originalIsSecret = issecretvalue
  issecretvalue = function(value) return values[value] ~= nil or originalIsSecret(value) end
  UnitHealth = function() return protectHealth and Protect(health) or health end
  UnitHealthMax = function() return protectHealth and Protect(100) or 100 end
  UnitGetIncomingHeals = function() return protectHealing and Protect(incoming) or incoming end
  UnitGetTotalHealAbsorbs = function() return protectHealing and Protect(absorbs) or absorbs end

  Enum.UnitHealAbsorbMode = {ReducedByIncomingHeals = 0}
  Enum.UnitIncomingHealClampMode = {MissingHealth = 0}
  CreateUnitHealPredictionCalculator = function()
    return {
      SetHealAbsorbMode = function(self, mode) self.absorbMode = mode end,
      SetIncomingHealClampMode = function(self, mode) self.clampMode = mode end,
      SetIncomingHealOverflowPercent = function(self, overflow) self.overflow = overflow end,
      GetMaximumHealth = function() return Protect(100) end,
      GetIncomingHeals = function(self)
        local amount = self.incoming
        if self.absorbMode == Enum.UnitHealAbsorbMode.ReducedByIncomingHeals then
          amount = math.max(0, amount - self.absorbs)
        end
        if self.clampMode == Enum.UnitIncomingHealClampMode.MissingHealth then
          amount = math.min(amount, math.max(0, 100 * (self.overflow or 1) - self.health))
        end
        return Protect(amount)
      end,
    }
  end
  UnitGetDetailedHealPrediction = function(unit, healer, calculator)
    if nativeReadFails then error("native heal prediction refused") end
    assert(unit == "player" and healer == nil, "the prediction should include every source healing the player")
    calculator.health, calculator.incoming, calculator.absorbs = health, incoming, absorbs
  end

  local addon = LoadHUD(class)
  Dispatch(addon, "PLAYER_LOGIN")
  local healthBar = addon.healthBar
  local function PredictionWidth(frame)
    if not frame:IsShown() then return end
    local color = frame.barColor
    if color and color[1] == 0.55 and color[2] == 1 and color[3] == 0.65 then
      local point = frame.point
      assert(point and point[1] == "LEFT" and point[2] == healthBar:GetStatusBarTexture() and point[3] == "RIGHT",
        "incoming healing should start at the right edge of actual health")
      assert(frame.parent.clipsChildren and frame.parent.width == 238,
        "the healing segment should be clipped inside the health bar")
      assert(issecretvalue(frame.value) and issecretvalue(frame.maximum),
        "the native widget should accept the protected heal amount and range")
      return frame.width * values[frame.value] / values[frame.maximum]
    end
    for _, child in ipairs(frame.children) do
      local width = PredictionWidth(child)
      if width then return width end
    end
  end
  local function AssertWidth(expected)
    local width = PredictionWidth(healthBar) or 0
    assert(math.abs(width - expected) < 0.001,
      string.format("protected healing should display %.1f pixels, got %.1f", expected, width))
  end

  inCombat, incoming = true, 35
  protectHealth = false
  Dispatch(addon, "UNIT_HEAL_PREDICTION", "player")
  AssertWidth(59.5)
  protectHealth, protectHealing = true, false
  Dispatch(addon, "UNIT_HEAL_PREDICTION", "player")
  AssertWidth(59.5)
  protectHealing = true
  Dispatch(addon, "UNIT_HEAL_PREDICTION", "player")
  AssertWidth(59.5)
  health = 90
  Dispatch(addon, "UNIT_HEALTH", "player")
  AssertWidth(23.8)
  health = 100
  Dispatch(addon, "UNIT_HEALTH", "player")
  AssertWidth(0)
  health, absorbs = 50, 40
  Dispatch(addon, "UNIT_HEAL_ABSORB_AMOUNT_CHANGED", "player")
  AssertWidth(0)
  absorbs, incoming = 0, 35
  Dispatch(addon, "UNIT_HEAL_PREDICTION", "player")
  AssertWidth(83.3)
  incoming = 0
  Dispatch(addon, "UNIT_HEAL_PREDICTION", "player")
  AssertWidth(0)

  incoming = 25
  Dispatch(addon, "UNIT_HEAL_PREDICTION", "player")
  AssertWidth(59.5)
  addon.preview = true
  Refresh(addon)
  AssertWidth(0)
  assert(VisibleTint(healthBar, 0.55, 1, 0.65), "preview should replace the live native prediction")
  addon.preview = false
  Refresh(addon)
  AssertWidth(59.5)
  addon.db.health.prediction = false
  Refresh(addon)
  AssertWidth(0)

  addon.db.health.prediction, nativeReadFails = true, true
  protectHealth, protectHealing = false, false
  Dispatch(addon, "UNIT_HEAL_PREDICTION", "player")
  AssertWidth(0)
  local fallback = assert(VisibleTint(healthBar, 0.55, 1, 0.65), "a failed native read should fall back to readable healing")
  assert(fallback.width == 59.5, "fallback should preserve the prediction amount")

  CreateUnitHealPredictionCalculator, UnitGetDetailedHealPrediction = nil, nil
  UnitGetIncomingHeals, UnitGetTotalHealAbsorbs = nil, nil
  issecretvalue, inCombat = originalIsSecret, false
  UnitHealth = function() return 150000 end
  UnitHealthMax = function() return 240000 end
end

TestProtectedHealingPrediction("DRUID")
TestProtectedHealingPrediction("PALADIN")
print("PASS: native incoming healing prediction with protected values")

local function AdvanceFrames(frame, elapsed)
  if not frame:IsShown() then return end
  if frame.scripts.OnUpdate then frame.scripts.OnUpdate(frame, elapsed) end
  for _, child in ipairs(frame.children) do AdvanceFrames(child, elapsed) end
end

local function TestManaPrediction(class)
  now, gcdInfo, inCombat = 10, nil, false
  local cast, channel, form
  UnitCastingInfo = function()
    if cast then return "Cast", nil, nil, 10000, 14000, nil, nil, nil, cast end
  end
  UnitChannelInfo = function()
    if channel then return "Channel", nil, nil, 10000, 14000, nil, nil, channel end
  end
  GetShapeshiftFormID = function() return form end
  C_Spell.GetSpellPowerCost = function(id)
    assert(id == 456)
    return {{type = Enum.PowerType.Energy, cost = 80},
      {type = Enum.PowerType.Mana, cost = 25, costPerSec = 10}}
  end

  local addon = LoadHUD(class)
  Dispatch(addon, "PLAYER_LOGIN")
  local primary = addon.manaBar or addon.energyBar
  local secondary = addon.secondaryBar
  local function Overlay(bar) return VisibleTint(bar, 0.03, 0.11, 0.23) end

  cast = 456
  Dispatch(addon, "UNIT_SPELLCAST_START", "player")
  local overlay = Overlay(primary)
  assert(overlay and overlay:GetWidth() == 59.5,
    class .. " should shade a quarter of the mana bar for a 25-mana cast")
  local clip = overlay.point[2]
  assert(overlay.point[1] == "BOTTOMRIGHT" and clip.allPoints == primary:GetStatusBarTexture() and clip.clipsChildren,
    "mana cost should be anchored and clipped to the current mana fill")
  if secondary then
    assert(not Overlay(secondary), "caster-form background energy should have no mana overlay")
    for _, catOrBear in ipairs({1, 5}) do
      inCombat, form = true, catOrBear
      Dispatch(addon, "UPDATE_SHAPESHIFT_FORM")
      assert(not Overlay(primary) and Overlay(secondary), "Cat and Bear should use secondary mana even in combat")
    end
    addon.db.secondary.enabled = false
    Refresh(addon)
    assert(not Overlay(secondary), "a disabled secondary bar should hide its prediction even in combat")
    addon.db.secondary.enabled = true
    inCombat = false
    Dispatch(addon, "PLAYER_REGEN_ENABLED")
    for _, manaForm in ipairs({31, 3}) do
      form = manaForm
      Dispatch(addon, "UPDATE_SHAPESHIFT_FORM")
      assert(Overlay(primary) and not Overlay(secondary), "Moonkin and travel forms should use primary mana")
    end
    addon.db.primary.enabled = false
    Refresh(addon)
    assert(not Overlay(primary) and not Overlay(secondary), "hidden primary mana should not move onto the energy bar")
    addon.db.primary.enabled = true
    Refresh(addon)
  end

  cast, channel = nil, 456
  Dispatch(addon, "UNIT_SPELLCAST_CHANNEL_START", "player")
  assert(math.abs(Overlay(primary):GetWidth() - 95.2) < 0.001, "show the total remaining cost when a channel starts")
  now = 12
  AdvanceFrames(addon.hud, 0.05)
  assert(math.abs(Overlay(primary):GetWidth() - 47.6) < 0.001, "the predicted cost should shrink as the channel advances")
  channel = nil
  Dispatch(addon, "UNIT_SPELLCAST_INTERRUPTED", "player")
  assert(not Overlay(primary), "an interrupted spell should clear the prediction")

  local deferred
  C_Timer = {After = function(_, callback) deferred = callback end}
  cast = 456
  Dispatch(addon, "UNIT_SPELLCAST_START", "player")
  Dispatch(addon, "UNIT_SPELLCAST_INTERRUPTED", "player")
  cast = nil
  if deferred then deferred() end
  assert(not Overlay(primary), "an interrupt should clear the overlay when cast info catches up after the event")
  C_Timer = nil
  cast = secret
  Dispatch(addon, "UNIT_SPELLCAST_START", "player")
  assert(not Overlay(primary), "an unreadable spell ID should have no overlay")
  cast = nil

  addon.preview = true
  Refresh(addon)
  assert(math.abs(Overlay(primary):GetWidth() - 47.6) < 0.001, "preview should show a sample mana cost")
  if secondary then
    form = 1
    Dispatch(addon, "UPDATE_SHAPESHIFT_FORM")
    assert(Overlay(secondary) and not Overlay(primary) and secondary.barColor[1] == addon.db.colors.mana[1],
      "Druid preview should put the sample cost over a mana-colored bar after changing form")
  end
  addon.preview = false
  Refresh(addon)
  assert(not Overlay(primary) and not (secondary and Overlay(secondary)), "leaving preview should clear the sample cost")
  UnitCastingInfo, UnitChannelInfo, GetShapeshiftFormID, C_Spell.GetSpellPowerCost = nil, nil, nil, nil
end

TestManaPrediction("MAGE")
TestManaPrediction("PALADIN")
TestManaPrediction("DRUID")
print("PASS: mana prediction for Mage, Paladin, and form-dependent Druid mana bars")

local function FindLabel(frame, text)
  if not frame:IsShown() then return end
  for _, region in ipairs(frame.regions) do
    if region:GetText() == text then return frame end
  end
  for _, child in ipairs(frame.children) do
    local owner = FindLabel(child, text)
    if owner then return owner end
  end
end

local function TestPaladinAura()
  now, gcdInfo, inCombat = 10, nil, false
  local count, activeSlot = 2, 1
  local spellIDs = {465, 7294}
  local originalIcons = {[465] = 135893, [7294] = 135873}
  local sharedTexture = 134400
  GetNumShapeshiftForms = function() return count end
  GetShapeshiftFormInfo = function(index)
    return sharedTexture, index == activeSlot, true, spellIDs[index]
  end
  local originalGetSpellTexture = C_Spell.GetSpellTexture
  C_Spell.GetSpellTexture = function(spellID)
    assert(spellID ~= secret, "the icon lookup requires a readable spell ID")
    return sharedTexture, originalIcons[spellID], sharedTexture
  end
  local originalUnitPower = UnitPower
  local mana = 35
  UnitPower = function(unit, powerType)
    assert(unit == "player" and powerType == Enum.PowerType.Mana, "Paladin must read the player's mana")
    return mana
  end

  local addon = LoadHUD("PALADIN", false, true)
  local originalClassColors = RAID_CLASS_COLORS
  RAID_CLASS_COLORS = {PALADIN = {r = 0.96, g = 0.55, b = 0.73}}
  VigilDB = {settingsUI = {accent = "class"}}
  Dispatch(addon, "UPDATE_SHAPESHIFT_FORM")
  Dispatch(addon, "PLAYER_LOGIN")
  assert(addon.UIWidgets.Accent()[3] == 0.73, "global Auto Class accent should use the Paladin color")
  assert(addon.manaBar.value == 35 and addon.manaText.text == "35")
  mana = 50
  Dispatch(addon, "UNIT_POWER_UPDATE", "player", "MANA")
  assert(addon.manaBar.value == 50 and addon.manaText.text == "50", "the mana bar should update as mana changes")
  local icon
  for _, child in ipairs(addon.hud.children) do
    if child.point and child.point[1] == "RIGHT" and child.point[2] == addon.hud
      and child.point[3] == "LEFT" and child.point[4] == -4 then
      icon = child
      break
    end
  end
  assert(icon and icon:GetWidth() == 38 and icon:GetHeight() == 38, "match the Druid shift badge")
  assert(icon:IsShown() and icon.texture.texture == originalIcons[465], "login should show Devotion Aura's original icon")

  inCombat, activeSlot = true, 2
  Dispatch(addon, "UPDATE_SHAPESHIFT_FORM")
  assert(icon:IsShown() and icon.texture.texture == originalIcons[7294],
    "switching auras in combat should show Retribution Aura's original icon")
  activeSlot = nil
  Dispatch(addon, "UPDATE_SHAPESHIFT_FORM")
  assert(not icon:IsShown() and icon.texture.texture == nil, "clearing the selection should hide the icon")
  Dispatch(addon, "UNIT_AURA", "player")
  assert(not icon:IsShown(), "buff changes alone should leave the icon hidden")

  inCombat = false
  Dispatch(addon, "PLAYER_REGEN_ENABLED")
  addon.preview = true
  Refresh(addon)
  assert(icon:IsShown() and icon.texture.texture == "Interface\\Icons\\Spell_Holy_DevotionAura",
    "preview should show Devotion Aura even without a selection")
  addon.ShowOptions("bars")
  local toggle = assert(FindLabel(VigilOptions, "Active Aura Icon"))
  assert(toggle:GetChecked(), "the aura icon should be enabled by default")
  assert(not FindLabel(VigilOptions, "Clearcasting alert") and not FindLabel(VigilOptions, "Missile Barrage alert"))
  toggle:SetChecked(false)
  toggle.scripts.OnClick(toggle)
  assert(not icon:IsShown() and not addon.db.paladinAura.enabled)
  toggle:SetChecked(true)
  toggle.scripts.OnClick(toggle)
  assert(icon:IsShown())

  addon.preview, activeSlot = false, 2
  Refresh(addon)
  assert(icon.texture.texture == originalIcons[7294], "closing preview should restore the live aura")
  originalIcons[7294] = secret
  Dispatch(addon, "UPDATE_SHAPESHIFT_FORMS")
  assert(not icon:IsShown() and icon.texture.texture == nil, "an unreadable original icon should clear the badge")
  originalIcons[7294] = 135873
  Dispatch(addon, "PLAYER_ENTERING_WORLD")
  assert(icon:IsShown() and icon.texture.texture == originalIcons[7294])
  spellIDs[2] = secret
  Dispatch(addon, "UPDATE_SHAPESHIFT_FORMS")
  assert(not icon:IsShown() and icon.texture.texture == nil, "an unreadable spell ID should clear the badge")
  spellIDs[2] = 7294
  C_Spell.GetSpellTexture = nil
  Dispatch(addon, "UPDATE_SHAPESHIFT_FORMS")
  assert(not icon:IsShown() and icon.texture.texture == nil, "a missing icon lookup should clear the badge")
  count = secret
  Dispatch(addon, "UPDATE_SHAPESHIFT_FORMS")
  assert(not icon:IsShown(), "an unreadable slot count should clear the live icon")
  count = 2
  addon.db.enabled = false
  Refresh(addon)
  assert(not icon:IsShown() and not addon.hud:IsShown())
  GetNumShapeshiftForms, GetShapeshiftFormInfo = nil, nil
  C_Spell.GetSpellTexture = originalGetSpellTexture
  UnitPower, RAID_CLASS_COLORS = originalUnitPower, originalClassColors
end

TestPaladinAura()
print("PASS: Paladin aura icon follows selection, combat, settings, and preview")

local function TestPaladinSealTimer()
  now, gcdInfo, inCombat = 10, nil, false
  local createFrame = CreateFrame
  local slots = {}
  local rejectBinding, rejectAlertBinding
  CustomAuraContainerAuraProcessingPolicy = {None = 0}
  Enum.StatusBarTimerDirection = {RemainingTime = 1}
  Enum.DurationTextBindingProperty = {RemainingDuration = 1}
  Enum.LuaCurveType = {Step = 1}
  C_StringUtil = {CreateNumericRuleFormatter = function()
    return {SetBreakpoints = function(self, points) self.points = points end}
  end}
  C_CurveUtil = {CreateColorCurve = function() return {SetType = function() end, AddPoint = function() end} end}
  CreateColor = function(...) return {...} end
  C_DurationUtil = {CreateDurationTextBinding = function()
    return {
      SetExpiredText = function(self, value) self.expired = value end,
      SetZeroDurationText = function(self, value) self.zero = value end,
      SetUpdateInterval = function() end,
    }
  end}
  CreateFrame = function(kind, name, parent)
    local frame = createFrame(kind, name, parent)
    if kind == "AuraContainer" then
      function frame:SetAuraProcessingPolicy(policy) self.policy = policy end
      function frame:SetUnit(unit) self.unit = unit end
      function frame:AddAuraSlot(key, filter, options)
        local button = createFrame("AuraButton", nil, self)
        function button:SetDurationBar(bar, bind)
          if rejectBinding then error("binding unavailable") end
          assert(bar.parent == self and bind.direction == Enum.StatusBarTimerDirection.RemainingTime)
          self.fill = bar
        end
        function button:SetDurationText(text, bind)
          assert(not inCombat and not rejectAlertBinding, "duration text binding unavailable")
          assert(text.parent == self)
          self.alertBinding = bind
        end
        function button:AddAuraShownAnimation(pulse) self.pulse = pulse end
        options.initializeFrame(button)
        button:Hide()
        slots[key] = {button = button, filter = filter, ids = options.candidateFilters.includeSpellIDs}
      end
    end
    return frame
  end
  local auraQueries = 0
  C_UnitAuras = {GetPlayerAuraBySpellID = function()
    auraQueries = auraQueries + 1
    return secret
  end}
  UnitAffectingCombat = function() return inCombat end
  UnitHealth = function() return 50 end
  UnitHealthMax = function() return 100 end
  UnitGetIncomingHeals = function() return 10 end

  local addon = LoadHUD("PALADIN", true, true)
  Dispatch(addon, "PLAYER_LOGIN")
  for _, expected in ipairs({
    {"righteousness", 21084, 255, 211, 77},
    {"crusader", 21082, 255, 150, 61},
    {"fury", 1311649, 239, 68, 68},
    {"command", 20375, 192, 132, 252},
    {"justice", 20164, 224, 224, 224},
    {"light", 20165, 101, 221, 128},
    {"wisdom", 20166, 69, 154, 255},
  }) do
    local seal, id, r, g, b = unpack(expected)
    local slot = assert(slots["VigilPaladinSeal_" .. seal])
    assert(slot.button.parent.unit == "player" and slot.filter == "HELPFUL" and slot.ids[id])
    local color = slot.button.fill.barColor
    assert(color[1] == r / 255 and color[2] == g / 255 and color[3] == b / 255 and color[4] == 1)
  end
  local righteous = slots.VigilPaladinSeal_righteousness.button
  local fury = slots.VigilPaladinSeal_fury.button
  local live = righteous.parent.parent
  local track = live.parent
  local preview
  local sampleGlow
  for _, child in ipairs(track.children) do
    if child.value == 0.5 then preview = child end
    if #child.regions == 4 then sampleGlow = child end
  end
  local alertSlot = assert(slots.VigilPaladinSealAlert)
  local alertButton = alertSlot.button
  local alertHost = alertButton.parent.parent
  for key, slot in pairs(slots) do
    if key ~= "VigilPaladinSealAlert" then
      for id in pairs(slot.ids) do assert(alertSlot.ids[id]) end
    end
  end
  local function GlowVisible(remaining)
    if alertHost.alpha ~= 1 or not alertButton:IsShown() or not alertButton.alertBinding then return false end
    local binding = alertButton.alertBinding
    if remaining == 0 then return binding.binding.expired ~= "" end
    local text
    for _, point in ipairs(binding.textFormat.components[1].formatter.points) do
      if remaining < point.threshold then break end
      text = point.format
    end
    return text ~= ""
  end
  local mana = addon.manaBar
  local function Top(frame) return frame.point[5] end
  local function Gap(upper, lower)
    return Top(upper) - upper:GetHeight() - Top(lower)
  end
  assert(track:IsShown() and track:GetHeight() == 3 and track.value == 0 and not preview:IsShown())
  assert(track.rhPanel.bg.tint[4] == addon.db.style.backdropColor[4]
    and track.rhBarTexture == mana.rhBarTexture)
  assert(Gap(mana, track) == addon.db.stackGap)
  assert(not addon.db.paladinSeal.actionGlow and addon.db.paladinSeal.glowThreshold == 2 and alertHost.alpha == 0)

  -- The simulated native slot owns the visible fill, including values Lua cannot query.
  local function NativeAuraChanged(spellID, remaining)
    for _, slot in pairs(slots) do
      local active = slot.ids[spellID] == true
      slot.button:SetShown(active)
      if slot.button.fill then slot.button.fill:SetValue(active and remaining or 0) end
    end
    Dispatch(addon, "UNIT_AURA", "player")
  end
  NativeAuraChanged(25780, 1)
  assert(track:IsShown() and not righteous:IsShown() and not fury:IsShown())
  NativeAuraChanged(21084, 1)
  assert(live.alpha == 1 and righteous:IsShown() and righteous.fill.value == 1)
  assert(not GlowVisible(1))
  addon.db.paladinSeal.actionGlow = true
  Refresh(addon)
  assert(GlowVisible(2) and not GlowVisible(2.01) and not GlowVisible(0))
  NativeAuraChanged(21084, 0.5)
  assert(righteous.fill.value == 0.5)
  NativeAuraChanged(21084, 1)
  assert(righteous.fill.value == 1, "refreshing a seal returns to full duration")
  assert(not GlowVisible(30), "reapplying a seal above the threshold clears the glow")
  inCombat = true
  Dispatch(addon, "PLAYER_REGEN_DISABLED")
  NativeAuraChanged(1311649, 1)
  assert(fury:IsShown() and fury.fill.value == 1 and not righteous:IsShown() and auraQueries == 0)
  assert(GlowVisible(2))
  addon.db.paladinSeal.actionGlow = false
  Refresh(addon)
  assert(not GlowVisible(2) and live.alpha == 1)
  addon.db.paladinSeal.actionGlow = true
  Refresh(addon)
  assert(GlowVisible(2))
  addon.ShowOptions("bars")
  local thresholdRow = assert(FindLabel(VigilOptions, "Glow Threshold (seconds)"))
  local thresholdInput
  for _, child in ipairs(thresholdRow.children) do
    if child.scripts.OnEnterPressed then thresholdInput = child end
  end
  assert(thresholdInput)
  thresholdInput:SetText("0")
  thresholdInput.scripts.OnEnterPressed(thresholdInput)
  assert(thresholdInput:GetText() == "2" and GlowVisible(2))
  thresholdInput:SetText("3.5")
  thresholdInput.scripts.OnEnterPressed(thresholdInput)
  assert(not GlowVisible(2) and live.alpha == 1, "combat edits suppress stale artwork while the timer continues")
  local health = addon.healthBar
  local gradient
  for _, region in ipairs(health.regions) do
    if region.gradient then gradient = region end
  end
  assert(gradient and gradient:IsShown() and VisibleTint(health, 0.55, 1, 0.65))
  assert(health.barColor[1] == addon.db.colors.health[1])
  NativeAuraChanged(nil, 0)
  assert(track:IsShown() and not fury:IsShown() and fury.fill.value == 0, "expiry leaves the empty track")
  assert(not GlowVisible(0))

  addon.preview = true
  Refresh(addon)
  assert(preview:IsShown() and preview.value == 0.5 and preview.barColor[2] == 211 / 255 and live.alpha == 0)
  assert(sampleGlow:IsShown() and alertHost.alpha == 0)
  NativeAuraChanged(1311649, 0.25)
  addon.preview = false
  Refresh(addon)
  assert(not preview:IsShown() and live.alpha == 1 and fury:IsShown() and fury.fill.value == 0.25)
  assert(not sampleGlow:IsShown())
  inCombat = false
  Dispatch(addon, "PLAYER_REGEN_ENABLED")
  assert(GlowVisible(3.5) and not GlowVisible(3.51))
  NativeAuraChanged(25780, 1)
  assert(not GlowVisible(1), "unrelated buffs do not trigger the glow")

  addon.ShowOptions("bars")
  local orderRow = assert(FindLabel(VigilOptions, "Seal Timer"))
  local up = assert(FindLabel(orderRow, "Up"))
  up.scripts.OnClick(up)
  assert(Gap(track, mana) == addon.db.stackGap)
  assert(FindLabel(VigilOptions, "Seal Timer Height"))
  assert(FindLabel(VigilOptions, "Seal Timer Action Glow"))
  assert(FindLabel(VigilOptions, "Glow Threshold (seconds)"))
  addon.db.paladinSeal.height = 5
  addon.db.paladinSeal.colors.righteousness = {0.2, 0.4, 0.8, 1}
  addon.db.style.barTexture = "blizzard"
  Refresh(addon)
  assert(track:GetHeight() == 5 and mana:GetHeight() == 20)
  assert(righteous.fill:GetStatusBarTexture().texture == track.rhBarTexture and righteous.fill.barColor[1] == 0.2)
  assert(preview.barColor[1] == 0.2 and fury.fill.barColor[1] == 239 / 255)
  addon.db.health.enabled = false
  Refresh(addon)
  assert(track:IsShown(), "the seal timer is independent of health-bar visibility")
  addon.db.paladinSeal.enabled = false
  Refresh(addon)
  assert(not track:IsShown() and live.alpha == 0 and not preview:IsShown())

  rejectAlertBinding, slots = true, {}
  addon = LoadHUD("PALADIN", true)
  Dispatch(addon, "PLAYER_LOGIN")
  addon.db.paladinSeal.actionGlow = true
  Refresh(addon)
  righteous = slots.VigilPaladinSeal_righteousness.button
  assert(righteous.fill and righteous.parent.parent.alpha == 1
    and slots.VigilPaladinSealAlert.button.parent.parent.alpha == 0,
    "a refused glow binding must not disable the timer")

  rejectBinding, slots = true, {}
  addon = LoadHUD("PALADIN", true)
  Dispatch(addon, "PLAYER_LOGIN")
  righteous = slots.VigilPaladinSeal_righteousness.button
  track = righteous.parent.parent.parent
  assert(track:IsShown() and track.value == 0 and not righteous.fill, "refused binding leaves an empty track")
  CreateFrame, CustomAuraContainerAuraProcessingPolicy, C_UnitAuras = createFrame, nil, nil
  C_StringUtil, C_CurveUtil, C_DurationUtil, CreateColor = nil, nil, nil, nil
  Enum.StatusBarTimerDirection, Enum.DurationTextBindingProperty, Enum.LuaCurveType = nil, nil, nil
  UnitAffectingCombat, UnitGetIncomingHeals = nil, nil
  print("PASS: Paladin Seal Timer draws a reorderable track, native countdowns, and threshold glow")
end

TestPaladinSealTimer()

local function FindAtlas(frame, atlas)
  for _, region in ipairs(frame.regions) do
    if region.atlas == atlas then return region end
  end
  for _, child in ipairs(frame.children) do
    local icon = FindAtlas(child, atlas)
    if icon then return icon end
  end
end

local function TestPvPFlag(class)
  now, gcdInfo, inCombat = 10, nil, false
  local faction, flagged = "Alliance", true
  UnitFactionGroup = function() return faction end
  UnitIsPVP = function() return flagged end
  UnitAffectingCombat = function() return inCombat end
  local addon = LoadHUD(class, false, true)
  local legacyHealth = {pvpIndicator = false, combatIcon = false}
  VigilDB = {classes = {[class] = {profiles = {Default = {health = legacyHealth}}}}}
  Dispatch(addon, "PLAYER_LOGIN")
  local flag = assert(FindAtlas(addon.hud, "UI-HUD-UnitFrame-SmallCircle-Alliance"))
  assert(flag:IsShown() and flag:GetWidth() == 16 and flag:GetHeight() == 16,
    class .. " should default to a visible flag at native size, ignoring the old class value")
  assert(flag.point[1] == "LEFT" and flag.point[2] == addon.healthBar
    and flag.point[3] == "RIGHT" and flag.point[4] == 4 and flag.point[5] == 0)

  flagged = false
  Dispatch(addon, "PLAYER_FLAGS_CHANGED")
  assert(not flag:IsShown())
  addon.preview = true
  Refresh(addon)
  assert(flag:IsShown())
  local swords = assert(FindAtlas(addon.hud, "combat_swords-icon"), class .. " should have the combat icon")
  assert(swords:IsShown() and swords.point[1] == "TOPLEFT" and swords.point[2] == flag
    and swords.point[3] == "BOTTOMLEFT" and swords.point[5] < 0,
    "combat swords should default to enabled and clear the flag in preview")
  addon.preview, inCombat, flagged = false, true, true
  Dispatch(addon, "PLAYER_REGEN_DISABLED")
  assert(flag:IsShown() and swords:IsShown() and swords.point[2] == flag)
  flagged = false
  Dispatch(addon, "PLAYER_FLAGS_CHANGED")
  assert(not flag:IsShown() and swords:IsShown() and swords.point[2] ~= flag)
  inCombat = false
  Dispatch(addon, "PLAYER_REGEN_ENABLED")
  assert(not swords:IsShown(), "combat swords should hide after leaving combat")
  addon.preview = true
  addon.db.health.enabled = false
  Refresh(addon)
  assert(not flag:IsShown(), "the flag should require the health bar")
  addon.db.health.enabled = true
  Refresh(addon)
  faction = "Horde"
  Dispatch(addon, "UNIT_FACTION", "player")
  assert(flag.atlas == "UI-HUD-UnitFrame-SmallCircle-Horde" and flag:GetWidth() == 19 and flag:GetHeight() == 21)

  addon.ShowOptions("general")
  assert(not FindLabel(VigilOptions, "PvP flag icon"))
  addon.ShowOptions("bars")
  assert(FindLabel(VigilOptions, "INDICATORS"))
  assert(not FindLabel(VigilOptions, "HEALTH INDICATORS"))
  local toggle = assert(FindLabel(VigilOptions, "PvP flag icon"))
  local flagRow = toggle.parent
  assert(flagRow.section == "INDICATORS")
  local combatToggle = assert(FindLabel(VigilOptions, "Combat icon"))
  local combatRow = combatToggle.parent
  assert(combatRow.section == "INDICATORS" and combatToggle:GetChecked())
  local rows = flagRow.parent.children
  for index, row in ipairs(rows) do
    if row == flagRow then
      assert(rows[index + 1] == combatRow, "the PvP flag should appear directly above the combat icon")
      break
    end
  end
  assert(toggle:GetChecked())
  toggle:SetChecked(false)
  toggle.scripts.OnClick(toggle)
  assert(not flag:IsShown() and VigilDB.globalSettings.pvpIndicator == false)
  assert(swords:IsShown() and swords.point[2] ~= flag)
  toggle:SetChecked(true)
  toggle.scripts.OnClick(toggle)
  combatToggle:SetChecked(false)
  combatToggle.scripts.OnClick(combatToggle)
  assert(flag:IsShown() and not swords:IsShown() and VigilDB.globalSettings.combatIcon == false)
  toggle:SetChecked(false)
  toggle.scripts.OnClick(toggle)
  addon.HUDProfiles.Switch("Alternate")
  addon.HUDProfiles.Reset()
  assert(not flag:IsShown() and addon.db.health.pvpIndicator == nil)
  local oldCode = "VIG1:" .. class .. ":6865616C74682E707670496E64696361746F72:b:74727565;"
    .. "6865616C74682E636F6D62617449636F6E:b:74727565"
  local originalDate = date
  date = function() return "20261208-120000" end
  assert(addon.ImportProfile(oldCode))
  date = originalDate
  assert(not flag:IsShown() and addon.db.health.pvpIndicator == nil)
  assert(not swords:IsShown() and VigilDB.globalSettings.combatIcon == false and addon.db.health.combatIcon == nil)
  assert(not addon.ExportProfile():find("6865616C74682E707670496E64696361746F72", 1, true))
  assert(not addon.ExportProfile():find("6865616C74682E636F6D62617449636F6E", 1, true))
  local shared = VigilDB.globalSettings
  local otherClass = ({MAGE = "PALADIN", PALADIN = "WARRIOR", WARRIOR = "DRUID", DRUID = "ROGUE", ROGUE = "MAGE"})[class]
  addon = LoadHUD(otherClass)
  VigilDB = {globalSettings = shared}
  flagged, inCombat = true, true
  Dispatch(addon, "PLAYER_LOGIN")
  flag = assert(FindAtlas(addon.hud, "UI-HUD-UnitFrame-SmallCircle-Horde"))
  assert(not flag:IsShown(), "the account-wide opt-out should survive login on another class")
  swords = assert(FindAtlas(addon.hud, "combat_swords-icon"))
  assert(not swords:IsShown(), "the combat icon opt-out should survive login on another class")
  UnitFactionGroup, UnitIsPVP, UnitAffectingCombat = nil, nil, nil
end

for _, class in ipairs(classes) do TestPvPFlag(class[1]) end
print("PASS: account-wide PvP and combat icon settings and visibility across all five HUDs")

local function TestPredictionSettings(class)
  now, gcdInfo, inCombat = 10, nil, false
  local addon = LoadHUD(class, false, true)
  local health = class == "MAGE" and {prediction = false, predictionColor = {0.2, 0.3, 0.4, 0.5}} or {}
  VigilDB = {classes = {[class] = {active = "Default", profiles = {Default = {health = health}}}}}
  Dispatch(addon, "PLAYER_LOGIN")
  addon.HUDProfiles.Switch("Alternate")
  addon.ShowOptions("bars")

  local savedColor = {0.7, 0.4, 0.2, 0.9}
  local function ChangePrediction(toggleLabel, colorLabel, shouldStartEnabled)
    local toggle = FindLabel(VigilOptions, toggleLabel)
    assert(toggle and toggle:GetChecked() == shouldStartEnabled, class .. " should expose " .. toggleLabel)
    local colorRow = assert(FindLabel(VigilOptions, colorLabel), class .. " should expose " .. colorLabel)
    local colorButton = assert(FindLabel(colorRow, "Choose"))
    assert(colorButton:IsEnabled() == shouldStartEnabled, "color should be editable only when prediction is enabled")
    if not shouldStartEnabled then
      toggle:SetChecked(true)
      toggle.scripts.OnClick(toggle)
    end
    ColorPickerFrame = {
      SetupColorPickerAndShow = function(_, info) info.swatchFunc() end,
      GetColorRGB = function() return unpack(savedColor, 1, 3) end,
      GetColorAlpha = function() return savedColor[4] end,
    }
    colorButton.scripts.OnClick(colorButton)
    ColorPickerFrame = nil
    toggle:SetChecked(false)
    toggle.scripts.OnClick(toggle)
    assert(not colorButton:IsEnabled(), "turning prediction off should disable its color picker")
  end

  ChangePrediction("Predict incoming healing", "Healing prediction color", class ~= "MAGE")
  local hasMana = class == "MAGE" or class == "DRUID" or class == "PALADIN"
  if hasMana then
    ChangePrediction("Predict mana spent by casts", "Mana prediction color", true)
  else
    assert(not FindLabel(VigilOptions, "Predict mana spent by casts"), "HUDs without a mana bar should have no mana toggle")
  end
  addon.HUDProfiles.Switch("Default")
  assert(health.prediction == (class ~= "MAGE") and health.predictionColor[1] == (class == "MAGE" and 0.2 or 0.55),
    "edits to another profile should preserve the original healing settings")
  if hasMana then assert(addon.db.mana.prediction and addon.db.mana.predictionColor[1] == 0.03) end
  addon.HUDProfiles.Switch("Alternate")
  assert(not addon.db.health.prediction and addon.db.health.predictionColor[4] == 0.9,
    "switching profiles should restore the edited healing toggle and color")
  if hasMana then assert(not addon.db.mana.prediction and addon.db.mana.predictionColor[4] == 0.9) end
end

TestPredictionSettings("MAGE")
TestPredictionSettings("PALADIN")
TestPredictionSettings("DRUID")
TestPredictionSettings("ROGUE")
TestPredictionSettings("WARRIOR")
print("PASS: prediction settings are editable and persist per HUD profile")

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
print("PASS: live, protected, and preview health text across all five HUDs")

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

local function TestPaladinCooldowns()
  now, inCombat = 100, false
  local names = {[20271] = "Judgement", [853] = "Hammer of Justice", [498] = "Divine Protection"}
  C_Spell.GetSpellInfo = function(id)
    if names[id] then return {spellID = id, name = names[id], iconID = id} end
  end
  IsPlayerSpell = function(id) return names[id] ~= nil end
  Enum.CooldownViewerCategory = {Essential = 0, Utility = 1}
  C_CooldownViewer = {
    GetCooldownViewerCategorySet = function(category) return category == 0 and {20271, 853} or {498} end,
    GetCooldownViewerCooldownInfo = function(id) return {spellID = id} end,
  }

  local addon = LoadHUD("PALADIN", true)
  Dispatch(addon, "PLAYER_LOGIN")
  local rows, cdm = addon.cooldownRows, addon.CDM
  assert(cdm.ActivePresetName() == "Blizzard Baseline")
  assert(VisibleSpells(rows.essential) == "20271,853" and VisibleSpells(rows.utility) == "498")
  assert(addon.essentialAuraDefaults == nil and addon.auraRankIDs == nil, "Mage spell rules must stay class-specific")
  assert(cdm.BeginDraft())
  cdm.Override(853, {row = "utility"})
  assert(cdm.SaveDraftAs("Paladin test"))
  assert(VisibleSpells(rows.essential) == "20271" and VisibleSpells(rows.utility) == "498,853")

  local account, character = VigilDB, VigilCharacterDB
  addon = LoadHUD("PALADIN", true)
  VigilDB, VigilCharacterDB = account, character
  Dispatch(addon, "PLAYER_LOGIN")
  assert(addon.CDM.ActivePresetName() == "Paladin test")
  assert(VisibleSpells(addon.cooldownRows.utility) == "498,853", "login should load the saved cooldown arrangement")
end

TestPaladinCooldowns()
print("PASS: Paladin cooldown rows load Blizzard Baseline and save edits in a class preset")

local druidDefaults = LoadHUD("DRUID").defaults
assert(druidDefaults.shiftingPower and druidDefaults.shiftingPower.enabled == true,
  "Shifting Power counter should be enabled by default")
assert(druidDefaults.shiftingPower.catOnly == true,
  "Shifting Power counter should default to Cat Form only")
print("PASS: Druid Shifting Power settings default to enabled and Cat Form only")

local knownSpells, activeForm = {}, 0
IsPlayerSpell = function(id) return knownSpells[id] == true end
IsSpellKnown = function() return false end
GetShapeshiftFormID = function() return activeForm end
C_Spell.GetSpellPowerCost = function(id)
  if id == 1322605 then return {{type = Enum.PowerType.Mana, cost = 20}} end
  if id == 768 then return {{type = Enum.PowerType.Mana, cost = 10}} end
end
C_Spell.GetSpellInfo = function(id) return {spellID = id, name = "Spell", iconID = id} end
local druid = LoadHUD("DRUID")
Dispatch(druid, "PLAYER_LOGIN")
druid.db.shiftingPower.catOnly = false
Refresh(druid)
assert(not druid.shiftingPowerLabel:IsShown(), "unknown Shifting Power should remain hidden")
knownSpells[1322605] = true
Dispatch(druid, "SPELLS_CHANGED")
local sp = druid.shiftingPowerLabel
local spGroup = druid.shiftingPowerGroup
assert(sp and spGroup and sp:IsShown(), "learned Shifting Power should show when Cat Form restriction is off")
assert(spGroup.point[1] == "BOTTOM" and spGroup.point[2] == druid.shiftFrame and spGroup.point[4] == 0,
  "Shifting Power label should be centered above the form counter")
activeForm = 1
Dispatch(druid, "UPDATE_SHAPESHIFT_FORM")
assert(sp:IsShown() and sp:GetText() == "2" and sp.digits[2]:GetText() == "SP 2",
  "known Shifting Power should show its affordable cast count with the SP label in Cat Form")
druid.db.shiftingPower.catOnly = true
activeForm = 0
Dispatch(druid, "UPDATE_SHAPESHIFT_FORM")
assert(not sp:IsShown(), "Cat Form restriction should hide Shifting Power outside Cat Form")
activeForm = 1
Dispatch(druid, "UPDATE_SHAPESHIFT_FORM")
assert(sp:IsShown(), "Cat Form restriction should show Shifting Power in Cat Form")
druid.db.shift.enabled = false
Refresh(druid)
assert(not druid.shiftFrame:IsShown() and sp:IsShown(), "Shifting Power should remain visible when Shift count is disabled")
druid.db.shiftingPower.catOnly = false
activeForm = 0
Dispatch(druid, "UPDATE_SHAPESHIFT_FORM")
assert(sp:IsShown(), "disabling Cat Form restriction should show Shifting Power in caster form")
druid.db.shiftingPower.enabled = false
Refresh(druid)
assert(not sp:IsShown(), "Shifting Power toggle should hide its counter independently")
druid.db.shiftingPower.enabled = true
druid.db.shift.maxCount = 1
Refresh(druid)
assert(sp:GetText() == "1" and sp.digits[1]:GetText() == "SP 1",
  "Maximum shown shifts should cap and label the Shifting Power count")
print("PASS: Druid Shifting Power talent, form, settings, count cap, and placement")
