-- Run from the Vigil directory with: luajit tests/native_aura.lua
local created = {}
local events = {}
local function Frame(kind)
  local frame = {kind = kind, groups = {}, slots = {}}
  local methods = {
    SetScript = function() end, Hide = function(self) self.hidden = true end,
    Show = function(self) self.hidden = false end,
    SetEnabled = function(self, value) self.enabled = value end,
    SetAuraProcessingPolicy = function() end,
    SetSize = function(self, width, height) self.width, self.height = width, height end,
    SetWidth = function(self, width) self.width = width end,
    SetAllPoints = function() end,
    ClearAllPoints = function(self) self.anchor = nil end,
    SetPoint = function(self, point, relative, relativePoint, x, y)
      self.anchor = {point, relative, relativePoint, x or 0, y or 0}
    end,
    SetParent = function(self, parent) self.parent = parent end,
    SetUnit = function(self, unit) self.unit = unit end,
    UpdateAllAuras = function(self) self.updates = (self.updates or 0) + 1 end,
    GetParent = function(self) return self.parent end,
    EnableMouse = function() end, SetIcon = function(self, icon) self.icon = icon end,
    SetAlpha = function(self, alpha) self.alpha = alpha end,
    SetShown = function(self, shown) self.hidden = not shown end,
    SetFlowLayoutAxis = function() end,
    SetFlowLayoutAnchorPoint = function() end,
    SetFlowLayoutGrowthDirection = function() end,
    SetFlowLayoutPadding = function() end,
    SetFlowLayoutMaximumLineSize = function() end,
    SetDurationCooldown = function(self, cooldown) self.durationCooldown = cooldown end,
    CreateTexture = function() return {} end,
    AddAuraGroup = function(self, key, filter, options)
      local button = Frame("AuraButton")
      self.groups[key] = {filter = filter, options = options, button = button}
      options.initializeFrame(button)
    end,
    AddAuraSlot = function(self, key, filter, options)
      self.slots[key] = {filter = filter, options = options}
      options.initializeFrame(Frame("AuraButton"))
    end,
  }
  return setmetatable(frame, {__index = methods})
end
CreateFrame = function(kind, _, parent)
  local frame = Frame(kind)
  frame.parent = parent
  created[#created + 1] = frame
  return frame
end
CustomAuraContainerAuraProcessingPolicy = {None = 0}
AnchorUtil = {FlowLayoutAxis = {Horizontal = 1}, FlowDirection = {Left = 1, Right = 2, Down = 3}}
C_UnitAuras = {}
local RH = {
  supported = true, isMage = true, preview = false, CDM = {}, hud = Frame("HUD"),
  db = {width = 240, style = {}, cooldown = {showSwipe = true, showNumbers = true,
    auraBorderColors = {target = {0, 0, 0, 1}, player = {0, 0, 0, 1}}}},
  Style = {CreateIcon = function(button) button.texture = {} end,
    ApplyIcon = function() end},
  SpellInfo = function(id)
    if id == 122 or id == 865 or id == 6131 or id == 10230 then return {name = "Frost Nova"} end
    if id == 118 or id == 12824 or id == 12825 or id == 12826 then return {name = "Polymorph"} end
  end,
  Plain = function(value) return value end,
  On = function(event, fn)
    events[event] = events[event] or {}
    events[event][#events[event] + 1] = fn
  end, AddRefresh = function() end,
}
assert(loadfile("CooldownAura.lua"))("Vigil", RH)
assert(loadfile("Mage/Cooldowns.lua"))("Vigil", RH)

local row = {holder = Frame("row")}
local nova = {spellID = 122, auraID = 122, unit = "target", auraKind = "debuff", caster = "mine"}
local poly = {spellID = 118, auraID = 118, unit = "target", auraKind = "debuff", caster = "any"}
RH.CDM.SetNativeAuraGroups(row, {nova, poly}, 36, 4, 200, "up")
assert(#row.nativeContainers == 1, "same-unit auras must share a dynamic container")
local container = row.nativeContainers[1]
assert(container.enabled and container.unit == "target")
assert(container.groups.Vigil1.filter == "HARMFUL|PLAYER")
assert(container.groups.Vigil2.filter == "HARMFUL")
assert(container.groups.Vigil1.options.maxFrameCount == 1)
assert(container.groups.Vigil1.options.candidateFilters.includeSpellIDs[10230],
  "Frost Nova's higher ranks must match")
assert(container.groups.Vigil2.options.candidateFilters.includeSpellIDs[12826],
  "Polymorph's higher ranks must match")
for _, handler in ipairs(events.PLAYER_TARGET_CHANGED) do handler() end
assert(container.updates == 1, "target changes must refresh the bound native group")
RH.CDM.SetNativeAuraGroups(row, {nova, poly}, 36, 4, 200, "up")
assert(row.nativeContainers[1] == container, "unchanged settings must reuse the native group")
RH.CDM.SetNativeAuraGroups(row, {}, 36, 4, 200, "up")
assert(not container.enabled and container.hidden, "removed groups must be disabled")

local icon = Frame("icon")
RH.CDM.TrackNativeAuraSlot(icon, nova, 36)
assert(icon.cdmEntry == nova and icon.nativeAuraSlot.slots.Vigil.filter == "HARMFUL|PLAYER")
assert(icon.nativeAuraSlot.slots.Vigil.options.candidateFilters.includeSpellIDs[865])
RH.CDM.ClearNativeAuraSlot(icon)
assert(icon.nativeAuraSlot == nil)
for _, unit in ipairs({"focus", "player", "pet"}) do
  local entry = {spellID = 122, auraID = 122, unit = unit,
    auraKind = "buff", caster = "any"}
  RH.CDM.TrackNativeAuraSlot(icon, entry, 36)
  assert(icon.nativeAuraSlot.unit == unit)
  assert(icon.nativeAuraSlot.slots.Vigil.filter == "HELPFUL")
  if unit == "focus" or unit == "pet" then
    local event = unit == "focus" and "PLAYER_FOCUS_CHANGED" or "UNIT_PET"
    for _, handler in ipairs(events[event]) do handler() end
    assert(icon.nativeAuraSlot.updates == 1, unit .. " changes must refresh its native slot")
  end
  RH.CDM.ClearNativeAuraSlot(icon)
end
local blastFrame = Frame("FireBlast")
blastFrame.spell = 2136
local flowRow = {holder = Frame("essential")}
RH.CDM.SetEssentialFlow(flowRow, {
  {entry = {spellID = 2136, mode = "cooldown"}, frame = blastFrame},
  {entry = nova},
  {entry = poly},
  {entry = {spellID = 1459, auraID = 1459, unit = "player", auraKind = "buff", caster = "mine"}},
}, 36, 2)
assert(#flowRow.essentialFlow.members == 4, "all editor entries must join one flow")
assert(flowRow.essentialFlow.members[1].frame == blastFrame)
assert(flowRow.essentialFlow.members[2].visibleAura.unit == "target")
assert(flowRow.essentialFlow.members[4].visibleAura.unit == "player")
assert(flowRow.essentialFlow.members[4].visibleAura.groups.Vigil.options.candidateFilters.includeSpellIDs[10157],
  "Arcane Intellect's higher ranks must match the player aura")
assert(flowRow.essentialFlow.members[4].shadowAura.unit == "player")
assert(flowRow.essentialFlow.members[4].shadowAura.groups.Vigil.button.alpha == 0)
assert(flowRow.essentialFlow.members[1].carrier.width == 38)
local function X(frame, point)
  if frame == flowRow.holder then return point == "TOPLEFT" and -120
    or point == "TOPRIGHT" and 120 or 0 end
  assert(frame.anchor, "frame has no anchor")
  local anchor = frame.anchor
  local target = X(anchor[2], anchor[3]) + anchor[4]
  local width = frame.width or 1
  local left = anchor[1] == "TOPRIGHT" and target - width
    or anchor[1] == "TOP" and target - width / 2 or target
  return point == "TOPRIGHT" and left + width
    or point == "TOP" and left + width / 2 or left
end
for mask = 0, 7 do
  for index = 2, 4 do
    local member = flowRow.essentialFlow.members[index]
    local active = math.floor(mask / 2 ^ (index - 2)) % 2 == 1
    member.visibleAura.width = active and member.visibleAura.groups.Vigil.options.layout.elementWidth or 1
    member.shadowAura.width = active and member.shadowAura.groups.Vigil.options.layout.elementWidth or 1
  end
  local positions = {X(blastFrame, "TOPLEFT")}
  for index = 2, 4 do
    local member = flowRow.essentialFlow.members[index]
    if math.floor(mask / 2 ^ (index - 2)) % 2 == 1 then
      positions[#positions + 1] = X(member.visibleAura, "TOPLEFT")
    end
  end
  assert(math.abs((positions[1] + positions[#positions] + 36) / 2) < 0.001,
    "visible icons must be centered for aura combination " .. mask .. ": " .. table.concat(positions, ","))
  for index = 2, #positions do
    assert(math.abs(positions[index] - positions[index - 1] - 38) < 0.001,
      "absent auras must leave no gap for combination " .. mask)
  end
end
blastFrame.hiddenByAura = true
RH.CDM.RefreshEssentialFlow(flowRow)
assert(flowRow.essentialFlow.members[1].carrier.width == 0,
  "a known hidden fixed icon must close its place in the flow")
for mask = 1, 7 do
  local positions = {}
  for index = 2, 4 do
    local member = flowRow.essentialFlow.members[index]
    local active = math.floor(mask / 2 ^ (index - 2)) % 2 == 1
    member.visibleAura.width = active and member.visibleAura.groups.Vigil.options.layout.elementWidth or 1
    member.shadowAura.width = active and member.shadowAura.groups.Vigil.options.layout.elementWidth or 1
    if active then positions[#positions + 1] = member.visibleAura end
  end
  local left, right = X(positions[1], "TOPLEFT"), X(positions[#positions], "TOPLEFT") + 36
  assert(math.abs((left + right) / 2) < 0.001, "auras alone must remain centered")
end
local oldAura = flowRow.essentialFlow.members[2].visibleAura
RH.db.cooldown.auraBorderColors.target[1] = 0.8
RH.CDM.SetEssentialFlow(flowRow, {
  {entry = {spellID = 2136, mode = "cooldown"}, frame = blastFrame},
  {entry = nova}, {entry = poly},
  {entry = {spellID = 1459, auraID = 1459, unit = "player", auraKind = "buff", caster = "mine"}},
}, 36, 2)
assert(flowRow.essentialFlow.members[2].visibleAura ~= oldAura and not oldAura.enabled,
  "a unit border color edit must rebuild the locked native button")
print("PASS: native aura groups and dim slots use configured filters and Mage ranks")
