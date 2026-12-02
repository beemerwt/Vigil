-- Run with luajit tests/mage_clearcasting.lua [native].
local listeners, refreshers = {}, {}
local now, aura, restricted, talentKnown, manaCost, inCombat = 0, nil, false, true, 40, false
local barrageAura, barrageRestricted, missilesCost = nil, false, 40
local glowStarts = 0
local frames = {}
local costQueries = {}
local native, nativeAuraID = arg[1] == "native", nil
local bar = {visible = true}
function bar:GetSize() return 240, 20 end
function bar:IsVisible() return self.visible end
local gcd = {}
function gcd:GetFrameLevel() return 10 end

local function Frame()
  local frame = {}
  function frame:SetAlpha(value)
    assert(not (self.kind == "AuraContainer" and self.enabled and inCombat),
      "native aura containers can restrict changes in combat")
    self.alpha = value
  end
  function frame:SetScript(name, fn) self[name] = fn end
  function frame:ClearAllPoints() end
  function frame:SetPoint(...) self.point = {...} end
  function frame:SetSize(width, height) self.width, self.height = width, height end
  function frame:SetAllPoints() end
  function frame:Show() self.shown = true end
  function frame:SetFrameLevel() end
  function frame:SetFrameStrata(strata) self.strata = strata end
  function frame:EnableMouse() end
  function frame:SetEnabled(value) self.enabled = value end
  function frame:SetAuraProcessingPolicy() end
  function frame:SetUnit(unit) self.unit = unit end
  function frame:AddAuraSlot(_, filter, options)
    assert(filter == "HELPFUL")
    self.auraIDs = options.candidateFilters.includeSpellIDs
    self.button = CreateFrame("AuraButton", nil, self)
    options.initializeFrame(self.button)
  end
  function frame:CreateTexture()
    local texture = {}
    function texture:SetAllPoints() end
    function texture:SetTexture(id) self.id = id end
    function texture:SetTexCoord(...) self.coords = {...} end
    texture.SetPoint = frame.SetPoint
    texture.SetSize = frame.SetSize
    self.texture = texture
    self.textures = self.textures or {}
    self.textures[#self.textures + 1] = texture
    return texture
  end
  return frame
end

UIParent = Frame()
CreateFrame = function(kind, _, parent)
  local frame = Frame()
  frame.kind, frame.parent = kind, parent
  frames[#frames + 1] = frame
  return frame
end
if native then CustomAuraContainerAuraProcessingPolicy = {None = 0} end
GetTime = function() return now end
InCombatLockdown = function() return inCombat end
Enum = {PowerType = {Mana = 0}}
C_Secrets = {ShouldSpellAuraBeSecret = function(id)
  if id == 12536 then return restricted end
  assert(id == 400589)
  return barrageRestricted
end}
C_UnitAuras = {GetPlayerAuraBySpellID = function(id)
  if id == 12536 then return aura end
  assert(id == 400589)
  return barrageAura
end}
C_Spell = {
  GetSpellPowerCost = function(id)
    costQueries[id] = true
    return {{type = 0, cost = id == 5143 and missilesCost or manaCost}}
  end,
  GetSpellInfo = function(id) return {name = tostring(id), spellID = id} end,
}
LibStub = function() return {PixelGlow_Start = function() glowStarts = glowStarts + 1 end} end

local RH = {
  isMage = true, hud = Frame(), manaBar = bar, gcd = gcd,
  db = {enabled = true, mana = {enabled = true}, omen = {enabled = true},
    missileBarrage = {enabled = true}, style = {borderSize = 1}},
  Style = {Pixel = function() return 1 end},
  Safe = function(fn, ...) return fn(...) end,
  Plain = function(value) return value end,
  IsSecret = function() return false end,
  Knows = function(id) return id ~= 11213 or talentKnown end,
  SpellInfo = function(id) return C_Spell.GetSpellInfo(id) end,
  UpdateManaColor = function(self) end,
  On = function(event, fn) listeners[event] = fn end,
  AddRefresh = function(fn) refreshers[#refreshers + 1] = fn end,
}
RH.UpdateManaColor = function()
  bar.cyan = RH.db.omen.enabled and RH.clearcastingActive
end

assert(loadfile("Mage/Cues.lua"))("Vigil", RH)
listeners.PLAYER_LOGIN()
for _, refresh in ipairs(refreshers) do refresh() end

if native then
  local function VisibleMissiles()
    local visible = 0
    for _, frame in ipairs(frames) do
      local parent, shown = frame, true
      while parent do
        local container = parent.kind == "AuraButton" and parent.parent
        if parent.alpha == 0 or (container and (not container.shown or not container.enabled
          or container.unit ~= "player" or not container.auraIDs[nativeAuraID])) then
          shown = false
          break
        end
        parent = parent.parent
      end
      if shown then
        for _, texture in ipairs(frame.textures or {}) do
          if texture.id == 449486 then visible = visible + 1 end
        end
      end
    end
    return visible
  end

  inCombat, barrageRestricted, missilesCost, nativeAuraID = true, true, 0, 400589
  listeners.UNIT_AURA(nil, "player")
  assert(VisibleMissiles() == 2, "Missile Barrage must already be visible")

  restricted, manaCost = true, 0
  listeners.UNIT_AURA(nil, "player")
  assert(RH.clearcastingActive, "Clearcasting must be active")
  assert(VisibleMissiles() == 2, "Clearcasting hid the active Missile Barrage textures")

  nativeAuraID = nil
  listeners.UNIT_AURA(nil, "player")
  assert(VisibleMissiles() == 0, "Clearcasting alone must leave the textures hidden")
  nativeAuraID = 1326083
  listeners.UNIT_AURA(nil, "player")
  assert(VisibleMissiles() == 2, "Missile Barrage must appear if it starts during Clearcasting")

  RH.db.missileBarrage.enabled = false
  RH.UpdateMageCues()
  assert(VisibleMissiles() == 0, "turning off the alert hides the native textures")
  RH.db.missileBarrage.enabled, RH.preview = true, true
  RH.UpdateMageCues()
  assert(VisibleMissiles() == 2, "preview shows exactly one pair during a proc")
  nativeAuraID = nil
  assert(VisibleMissiles() == 2, "preview shows the textures without a proc")
  RH.db.enabled = false
  RH.UpdateMageCues()
  assert(VisibleMissiles() == 0, "turning off the HUD hides preview textures")
  print("PASS: native Missile Barrage textures track both aura IDs independently of Clearcasting")
  return
end

assert(not RH.clearcastingActive and glowStarts == 1,
  "initial active=" .. tostring(RH.clearcastingActive) .. " glow starts=" .. glowStarts)
assert(costQueries[116] and costQueries[5143] and not costQueries[133],
  "Clearcasting uses Frostbolt; Barrage learns Arcane Missiles' normal cost")
assert(#frames == 4 and frames[2].parent == UIParent and frames[3].parent == UIParent)
assert(frames[2].width == 128 and frames[2].height == 256
  and frames[3].width == 128 and frames[3].height == 256)
assert(frames[2].point[1] == "CENTER" and frames[2].point[3] == "CENTER"
  and frames[2].point[4] == -200 and frames[2].point[5] == 0)
assert(frames[3].point[4] == 200 and frames[3].point[5] == 0)
assert(frames[2].texture.id == 449486 and frames[3].texture.id == 449486)
assert(not frames[2].texture.coords and frames[3].texture.coords[1] == 1
  and frames[3].texture.coords[2] == 0)
assert(frames[2].alpha == 0 and frames[3].alpha == 0)

aura = {}
listeners.UNIT_AURA(nil, "player")
assert(RH.clearcastingActive and bar.cyan and frames[1].alpha == 1)

RH.db.omen.enabled = false
RH.UpdateMageCues()
assert(not bar.cyan and frames[1].alpha == 0)

RH.db.omen.enabled = true
aura, restricted, manaCost = nil, true, 0
inCombat = true
RH.UpdateMageCues()
assert(RH.clearcastingActive and bar.cyan and frames[1].alpha == 1)

manaCost = 40
RH.UpdateMageCues()
assert(not RH.clearcastingActive and not bar.cyan)

talentKnown = false
listeners.SPELLS_CHANGED()
manaCost = 0
RH.UpdateMageCues()
assert(not RH.clearcastingActive, "fallback requires Arcane Concentration")

restricted, aura = false, {}
RH.UpdateMageCues()
assert(RH.clearcastingActive, "confirmed buff must work without talent knowledge")

RH.preview, aura = true, nil
RH.UpdateMageCues()
assert(RH.clearcastingActive, "preview shows the alert")
RH.preview = false
restricted, manaCost = true, 40
RH.UpdateMageCues()
assert(RH.clearcastingActive, "unknown aura state briefly preserves a confirmed proc")
now = 16
RH.UpdateMageCues()
assert(not RH.clearcastingActive, "unknown state expires after the proc duration")

restricted, aura = false, nil
barrageAura = {}
RH.UpdateMageCues()
assert(frames[2].alpha == 1 and frames[3].alpha == 1,
  "confirmed Missile Barrage shows both textures")
RH.db.missileBarrage.enabled = false
RH.UpdateMageCues()
assert(frames[2].alpha == 0 and frames[3].alpha == 0,
  "Missile Barrage has an independent toggle")
RH.db.missileBarrage.enabled = true
barrageAura = nil
RH.preview = true
RH.UpdateMageCues()
assert(frames[2].alpha == 1 and frames[3].alpha == 1, "preview shows the textures")
RH.db.enabled = false
RH.UpdateMageCues()
assert(frames[2].alpha == 0 and frames[3].alpha == 0, "disabled HUD hides the cue")
RH.db.enabled, RH.preview = true, false

barrageRestricted, missilesCost, manaCost = true, 0, 40
RH.UpdateMageCues()
assert(frames[2].alpha == 1 and frames[3].alpha == 1,
  "free Arcane Missiles with paid Frostbolt is a Barrage fallback")
manaCost = 0
RH.UpdateMageCues()
assert(frames[2].alpha == 0 and frames[3].alpha == 0,
  "free Frostbolt makes the fallback ambiguous with Clearcasting")
barrageRestricted, manaCost = false, 40
RH.UpdateMageCues()
assert(frames[2].alpha == 0 and frames[3].alpha == 0,
  "known-absent aura overrides the free-cost fallback")
barrageAura = {}
RH.UpdateMageCues()
assert(frames[2].alpha == 1 and frames[3].alpha == 1,
  "confirmed aura overrides the cost fallback")

print("PASS: Mage Clearcasting and Missile Barrage cues")
