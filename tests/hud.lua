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
  ["Mage/HUD.lua"] = true, ["Rogue/HUD.lua"] = true, ["Druid/HUD.lua"] = true,
}

local function LoadHUD(class)
  UnitClass = function() return class, class end
  VigilDB, VigilCharacterDB = nil, nil
  local addon = {}
  for path in io.lines("Vigil.toc") do
    if hudFiles[path] then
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
}

for _, class in ipairs(classes) do TestGCD(unpack(class)) end
print("PASS: GCD timing, preview, and profile changes across all three HUDs")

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
print("PASS: live, protected, and preview health text across all three HUDs")
