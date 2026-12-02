local _, RH = ...
if not RH.isMage then return end

local rows = {}
RH.cooldownRows = {}
RH.cooldownCategoryStatus = {essential = "unavailable", utility = "unavailable"}
local pendingLayout = false
local armedRange = {}
local FROST_NOVA_RANKS = {122, 865, 6131, 10230}
local POLYMORPH_RANKS = {118, 12824, 12825, 12826}
local ARCANE_INTELLECT_RANKS = {1459, 1460, 1461, 10156, 10157}
RH.essentialAuraDefaults = {
  [400588] = {mode = "aura", auraID = 400589, unit = "player", auraKind = "buff",
    caster = "any", hideAbsent = true},
}
RH.auraRankIDs = {}
for _, ranks in ipairs({FROST_NOVA_RANKS, POLYMORPH_RANKS, ARCANE_INTELLECT_RANKS}) do
  for _, id in ipairs(ranks) do RH.auraRankIDs[id] = ranks end
end

local function IsFrostNova(id)
  for _, rank in ipairs(FROST_NOVA_RANKS) do if id == rank then return true end end
  local info = RH.SpellInfo(id)
  local base = RH.SpellInfo(FROST_NOVA_RANKS[1])
  return type(info) == "table" and type(base) == "table"
    and RH.Plain(info.name) ~= nil and RH.Plain(info.name) == RH.Plain(base.name)
end

local function Entries(which)
  local base, status = RH.CDM.Entries(which)
  RH.cooldownCategoryStatus[which] = status
  local result, seen = {}, {}
  for _, entry in ipairs(base) do
    local id = entry.spellID
    local known = entry.mode == "aura" and id
      or RH.BestKnownForID(id) or (IsFrostNova(id) and RH.KnownRank(FROST_NOVA_RANKS)) or (RH.preview and id)
    local key = entry.uid or (tostring(id) .. ":" .. (entry.mode or "cooldown"))
    if known and not seen[key] then
      entry.spellID = known
      result[#result + 1] = entry
      seen[key] = true
    end
  end
  return result
end
RH.CooldownEntries = Entries

local function CreateIcon(row, which)
  local frame = RH.NewIcon(row.holder, RH.db.cooldown.essentialSize, RH.CDM.EssentialIconTemplate(which))
  frame:EnableMouse(false)
  frame.cooldown = CreateFrame("Cooldown", nil, frame, "CooldownFrameTemplate")
  frame.cooldown:SetAllPoints(frame.texture)
  frame.cooldown:EnableMouse(false)
  if frame.cooldown.SetDrawEdge then frame.cooldown:SetDrawEdge(false) end
  RH.Style.ApplyIcon(frame)
  return frame
end

local function Build()
  for _, which in ipairs({"essential", "utility"}) do
    local row = {which = which, holder = CreateFrame("Frame", nil, RH.hud), icons = {}}
    rows[which] = row
    RH.cooldownRows[which] = row.holder
    row.holder:SetSize(1, 1)
  end
end

local function ArmRange(wanted)
  if not (C_Spell and C_Spell.EnableSpellRangeCheck) then return end
  for id in pairs(armedRange) do
    if not wanted[id] then
      RH.Safe(C_Spell.EnableSpellRangeCheck, id, false)
      armedRange[id] = nil
    end
  end
  for id in pairs(wanted) do
    if not armedRange[id] and pcall(C_Spell.EnableSpellRangeCheck, id, true) then armedRange[id] = true end
  end
end

local function CooldownState(id)
  if not (C_Spell and C_Spell.GetSpellCooldown) then return nil end
  local info = RH.Safe(C_Spell.GetSpellCooldown, id)
  if type(info) ~= "table" or RH.IsSecret(info) then return nil end
  local enabled, active, onGCD = info.isEnabled, info.isActive, info.isOnGCD
  if RH.IsSecret(enabled) or RH.IsSecret(active) or RH.IsSecret(onGCD) then return nil, info end
  if enabled == false then return false, info end
  if active == nil then
    local duration = RH.Plain(info.duration)
    if type(duration) == "number" then return duration > 1.5, info end
    return nil, info
  end
  return active == true and onGCD ~= true, info
end

local function ClearCooldown(cooldown)
  if cooldown.Clear then cooldown:Clear() else cooldown:SetCooldown(0, 0) end
end

local function UpdateCooldown(frame)
  if not frame.spell or (frame.cdmEntry and frame.cdmEntry.mode == "aura") or not RH.db then return end
  local cfg, id = RH.db.cooldown, frame.spell
  if frame.cooldown.SetDrawSwipe then frame.cooldown:SetDrawSwipe(cfg.showSwipe) end
  if frame.cooldown.SetHideCountdownNumbers then frame.cooldown:SetHideCountdownNumbers(not cfg.showNumbers) end
  local onCooldown, info = CooldownState(id)
  if onCooldown == nil then onCooldown = frame.onCooldown or false end
  frame.onCooldown = onCooldown
  if onCooldown then
    local applied = false
    if C_Spell and C_Spell.GetSpellCooldownDuration and frame.cooldown.SetCooldownFromDurationObject then
      local duration = RH.Safe(C_Spell.GetSpellCooldownDuration, id, true)
      if duration then applied = pcall(frame.cooldown.SetCooldownFromDurationObject, frame.cooldown, duration, true) end
    end
    if not applied and info and type(RH.Plain(info.startTime)) == "number"
      and type(RH.Plain(info.duration)) == "number" then
      frame.cooldown:SetCooldown(info.startTime, info.duration)
    end
  else ClearCooldown(frame.cooldown) end
  local r, g, b = 1, 1, 1
  if not onCooldown and cfg.dimUnusable and C_Spell and C_Spell.IsSpellUsable then
    local usable, noPower = RH.Safe(C_Spell.IsSpellUsable, id)
    if not RH.IsSecret(usable) and not RH.IsSecret(noPower) then
      if noPower == true then r, g, b = 0.5, 0.5, 1
      elseif usable == false then r, g, b = 0.4, 0.4, 0.4 end
    end
  end
  if cfg.outOfRange and C_Spell and C_Spell.IsSpellInRange and UnitExists and UnitExists("target") then
    local inRange = RH.Safe(C_Spell.IsSpellInRange, id, "target")
    if not RH.IsSecret(inRange) and inRange == false then r, g, b = 0.64, 0.15, 0.15 end
  end
  frame.texture:SetVertexColor(r, g, b)
  frame.texture:SetDesaturated(onCooldown and cfg.desaturate or false)
  frame:SetAlpha(onCooldown and cfg.cooldownAlpha or (cfg.hideReady and 0 or cfg.readyAlpha))
end

local function LayoutRow(row)
  if not row or not RH.db then return end
  if row.which == "essential" and row.essentialFlow then
    RH.CDM.RefreshEssentialFlow(row)
    if RH.ReflowHUDStack then RH.ReflowHUDStack() end
    return
  end
  local cfg = RH.db.cooldown
  local which = row.which
  local size, gap = cfg[which .. "Size"], cfg[which .. "Gap"]
  local perLine = math.max(1, math.floor((RH.db.width + gap) / (size + gap)))
  local count = 0
  for _, frame in ipairs(row.icons) do
    local visible = frame.spell and not frame.hiddenByAura
    if visible then
      local column, line = count % perLine, math.floor(count / perLine)
      frame:ClearAllPoints()
      frame:SetPoint("TOPLEFT", row.holder, "TOPLEFT", column * (size + gap), -line * (size + gap))
      frame:Show()
      count = count + 1
    else frame:Hide() end
  end
  row.holder:SetShown(count > 0)
  if count > 0 then
    local columns, lines = math.min(perLine, count), math.ceil(count / perLine)
    row.holder:SetSize(columns * size + (columns - 1) * gap, lines * size + (lines - 1) * gap)
  else row.holder:SetSize(1, 1) end
  if RH.ReflowHUDStack then RH.ReflowHUDStack() end
end

local function UpdateAllCooldowns()
  for _, row in pairs(rows) do
    for _, frame in ipairs(row.icons) do if frame.spell then UpdateCooldown(frame) end end
  end
end
RH.UpdateCooldowns = UpdateAllCooldowns

local function Refresh()
  if not RH.db or not RH.hud then return end
  if InCombatLockdown() then
    pendingLayout = true
    if rows.essential and rows.essential.essentialFlow then
      UpdateAllCooldowns()
      return
    end
  end
  local cfg, wantedRange = RH.db.cooldown, {}
  for _, which in ipairs({"essential", "utility"}) do
    local row = rows[which]
    local available = Entries(which)
    local allEntries = RH.db.enabled and cfg[which] and available or {}
    local entries, conditional = {}, {}
    for _, entry in ipairs(allEntries) do
      if entry.mode == "aura" and entry.hideAbsent ~= false and RH.CDM.NativeAvailable() then
        conditional[#conditional + 1] = entry
      else
        entries[#entries + 1] = entry
      end
    end
    RH.CDM.SetNativeAuraGroups(row, which == "utility" and conditional or {},
      cfg[which .. "Size"], cfg[which .. "Gap"], RH.db.width,
      which == "essential" and "up" or "down")
    local fixedByEntry = {}
    if #entries > 0 then
      local size, gap = cfg[which .. "Size"], cfg[which .. "Gap"]
      for index, entry in ipairs(entries) do
        local id = entry.spellID
        if entry.mode ~= "aura" then wantedRange[id] = true end
        local frame = row.icons[index]
        if not frame then frame = CreateIcon(row, which) row.icons[index] = frame end
        if frame.spell ~= id or (frame.cdmEntry and frame.cdmEntry.mode ~= entry.mode) then
          frame.onCooldown, frame.auraActive = nil, false
          ClearCooldown(frame.cooldown)
        end
        RH.CDM.UntrackAura(frame)
        if entry.mode ~= "aura" or not RH.CDM.NativeAvailable() then
          RH.CDM.ClearNativeAuraSlot(frame)
        end
        frame.spell = id
        fixedByEntry[entry] = frame
        frame:SetSize(size, size)
        frame.texture:SetTexture(RH.SpellIcon(id))
        frame.texture:SetAlpha(1)
        frame.rhAuraBorderColor = entry.mode == "aura" and
          cfg.auraBorderColors[entry.unit or "target"] or nil
        RH.Style.ApplyIcon(frame)
        if entry.mode == "aura" and RH.CDM.NativeAvailable() then
          frame.texture:SetVertexColor(1, 1, 1)
          frame.texture:SetDesaturated(false)
          frame:SetAlpha(1)
          frame.texture:SetAlpha(0.4)
          RH.CDM.TrackNativeAuraSlot(frame, entry, size)
        elseif entry.mode == "aura" then RH.CDM.TrackAura(frame, entry, function() LayoutRow(row) end)
        else UpdateCooldown(frame) end
      end
    end
    for index = #entries + 1, #row.icons do
      row.icons[index]:Hide()
      RH.CDM.UntrackAura(row.icons[index])
      RH.CDM.ClearNativeAuraSlot(row.icons[index])
      row.icons[index].spell = nil
    end
    if which == "essential" then
      local specs = {}
      for _, entry in ipairs(allEntries) do
        specs[#specs + 1] = {entry = entry, frame = fixedByEntry[entry]}
      end
      RH.CDM.SetEssentialFlow(row, specs, cfg.essentialSize, cfg.essentialGap)
    end
    if which == "utility" then LayoutRow(row) end
  end
  LayoutRow(rows.essential)
  ArmRange(wantedRange)
  RH.LayoutHUD()
end

RH.On("PLAYER_LOGIN", Build)
RH.AddRefresh(Refresh)
RH.On("SPELLS_CHANGED", Refresh)
RH.On("PLAYER_TALENT_UPDATE", Refresh)
RH.On("PLAYER_ENTERING_WORLD", Refresh)
RH.On("SPELL_UPDATE_COOLDOWN", UpdateAllCooldowns)
RH.On("SPELL_UPDATE_CHARGES", UpdateAllCooldowns)
RH.On("ACTIONBAR_UPDATE_COOLDOWN", UpdateAllCooldowns)
RH.On("SPELL_UPDATE_USABLE", UpdateAllCooldowns)
RH.On("SPELL_RANGE_CHECK_UPDATE", UpdateAllCooldowns)
RH.On("PLAYER_TARGET_CHANGED", UpdateAllCooldowns)
RH.On("PLAYER_REGEN_ENABLED", function() if pendingLayout then pendingLayout = false Refresh() end end)
