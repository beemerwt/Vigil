-- Run from the Vigil directory with: luajit tests/native_aura.lua
local created = {}
local events = {}
local now = 100
local private = {}
local secretValues = {}
local function Secret(value)
  local token = setmetatable({}, {
    __lt = function() error("Lua cannot compare a secret value") end,
    __sub = function() error("Lua cannot calculate with a secret value") end,
  })
  secretValues[token] = value
  return token
end
GetTime = function() return now end
local layoutTemplate = "DisableUntrustedLayoutScriptsTemplate"
local enforceLayoutRestrictions, failVisibleAnchor, restrictAlertChanges, failAlertAnchor
local deferAuraGroups, rejectDurationBinding
local function Frame(kind, template)
  local frame = {kind = kind, template = template, groups = {}, slots = {}, regions = {}, scripts = {}}
  local methods = {
    RegisterEvent = function() end, GetEffectiveScale = function() return 1 end,
    SetBlendMode = function() end, SetTexCoord = function() end,
    SetFont = function() end, SetTextColor = function() end,
    SetText = function(self, text) self.text = text self.width = #text * 48 end,
    GetStringWidth = function(self) return #(self.text or "") * 48 end,
    SetScale = function(self, scale) self.scale = scale end,
    SetJustifyH = function() end, SetWordWrap = function() end,
    SetClipsChildren = function(self, value) self.clipsChildren = value end,
    GetFrameLevel = function() return 1 end, SetFrameLevel = function() end,
    SetScript = function(self, name, fn) self.scripts[name] = fn end, Hide = function(self) self.hidden = true end,
    Show = function(self) self.hidden = false end,
    SetEnabled = function(self, value) self.enabled = value end,
    SetAuraProcessingPolicy = function() end,
    SetSize = function(self, width, height) self.width, self.height = width, height end,
    SetWidth = function(self, width) self.width = width end,
    SetAllPoints = function(self, relative)
      self.allPoints = relative
    end,
    ClearAllPoints = function(self) self.anchor, self.points = nil, nil end,
    SetPoint = function(self, point, relative, relativePoint, x, y)
      if failAlertAnchor and self.kind == "Frame" and relative and relative.kind == "AuraContainer"
        and x == 0 and y == 0 then
        error("simulated alert anchor rejection")
      end
      if enforceLayoutRestrictions and relative then
        if relative.restrictedLayout and not (self.template and self.template:find(layoutTemplate, 1, true)) then
          error("Frame:SetPoint(): Anchoring disallowed: UntrustedLayoutScriptExecution")
        end
        self.restrictedLayout = self.kind == "AuraContainer" or relative.restrictedLayout
        if failVisibleAnchor and self.kind == "AuraContainer" and point == "TOPLEFT" then
          error("simulated visible aura anchor failure")
        end
      end
      self.anchor = {point, relative, relativePoint, x or 0, y or 0}
      self.points = self.points or {}
      self.points[point] = self.anchor
    end,
    SetParent = function(self, parent) self.parent = parent end,
    SetUnit = function(self, unit) self.unit = unit end,
    UpdateAllAuras = function(self) self.updates = (self.updates or 0) + 1 end,
    GetParent = function(self) return self.parent end,
    EnableMouse = function() end, SetIcon = function(self, icon) self.icon = icon end,
    SetTexture = function(self, icon) self.icon = icon end,
    SetColorTexture = function(self, ...) self.color = {...} end,
    SetHeight = function(self, height) self.height = height end,
    SetVertexColor = function(self, ...) self.tint = {...} end, SetDesaturated = function() end,
    Clear = function(self) self.cooldownDuration = nil end,
    SetCooldown = function(self, _, duration) self.cooldownDuration = duration end,
    SetAlpha = function(self, alpha)
      if self.rejectAlertAlpha then
        self.rejectedAlphaWrites = (self.rejectedAlphaWrites or 0) + 1
        error("simulated unsupported alert alpha update")
      end
      local owner = self
      while owner do
        assert(not owner.forbidAddonAccess, "cannot call SetAlpha on a forbidden aura object")
        owner = owner.parent
      end
      if secretValues[alpha] ~= nil then alpha = secretValues[alpha] end
      self.alpha = alpha
    end,
    SetShown = function(self, shown)
      assert(not restrictAlertChanges or not (self.atlas or self.color),
        "combat alert updates must not change artwork visibility")
      self.hidden = not shown
    end,
    SetFlowLayoutAxis = function() end,
    SetFlowLayoutAnchorPoint = function() end,
    SetFlowLayoutGrowthDirection = function() end,
    SetFlowLayoutPadding = function() end,
    SetFlowLayoutMaximumLineSize = function() end,
    SetDurationCooldown = function(self, cooldown) self.durationCooldown = cooldown end,
    SetDurationText = function(self, text, options)
      assert(not self.forbidAddonAccess and not rejectDurationBinding, "simulated duration binding refusal")
      self.durationBinding = {text = text, options = options}
    end,
    CreateFontString = function(self)
      local region = Frame("FontString")
      region.parent = self
      return region
    end,
    CreateTexture = function(self)
      local region = Frame("Texture")
      self.regions[#self.regions + 1] = region
      return region
    end,
    SetAtlas = function(self, atlas) self.atlas = atlas end,
    CreateAnimationGroup = function(self)
      local group = {
        SetLooping = function(self, loop) self.loop = loop end,
        Play = function(group)
          assert(not restrictAlertChanges or not self.atlas, "combat alert updates must not start artwork animations")
          group.playing = true
        end,
        Stop = function(group)
          assert(not restrictAlertChanges or not self.atlas, "combat alert updates must not stop artwork animations")
          group.playing = false
        end,
        CreateAnimation = function()
          return {SetTarget = function() end, SetDuration = function() end, SetFlipBookColumns = function() end,
            SetFlipBookRows = function() end, SetFlipBookFrames = function() end,
            SetFlipBookFrameWidth = function() end, SetFlipBookFrameHeight = function() end}
        end,
      }
      self.animation = group
      return group
    end,
    AddAuraShownAnimation = function(self, animation) self.auraAnimation = animation end,
    AddAuraGroup = function(self, key, filter, options)
      local button = Frame("AuraButton")
      button.parent = self
      self.groups[key] = {filter = filter, options = options, button = button}
      if not deferAuraGroups then options.initializeFrame(button) end
    end,
    AddAuraSlot = function(self, key, filter, options)
      local button = Frame("AuraButton", options.templateNames and table.concat(options.templateNames, ", "))
      button.parent = self
      self.slots[key] = {filter = filter, options = options, button = button}
      options.initializeFrame(button)
    end,
  }
  return setmetatable(frame, {__index = methods})
end
CreateFrame = function(kind, _, parent, template)
  local frame = Frame(kind, template)
  frame.parent = parent
  created[#created + 1] = frame
  return frame
end
CustomAuraContainerAuraProcessingPolicy = {None = 0}
AnchorUtil = {FlowLayoutAxis = {Horizontal = 1}, FlowDirection = {Left = 1, Right = 2, Down = 3}}
local targetAuras = {}
C_UnitAuras = {GetUnitAuras = function(unit, filter)
  if unit == "target" and filter == "HARMFUL|PLAYER" then return targetAuras end
  return {}
end}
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
  Plain = function(value)
    if value ~= private and secretValues[value] == nil then return value end
  end,
  IsSecret = function(value) return value == private or secretValues[value] ~= nil end,
  Safe = function(fn, ...) local ok, a, b = pcall(fn, ...); if ok then return a, b end end,
  On = function(event, fn)
    events[event] = events[event] or {}
    events[event][#events[event] + 1] = fn
  end, AddRefresh = function() end,
}
assert(loadfile("CooldownModel.lua"))("Vigil", RH)
assert(loadfile("CooldownAura.lua"))("Vigil", RH)
assert(loadfile("CooldownIcons.lua"))("Vigil", RH)
assert(loadfile("Mage/Cooldowns.lua"))("Vigil", RH)

local row = {holder = Frame("row")}
local nova = {spellID = 122, auraID = 122, unit = "target", auraKind = "debuff", caster = "mine"}
local poly = {spellID = 118, auraID = 118, unit = "target", auraKind = "debuff", caster = "any"}
local function ShowAura(button, active)
  button:SetShown(active)
  local animation = button.auraAnimation
  -- The native button controls its registered animation inside the client.
  if animation then animation.playing = active end
end

local function HasActionGlow(button)
  if button.hidden then return false end
  for _, texture in ipairs(button.regions) do
    local animation = texture.animation
    if texture.atlas == "UI-HUD-ActionBar-Proc-Loop-Flipbook"
      and animation and animation.playing and animation.loop == "REPEAT" then return true end
  end
  return false
end

local actionGlow = {row = "essential", mode = "aura", spellID = 122, actionGlow = true}
local glowRow = {holder = Frame("essential")}
RH.CDM.SetEssentialFlow(glowRow, {{entry = actionGlow}}, 36, 2)
local glowMember = glowRow.essentialFlow.members[1]
local button = glowMember.visibleAura.groups.Vigil.button
ShowAura(button, true)
assert(HasActionGlow(button), "an active Essential aura must show Action Glow")
assert(not glowMember.shadowAura.groups.Vigil.button.auraAnimation, "the layout-only button must not glow")
ShowAura(button, false)
assert(not HasActionGlow(button), "Action Glow must stop when the hidden-slot aura goes away")
actionGlow.actionGlow = false
RH.CDM.SetEssentialFlow(glowRow, {{entry = actionGlow}}, 36, 2)
ShowAura(glowRow.essentialFlow.members[1].visibleAura.groups.Vigil.button, true)
assert(not HasActionGlow(glowRow.essentialFlow.members[1].visibleAura.groups.Vigil.button),
  "clearing Action Glow must remove it even when the aura is active")

local dimIcon = Frame("icon")
actionGlow.hideAbsent = false
RH.CDM.TrackNativeAuraSlot(dimIcon, actionGlow, 36)
actionGlow.actionGlow = true
RH.CDM.TrackNativeAuraSlot(dimIcon, actionGlow, 36)
local activeIcon = dimIcon.nativeAuraSlot.slots.Vigil.button
ShowAura(activeIcon, true)
assert(HasActionGlow(activeIcon), "enabling Action Glow must light the active aura over a dim slot")
ShowAura(activeIcon, false)
assert(not dimIcon.hidden and not HasActionGlow(activeIcon) and not HasActionGlow(dimIcon),
  "the dim placeholder remains visible without a glow")
actionGlow.row = "utility"
RH.CDM.TrackNativeAuraSlot(dimIcon, actionGlow, 36)
activeIcon = dimIcon.nativeAuraSlot.slots.Vigil.button
ShowAura(activeIcon, true)
assert(not HasActionGlow(activeIcon), "an active Utility aura must not show Action Glow")

local function AdvanceTime(time, elapsed)
  now = time
  for _, frame in ipairs(created) do
    if frame.scripts.OnUpdate then frame.scripts.OnUpdate(frame, elapsed or 0.2) end
  end
end

local function AlertAtIcon(frame, icon)
  local container = icon.parent
  if icon.kind ~= "AuraButton" or not container or not frame.anchor then return false end
  if container.slots.Vigil then return frame.anchor[2] == container.parent end
  return frame.anchor[2] == container
end

local function ShowsAlertBorder(icon)
  local function HasRedEdge(frame)
    for _, region in ipairs(frame.regions) do
      if region.color and region.color[1] == 1 and region.color[2] == 0
        and region.color[3] == 0 and not region.hidden and region.alpha ~= 0 then return true end
    end
    return false
  end
  if HasRedEdge(icon) then return true end
  for _, frame in ipairs(created) do
    if AlertAtIcon(frame, icon) and not frame.hidden and frame.alpha ~= 0 and HasRedEdge(frame) then return true end
  end
  return false
end

local function ShowsAlertGlow(icon)
  for _, frame in ipairs(created) do
    if AlertAtIcon(frame, icon) and not frame.hidden and frame.alpha ~= 0 then
      for _, region in ipairs(frame.regions) do
        if region.atlas == "UI-HUD-ActionBar-Proc-Loop-Flipbook" and not region.hidden
          and region.animation.playing then return true end
      end
    end
  end
  return false
end

local function SetNativeRemaining(button, remaining)
  ShowAura(button, remaining ~= nil)
  local binding = button.durationBinding
  if not binding then return end
  local component = binding.options.textFormat.components[1]
  assert(component.property == Enum.DurationTextBindingProperty.RemainingDuration)
  local text = ""
  if remaining == nil then
    local settings = binding.options.binding
    text = settings and settings.zeroDurationText or ""
  elseif remaining == 0 then
    local settings = binding.options.binding
    text = settings and settings.expiredText or "0"
  elseif remaining then
    for _, point in ipairs(component.formatter.breakpoints) do
      if remaining < point.threshold then break end
      text = point.format
    end
  end
  -- The engine updates layout from the bound text, outside addon Lua.
  binding.text.width = #text * 48 * (binding.text.scale or 1)
  if button.durationCooldown then button.durationCooldown.cooldownDuration = remaining ~= 0 and remaining or nil end
end

local function NativeAlertVisible(button, effect)
  if not button.parent.enabled then return false end
  local owner = button
  while owner do
    if owner.hidden or owner.alpha == 0 then return false end
    owner = owner.parent
  end
  for _, art in ipairs(created) do
    local clip = art.parent
    local left = clip and clip.points and clip.points.LEFT
    local right = clip and clip.points and clip.points.RIGHT
    if clip and clip.parent == button and clip.clipsChildren and not clip.hidden and left and right
      and left[2] == right[2] and (left[2].width or 0) > 0 then
      for _, texture in ipairs(art.regions) do
        if effect == "border" and texture.color and texture.color[1] == 1 and not texture.hidden then return true end
        if effect == "actionGlow" and texture.atlas == "UI-HUD-ActionBar-Proc-Loop-Flipbook"
          and texture.animation.playing then return true end
      end
    end
  end
  return false
end

local function EnableNativeAlertAPI()
  Enum = {DurationTextBindingProperty = {RemainingDuration = 1}, LuaCurveType = {Step = 1}}
  C_StringUtil = {CreateNumericRuleFormatter = function()
    return {SetBreakpoints = function(self, points) self.breakpoints = points end}
  end}
  C_CurveUtil = {CreateColorCurve = function()
    return {SetType = function() end, AddPoint = function() end}
  end}
  C_DurationUtil = {CreateDurationTextBinding = function()
    return {SetExpiredText = function(self, text) self.expiredText = text end,
      SetZeroDurationText = function(self, text) self.zeroDurationText = text end, SetUpdateInterval = function() end}
  end}
  CreateColor = function(...) return {...} end
end

do
  EnableNativeAlertAPI()
  local entry = {row = "essential", mode = "aura", spellID = 1822, timerAlert = true,
    timerAlertSeconds = 2.5, timerAlertEffect = "actionGlow", hideAbsent = false}
  local icon = Frame("icon")
  RH.CDM.TrackNativeAuraSlot(icon, entry, 36)
  local button = icon.nativeAuraSlot.slots.Vigil.button
  button.forbidAddonAccess = true
  targetAuras = private
  local getAuras = C_UnitAuras.GetUnitAuras
  local scans = 0
  C_UnitAuras.GetUnitAuras = function(...) scans = scans + 1 return getAuras(...) end
  SetNativeRemaining(button, 2.5)
  AdvanceTime(100)
  assert(button.durationCooldown == button.cooldown and NativeAlertVisible(button, "actionGlow"),
    "Rake must show Action Glow at 2.5 seconds while its aura data is unavailable")
  for _, handler in ipairs(events.UNIT_AURA) do handler(nil, "target") end
  assert(scans == 0, "a bound native alert must never poll aura data")
  SetNativeRemaining(button, 2.5001)
  assert(not NativeAlertVisible(button, "actionGlow"), "a refresh above the threshold must close the clip")
  SetNativeRemaining(button, 0)
  assert(not NativeAlertVisible(button, "actionGlow"), "expiry must close the clip before the aura button hides")
  SetNativeRemaining(button, nil)
  assert(not NativeAlertVisible(button, "actionGlow"), "losing the aura must leave the dim slot unlit")
  SetNativeRemaining(button, 2)
  entry.timerAlertEffect = "border"
  entry.timerAlertSeconds = 1.25
  RH.CDM.TrackNativeAuraSlot(icon, entry, 36)
  local borderButton = icon.nativeAuraSlot.slots.Vigil.button
  SetNativeRemaining(borderButton, 2)
  assert(not NativeAlertVisible(borderButton, "border") and not NativeAlertVisible(button, "actionGlow"),
    "changing Timer Alert must retire the old glow and use the new threshold")
  SetNativeRemaining(borderButton, 1.25)
  assert(NativeAlertVisible(borderButton, "border"), "the fixed aura slot must also support native Border")
  C_UnitAuras.GetUnitAuras = getAuras
  RH.CDM.ClearNativeAuraSlot(icon)
  Enum, C_StringUtil, C_CurveUtil, C_DurationUtil, CreateColor = nil, nil, nil, nil, nil
  targetAuras = {}
end

do
  EnableNativeAlertAPI()
  local entry = {row = "essential", mode = "aura", spellID = 1822, timerAlert = true,
    timerAlertSeconds = 2.5, timerAlertEffect = "border"}
  local flow = {holder = Frame("essential")}
  deferAuraGroups = true
  RH.CDM.SetEssentialFlow(flow, {{entry = entry}}, 36, 2)
  deferAuraGroups = false
  local member = flow.essentialFlow.members[1]
  local group, shadow = member.visibleAura.groups.Vigil, member.shadowAura.groups.Vigil
  group.options.initializeFrame(group.button)
  shadow.options.initializeFrame(shadow.button)
  SetNativeRemaining(group.button, 2.5)
  assert(NativeAlertVisible(group.button, "border"),
    "a deferred flow icon must show its native Border at the threshold")
  assert(not shadow.button.durationBinding, "the layout-only aura must never own a duration alert")
  entry.timerAlertEffect = "actionGlow"
  RH.CDM.SetEssentialFlow(flow, {{entry = entry}}, 36, 2)
  local glowButton = flow.essentialFlow.members[1].visibleAura.groups.Vigil.button
  SetNativeRemaining(glowButton, 2)
  assert(NativeAlertVisible(glowButton, "actionGlow") and not NativeAlertVisible(group.button, "border"),
    "the flow must also support native Action Glow after changing effects")
  RH.CDM.SetEssentialFlow(flow, {}, 36, 2)
  assert(not NativeAlertVisible(glowButton, "actionGlow"), "retiring the native flow must hide its alert")
  Enum, C_StringUtil, C_CurveUtil, C_DurationUtil, CreateColor = nil, nil, nil, nil, nil
end

do
  EnableNativeAlertAPI()
  local flow = {holder = Frame("essential")}
  local entry = {row = "essential", mode = "aura", spellID = 1822, timerAlert = true}
  rejectDurationBinding = true
  RH.CDM.SetEssentialFlow(flow, {{entry = entry}}, 36, 2)
  rejectDurationBinding = false
  local icon = flow.essentialFlow.members[1].visibleAura.groups.Vigil.button
  ShowAura(icon, true)
  targetAuras = {{spellId = 1822, expirationTime = 102}}
  AdvanceTime(100)
  assert(icon.durationCooldown == icon.cooldown and ShowsAlertBorder(icon) and not NativeAlertVisible(icon, "border"),
    "a rejected native binding must leave the countdown and usable fallback intact")
  targetAuras = private
  for _, handler in ipairs(events.UNIT_AURA) do handler(nil, "target") end
  assert(not ShowsAlertBorder(icon), "the fallback must clear when aura timing is lost")
  RH.CDM.SetEssentialFlow(flow, {}, 36, 2)
  Enum, C_StringUtil, C_CurveUtil, C_DurationUtil, CreateColor = nil, nil, nil, nil, nil
  targetAuras = {}
  print("PASS: native Timer Alerts without readable aura data and fallback after binding refusal")
end

local alertEntry = {row = "essential", mode = "aura", spellID = 122, timerAlert = true, actionGlow = true}
RH.CDM.SetEssentialFlow(glowRow, {{entry = alertEntry}}, 36, 2)
local alertIcon = glowRow.essentialFlow.members[1].visibleAura.groups.Vigil.button
ShowAura(alertIcon, true)
alertIcon.forbidAddonAccess = true
local flowAlertIcon = alertIcon
for _, handler in ipairs(events.UNIT_AURA) do handler(nil, "target") end
assert(not ShowsAlertBorder(alertIcon), "no timing must leave the native alert clear")
targetAuras = {{spellId = 122, expirationTime = 110}}
AdvanceTime(107)
assert(not ShowsAlertBorder(alertIcon) and not HasActionGlow(alertIcon), "native alerts must wait for the threshold")
restrictAlertChanges = true
AdvanceTime(108, 0.016)
assert(ShowsAlertBorder(alertIcon), "a timed native aura must show Border at the threshold")
targetAuras[1].expirationTime = private
AdvanceTime(109)
restrictAlertChanges = false
assert(not ShowsAlertBorder(alertIcon) and not alertIcon.hidden and alertIcon.durationCooldown,
  "private timing must clear the effect while leaving the native aura displayed")

alertEntry.hideAbsent = false
RH.CDM.TrackNativeAuraSlot(dimIcon, alertEntry, 36)
alertIcon = dimIcon.nativeAuraSlot.slots.Vigil.button
ShowAura(alertIcon, true)
alertIcon.forbidAddonAccess = true
targetAuras[1].expirationTime = 110
AdvanceTime(109)
assert(ShowsAlertBorder(alertIcon) and not ShowsAlertBorder(dimIcon), "Border belongs on the active aura over a dim slot")
AdvanceTime(110)
assert(not ShowsAlertBorder(alertIcon), "the native alert must clear at expiration")

local rejectedOverlay
for _, frame in ipairs(created) do
  if AlertAtIcon(frame, alertIcon) and frame.parent == dimIcon then rejectedOverlay = frame end
end
assert(rejectedOverlay, "the dim slot must have its own alert overlay")
rejectedOverlay.rejectAlertAlpha = true
targetAuras[1].expirationTime = 112
for _, handler in ipairs(events.UNIT_AURA) do handler(nil, "target") end
assert(not ShowsAlertBorder(alertIcon) and ShowsAlertBorder(flowAlertIcon),
  "an unavailable alert must not interrupt an independent alert on the same unit")
AdvanceTime(110.5)
assert(rejectedOverlay.rejectedAlphaWrites == 1, "an unavailable alert must stop retrying rejected alpha writes")

alertEntry.timerAlertEffect = "actionGlow"
targetAuras[1].expirationTime = 111
RH.CDM.TrackNativeAuraSlot(dimIcon, alertEntry, 36)
local glowAlertIcon = dimIcon.nativeAuraSlot.slots.Vigil.button
ShowAura(glowAlertIcon, true)
glowAlertIcon.forbidAddonAccess = true
restrictAlertChanges = true
AdvanceTime(110)
assert(ShowsAlertGlow(glowAlertIcon) and not ShowsAlertBorder(glowAlertIcon),
  "switching to Action Glow must show the selected effect on the native icon")
AdvanceTime(111)
assert(not ShowsAlertGlow(glowAlertIcon), "Action Glow must clear at expiration in combat")
restrictAlertChanges = false
targetAuras[1].expirationTime = 113
AdvanceTime(112)
assert(ShowsAlertGlow(glowAlertIcon), "a refreshed aura must be able to alert again")
alertEntry.timerAlert = false
RH.CDM.TrackNativeAuraSlot(dimIcon, alertEntry, 36)
local restoredIcon = dimIcon.nativeAuraSlot.slots.Vigil.button
ShowAura(restoredIcon, true)
assert(HasActionGlow(restoredIcon) and not ShowsAlertGlow(glowAlertIcon),
  "turning off the alert must restore the previous full-duration glow")

do
  local unsupportedRow = {holder = Frame("essential")}
  local entry = {row = "essential", mode = "aura", spellID = 1822, timerAlert = true}
  failAlertAnchor = true
  RH.CDM.SetEssentialFlow(unsupportedRow, {{entry = entry}}, 36, 2)
  failAlertAnchor = false
  local container = unsupportedRow.essentialFlow.members[1].visibleAura
  local icon = container.groups.Vigil.button
  ShowAura(icon, true)
  targetAuras = {{spellId = 1822, expirationTime = 113}}
  AdvanceTime(112)
  assert(container.enabled and not icon.hidden and icon.durationCooldown == icon.cooldown and not ShowsAlertBorder(icon),
    "a rejected alert anchor must leave the native aura and countdown active")
  RH.CDM.SetEssentialFlow(unsupportedRow, {}, 36, 2)
  targetAuras = {}
end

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
local function X(frame, point, holder)
  holder = holder or flowRow.holder
  if frame == holder then return point == "TOPLEFT" and -holder.width / 2
    or point == "TOPRIGHT" and holder.width / 2 or 0 end
  if frame.allPoints then return X(frame.allPoints, point, holder) end
  assert(frame.anchor, "frame has no anchor")
  local anchor = frame.anchor
  local target = X(anchor[2], anchor[3], holder) + anchor[4]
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
assert(blastFrame.hidden, "a known hidden fixed icon must leave the row")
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

local buildMageCooldowns = events.PLAYER_LOGIN[1]
assert(loadfile("HUDGCD.lua"))("Vigil", RH)
assert(loadfile("HUDHealth.lua"))("Vigil", RH)
assert(loadfile("HUDPredictions.lua"))("Vigil", RH)
assert(loadfile("Mage/HUD.lua"))("Vigil", RH)
InCombatLockdown = function() return false end
GetTime = function() return 10 end
RH.LayoutHUD = function() end
RH.Style.CreateIcon = function(button) button.texture = Frame("Texture") end
RH.db.enabled = true
local cfg = RH.db.cooldown
cfg.essential, cfg.utility = true, true
cfg.essentialSize, cfg.essentialGap, cfg.utilitySize, cfg.utilityGap = 36, 2, 28, 2
cfg.readyAlpha = 1
local modelEntries = RH.CDM.Entries
RH.CDM.Entries = function(which)
  if which == "utility" then return {{spellID = 1459, mode = "cooldown"}}, "ready" end
  return {
    {spellID = 2136, mode = "cooldown"},
    {spellID = 122, mode = "aura", auraID = 122, unit = "target", auraKind = "debuff", caster = "mine"},
    {spellID = 118, mode = "aura", auraID = 118, unit = "target", auraKind = "debuff", caster = "mine"},
  }, "ready"
end
RH.BestKnownForID = function(id) return id end
RH.SpellIcon = function(id) return id end
buildMageCooldowns()
local refreshMageCooldowns = events.SPELLS_CHANGED[1]
local mageRow
local setEssentialFlow = RH.CDM.SetEssentialFlow
RH.CDM.SetEssentialFlow = function(row, ...)
  mageRow = row
  return setEssentialFlow(row, ...)
end

enforceLayoutRestrictions = true
RH.preview = true
refreshMageCooldowns()
local previewIcon = mageRow.essentialFlow.members[1].frame
RH.preview = false
refreshMageCooldowns()
local members = mageRow.essentialFlow.members
assert(#members == 3 and members[1].frame.spell == 2136 and not members[1].frame.hidden,
  "Mage refresh must show Fire Blast in a mixed Essentials row")
assert(members[1].frame == previewIcon, "a fixed icon created in preview must work in the native layout")
for index, rank in ipairs({10230, 12826}) do
  local aura = members[index + 1].visibleAura
  assert(aura.enabled and aura.unit == "target" and aura.groups.Vigil.filter == "HARMFUL|PLAYER"
    and aura.groups.Vigil.options.candidateFilters.includeSpellIDs[rank],
    "Mage refresh must enable the configured native debuff filter")
end

cfg.essentialGap = 3
local firstNewFrame = #created + 1
failVisibleAnchor = true
local ok, err = pcall(refreshMageCooldowns)
assert(not ok and err:find("simulated visible aura anchor failure", 1, true))
assert(mageRow.essentialFlow == nil, "a failed anchor must leave the flow out of the cache")
local partialAuras = {}
for index = firstNewFrame, #created do
  local f = created[index]
  if f.kind == "AuraContainer" then partialAuras[#partialAuras + 1] = f end
end
assert(#partialAuras == 3, "the failure must interrupt a partially built native layout")

failVisibleAnchor = false
refreshMageCooldowns()
assert(#mageRow.essentialFlow.members == 3 and mageRow.essentialFlow.members[3].visibleAura.enabled,
  "an identical refresh must rebuild the incomplete flow")
for _, aura in ipairs(partialAuras) do
  assert(not aura.enabled and aura.hidden and aura.anchor == nil,
    "retry must retire previously created aura containers")
end
local rebuilt = mageRow.essentialFlow
refreshMageCooldowns()
assert(mageRow.essentialFlow == rebuilt, "an identical refresh must reuse a completed flow")

local privateDuration = Secret(90)
previewIcon.cooldown.SetCooldownFromDurationObject = function(timer, value)
  timer.cooldownDuration = assert(secretValues[value])
end
C_Spell = {
  GetSpellCooldown = function() return {isActive = true, startTime = private, duration = private} end,
  GetSpellCooldownDuration = function(id) if id == 2136 then return privateDuration end end,
}
refreshMageCooldowns()
assert(previewIcon.cooldown.cooldownDuration == 90, "Fire Blast must display its opaque duration object")
C_Spell.GetSpellCooldownDuration = nil
C_Spell.GetSpellCooldown = function() return {isActive = true, startTime = 10, duration = 60} end
refreshMageCooldowns()
assert(previewIcon.cooldown.cooldownDuration == 60, "Fire Blast must show its cooldown when active")
C_Spell.GetSpellCooldown = function() return private end
refreshMageCooldowns()
assert(previewIcon.cooldown.cooldownDuration == 60, "an equivalent refresh must retain the timer when the cooldown is unreadable")
cfg.essential = false
refreshMageCooldowns()
assert(mageRow.holder.hidden and #mageRow.essentialFlow.members == 0,
  "disabling Essentials must retire its flow and hide the row")
assert(previewIcon.cooldown.cooldownDuration == nil, "retiring Fire Blast must clear its previous timer")
cfg.essential = true
refreshMageCooldowns()
assert(not previewIcon.hidden and previewIcon.cooldown.cooldownDuration == nil,
  "re-enabling Fire Blast must not resurrect a retired timer while the spell cooldown is unreadable")
C_Spell = nil

print("PASS: native auras, mixed Mage Essentials layout, and anchor failure recovery")

do
  local previousEntries = RH.CDM.Entries
  RH.CDM.Entries = function(which)
    local entries, status = previousEntries(which)
    if which == "essential" then
      entries[2].whenAbsent, entries[2].timerAlert = "show", true
      entries[2].row = "essential"
    else
      table.insert(entries, 1, {row = "utility", spellID = 122, mode = "aura", whenAbsent = "show"})
    end
    return entries, status
  end
  local previousClock = GetTime
  GetTime = function() return now end
  local function TargetChanged()
    for _, handler in ipairs(events.PLAYER_TARGET_CHANGED) do handler() end
  end
  targetAuras = {}
  refreshMageCooldowns()
  local show = mageRow.essentialFlow.members[2]
  local native = mageRow.essentialFlow.members[3]
  local utility = RH.cooldownRows.utility
  local icon = assert(show.frame, "Show must use an addon-managed icon on native clients")
  assert(not icon.nativeAuraSlot and native.visibleAura.enabled, "only Show should bypass native aura buttons")
  assert(not icon.hidden and utility.width == 58 and icon.timerAlertBorder.shown,
    "confirmed absence should include Show in both rows")

  local previousCombat = InCombatLockdown
  InCombatLockdown = function() return true end
  targetAuras = {{spellId = 10230, expirationTime = Secret(now + 10), duration = Secret(10)}}
  TargetChanged()
  assert(icon.hidden and utility.width == 28 and not icon.timerAlertBorder.shown,
    "known presence with unreadable timing should close the slot in each row")
  targetAuras = {{spellId = Secret(10230)}}
  TargetChanged()
  assert(not icon.hidden and utility.width == 58
    and icon.alpha == 1 and not icon.timerAlertBorder.shown,
    "unknown presence should display a plain icon")
  local previousLookup = C_UnitAuras.GetUnitAuras
  C_UnitAuras.GetUnitAuras = function() error("client restricted access") end
  TargetChanged()
  assert(not icon.hidden and not icon.timerAlertBorder.shown, "failed lookup should also display a plain icon")
  C_UnitAuras.GetUnitAuras = previousLookup

  local duration = {
    GetRemainingDuration = function() return math.max(0, 220 - now) end,
    GetTotalDuration = function() return 10 end,
  }
  local previousDuration = C_UnitAuras.GetAuraDuration
  local previousBinding = icon.cooldown.SetCooldownFromDurationObject
  local previousNow = now
  C_UnitAuras.GetAuraDuration = function() return duration end
  icon.cooldown.SetCooldownFromDurationObject = function(self, object) self.cooldownDuration = object end
  now = 218
  targetAuras = {{spellId = 10230, auraInstanceID = 101, expirationTime = private, duration = private}}
  TargetChanged()
  assert(not icon.hidden and icon.timerAlertBorder.shown and icon.cooldown.cooldownDuration == duration,
    "a readable duration object should drive the threshold and countdown")
  now = 220
  TargetChanged()
  assert(not icon.hidden and icon.timerAlertBorder.shown and not icon.cooldown.cooldownDuration,
    "a timed duration object reaching zero should leave the absent alert")

  InCombatLockdown, now = previousCombat, previousNow
  C_UnitAuras.GetAuraDuration, icon.cooldown.SetCooldownFromDurationObject = previousDuration, previousBinding
  RH.CDM.Entries, GetTime, targetAuras = previousEntries, previousClock, {}
  refreshMageCooldowns()
  assert(not icon.timerAlertBorder.shown, "rebinding the row must clear the previous alert")
end

print("PASS: Show drives native-client Essential and Utility layout and handles restricted aura data")

do
  local previousRows, previousEntries = RH.cooldownRows, RH.CDM.Entries
  local previousLookup, previousExists = C_UnitAuras.GetUnitAuras, UnitExists
  local previousClock, previousNow = GetTime, now
  RH.isMage, RH.isPaladin = false, true
  assert(loadfile("Mage/Cooldowns.lua"))("Vigil", RH)
  events.PLAYER_LOGIN[#events.PLAYER_LOGIN]()
  local refreshPaladin = events.SPELLS_CHANGED[#events.SPELLS_CHANGED]
  local holder = RH.cooldownRows.essential
  local function ShowTracker(id, seconds)
    return {spellID = id, row = "essential", mode = "aura", auraID = id, unit = "focus",
      auraKind = "buff", caster = "mine", whenAbsent = "show", timerAlert = true,
      timerAlertSeconds = seconds, timerAlertEffect = "actionGlow"}
  end
  local blessing, seal = ShowTracker(19834, 5), ShowTracker(20287, 4)
  local judgement = {spellID = 20271, row = "essential", mode = "cooldown"}
  local native = {spellID = 20154, row = "essential", mode = "aura", auraKind = "buff", unit = "player"}
  local entries = {judgement, blessing, native, seal}
  RH.CDM.Entries = function(which) return which == "essential" and entries or {}, "ready" end
  UnitExists = function(unit) return unit == "focus" end
  local auras = {}
  C_UnitAuras.GetUnitAuras = function(unit, filter)
    return unit == "focus" and filter == "HELPFUL|PLAYER" and auras or {}
  end
  GetTime = function() return now end
  now = 100
  refreshPaladin()

  -- A frame with one anchor point needs a positive explicit size to resolve its rectangle.
  local function HasRect(frame)
    if frame == holder then return true end
    return frame.width and frame.width > 0 and frame.anchor and HasRect(frame.anchor[2])
  end
  local function CheckRow(label, ...)
    local expected, visible = {...}, {}
    assert(not holder.hidden, label .. ": the row should stay shown")
    for _, frame in ipairs(created) do
      local group = frame.parent == holder and frame.enabled and frame.groups.Vigil
      if group then frame.width = group.options.layout.elementWidth end
    end
    for _, frame in ipairs(created) do
      if frame.parent == holder and not frame.hidden then
        local group = frame.enabled and frame.groups.Vigil
        local spell = frame.spell or (group and group.button.alpha ~= 0 and native.spellID)
        if spell then
          assert(HasRect(frame), label .. ": spell " .. spell .. " lost its anchor")
          visible[#visible + 1] = {spell = spell, x = X(frame, "TOPLEFT", holder)}
        end
      end
    end
    table.sort(visible, function(left, right) return left.x < right.x end)
    assert(#visible == #expected, label .. ": wrong number of visible icons")
    for index, icon in ipairs(visible) do
      assert(icon.spell == expected[index], label .. ": wrong icon order")
      assert(icon.x == -18 + (index - (#expected + 1) / 2) * 39, label .. ": row has a gap or is off-center")
    end
  end
  local function UpdatePlayerAuras()
    for _, handler in ipairs(events.UNIT_AURA) do handler("UNIT_AURA", "focus") end
  end
  CheckRow("Both reminders visible", 20271, 19834, 20154, 20287)
  auras = {{spellId = 20287, expirationTime = 120, duration = 20}}
  UpdatePlayerAuras()
  CheckRow("Seal applied", 20271, 19834, 20154)
  AdvanceTime(116)
  CheckRow("Seal in alert window", 20271, 19834, 20154, 20287)
  AdvanceTime(120)
  CheckRow("Seal expired", 20271, 19834, 20154, 20287)
  auras = {{spellId = 19834, expirationTime = 240, duration = 120}}
  UpdatePlayerAuras()
  CheckRow("Blessing applied", 20271, 20154, 20287)
  auras = {}
  UpdatePlayerAuras()
  CheckRow("Blessing removed", 20271, 19834, 20154, 20287)
  entries = {judgement, seal}
  refreshPaladin()
  auras = {{spellId = 20287, expirationTime = 140, duration = 20}}
  UpdatePlayerAuras()
  CheckRow("Single reminder applied", 20271)

  entries = {}
  refreshPaladin()
  RH.isMage, RH.isPaladin = true, false
  RH.cooldownRows, RH.CDM.Entries = previousRows, previousEntries
  C_UnitAuras.GetUnitAuras, UnitExists = previousLookup, previousExists
  GetTime, now = previousClock, previousNow
end
print("PASS: Paladin Essentials keeps its icons anchored through Show aura transitions")

local function TestPrivateSeal()
  EnableNativeAlertAPI()
  local previousRows, previousEntries = RH.cooldownRows, RH.CDM.Entries
  local previousLookup, previousExists = C_UnitAuras.GetUnitAuras, UnitExists
  local previousCombat = InCombatLockdown
  RH.isMage, RH.isPaladin = false, true
  assert(loadfile("Mage/Cooldowns.lua"))("Vigil", RH)
  events.PLAYER_LOGIN[#events.PLAYER_LOGIN]()
  local refresh = events.SPELLS_CHANGED[#events.SPELLS_CHANGED]
  local holder = RH.cooldownRows.essential
  local spellID = 20287
  local entries = {
    {spellID = 20271, row = "essential", mode = "cooldown"},
    {spellID = spellID, auraID = spellID, row = "essential", mode = "aura", unit = "player",
      auraKind = "buff", caster = "mine", whenAbsent = "show", timerAlert = true,
      timerAlertSeconds = 2, timerAlertEffect = "actionGlow"},
  }
  RH.CDM.Entries = function(which) return which == "essential" and entries or {}, "ready" end
  UnitExists = function(unit) return unit == "player" end
  local combat = false
  C_UnitAuras.GetUnitAuras = function()
    if combat then error("client restricted aura access") end
    return {}
  end
  local first = #created + 1
  refresh()
  InCombatLockdown = function() return combat end

  local function ApplyClientAura(remaining)
    local countdown
    for index = first, #created do
      local container = created[index]
      for _, group in pairs(container.groups) do
        if container.unit == "player" and group.filter == "HELPFUL|PLAYER"
          and group.options.candidateFilters.includeSpellIDs[spellID] then
          container.width = remaining and group.options.layout.elementWidth or 1
          SetNativeRemaining(group.button, remaining)
        end
      end
      for _, slot in pairs(container.slots) do
        if container.unit == "player" and slot.filter == "HELPFUL|PLAYER"
          and slot.options.candidateFilters.includeSpellIDs[spellID] then
          SetNativeRemaining(slot.button, remaining)
          countdown = slot.button.durationCooldown or countdown
        end
      end
    end
    for _, handler in ipairs(events.UNIT_AURA) do handler("UNIT_AURA", "player") end
    return countdown
  end
  local function CheckRow(label, shouldShow)
    local judgement, seal
    for index = first, #created do
      local frame = created[index]
      if frame.spell == 20271 then judgement = frame end
      if frame.texture and frame.texture.icon == spellID then seal = frame end
    end
    assert(judgement and not judgement.hidden, label .. ": Judgement should stay visible")
    assert(seal, label .. ": expected Seal artwork")
    local visible = not seal.hidden
    local parent = seal.parent
    if parent and parent.clipsChildren then
      local left, right = parent.points.TOPLEFT, parent.points.BOTTOMRIGHT
      visible = visible and X(right[2], right[3], holder) + right[4]
        > X(left[2], left[3], holder) + left[4]
    end
    assert(visible == shouldShow, label .. ": wrong Seal visibility")
    local judgementLeft = X(judgement, "TOPLEFT", holder)
    assert(math.abs(judgementLeft - (shouldShow and -37.5 or -18)) < 0.01, label .. ": wrong row centering")
    if shouldShow then assert(HasActionGlow(seal), label .. ": the reminder should glow") end
  end
  combat = true
  ApplyClientAura(nil)
  CheckRow("Private Seal absent on combat entry", true)
  ApplyClientAura(25)
  CheckRow("Private Seal applied", false)
  combat = false
  CheckRow("Active Seal after combat", false)
  combat = true
  ApplyClientAura(25)
  CheckRow("Active Seal on combat entry", false)
  ApplyClientAura(2.5)
  CheckRow("Private Seal above threshold", false)
  local countdown = ApplyClientAura(2)
  CheckRow("Private Seal at threshold", true)
  assert(countdown and countdown.cooldownDuration == 2, "the threshold should use the native countdown")
  ApplyClientAura(29)
  CheckRow("Private Seal refreshed", false)
  ApplyClientAura(2)
  CheckRow("Private Seal nearing expiry again", true)
  ApplyClientAura(0)
  CheckRow("Private Seal timer expired before aura removal", true)
  assert(not countdown.cooldownDuration, "expiration should clear the countdown")
  ApplyClientAura(nil)
  CheckRow("Private Seal removed", true)
  entries = {}
  InCombatLockdown = previousCombat
  refresh()
  RH.isMage, RH.isPaladin = true, false
  RH.cooldownRows, RH.CDM.Entries = previousRows, previousEntries
  C_UnitAuras.GetUnitAuras, UnitExists = previousLookup, previousExists
  Enum, C_StringUtil, C_CurveUtil, C_DurationUtil, CreateColor = nil, nil, nil, nil, nil
end
TestPrivateSeal()
print("PASS: private Seal presence and Timer Alert control the centered Essentials row")

-- Replay game events and measure the visible Druid row against the HUD center.
events = {PLAYER_TARGET_CHANGED = events.PLAYER_TARGET_CHANGED}
RH.CDM.SetEssentialFlow = setEssentialFlow
RH.isMage, RH.isDruid = false, true
RH.UpdateResources = nil
RH.hud = Frame("HUD")
local safe = RH.Safe
RH.Safe = function(fn, ...) return fn(...) end
RH.Knows = function() return true end
RH.Style.Text = function() end
RH.NewText = function() return {SetPoint = function() end, SetText = function() end} end
RH.NewIcon = function(parent, size, template)
  local icon = CreateFrame("DruidSpellIcon", nil, parent, template)
  icon:SetSize(size, size)
  icon.texture = Frame("Texture")
  return icon
end
RH.LayoutHUD = function()
  RH.cooldownRows.essential:SetPoint("TOP", RH.hud, "TOP")
end
local modelConfig = RH.CDM.CurrentConfig
local druidEntries = {{spellID = 770, mode = "cooldown"}}
local druidUtilityEntries = {}
RH.CDM.Entries = function(which)
  if which == "utility" then return druidUtilityEntries, "ready" end
  return druidEntries, "ready"
end
RH.CDM.CurrentConfig = function() return {nativeOverrides = {}} end
cfg.essential = true

local formID = 0
GetShapeshiftFormID = function() return formID end
Enum = {PowerType = {Energy = 3, Rage = 1}}

assert(loadfile("Druid/Forms.lua"))("Vigil", RH)
assert(loadfile("Druid/Cooldowns.lua"))("Vigil", RH)

local function Fire(event, ...)
  for _, handler in ipairs(events[event]) do handler(nil, ...) end
end

local function AnchorOffset(point, width)
  if point:find("LEFT", 1, true) then return 0 end
  if point:find("RIGHT", 1, true) then return width end
  return width / 2
end

local function DruidX(frame, point)
  if frame == RH.hud then return 0 end
  local anchor = assert(frame.anchor, "visible frame must have an anchor")
  return DruidX(anchor[2], anchor[3]) + anchor[4]
    + AnchorOffset(point, frame.width) - AnchorOffset(anchor[1], frame.width)
end

local firstDruidFrame = #created + 1
local function AssertDruidCentered(label, expectedCount)
  local left, right = math.huge, -math.huge
  local count = 0
  for index = firstDruidFrame, #created do
    local frame = created[index]
    local group = frame.groups.Vigil
    local visibleAura = frame.enabled and group and group.button.alpha ~= 0 and not group.button.hidden
    if (frame.kind == "DruidSpellIcon" or visibleAura) and not frame.hidden and frame.parent.alpha == 1 then
      local x = DruidX(frame, "TOPLEFT")
      local iconWidth = visibleAura and group.button.width or frame.width
      left = math.min(left, x)
      right = math.max(right, x + iconWidth)
      count = count + 1
    end
  end
  assert(count == expectedCount, ("%s must show %d Essential icon(s), got %d"):format(label, expectedCount, count))
  local midpoint = (left + right) / 2
  assert(midpoint == 0, ("%s must center the Essential row, got midpoint %g"):format(label, midpoint))
end

Fire("PLAYER_LOGIN")
Fire("PLAYER_ENTERING_WORLD")
AssertDruidCentered("Fresh caster", 1)
local faerieFire
for index = firstDruidFrame, #created do
  local frame = created[index]
  if frame.kind == "DruidSpellIcon" and frame.texture.icon == 770 and frame.parent.alpha == 1 then
    faerieFire = frame
    break
  end
end
assert(faerieFire, "Faerie Fire must have a visible cooldown icon in caster form")
C_Spell = {GetSpellCooldown = function() return {isActive = true, startTime = 10, duration = 120} end}
Fire("SPELL_UPDATE_COOLDOWN")
assert(faerieFire.cooldown.cooldownDuration == 120, "Faerie Fire must show the spell cooldown")
druidEntries[1] = {spellID = 770, mode = "aura", auraID = 122, unit = "target", hideAbsent = false}
Fire("SPELLS_CHANGED")
assert(faerieFire.cooldown.cooldownDuration == nil, "switching to a fixed native aura must clear the old spell timer")
local oldNativeAura = faerieFire.nativeAuraSlot
druidEntries[1].auraID, druidEntries[1].unit = 118, "focus"
Fire("SPELLS_CHANGED")
assert(not oldNativeAura.enabled and faerieFire.nativeAuraSlot.unit == "focus"
  and faerieFire.nativeAuraSlot.slots.Vigil.options.candidateFilters.includeSpellIDs[118],
  "switching aura spell and unit must stop tracking the previous native aura")

local nativePolicy = CustomAuraContainerAuraProcessingPolicy
CustomAuraContainerAuraProcessingPolicy = nil
C_UnitAuras.GetAuraDataBySpellName = function(unit, name)
  if unit == "focus" and name == "Polymorph" then return {name = name, duration = 30, expirationTime = 35} end
end
Fire("SPELLS_CHANGED")
assert(faerieFire.cooldown.cooldownDuration == 30, "the Lua aura fallback must show the watched aura's timer")
druidEntries[1] = {spellID = 770, mode = "cooldown"}
C_Spell.GetSpellCooldown = function() return private end
Fire("SPELLS_CHANGED")
assert(faerieFire.cooldown.cooldownDuration == nil, "switching from a Lua aura must clear its timer before showing the spell")
CustomAuraContainerAuraProcessingPolicy = nativePolicy
C_UnitAuras.GetAuraDataBySpellName = nil
C_Spell = nil
formID = 1
Fire("UPDATE_SHAPESHIFT_FORM")
AssertDruidCentered("Switch to Cat Form", 1)
Fire("SPELLS_CHANGED")
AssertDruidCentered("Refresh Cat Form spells", 1)
formID = 0
Fire("UPDATE_SHAPESHIFT_FORM")
AssertDruidCentered("Return to caster", 1)

-- Simulate the native aura container expanding or collapsing its displayed slot.
local function SetDruidAuraPresent(present)
  for index = firstDruidFrame, #created do
    local frame = created[index]
    local group = frame.groups.Vigil
    if frame.enabled and group then
      group.button:SetShown(present)
      frame:SetWidth(present and group.options.layout.elementWidth or 1)
    end
  end
end

druidEntries[2] = {spellID = 22812, row = "essential", mode = "aura", unit = "player", auraKind = "buff"}
Fire("SPELLS_CHANGED")
SetDruidAuraPresent(true)
AssertDruidCentered("Active aura in caster", 2)
InCombatLockdown = function() return true end
formID = 5
Fire("UPDATE_SHAPESHIFT_FORM")
AssertDruidCentered("Active aura after switching to Bear Form in combat", 2)
SetDruidAuraPresent(false)
AssertDruidCentered("Hidden aura in Bear Form", 1)
InCombatLockdown = function() return false end
Fire("PLAYER_REGEN_ENABLED")
AssertDruidCentered("Refresh Bear Form after combat", 1)

print("PASS: Druid Essential row centering across form changes and spell refreshes")

do
  druidUtilityEntries[1] = {spellID = 1238122, mode = "cooldown"}
  C_Spell = {GetSpellCooldown = function(id)
    if id == 16979 then return {isActive = true, startTime = 10, duration = 15} end
    return private
  end}
  Fire("SPELLS_CHANGED")
  local charge
  for index = firstDruidFrame, #created do
    local frame = created[index]
    if frame.kind == "DruidSpellIcon" and frame.texture.icon == 16979 then charge = frame end
  end
  assert(charge and charge.cooldown.cooldownDuration == 15, "Bear Form must show its Feral Charge cooldown")
  InCombatLockdown = function() return true end
  formID = 1
  Fire("UPDATE_SHAPESHIFT_FORM")
  assert(charge.texture.icon == 414924 and charge.cooldown.cooldownDuration == nil,
    "the Cat Feral Charge icon must not display the Bear timer while the Cat timer is unreadable")
  InCombatLockdown = function() return false end
  Fire("PLAYER_REGEN_ENABLED")
  C_Spell.GetSpellCooldown = function(id)
    if id == 414924 then return {isActive = true, startTime = 10, duration = 30} end
    return private
  end
  Fire("SPELL_UPDATE_COOLDOWN")
  assert(charge.cooldown.cooldownDuration == 30, "the Cat Feral Charge icon must show its own readable timer")
  formID = 5
  Fire("UPDATE_SHAPESHIFT_FORM")
  assert(charge.texture.icon == 16979 and charge.cooldown.cooldownDuration == nil,
    "switching back outside combat must clear the Cat timer from the Bear icon")
  C_Spell = nil
  print("PASS: Druid Feral Charge uses the current form's timer inside and outside combat")
end

-- Feed the Druid HUD the saved Rake settings and keep expiration opaque to Lua.
RH.CDM.Entries, RH.CDM.CurrentConfig = modelEntries, modelConfig
RH.Safe = safe
local rake = {uid = 1, position = 100, spellID = 1822, auraID = 1822, mode = "aura",
  row = "essential", unit = "target", auraKind = "debuff", caster = "mine", hideAbsent = false,
  timerAlert = true, timerAlertSeconds = 2, timerAlertEffect = "actionGlow"}
RH.store = {cooldownPresets = {{name = "Druid", entries = {rake}, suppressNative = true}}}
RH.characterDB = {cooldownPresetID = 1}
GetTime = function() return now end
local auraEnd = 210
Enum.LuaCurveType = {Step = 1}
C_CurveUtil = {
  CreateCurve = function()
    local points = {}
    return {
      SetType = function(_, curveType) assert(curveType == Enum.LuaCurveType.Step) end,
      AddPoint = function(_, x, y) points[#points + 1] = {x, y} end,
      Evaluate = function(_, x)
        local y = points[1][2]
        for _, point in ipairs(points) do
          if x < point[1] then break end
          y = point[2]
        end
        return y
      end,
    }
  end,
  EvaluateColorValueFromBoolean = function(active, alpha, inactiveAlpha)
    if secretValues[active] then return alpha end
    return inactiveAlpha
  end,
}
C_UnitAuras.GetAuraDuration = function(unit, instanceID)
  if unit ~= "target" or instanceID ~= 72 then return end
  local expiration = auraEnd
  return {
    GetRemainingDuration = function() return Secret(math.max(0, expiration - now)) end,
    EvaluateRemainingDuration = function(_, curve)
      return Secret(curve:Evaluate(math.max(0, expiration - now)))
    end,
    IsActive = function() return Secret(now < expiration) end,
  }
end
formID = 1
Fire("UPDATE_SHAPESHIFT_FORM")
Fire("SPELLS_CHANGED")
local rakeSlot
for _, frame in ipairs(created) do
  if frame.kind == "DruidSpellIcon" and frame.spell == 1822 then rakeSlot = frame end
end
assert(rakeSlot, "the Druid preset must allocate a Rake slot in Cat Form")
local function AssertDimRake()
  assert(not rakeSlot.hidden and rakeSlot.alpha == 1 and rakeSlot.parent.alpha == 1
    and rakeSlot.texture.icon == 1822 and rakeSlot.texture.alpha == 0.4,
    "Cat Form must show the dim Rake icon while the target debuff is absent")
end
local function AssertRakeAlert(showEffect)
  local native = rakeSlot.nativeAuraSlot
  local active = native.slots.Vigil.button
  assert(native.slots.Vigil.filter == "HARMFUL|PLAYER"
    and native.slots.Vigil.options.candidateFilters.includeSpellIDs[1822])
  ShowAura(active, false)
  targetAuras = {}
  AssertDimRake()
  InCombatLockdown = function() return true end
  restrictAlertChanges = true
  targetAuras = {{spellId = 1822, auraInstanceID = 72, expirationTime = private}}
  ShowAura(active, true)
  active.forbidAddonAccess = true
  assert(active.durationCooldown == active.cooldown, "Rake must display its native countdown")
  AdvanceTime(auraEnd - 3)
  assert(not showEffect(active), "the Rake alert must stay clear above two seconds")
  AdvanceTime(auraEnd - 2, 0.016)
  assert(showEffect(active), "the Rake alert must appear at two seconds with private timing")
  auraEnd = auraEnd + 5
  AdvanceTime(auraEnd - 6)
  assert(not showEffect(active), "refreshing Rake must clear the alert above two seconds")
  AdvanceTime(auraEnd - 1, 0.016)
  assert(showEffect(active), "the refreshed Rake must alert inside the threshold")
  AdvanceTime(auraEnd, 0.016)
  assert(not showEffect(active), "the Rake alert must clear at zero remaining even before the native button hides")
  auraEnd = auraEnd + 1
  AdvanceTime(auraEnd - 1)
  assert(showEffect(active), "a new Rake must alert before the target changes")
  targetAuras = {}
  Fire("PLAYER_TARGET_CHANGED")
  assert(not showEffect(active), "changing to a target without Rake must clear the previous alert")
  ShowAura(active, false)
  AssertDimRake()
  restrictAlertChanges = false
  InCombatLockdown = function() return false end
end
AssertRakeAlert(ShowsAlertGlow)
rake.timerAlertEffect = "border"
Fire("SPELLS_CHANGED")
AssertRakeAlert(ShowsAlertBorder)
formID = 0
Fire("UPDATE_SHAPESHIFT_FORM")
assert(rakeSlot.parent.alpha == 0, "the Rake slot must disappear outside Cat Form")
print("PASS: Druid Rake dim slot, native countdown, and both combat Timer Alerts with private timing")

do
  local priorEnum, priorCurves = Enum, C_CurveUtil
  EnableNativeAlertAPI()
  Enum.PowerType = priorEnum.PowerType
  rake.timerAlertSeconds = 2.5
  formID = 1
  Fire("UPDATE_SHAPESHIFT_FORM")
  local slot = rakeSlot.nativeAuraSlot
  local button = slot.slots.Vigil.button
  button.forbidAddonAccess = true
  InCombatLockdown = function() return true end
  SetNativeRemaining(button, 2)
  assert(NativeAlertVisible(button, "border"), "Cat Form must show the native Rake alert")
  formID = 0
  Fire("UPDATE_SHAPESHIFT_FORM")
  assert(not NativeAlertVisible(button, "border"), "leaving Cat Form in combat must hide the lit alert")
  formID = 1
  Fire("UPDATE_SHAPESHIFT_FORM")
  assert(NativeAlertVisible(button, "border"), "returning to Cat Form must show the active alert")
  SetNativeRemaining(button, nil)
  Fire("PLAYER_TARGET_CHANGED")
  assert(slot.updates and not NativeAlertVisible(button, "border"),
    "a target without Rake must clear the native alert")
  InCombatLockdown = function() return false end
  Enum, C_CurveUtil = priorEnum, priorCurves
  C_StringUtil, C_DurationUtil, CreateColor = nil, nil, nil
  print("PASS: native Rake Timer Alert follows combat form visibility and target changes")
end

do
  events = {}
  RH.isDruid, RH.isRogue = false, true
  RH.hud = Frame("HUD")
  RH.LayoutHUD = function() end
  RH.Style.BorderColor = function(frame, color) frame.borderColor = color end
  RH.NewText = function()
    return {SetPoint = function() end, SetText = function() end}
  end
  RH.KnownRank = function(ranks) return ranks[1] end
  RH.db.hints = {enabled = true}
  RH.db.style.borderColor = {0, 0, 0, 1}
  local reflows = 0
  RH.ReflowHUDStack = function() reflows = reflows + 1 end
  local riposte = {uid = 1, position = 100, spellID = 14251, mode = "cooldown", row = "essential"}
  RH.store = {cooldownPresets = {{name = "Rogue", entries = {riposte}, suppressNative = true}}}
  local usable = false
  local spellCooldown = {isEnabled = false, duration = 0, startTime = 0}
  C_Spell = {
    GetSpellCooldown = function() return spellCooldown end,
    IsSpellUsable = function() return usable end,
  }
  assert(loadfile("Rogue/Data.lua"))("Vigil", RH)
  assert(loadfile("Rogue/Cooldowns.lua"))("Vigil", RH)
  Fire("PLAYER_LOGIN")
  Fire("SPELLS_CHANGED")

  local icon = assert(RH.cooldownIcons.riposte)
  assert(icon.hidden, "Riposte is hidden without an opportunity")
  local initialReflows = reflows
  usable = true
  Fire("SPELL_UPDATE_USABLE")
  assert(not icon.hidden and icon.borderColor[1] == 1 and reflows > initialReflows,
    "a Riposte opportunity must show its warning and reflow the row")
  usable = false
  Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 14251)
  assert(not icon.hidden and icon.borderColor[1] == 0,
    "Riposte must stay visible without its warning while the cast is pending")
  spellCooldown = {isEnabled = false, duration = 6, startTime = now}
  Fire("SPELL_UPDATE_COOLDOWN")
  assert(not icon.hidden and icon.cooldown.cooldownDuration == 6,
    "Riposte must show the real cooldown after a pending cast")

  riposte.mode, riposte.unit, riposte.hideAbsent = "aura", "target", false
  Fire("SPELLS_CHANGED")
  assert(icon.cooldown.cooldownDuration == nil, "rebinding Riposte to a native aura must remove the old spell timer")
  assert(not icon.hidden and icon.texture.alpha == 0.4,
    "the configured dim aura must stay visible after Riposte stops reporting cooldown visibility")
  print("PASS: Rogue Riposte opportunity, pending cast, cooldown, and native aura replacement")
end

-- Start with saved Aura entries before Core dispatches the first login.
do
  local spells = {1822, 1079, 5221, 770}
  UnitClass = function() return "Druid", "DRUID" end
  InCombatLockdown = function() return false end
  IsPlayerSpell = function(id)
    for _, spell in ipairs(spells) do if id == spell then return true end end
    return false
  end
  C_Spell = {GetSpellTexture = function(id) return id end}
  Enum.CooldownViewerCategory = {Essential = 1, Utility = 2}
  C_CooldownViewer = {
    GetCooldownViewerCategorySet = function(category) return category == 1 and spells or {} end,
    GetCooldownViewerCooldownInfo = function(id) return {spellID = id} end,
  }

  local function Reload(cooldownSettings)
    local first = #created + 1
    local addon = {hud = Frame("HUD")}
    local overrides = {}
    for _, id in ipairs({1822, 1079}) do
      overrides[id] = {mode = "aura", auraID = id, unit = "target", auraKind = "debuff",
        caster = "mine", hideAbsent = false}
    end
    VigilDB = {classes = {DRUID = {
      profiles = {Default = {style = {borderColor = {0.3, 0.5, 0.7, 1}}, cooldown = cooldownSettings}},
      cooldownPresets = {{name = "Cat", nativeOverrides = overrides}},
    }}}
    VigilCharacterDB = {cooldownPresetID = 1}
    for _, path in ipairs({"Core.lua", "HUDProfiles.lua", "Style.lua", "CooldownModel.lua", "CooldownAura.lua",
      "CooldownIcons.lua", "Druid/Forms.lua", "Druid/Cooldowns.lua"}) do
      assert(loadfile(path))("Vigil", addon)
    end
    addon.NewIcon = function(parent, size, template)
      local icon = CreateFrame("DruidReloadIcon", nil, parent, template)
      icon:SetSize(size, size)
      addon.Style.CreateIcon(icon)
      return icon
    end
    addon.NewText = function() return Frame("FontString") end
    addon.LayoutHUD = function() addon.cooldownRows.essential:SetPoint("TOP", addon.hud, "TOP") end

    local gameForm = 1
    GetShapeshiftFormID = function() return gameForm end
    local function Dispatch(event, ...)
      addon.events.scripts.OnEvent(addon.events, event, ...)
    end
    local function SwitchForm(id)
      gameForm = id
      Dispatch("UPDATE_SHAPESHIFT_FORM")
    end
    local function Visible(frame)
      return not frame or (not frame.hidden and frame.alpha ~= 0 and Visible(frame.parent))
    end
    local function VisibleIcons()
      local result = {}
      for index = first, #created do
        local frame = created[index]
        if frame.kind == "DruidReloadIcon" and frame.texture and frame.texture.icon and frame.anchor and Visible(frame) then
          result[frame.texture.icon] = frame
        end
      end
      return result
    end
    Dispatch("PLAYER_LOGIN")
    Dispatch("PLAYER_ENTERING_WORLD")
    return addon, VisibleIcons, SwitchForm, Dispatch
  end

  local addon, VisibleIcons, SwitchForm = Reload({})
  local function AssertCatRow(icons, moduleError)
    local count = 0
    for _ in pairs(icons) do count = count + 1 end
    assert(count == 4, ("Cat Form must show four Essential icons, got %d (%s)"):format(
      count, moduleError or "no module error"))
    for _, id in ipairs(spells) do assert(icons[id], "missing Essential icon for " .. id) end
    for _, id in ipairs({1822, 1079}) do
      local slot = icons[id].nativeAuraSlot
      assert(slot and slot.enabled and slot.slots.Vigil.options.candidateFilters.includeSpellIDs[id],
        "the saved Aura entry must bind its native slot for " .. id)
    end
  end
  AssertCatRow(VisibleIcons(), addon.lastError)
  local function RakeBorder(icons)
    return table.concat(icons[1822].rhPanel.edges.top.tint, ",")
  end
  assert(RakeBorder(VisibleIcons()) == "0,0,0,1", "login must supply the default black aura border")
  SwitchForm(0)
  local casterIcons = VisibleIcons()
  assert(casterIcons[770] and not casterIcons[1822] and not casterIcons[1079],
    "caster form must keep its own Essentials and hide cat-only auras")
  SwitchForm(1)
  AssertCatRow(VisibleIcons(), addon.lastError)
  assert(not addon.lastError, addon.lastError)
  print("PASS: saved Rake and Rip aura slots survive login and form changes")

  local customAddon, CustomIcons, _, Dispatch = Reload({auraBorderColors = {target = {0.2, 0.4, 0.6, 0.8}}})
  AssertCatRow(CustomIcons(), customAddon.lastError)
  assert(RakeBorder(CustomIcons()) == "0.2,0.4,0.6,0.8",
    "the saved custom target aura border must survive profile fill")
  print("PASS: Druid login preserves the custom aura border color")

  customAddon.db.cooldown.auraBorderColors = nil
  Dispatch("SPELLS_CHANGED")
  assert(not customAddon.lastError, customAddon.lastError)
  AssertCatRow(CustomIcons(), customAddon.lastError)
  assert(RakeBorder(CustomIcons()) == "0.3,0.5,0.7,1",
    "a missing aura palette must fall back to the HUD icon border")
  print("PASS: fixed aura slots render with the normal border when the aura palette is missing")
end

-- Keep a combat-native alert in its stance row when the player changes stance.
do
  EnableNativeAlertAPI()
  local first = #created + 1
  local stance, combat = 17, false
  UnitClass = function() return "Warrior", "WARRIOR" end
  GetShapeshiftFormID = function() return stance end
  InCombatLockdown = function() return combat end
  IsPlayerSpell = function(id) return id == 772 end
  C_Spell = {GetSpellTexture = function(id) return id end}
  C_CooldownViewer = nil
  VigilDB = {classes = {WARRIOR = {cooldownPresets = {{name = "Stance alerts", entries = {
    {uid = 1, spellID = 772, auraID = 999, mode = "aura", row = "essential", position = 100,
      unit = "target", auraKind = "debuff", timerAlert = true, timerAlertSeconds = 2, timerAlertEffect = "border"},
  }}}}}}
  VigilCharacterDB = {cooldownPresetID = 1}
  local addon = {hud = Frame("HUD"), ReflowHUDStack = function() end}
  for _, path in ipairs({"Core.lua", "HUDProfiles.lua", "Style.lua", "CooldownModel.lua", "CooldownAura.lua",
    "CooldownIcons.lua", "Warrior/Stances.lua", "Warrior/Cooldowns.lua"}) do
    assert(loadfile(path))("Vigil", addon)
  end
  local function Dispatch(event)
    addon.events.scripts.OnEvent(addon.events, event)
    assert(not addon.lastError, addon.lastError)
  end

  Dispatch("PLAYER_LOGIN")
  local alerts = {}
  for index = first, #created do
    local frame = created[index]
    local group = frame.groups.Vigil
    if group and group.button.durationBinding and group.options.candidateFilters.includeSpellIDs[999] then
      alerts[#alerts + 1] = group.button
      SetNativeRemaining(group.button, 1)
    end
  end
  assert(#alerts == 2, "Rend should bind its separately configured aura in Battle and Defensive")
  assert(NativeAlertVisible(alerts[1], "border") and not NativeAlertVisible(alerts[2], "border"),
    "only Battle should display its native alert at login")
  local built = #created
  combat, stance, restrictAlertChanges = true, 18, true
  Dispatch("UPDATE_SHAPESHIFT_FORM")
  assert(not NativeAlertVisible(alerts[1], "border") and NativeAlertVisible(alerts[2], "border"),
    "the existing Defensive alert should take over during combat")
  stance = 19
  Dispatch("UPDATE_SHAPESHIFT_FORM")
  assert(not NativeAlertVisible(alerts[1], "border") and not NativeAlertVisible(alerts[2], "border"),
    "Berserker should hide both Rend alerts")
  assert(#created == built and addon.CDM.ActivePresetID() == 1,
    "stance switches must not rebuild native alert frames or change the preset")
  restrictAlertChanges = false
  print("PASS: Warrior native Timer Alert follows the active stance during combat")
end
