local _, RH = ...
if not RH.isDruid then return end

local forms = {"caster", "moonkin", "cat", "bear"}
local CHARGE_TALENT, CHARGE_BEAR, CHARGE_CAT = 1238122, 16979, 414924
local function IsFeralCharge(id)
  return id == CHARGE_TALENT or id == CHARGE_BEAR or id == CHARGE_CAT
end
local function ChargeForForm()
  return RH.formKind == "cat" and CHARGE_CAT or CHARGE_BEAR
end
local rows = {}
local LayoutVisibleAuras
RH.cooldownRows = {}
RH.cooldownCategoryStatus = {essential = "unavailable", utility = "unavailable"}
local pendingLayout = false
local armedRange = {}

RH.druidCatalogue = {
  {1322605, "essential", "cat"}, {417141, "essential", "cat"},
  {407995, "essential", "cat"}, {5215, "essential", "cat"},
  {9005, "essential", "cat"}, {1850, "utility", "cat"},
  {8998, "utility", "cat"}, {5229, "essential", "bear"},
  {6795, "essential", "bear"}, {5211, "essential", "bear"},
  {22842, "essential", "bear"}, {99, nil, "bear"},
  {5209, "utility", "bear"}, {408024, "utility", "feral"},
  {1238122, "utility", "feral"}, {770, "essential", "any"},
  {1079, "essential", "cat"}, {1822, "essential", "cat"},
  {22568, "essential", "cat"}, {5221, "essential", "cat"},
  {6807, "essential", "bear"}, {1328617, "essential", "bear"},
  {8921, "essential", "caster"}, {5570, "essential", "caster"},
  {22812, "essential", "any"}, {29166, "utility", "caster"},
  {17116, "utility", "caster"}, {18562, "utility", "caster"},
  {16689, "utility", "caster"}, {20484, "utility", "caster"},
  {740, "utility", "caster"}, {16914, "utility", "caster"},
  {408120, "utility", "caster"}, {417157, "essential", "caster"},
  {2912, nil, "caster"}, {20580, "utility", "any"},
}
local formByID = {}
for _, entry in ipairs(RH.druidCatalogue) do formByID[entry[1]] = entry[3] end
formByID[CHARGE_BEAR], formByID[CHARGE_CAT] = "bear", "cat"
for form, ids in pairs({
  cat = {1082, 5217, 6785, 9492, 9493, 9752, 9894, 9896, 1823, 1824, 9904,
    1328618, 22827, 22828, 22829, 31018, 6800, 8992, 9829, 9830, 9823, 9827},
  bear = {779, 9634, 33745, 1328616, 414644, 1235826, 1235827,
    6808, 6809, 8972, 9745, 9880, 9881, 1735, 9490, 9747, 9898},
  caster = {5176, 5185, 8924, 8925, 8926, 8927, 8928, 8929, 9833, 9834, 9835,
    24974, 24975, 24976, 24977, 8949, 8950, 8951, 9875, 9876, 25298},
  feral = {16857},
}) do
  for _, id in ipairs(ids) do formByID[id] = form end
end
local faerieRanks = {[770] = true, [778] = true, [9749] = true, [9907] = true, [16857] = true}
for id in pairs(faerieRanks) do formByID[id] = "any" end
RH.druidAuraRankIDs = formByID
local function Known(id)
  local name = RH.SpellInfo(id) and RH.Plain(RH.SpellInfo(id).name)
  if name and C_Spell and C_Spell.GetSpellInfo then
    local info = RH.Safe(C_Spell.GetSpellInfo, name)
    local ranked = type(info) == "table" and RH.Plain(info.spellID)
    if type(ranked) == "number" and RH.Knows(ranked) then return ranked end
  end
  return RH.Knows(id) and id or nil
end
local function InForm(id, form)
  local need = formByID[id]
  if not need then
    local info = RH.SpellInfo(id)
    local name = info and RH.Plain(info.name)
    if name then
      for _, entry in ipairs(RH.druidCatalogue) do
        local knownInfo = RH.SpellInfo(entry[1])
        if knownInfo and RH.Plain(knownInfo.name) == name then
          need = entry[3]
          break
        end
      end
    end
  end
  if not need or need == "any" then return true end
  form = form or RH.formKind or "caster"
  if need == "feral" then return form == "cat" or form == "bear" end
  if need == "caster" then return form == "caster" or form == "moonkin" end
  return need == form
end
RH.DruidInForm = InForm
local function Entries(which, form)
  local fallback = {}
  for _, entry in ipairs(RH.druidCatalogue) do
    if entry[2] == which then fallback[#fallback + 1] = entry[1] end
  end
  local base, status = RH.CDM.Entries(which, fallback)
  RH.cooldownCategoryStatus[which] = status
  local result, seen = {}, {}
  local function Add(source)
    local id = source.spellID
    if type(id) ~= "number" then return end
    if source.mode ~= "aura" and which == "utility" and IsFeralCharge(id) then
      if not (RH.Knows(CHARGE_TALENT) or RH.Knows(CHARGE_BEAR) or RH.Knows(CHARGE_CAT)) then return end
      local ranked = ChargeForForm()
      local key = source.uid or (tostring(ranked) .. ":" .. source.mode)
      if not seen[key] then
        result[#result + 1] = {id = ranked, root = id, offForm = false, feralCharge = true, cdmEntry = source}
        seen[key] = true
      end
      return
    end
    local ranked = source.mode == "aura" and id or Known(id)
    local key = source.uid or (tostring(ranked) .. ":" .. source.mode)
    if ranked and not seen[key] and (which ~= "essential" or InForm(id, form)) then
      result[#result + 1] = {id = ranked, root = id,
        offForm = which == "utility" and not InForm(id, RH.formKind), cdmEntry = source}
      seen[key] = true
    end
  end
  for _, entry in ipairs(base) do
    if status ~= "unavailable" or which ~= "utility" or not faerieRanks[entry.spellID] then Add(entry) end
  end
  local arrangement = RH.CDM.CurrentConfig()
  if status == "unavailable" and which == "essential"
    and not arrangement.suppressNative and not arrangement.nativeOverrides[770] then
    Add({spellID = 770, row = which, mode = "cooldown", native = true})
  end
  if status == "unavailable" and which == "utility"
    and not arrangement.suppressNative and not arrangement.nativeOverrides[CHARGE_TALENT] then
    Add({spellID = CHARGE_TALENT, row = which, mode = "cooldown", native = true})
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
  frame.auraCooldown = CreateFrame("Cooldown", nil, frame, "CooldownFrameTemplate")
  frame.auraCooldown:SetAllPoints(frame.texture)
  frame.auraCooldown:EnableMouse(false)
  if frame.auraCooldown.SetDrawSwipe then frame.auraCooldown:SetDrawSwipe(false) end
  if frame.auraCooldown.SetHideCountdownNumbers then frame.auraCooldown:SetHideCountdownNumbers(true) end
  frame.auraCooldown:Hide()
  RH.Style.ApplyIcon(frame)
  frame.hintOverlay = CreateFrame("Frame", nil, frame)
  frame.hintOverlay:SetAllPoints(frame.texture)
  frame.hintOverlay:SetFrameLevel(math.max(frame.cooldown:GetFrameLevel(), frame.auraCooldown:GetFrameLevel()) + 2)
  frame.hint = RH.NewText(frame.hintOverlay, 10)
  frame.hint:SetPoint("CENTER")
  RH.Style.Text(frame.hint, 10)
  frame.sourceHint = RH.NewText(frame.hintOverlay, 10)
  frame.sourceHint:SetPoint("TOPRIGHT", frame.texture, "TOPRIGHT", -1, -1)
  RH.Style.Text(frame.sourceHint, 10)
  return frame
end

local function Build()
  local stack = CreateFrame("Frame", nil, RH.hud)
  stack:SetSize(1, 1)
  RH.cooldownRows.essential = stack
  for _, form in ipairs(forms) do
    local row = {holder = CreateFrame("Frame", nil, stack), icons = {}}
    row.nativeParent = row.holder
    rows[form] = row
    row.holder:SetSize(1, 1)
    row.holder:SetPoint("BOTTOM", stack, "BOTTOM")
  end
  rows.utility = {holder = CreateFrame("Frame", nil, RH.hud), icons = {}}
  RH.cooldownRows.utility = rows.utility.holder
  rows.utility.holder:SetSize(1, 1)
end

function RH.SetDruidEssentialForm()
  for _, form in ipairs(forms) do
    if rows[form] then
      local alpha = RH.formKind == form and 1 or 0
      rows[form].holder:SetAlpha(alpha)
    end
  end
  if rows.utility then
    for _, frame in ipairs(rows.utility.icons) do
      if frame.feralCharge and frame.spell then
        local id = ChargeForForm()
        if frame.spell ~= id then
          frame.spell, frame.onCooldown = id, nil
          frame.texture:SetTexture(RH.SpellIcon(id))
        end
        frame.offForm = false
      elseif frame.spell then
        frame.offForm = not InForm(frame.root or frame.spell, RH.formKind)
      end
    end
  end
end

function RH.DruidCueFrame(id)
  local info = RH.SpellInfo(id)
  local name = info and RH.Plain(info.name)
  for index = 1, 2 do
    local row
    if index == 1 then row = rows[RH.formKind] else row = rows.utility end
    if row then
      for _, frame in ipairs(row.icons) do
        if frame.spell and not (frame.cdmEntry and frame.cdmEntry.mode == "aura") then
          local spellInfo = RH.SpellInfo(frame.spell)
          if frame.spell == id or (name and spellInfo and RH.Plain(spellInfo.name) == name) then return frame end
        end
      end
    end
  end
end

function RH.ForEachActiveDruidCooldownIcon(fn)
  for index = 1, 2 do
    local row
    if index == 1 then row = rows[RH.formKind] else row = rows.utility end
    if row then
      for _, frame in ipairs(row.icons) do
        if frame.spell and not (frame.cdmEntry and frame.cdmEntry.mode == "aura") then fn(frame) end
      end
    end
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
  if frame.cooldown.SetHideCountdownNumbers then
    frame.cooldown:SetHideCountdownNumbers(not cfg.showNumbers or (RH.db.hints.enabled and frame.hasTargetAuraTimer))
  end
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
  if frame.offForm then r, g, b = 0.4, 0.4, 0.4 end
  frame.texture:SetVertexColor(r, g, b)
  frame.texture:SetDesaturated(onCooldown and cfg.desaturate or false)
  frame:SetAlpha(onCooldown and cfg.cooldownAlpha or (cfg.hideReady and 0 or cfg.readyAlpha))
end

LayoutVisibleAuras = function()
  if not RH.db then return end
  local cfg = RH.db.cooldown
  local maxHeight, anyEssential = 1, false
  for _, key in ipairs({"caster", "moonkin", "cat", "bear", "utility"}) do
    local row = rows[key]
    if row then
      local which = key == "utility" and "utility" or "essential"
      if which == "essential" and row.essentialFlow then
        RH.CDM.RefreshEssentialFlow(row)
        if #row.essentialFlow.members > 0 then
          anyEssential, maxHeight = true, math.max(maxHeight, cfg.essentialSize)
        end
      else
      local size, gap = cfg[which .. "Size"], cfg[which .. "Gap"]
      local perLine = math.max(1, math.floor((RH.db.width + gap) / (size + gap)))
      local visible = {}
      for _, frame in ipairs(row.icons) do
        if frame.spell and not frame.hiddenByAura then visible[#visible + 1] = frame
        elseif frame.spell then frame:Hide() end
      end
      local count = #visible
      row.holder:SetShown(count > 0 or row.hasConditional)
      local lines = math.ceil(count / perLine)
      local height = count > 0 and lines * size + (lines - 1) * gap or 1
      row.holder:SetSize(RH.db.width, height)
      if which == "essential" and (count > 0 or row.hasConditional) then
        anyEssential, maxHeight = true, math.max(maxHeight, height)
      end
      for index, frame in ipairs(visible) do
        local column, line = (index - 1) % perLine, math.floor((index - 1) / perLine)
        local inLine = math.min(perLine, count - line * perLine)
        local lineWidth = inLine * size + (inLine - 1) * gap
        local x = (RH.db.width - lineWidth) / 2 + column * (size + gap)
        frame:ClearAllPoints()
        if which == "utility" then
          frame:SetPoint("TOPLEFT", row.holder, "TOPLEFT", x, -line * (size + gap))
        else
          frame:SetPoint("BOTTOMLEFT", row.holder, "BOTTOMLEFT", x, line * (size + gap))
        end
        frame:Show()
      end
      end
    end
  end
  local stack = RH.cooldownRows.essential
  if stack then stack:SetSize(RH.db.width, maxHeight) stack:SetShown(anyEssential) end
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
    if rows.caster and rows.caster.essentialFlow then
      RH.SetDruidEssentialForm()
      UpdateAllCooldowns()
      return
    end
  end
  local cfg, wantedRange = RH.db.cooldown, {}
  local stack = RH.cooldownRows.essential
  local maxHeight, anyEssential = 1, false
  for _, key in ipairs({"caster", "moonkin", "cat", "bear", "utility"}) do
    local which = key == "utility" and "utility" or "essential"
    local row = rows[key]
    local available = Entries(which, key)
    local allEntries = RH.db.enabled and cfg[which] and available or {}
    local entries, conditional = {}, {}
    for _, entry in ipairs(allEntries) do
      if entry.cdmEntry.mode == "aura" and entry.cdmEntry.hideAbsent ~= false
        and RH.CDM.NativeAvailable() then
        conditional[#conditional + 1] = entry.cdmEntry
      else
        entries[#entries + 1] = entry
      end
    end
    RH.CDM.SetNativeAuraGroups(row, which == "utility" and conditional or {}, cfg[which .. "Size"],
      cfg[which .. "Gap"], RH.db.width, which == "essential" and "up" or "down")
    local fixedByEntry = {}
    row.hasConditional = #conditional > 0
    local enabled = #entries > 0 or row.hasConditional
    row.holder:SetShown(enabled)
    if enabled then
      local size, gap = cfg[which .. "Size"], cfg[which .. "Gap"]
      local perLine = math.max(1, math.floor((RH.db.width + gap) / (size + gap)))
      local columns, lines = math.min(perLine, #entries), math.ceil(#entries / perLine)
      local rowHeight = which == "essential" and size
        or lines > 0 and lines * size + (lines - 1) * gap or 1
      row.holder:SetSize(RH.db.width, rowHeight)
      if which == "essential" then maxHeight, anyEssential = math.max(maxHeight, rowHeight), true end
      for index, entry in ipairs(entries) do
        local id = entry.id
        if entry.cdmEntry.mode ~= "aura" then wantedRange[id] = true end
        local frame = row.icons[index]
        if not frame then frame = CreateIcon(row, which) row.icons[index] = frame end
        if frame.spell ~= id then frame.onCooldown = nil ClearCooldown(frame.cooldown) end
        RH.CDM.UntrackAura(frame)
        if entry.cdmEntry.mode ~= "aura" or not RH.CDM.NativeAvailable() then
          RH.CDM.ClearNativeAuraSlot(frame)
        end
        frame.spell = id
        fixedByEntry[entry] = frame
        frame.root = entry.root
        frame.offForm = entry.offForm
        frame.feralCharge = entry.feralCharge
        frame:SetSize(size, size)
        frame.texture:SetTexture(RH.SpellIcon(id))
        frame.texture:SetAlpha(1)
        frame.rhAuraBorderColor = entry.cdmEntry.mode == "aura" and
          cfg.auraBorderColors[entry.cdmEntry.unit or "target"] or nil
        RH.Style.ApplyIcon(frame)
        RH.Style.Text(frame.hint, 10)
        RH.Style.Text(frame.sourceHint, 10)
        if entry.cdmEntry.mode == "aura" and frame.auraContainer then
          RH.Safe(frame.auraContainer.SetEnabled, frame.auraContainer, false)
        elseif RH.ConfigureDruidAuraTimer then
          RH.ConfigureDruidAuraTimer(frame, which == "essential" and entry.root or nil, size)
        end
        frame:ClearAllPoints()
        if which == "utility" then
          local column, line = (index - 1) % perLine, math.floor((index - 1) / perLine)
          local inLine = math.min(perLine, #entries - line * perLine)
          local lineWidth = inLine * size + (inLine - 1) * gap
          local x = (RH.db.width - lineWidth) / 2 + column * (size + gap)
          frame:SetPoint("TOPLEFT", row.holder, "TOPLEFT", x, -line * (size + gap))
        else
          frame:SetPoint("TOPLEFT", row.holder, "TOPLEFT", (index - 1) * (size + gap), 0)
        end
        frame:Show()
        if entry.cdmEntry.mode == "aura" and RH.CDM.NativeAvailable() then
          frame:SetAlpha(1)
          frame.texture:SetAlpha(0.4)
          RH.CDM.TrackNativeAuraSlot(frame, entry.cdmEntry, size)
        elseif entry.cdmEntry.mode == "aura" then
          RH.CDM.TrackAura(frame, entry.cdmEntry, LayoutVisibleAuras)
        else UpdateCooldown(frame) end
      end
    end
    for index = #entries + 1, #row.icons do
      RH.CDM.UntrackAura(row.icons[index])
      RH.CDM.ClearNativeAuraSlot(row.icons[index])
      row.icons[index]:Hide() row.icons[index].spell = nil
    end
    if which == "essential" then
      local specs = {}
      for _, entry in ipairs(allEntries) do
        specs[#specs + 1] = {entry = entry.cdmEntry, frame = fixedByEntry[entry]}
      end
      RH.CDM.SetEssentialFlow(row, specs, cfg.essentialSize, cfg.essentialGap)
    end
  end
  stack:SetSize(RH.db.width, maxHeight)
  stack:SetShown(anyEssential)
  LayoutVisibleAuras()
  RH.SetDruidEssentialForm()
  ArmRange(wantedRange)
  RH.LayoutHUD()
  if RH.UpdateDruidCues then RH.UpdateDruidCues() end
end

RH.RebuildCooldowns = Refresh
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
