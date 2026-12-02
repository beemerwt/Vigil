local _, RH = ...
if not RH.supported then return end

local frames = setmetatable({}, {__mode = "k"})
local elapsedTime = 0
local ticker = CreateFrame("Frame")

local function Clear(cooldown)
  if cooldown.Clear then cooldown:Clear() else cooldown:SetCooldown(0, 0) end
end

local function Aura(entry)
  if RH.preview then return {preview = true} end
  local unit = entry.unit or "target"
  local info = RH.SpellInfo(entry.auraID or entry.spellID)
  local name = info and RH.Plain(info.name)
  if type(name) ~= "string" then return nil end
  local filter = entry.auraKind == "buff" and "HELPFUL" or "HARMFUL"
  if entry.caster ~= "any" then filter = filter .. "|PLAYER" end
  local aura = C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName and
    RH.Safe(C_UnitAuras.GetAuraDataBySpellName, unit, name, filter)
  if type(aura) ~= "table" or RH.IsSecret(aura) then
    aura = nil
    if AuraUtil and AuraUtil.FindAuraByName then
      local foundName, _, _, _, duration, expiration = RH.Safe(AuraUtil.FindAuraByName, name, unit, filter)
      if RH.Plain(foundName) == name then
        aura = {name = name, duration = duration, expirationTime = expiration}
      end
    end
  end
  if not aura and C_UnitAuras and C_UnitAuras.GetUnitAuraBySpellID then
    local id = entry.auraID or entry.spellID
    local ranks = RH.auraRankIDs and RH.auraRankIDs[id] or {id}
    for _, rankID in ipairs(ranks) do
      local candidate = RH.Safe(C_UnitAuras.GetUnitAuraBySpellID, unit, rankID)
      if type(candidate) == "table" and not RH.IsSecret(candidate) then
        local candidateName = RH.Plain(candidate.name)
        local correctKind = entry.auraKind == "buff" and RH.Plain(candidate.isHelpful) == true
          or entry.auraKind ~= "buff" and RH.Plain(candidate.isHarmful) == true
        local correctCaster = entry.caster == "any" or RH.Plain(candidate.sourceUnit) == "player"
        if (candidateName == nil or candidateName == name) and correctKind and correctCaster then
          aura = candidate
          break
        end
      end
    end
  end
  if not aura then return nil end
  local auraName = RH.Plain(aura.name)
  if auraName ~= nil and auraName ~= name then return nil end
  local expires = RH.Plain(aura.expirationTime)
  if type(expires) == "number" and expires > 0 and expires <= GetTime() then return nil end
  return aura
end

function RH.CDM.TrackAura(frame, entry, relayout)
  frame.cdmEntry = entry
  frame.cdmRelayout = relayout
  frames[frame] = true
  RH.CDM.UpdateAura(frame)
end

function RH.CDM.UntrackAura(frame)
  frames[frame] = nil
  frame.cdmEntry = nil
  frame.cdmRelayout = nil
  frame.cdmAuraActive = nil
  frame.hiddenByAura = nil
end

function RH.CDM.UpdateAura(frame)
  local entry = frame.cdmEntry
  if not entry or not frame.spell then return end
  local aura = Aura(entry)
  local active = aura ~= nil
  local hidden = not active and entry.hideAbsent ~= false
  local changed = frame.hiddenByAura ~= hidden
  frame.cdmAuraActive = active
  frame.hiddenByAura = hidden
  local cfg = RH.db and RH.db.cooldown
  if cfg then
    if frame.cooldown.SetDrawSwipe then frame.cooldown:SetDrawSwipe(cfg.showSwipe) end
    if frame.cooldown.SetHideCountdownNumbers then frame.cooldown:SetHideCountdownNumbers(not cfg.showNumbers) end
  end
  if active then
    local applied = false
    if aura.preview then
      frame.cooldown:SetCooldown(GetTime() - 2, 8)
      applied = true
    else
      local auraID = RH.Plain(aura.auraInstanceID)
      if type(auraID) == "number" and C_UnitAuras.GetAuraDuration
        and frame.cooldown.SetCooldownFromDurationObject then
        local duration = RH.Safe(C_UnitAuras.GetAuraDuration, entry.unit or "target", auraID)
        if duration then applied = pcall(frame.cooldown.SetCooldownFromDurationObject, frame.cooldown, duration, true) end
      end
      if not applied then
        local duration, expiration = RH.Plain(aura.duration), RH.Plain(aura.expirationTime)
        if type(duration) == "number" and duration > 0 and type(expiration) == "number" then
          frame.cooldown:SetCooldown(expiration - duration, duration)
          applied = true
        end
      end
    end
    if not applied then Clear(frame.cooldown) end
  else
    Clear(frame.cooldown)
  end
  frame.texture:SetVertexColor(1, 1, 1)
  frame.texture:SetDesaturated(false)
  frame:SetAlpha(active and 1 or 0.4)
  if changed and frame.cdmRelayout then frame.cdmRelayout() end
end

local function UpdateUnit(unit)
  for frame in pairs(frames) do
    if frame.cdmEntry and (not unit or (frame.cdmEntry.unit or "target") == unit) then RH.CDM.UpdateAura(frame) end
  end
end

ticker:SetScript("OnUpdate", function(_, elapsed)
  elapsedTime = elapsedTime + elapsed
  if elapsedTime < 0.2 then return end
  elapsedTime = 0
  UpdateUnit()
end)
RH.On("PLAYER_TARGET_CHANGED", function() UpdateUnit("target") end)
RH.On("PLAYER_FOCUS_CHANGED", function() UpdateUnit("focus") end)
RH.On("UNIT_PET", function() UpdateUnit("pet") end)
RH.On("UNIT_AURA", function(_, unit) UpdateUnit(unit) end)

-- AuraContainer makes the presence and duration decisions inside Blizzard's
-- restricted code. Lua cannot reliably read either value on secret-aura clients.
local retired
local nativeContainers = setmetatable({}, {__mode = "k"})

local function Retire(container)
  if not container then return end
  container:SetEnabled(false)
  nativeContainers[container] = nil
  container:Hide()
  container:ClearAllPoints()
  if not retired then retired = CreateFrame("Frame") retired:Hide() end
  container:SetParent(retired)
end

local function NativeFilter(entry)
  local filter = entry.auraKind == "buff" and "HELPFUL" or "HARMFUL"
  if entry.caster ~= "any" then filter = filter .. "|PLAYER" end
  return filter
end

local function NativeIDs(entry)
  local id = entry.auraID or entry.spellID
  local ranks = RH.auraRankIDs and RH.auraRankIDs[id] or {id}
  local ids = {}
  for _, rank in ipairs(ranks) do ids[rank] = true end
  local info = RH.SpellInfo(id)
  local name = info and RH.Plain(info.name)
  if type(name) == "string" then
    for _, family in pairs(RH.spells or {}) do
      if type(family) == "table" then
        for _, rank in ipairs(family) do
          local rankInfo = RH.SpellInfo(rank)
          if rankInfo and RH.Plain(rankInfo.name) == name then ids[rank] = true end
        end
      end
    end
    for rank in pairs(RH.druidAuraRankIDs or {}) do
      local rankInfo = RH.SpellInfo(rank)
      if rankInfo and RH.Plain(rankInfo.name) == name then ids[rank] = true end
    end
  end
  return ids
end

local function NativeButton(button, size, entry)
  button:SetSize(size, size)
  button:EnableMouse(false)
  button.rhAuraBorderColor = RH.db.cooldown.auraBorderColors
    and RH.db.cooldown.auraBorderColors[entry.unit or "target"]
  RH.Style.CreateIcon(button)
  button:SetIcon(button.texture)
  button.cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
  button.cooldown:EnableMouse(false)
  if button.cooldown.SetDrawEdge then button.cooldown:SetDrawEdge(false) end
  RH.Style.ApplyIcon(button)
  local cfg = RH.db.cooldown
  if button.cooldown.SetDrawSwipe then button.cooldown:SetDrawSwipe(cfg.showSwipe) end
  if button.cooldown.SetHideCountdownNumbers then
    button.cooldown:SetHideCountdownNumbers(not cfg.showNumbers)
  end
  button:SetDurationCooldown(button.cooldown)
end

local layoutTemplate = "DisableUntrustedLayoutScriptsTemplate"

local function NativeLayoutAvailable()
  return CustomAuraContainerAuraProcessingPolicy ~= nil
    and C_UnitAuras ~= nil and AnchorUtil ~= nil
    and AnchorUtil.FlowLayoutAxis ~= nil and AnchorUtil.FlowDirection ~= nil
end

function RH.CDM.NativeAvailable()
  return not RH.preview and NativeLayoutAvailable()
end

function RH.CDM.EssentialIconTemplate(which)
  -- A fixed icon created in preview can be reused in the native layout.
  if which == "essential" and NativeLayoutAvailable() then return layoutTemplate end
end

local function NativeStyleSignature()
  local style, cfg = RH.db.style, RH.db.cooldown
  local parts = {
    tostring(style.iconShape), tostring(style.iconZoom), tostring(style.iconOverlay),
    tostring(style.ownIconBorder), tostring(style.iconBorderSize), tostring(style.borderSize),
    table.concat(style.iconBorderColor or {}, ","), table.concat(style.borderColor or {}, ","),
    table.concat(style.backdropColor or {}, ","),
    tostring(style.swipeAlpha), tostring(cfg.showSwipe), tostring(cfg.showNumbers)}
  for _, unit in ipairs({"target", "focus", "player", "pet"}) do
    parts[#parts + 1] = table.concat(cfg.auraBorderColors and cfg.auraBorderColors[unit] or {}, ",")
  end
  return table.concat(parts, ":")
end

-- Each configured aura is one group member. Blizzard lays out only present
-- members and changes the container's size without a Lua visibility check.
function RH.CDM.SetNativeAuraGroups(row, entries, size, gap, width, growth)
  local signatures, units, groups = {}, {}, {}
  for _, entry in ipairs(entries) do
    local unit = entry.unit or "target"
    if not groups[unit] then groups[unit] = {} units[#units + 1] = unit end
    groups[unit][#groups[unit] + 1] = entry
    signatures[#signatures + 1] = table.concat({unit, entry.auraID or entry.spellID,
      entry.auraKind or "debuff", entry.caster or "mine"}, ":")
  end
  local signature = table.concat(signatures, "|") .. "/" .. size .. "/" .. gap
    .. "/" .. width .. "/" .. growth .. "/" .. NativeStyleSignature()
  if row.nativeSignature == signature then return end
  for _, container in ipairs(row.nativeContainers or {}) do Retire(container) end
  row.nativeContainers, row.nativeSignature = {}, signature
  if #entries == 0 or not RH.CDM.NativeAvailable() then return end
  local offset = gap
  for _, unit in ipairs(units) do
    local container = CreateFrame("AuraContainer", nil, row.nativeParent or RH.hud,
      "CustomAuraContainerTemplate, DisableUntrustedLayoutScriptsTemplate")
    container:SetEnabled(false)
    container:SetAuraProcessingPolicy(CustomAuraContainerAuraProcessingPolicy.None)
    container:SetSize(width, size)
    container:ClearAllPoints()
    if growth == "up" then
      container:SetPoint("BOTTOMLEFT", row.holder, "TOPLEFT", 0, offset)
    else
      container:SetPoint("TOPLEFT", row.holder, "BOTTOMLEFT", 0, -offset)
    end
    for index, entry in ipairs(groups[unit]) do
      local configured = entry
      local key = "Vigil" .. index
      container:AddAuraGroup(key, NativeFilter(configured), {
        maxFrameCount = 1,
        candidateFilters = {includeSpellIDs = NativeIDs(configured)},
        layout = {elementWidth = size, elementHeight = size,
          elementSpacing = gap, lineSpacing = gap, layoutIndex = index},
        initializeFrame = function(button) NativeButton(button, size, configured) end,
      })
    end
    container:SetUnit(unit)
    nativeContainers[container] = unit
    container:SetEnabled(true)
    container:Show()
    row.nativeContainers[#row.nativeContainers + 1] = container
    -- Different unit tokens require different containers. Reserve their
    -- maximum span; each unit's own members still close gaps dynamically.
    offset = offset + size * #groups[unit] + gap * (#groups[unit] - 1) + gap
  end
end

-- Essential uses two parallel chains. The visible one advances by a full
-- icon step for a present aura; the hidden one advances by half a step in
-- the opposite direction. Blizzard changes both native widths in combat,
-- so the visible chain starts half its live length left of the HUD centre.
-- No Lua code inspects those secret widths or aura presence.
local function FlowFrame(parent)
  local frame = CreateFrame("Frame", nil, parent, layoutTemplate)
  frame:EnableMouse(false)
  if frame.SetRoundLayoutToNearestPixel then frame:SetRoundLayoutToNearestPixel(false) end
  return frame
end

local function BuildFlowAura(member, parent, elementWidth, size, shadow)
  local container = CreateFrame("AuraContainer", nil, parent,
    "CustomAuraContainerTemplate, " .. layoutTemplate)
  member[shadow and "shadowAura" or "visibleAura"] = container
  local entry = member.entry
  container:EnableMouse(false)
  container:SetEnabled(false)
  container:SetAuraProcessingPolicy(CustomAuraContainerAuraProcessingPolicy.None)
  container:SetSize(1, size)
  container:SetFlowLayoutAxis(AnchorUtil.FlowLayoutAxis.Horizontal)
  container:SetFlowLayoutAnchorPoint(shadow and "TOPRIGHT" or "TOPLEFT")
  container:SetFlowLayoutGrowthDirection(shadow and AnchorUtil.FlowDirection.Left
    or AnchorUtil.FlowDirection.Right, AnchorUtil.FlowDirection.Down)
  container:SetFlowLayoutPadding(0, 0, 0, 0)
  container:SetFlowLayoutMaximumLineSize(elementWidth + size + 2)
  if container.SetRoundLayoutToNearestPixel then container:SetRoundLayoutToNearestPixel(false) end
  container:AddAuraGroup("Vigil", NativeFilter(entry), {
    maxFrameCount = 1,
    candidateFilters = {includeSpellIDs = NativeIDs(entry)},
    layout = {elementWidth = elementWidth, elementHeight = size,
      elementSpacing = 0, lineSpacing = 0},
    initializeFrame = function(button)
      if shadow then
        button:SetSize(1, 1)
        button:SetAlpha(0)
        button:EnableMouse(false)
      else
        NativeButton(button, size, entry)
      end
    end,
  })
  container:SetUnit(entry.unit or "target")
  nativeContainers[container] = entry.unit or "target"
  container:SetEnabled(true)
  container:Show()
end

local function RefreshFlow(row, flow, isVisible)
  local step, half = flow.size + flow.gap, (flow.size + flow.gap) / 2
  for _, member in ipairs(flow.members) do
    if member.frame then
      local show = member.frame.spell and not member.frame.hiddenByAura
        and (not isVisible or isVisible(member.frame))
      member.carrier:SetWidth(show and step or 0)
      member.shadowFrame:SetWidth(show and half or 0)
      member.frame:SetShown(show and true or false)
    end
  end
  row.holder:SetShown(#flow.members > 0)
  row.holder:SetSize(RH.db.width, flow.size)
end

local function ClearFlowFrame(frame)
  if not frame then return end
  frame:ClearAllPoints()
  frame:Hide()
end

local function ClearFlow(flow)
  -- Release dependents before the frames they are anchored to.
  for index = #flow.members, 1, -1 do
    local member = flow.members[index]
    if member.carrier then member.frame:ClearAllPoints() end
    ClearFlowFrame(member.carrier)
    Retire(member.visibleAura)
  end
  ClearFlowFrame(flow.start)
  for index = #flow.members, 1, -1 do
    local member = flow.members[index]
    ClearFlowFrame(member.shadowFrame)
    Retire(member.shadowAura)
  end
  ClearFlowFrame(flow.center)
end

local function AnchorFlow(row, flow, specs)
  if #specs == 0 then return end
  local size, gap = flow.size, flow.gap
  flow.center = FlowFrame(row.holder)
  flow.center:SetSize(1, 1)
  flow.center:SetPoint("TOP", row.holder, "TOP", 0, 0)
  flow.start = FlowFrame(row.holder)
  flow.start:SetSize(1, 1)
  local half = (size + gap) / 2
  local previous, point, offset = flow.center, "TOP", 0
  for _, spec in ipairs(specs) do
    local member = {frame = spec.frame, entry = spec.entry}
    flow.members[#flow.members + 1] = member
    if spec.frame then
      member.shadowFrame = FlowFrame(row.holder)
      member.shadowFrame:SetSize(half, 1)
      member.shadowFrame:SetPoint("TOPRIGHT", previous, point, offset, 0)
      previous, point, offset = member.shadowFrame, "TOPLEFT", 0
    else
      BuildFlowAura(member, row.holder, half + 1, size, true)
      member.shadowAura:SetPoint("TOPRIGHT", previous, point, offset, 0)
      previous, point, offset = member.shadowAura, "TOPLEFT", 1
    end
  end
  -- The native step includes the configured trailing gap. Moving the start
  -- right by half that gap centres the visible artwork rather than the step.
  flow.start:SetPoint("TOPLEFT", previous, point, offset + gap / 2, 0)
  previous, point, offset = flow.start, "TOPLEFT", 0
  for _, member in ipairs(flow.members) do
    if member.frame then
      member.carrier = FlowFrame(row.holder)
      member.carrier:SetSize(size + gap, size)
      member.carrier:SetPoint("TOPLEFT", previous, point, offset, 0)
      member.frame:ClearAllPoints()
      member.frame:SetPoint("TOPLEFT", member.carrier, "TOPLEFT", 0, 0)
      previous, point, offset = member.carrier, "TOPRIGHT", 0
    else
      BuildFlowAura(member, row.holder, size + gap + 1, size, false)
      member.visibleAura:SetPoint("TOPLEFT", previous, point, offset, 0)
      previous, point, offset = member.visibleAura, "TOPRIGHT", -1
    end
  end
end

function RH.CDM.SetEssentialFlow(row, specs, size, gap)
  local parts = {tostring(size), tostring(gap), NativeStyleSignature()}
  for _, spec in ipairs(specs) do
    local entry = spec.entry
    parts[#parts + 1] = table.concat({spec.frame and "fixed" or "aura",
      tostring(spec.frame), tostring(entry.spellID), tostring(entry.auraID),
      tostring(entry.unit), tostring(entry.auraKind), tostring(entry.caster)}, ":")
  end
  local signature = table.concat(parts, "|")
  if row.essentialFlow and row.essentialFlow.signature == signature then
    RefreshFlow(row, row.essentialFlow)
    return
  end
  local old = row.pendingEssentialFlow or row.essentialFlow
  if old then ClearFlow(old) end

  local flow = {signature = signature, members = {}, size = size, gap = gap}
  -- Keep failed builds available for cleanup without letting refresh reuse them.
  row.essentialFlow, row.pendingEssentialFlow = nil, flow
  AnchorFlow(row, flow, specs)
  RefreshFlow(row, flow)
  row.essentialFlow, row.pendingEssentialFlow = flow, nil
end

function RH.CDM.RefreshEssentialFlow(row, isVisible)
  local flow = row and row.essentialFlow
  if flow then RefreshFlow(row, flow, isVisible) end
end

function RH.CDM.ClearNativeAuraSlot(frame)
  Retire(frame.nativeAuraSlot)
  frame.nativeAuraSlot, frame.nativeAuraSignature = nil, nil
end

-- A fixed dim slot remains in the normal row. The native aura button draws
-- over it only while the matching aura is present.
function RH.CDM.TrackNativeAuraSlot(frame, entry, size)
  frame.cdmEntry = entry
  local signature = table.concat({entry.unit or "target", entry.auraID or entry.spellID,
    entry.auraKind or "debuff", entry.caster or "mine", size,
    NativeStyleSignature()}, ":")
  if frame.nativeAuraSignature == signature then return end
  RH.CDM.ClearNativeAuraSlot(frame)
  local container = CreateFrame("AuraContainer", nil, frame, "CustomAuraContainerTemplate")
  container:SetSize(size, size)
  container:SetAllPoints(frame)
  container:SetEnabled(false)
  container:SetAuraProcessingPolicy(CustomAuraContainerAuraProcessingPolicy.None)
  container:AddAuraSlot("Vigil", NativeFilter(entry), {
    candidateFilters = {includeSpellIDs = NativeIDs(entry)},
    initializeFrame = function(button)
      NativeButton(button, size, entry)
      button:ClearAllPoints()
      button:SetPoint("CENTER", container, "CENTER")
    end,
  })
  container:SetUnit(entry.unit or "target")
  nativeContainers[container] = entry.unit or "target"
  container:SetEnabled(true)
  container:Show()
  frame.nativeAuraSlot, frame.nativeAuraSignature = container, signature
end

local function RefreshNativeUnit(unit)
  for container, watched in pairs(nativeContainers) do
    if watched == unit and container.UpdateAllAuras then
      pcall(container.UpdateAllAuras, container)
    end
  end
end
RH.On("PLAYER_TARGET_CHANGED", function() RefreshNativeUnit("target") end)
RH.On("PLAYER_FOCUS_CHANGED", function() RefreshNativeUnit("focus") end)
RH.On("UNIT_PET", function() RefreshNativeUnit("pet") end)
