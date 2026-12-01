-- Run from the Vigil directory with: luajit tests/aura_lookup.lua
local now = 100
local auraByID = {}
local messages = {}
local names = {[122] = "Frost Nova", [865] = "Frost Nova", [6131] = "Frost Nova", [10230] = "Frost Nova",
  [118] = "Polymorph", [12824] = "Polymorph", [12825] = "Polymorph", [12826] = "Polymorph"}

SlashCmdList = {}
CreateFrame = function() return {SetScript = function() end} end
GetTime = function() return now end
C_UnitAuras = {
  GetAuraDataBySpellName = function() return nil end,
  GetUnitAuraBySpellID = function(_, id) return auraByID[id] end,
}
AuraUtil = {FindAuraByName = function() return nil end}

local RH = {
  supported = true, isMage = true, class = "MAGE", CDM = {}, db = {cooldown = {showSwipe = true, showNumbers = true}},
  Safe = function(fn, ...) local ok, a, b, c, d, e, f = pcall(fn, ...); if ok then return a, b, c, d, e, f end end,
  Plain = function(value) return value end,
  IsSecret = function() return false end,
  SpellInfo = function(id) return names[id] and {name = names[id]} or nil end,
  Message = function(text) messages[#messages + 1] = text end,
  On = function() end, AddRefresh = function() end,
}
assert(loadfile("CooldownAura.lua"))("Vigil", RH)
assert(loadfile("Mage/Cooldowns.lua"))("Vigil", RH)

local function Frame()
  local cooldown = {
    Clear = function(self) self.cleared = true end,
    SetCooldown = function(self, start, duration) self.start, self.duration = start, duration end,
    SetDrawSwipe = function() end, SetHideCountdownNumbers = function() end,
  }
  return {spell = 122, cooldown = cooldown,
    texture = {SetVertexColor = function() end, SetDesaturated = function() end},
    SetAlpha = function(self, alpha) self.alpha = alpha end}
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

print("PASS: direct spell ID lookup restores Frost Nova and Polymorph across ranks")
