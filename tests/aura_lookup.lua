-- Run from the Vigil directory with: luajit tests/aura_lookup.lua
local now = 100
local auraByID = {}
local messages, events = {}, {}
local tick
local names = {[122] = "Frost Nova", [865] = "Frost Nova", [6131] = "Frost Nova", [10230] = "Frost Nova",
  [118] = "Polymorph", [12824] = "Polymorph", [12825] = "Polymorph", [12826] = "Polymorph"}

SlashCmdList = {}
CreateFrame = function() return {SetScript = function(_, event, handler) if event == "OnUpdate" then tick = handler end end} end
GetTime = function() return now end
C_UnitAuras = {
  GetAuraDataBySpellName = function() return nil end,
  GetUnitAuraBySpellID = function(_, id) return auraByID[id] end,
}
AuraUtil = {FindAuraByName = function() return nil end}

local RH = {
  supported = true, isMage = true, class = "MAGE", CDM = {},
  db = {cooldown = {showSwipe = true, showNumbers = true, essentialSize = 36}},
  Safe = function(fn, ...) local ok, a, b, c, d, e, f = pcall(fn, ...); if ok then return a, b, c, d, e, f end end,
  Plain = function(value) return value end,
  IsSecret = function() return false end,
  SpellInfo = function(id) return names[id] and {name = names[id]} or nil end,
  Message = function(text) messages[#messages + 1] = text end,
  On = function(event, handler) events[event] = events[event] or {}; table.insert(events[event], handler) end,
  AddRefresh = function() end,
}
assert(loadfile("CooldownModel.lua"))("Vigil", RH)
assert(loadfile("CooldownAura.lua"))("Vigil", RH)
assert(loadfile("CooldownIcons.lua"))("Vigil", RH)
assert(loadfile("Mage/Cooldowns.lua"))("Vigil", RH)

local function Frame()
  local cooldown = {
    Clear = function(self) self.start, self.duration = nil, nil end,
    SetCooldown = function(self, start, duration) self.start, self.duration = start, duration end,
    SetDrawSwipe = function() end, SetHideCountdownNumbers = function() end,
  }
  return {spell = 122, cooldown = cooldown, regions = {},
    texture = {SetVertexColor = function() end, SetDesaturated = function() end},
    SetAlpha = function(self, alpha) self.alpha = alpha end,
    CreateTexture = function(self)
      local texture = {SetPoint = function() end, SetSize = function() end, SetAtlas = function() end,
        SetWidth = function() end, SetHeight = function() end,
        SetColorTexture = function(region, ...) region.color = {...} end,
        SetShown = function(region, shown) region.shown = shown end}
      function texture:CreateAnimationGroup()
        return {SetLooping = function() end,
          Play = function() self.animating = true end, Stop = function() self.animating = false end,
          CreateAnimation = function()
            return {SetTarget = function() end, SetDuration = function() end, SetFlipBookRows = function() end,
              SetFlipBookColumns = function() end, SetFlipBookFrames = function() end,
              SetFlipBookFrameWidth = function() end, SetFlipBookFrameHeight = function() end}
          end}
      end
      self.overlay = texture
      self.regions[#self.regions + 1] = texture
      return texture
    end}
end

for _, case in ipairs({{base = 122, aura = 122, rank = 10230},
  {base = 122, aura = 865, rank = 10230}, {base = 118, aura = 118, rank = 12826}}) do
  auraByID = {[case.rank] = {spellId = case.rank, name = names[case.rank],
    isHarmful = true, isHelpful = false, sourceUnit = "player", duration = 20, expirationTime = 120}}
  local frame = Frame()
  RH.CDM.TrackAura(frame, {spellID = case.base, auraID = case.aura, unit = "target",
    auraKind = "debuff", caster = "mine", hideAbsent = true})
  assert(frame.cdmAuraActive and not frame.hiddenByAura,
    names[case.base] .. " must activate from a higher rank when name lookups return nil")
  assert(frame.cooldown.duration == 20, names[case.base] .. " must show the aura timer")
  RH.CDM.UntrackAura(frame)
end

auraByID = {[12826] = {spellId = 12826, name = "Polymorph", isHarmful = true,
  isHelpful = false, sourceUnit = "party1", duration = 20, expirationTime = 120}}
local otherCaster = Frame()
local entry = {spellID = 118, auraID = 118, unit = "target", auraKind = "debuff",
  caster = "mine", hideAbsent = true}
RH.CDM.TrackAura(otherCaster, entry)
assert(not otherCaster.cdmAuraActive, "Mine must reject another caster")
entry.caster = "any"
RH.CDM.UpdateAura(otherCaster)
assert(otherCaster.cdmAuraActive, "Any must accept another caster")
entry.auraKind = "buff"
RH.CDM.UpdateAura(otherCaster)
assert(not otherCaster.cdmAuraActive, "Buff tracking must reject a debuff")

local glowIcon = Frame()
local glowEntry = {row = "essential", mode = "aura", spellID = 118, auraID = 118, unit = "target",
  auraKind = "debuff", caster = "any", hideAbsent = false, actionGlow = true}
RH.CDM.TrackAura(glowIcon, glowEntry)
assert(glowIcon.overlay and glowIcon.overlay.shown and glowIcon.overlay.animating,
  "an active Essential aura must show a looping glow in the Lua renderer")
now = 120
RH.CDM.UpdateAura(glowIcon)
assert(not glowIcon.overlay.shown and not glowIcon.overlay.animating and glowIcon.alpha == 0.4,
  "an expired aura must leave only the dim slot")
RH.preview = true
RH.CDM.UpdateAura(glowIcon)
assert(glowIcon.overlay.shown and glowIcon.overlay.animating, "the simulated aura should glow in preview")
RH.CDM.UntrackAura(glowIcon)
assert(not glowIcon.overlay.shown and not glowIcon.overlay.animating,
  "a reusable icon must stop glowing when it stops tracking the aura")

RH.preview = false
now = 117
glowEntry.timerAlert = true
glowEntry.timerAlertEffect = "actionGlow"
RH.CDM.TrackAura(glowIcon, glowEntry)
assert(not glowIcon.overlay.shown, "the alert must suppress the full-duration glow above the threshold")
now = 118
RH.CDM.UpdateAura(glowIcon)
assert(glowIcon.overlay.shown and glowIcon.overlay.animating, "the aura must glow at two seconds remaining")
auraByID[12826].expirationTime = 138
RH.CDM.UpdateAura(glowIcon)
assert(not glowIcon.overlay.shown, "refreshing above the threshold must clear the alert")
now = 137
RH.CDM.UpdateAura(glowIcon)
assert(glowIcon.overlay.shown, "the refreshed aura must alert again")
now = 138
RH.CDM.UpdateAura(glowIcon)
assert(not glowIcon.overlay.shown and glowIcon.alpha == 0.4, "the dim placeholder must not alert")
RH.CDM.UntrackAura(glowIcon)

local borderIcon = Frame()
local function ShowsRedBorder(frame)
  for _, region in ipairs(frame.regions) do
    if region.shown and region.color and region.color[1] == 1 and region.color[2] == 0
      and region.color[3] == 0 and region.color[4] == 1 then return true end
  end
  return false
end
now = 136
glowEntry.timerAlertEffect = nil
glowEntry.timerAlertSeconds = 1.5
RH.CDM.TrackAura(borderIcon, glowEntry)
assert(not ShowsRedBorder(borderIcon), "the red border should wait for the configured threshold")
now = 136.5
RH.CDM.UpdateAura(borderIcon)
assert(ShowsRedBorder(borderIcon), "Border should show a red outline independently of normal styling")
RH.CDM.UntrackAura(borderIcon)
assert(not ShowsRedBorder(borderIcon), "untracking must clear the red border")

local showIcon, relayouts = Frame(), 0
local showEntry = {row = "essential", mode = "aura", spellID = 118, auraID = 118,
  unit = "target", auraKind = "debuff", caster = "mine", whenAbsent = "show",
  timerAlert = true, timerAlertSeconds = 1.5, actionGlow = true}
local unitExists, targetAuras = true, {}
UnitExists = function(unit) return unit == "target" and unitExists end
C_UnitAuras.GetUnitAuras = function(unit, filter)
  assert(unit == "target" and filter == "HARMFUL|PLAYER")
  return targetAuras
end
local function Fire(event, unit)
  for _, handler in ipairs(events[event]) do handler(event, unit) end
end
RH.CDM.UntrackAura(otherCaster)
now = 140
RH.CDM.TrackAura(showIcon, showEntry, function() relayouts = relayouts + 1 end)
assert(not showIcon.hiddenByAura and showIcon.alpha == 1 and ShowsRedBorder(showIcon),
  "Show should alert on initial confirmed absence")
local targetAura = {spellId = 12826, duration = 10, expirationTime = 150}
targetAuras[1] = targetAura
Fire("UNIT_AURA", "target")
assert(showIcon.hiddenByAura and not ShowsRedBorder(showIcon), "a fresh application should hide the icon")
now = 148.5
local beforeAlert = relayouts
tick(nil, 0.01)
assert(not showIcon.hiddenByAura and ShowsRedBorder(showIcon) and showIcon.cooldown.duration == 10,
  "the threshold should reveal the icon with its countdown")
assert(relayouts == beforeAlert + 1, "the threshold should request a reflow")
now = 150
tick(nil, 0.01)
assert(not showIcon.hiddenByAura and ShowsRedBorder(showIcon) and not showIcon.cooldown.duration,
  "expiration should clear the countdown and leave the alert visible")

targetAura.expirationTime = 151
Fire("UNIT_AURA", "target")
assert(not showIcon.hiddenByAura and ShowsRedBorder(showIcon), "a short application should alert immediately")
targetAura.expirationTime = 165
Fire("UNIT_AURA", "target")
assert(showIcon.hiddenByAura and not ShowsRedBorder(showIcon), "a refresh above the threshold should hide")
targetAuras = {}
Fire("UNIT_AURA", "target")
assert(not showIcon.hiddenByAura and ShowsRedBorder(showIcon), "an early dispel should show the alert")
Fire("PLAYER_TARGET_CHANGED")
assert(not showIcon.hiddenByAura and ShowsRedBorder(showIcon), "an unbuffed new target should show the alert")
unitExists = false
Fire("PLAYER_TARGET_CHANGED")
assert(showIcon.hiddenByAura and not ShowsRedBorder(showIcon), "no target should hide the tracker")
unitExists = true
showEntry.timerAlertEffect = "actionGlow"
Fire("PLAYER_TARGET_CHANGED")
assert(showIcon.actionGlow and showIcon.actionGlow.shown, "Show should apply the selected Action Glow effect")
showEntry.timerAlert = false
RH.CDM.UpdateAura(showIcon)
assert(not showIcon.hiddenByAura and not showIcon.actionGlow.shown,
  "Show should use a plain icon when Timer Alert is disabled")

C_UnitAuras.GetUnitAuras = nil
C_UnitAuras.GetAuraDataByIndex = function(_, index) return targetAuras[index] end
targetAuras[1] = targetAura
RH.CDM.UpdateAura(showIcon)
assert(showIcon.hiddenByAura, "indexed lookup should detect an active aura on older clients")
targetAuras[1] = nil
RH.CDM.UpdateAura(showIcon)
assert(not showIcon.hiddenByAura, "indexed lookup should confirm an absent aura")
RH.CDM.UntrackAura(showIcon)

print("PASS: direct spell ID lookup restores Frost Nova and Polymorph across ranks")
print("PASS: Show follows aura presence, timer thresholds, and unit changes")
