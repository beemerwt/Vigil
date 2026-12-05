local _, RH = ...
if not RH.isWarrior then return end

local CDM, Icons, Stances = RH.CDM, RH.CooldownIcons, RH.WarriorStances
local rows, armedRange = {}, {}
local stack, utilityStack, pendingLayout
RH.cooldownRows = {}
RH.cooldownCategoryStatus = {essential = "unavailable", utility = "unavailable"}

local function KnownSpell(entryID)
  local learnedID = Stances.KnownRank(entryID)
  if not learnedID then
    local info = RH.SpellInfo(entryID)
    local name = type(info) == "table" and not RH.IsSecret(info) and RH.Plain(info.name)
    local ranked = name and RH.SpellInfo(name)
    local id = type(ranked) == "table" and not RH.IsSecret(ranked) and RH.Plain(ranked.spellID)
    learnedID = type(id) == "number" and RH.Knows(id) and id or RH.BestKnownForID(entryID)
  end
  local spells = C_Spell
  if not learnedID then
    local base = RH.Plain(RH.Safe(spells and spells.GetBaseSpell, entryID))
    if type(base) == "number" then learnedID = RH.BestKnownForID(base) end
  end
  if not learnedID then return RH.preview and entryID or nil end
  local override = RH.Plain(RH.Safe(spells and spells.GetOverrideSpell, learnedID))
  return type(override) == "number" and override > 0 and override or learnedID
end

local function Entries(which)
  local entries, status = CDM.Entries(which)
  RH.cooldownCategoryStatus[which] = status
  local resolved = {}
  for _, entry in ipairs(entries) do
    local id = entry.mode == "aura" and entry.spellID or KnownSpell(entry.spellID)
    if id then resolved[#resolved + 1] = {id = id, entry = entry} end
  end
  return resolved
end

local function Build()
  stack = CreateFrame("Frame", nil, RH.hud)
  stack:SetSize(1, 1)
  RH.cooldownRows.essential = stack
  for _, stance in ipairs(Stances.order) do
    local holder = CreateFrame("Frame", nil, stack)
    holder:SetSize(1, 1)
    holder:SetPoint("BOTTOM", stack, "BOTTOM")
    holder:SetAlpha(0)
    rows[stance] = {holder = holder, icons = {}}
  end
  utilityStack = CreateFrame("Frame", nil, RH.hud)
  utilityStack:SetSize(1, 1)
  RH.cooldownRows.utility = utilityStack
  local utility = CreateFrame("Frame", nil, utilityStack)
  utility:SetSize(1, 1)
  utility:SetPoint("TOP", utilityStack, "TOP")
  rows.utility = {holder = utility, icons = {}, nativeParent = utilityStack}
end

local function UpdateCooldown(frame)
  if not frame.spell or (frame.cdmEntry and frame.cdmEntry.mode == "aura") then return end
  local cfg, id = RH.db.cooldown, frame.spell
  if frame.cooldown.SetDrawSwipe then frame.cooldown:SetDrawSwipe(cfg.showSwipe) end
  if frame.cooldown.SetHideCountdownNumbers then frame.cooldown:SetHideCountdownNumbers(not cfg.showNumbers) end
  local onCooldown = Icons.UpdateTimer(frame)
  local r, g, b = 1, 1, 1
  if not onCooldown and cfg.dimUnusable and C_Spell then
    local usable, noPower = RH.Safe(C_Spell.IsSpellUsable, id)
    if RH.Plain(noPower) == true then r, g, b = 0.5, 0.5, 1
    elseif RH.Plain(usable) == false then r, g, b = 0.4, 0.4, 0.4 end
  end
  if cfg.outOfRange and C_Spell and UnitExists and UnitExists("target") then
    local inRange = RH.Plain(RH.Safe(C_Spell.IsSpellInRange, id, "target"))
    if inRange == false then r, g, b = 0.64, 0.15, 0.15 end
  end
  frame.texture:SetVertexColor(r, g, b)
  frame.texture:SetDesaturated(onCooldown and cfg.desaturate or false)
  frame:SetAlpha(onCooldown and cfg.cooldownAlpha or (cfg.hideReady and 0 or cfg.readyAlpha))
end

local function UpdateCooldowns()
  for _, row in pairs(rows) do
    for _, frame in ipairs(row.icons) do UpdateCooldown(frame) end
  end
end

local function ArmRange(wanted)
  local toggle = C_Spell and C_Spell.EnableSpellRangeCheck
  if not toggle then return end
  for id in pairs(armedRange) do
    if not wanted[id] then
      RH.Safe(toggle, id, false)
      armedRange[id] = nil
    end
  end
  for id in pairs(wanted) do
    if not armedRange[id] and pcall(toggle, id, true) then armedRange[id] = true end
  end
end

-- All stance holders are anchored alike. Combat switching only changes opacity
-- on the existing parents, including parents of client-managed aura frames.
local function SelectStance()
  for _, stance in ipairs(Stances.order) do
    local row = rows[stance]
    if row then row.holder:SetAlpha(Stances.active == stance and 1 or 0) end
  end
end

Stances.OnChanged = function()
  SelectStance()
  UpdateCooldowns()
end

local function LayoutUtility()
  local db, row = RH.db, rows.utility
  local size, gap = db.cooldown.utilitySize, db.cooldown.utilityGap
  local perLine = math.max(1, math.floor((db.width + gap) / (size + gap)))
  local visible = {}
  for _, frame in ipairs(row.icons) do
    local shown = frame.spell ~= nil and not frame.hiddenByAura
    frame:SetShown(shown)
    if shown then visible[#visible + 1] = frame end
  end
  for index, frame in ipairs(visible) do
    local column, line = (index - 1) % perLine, math.floor((index - 1) / perLine)
    local inLine = math.min(perLine, #visible - line * perLine)
    local width = inLine * size + (inLine - 1) * gap
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", row.holder, "TOPLEFT", (db.width - width) / 2 + column * (size + gap), -line * (size + gap))
  end
  local lines = math.ceil(#visible / perLine)
  local fixedHeight = lines > 0 and lines * (size + gap) - gap or 1
  row.holder:SetSize(db.width, fixedHeight)
  utilityStack:SetSize(db.width, fixedHeight + (row.nativeCount or 0) * (size + gap))
  utilityStack:SetShown(lines > 0 or (row.nativeCount or 0) > 0)
  RH.ReflowHUDStack()
end

local function Populate(row, which, stance, entries, wanted)
  local cfg = RH.db.cooldown
  local size, gap = cfg[which .. "Size"], cfg[which .. "Gap"]
  local specs, conditional = {}, {}
  local fixed = 0
  local relayout = stance and function() CDM.RefreshEssentialFlow(row) end or LayoutUtility
  for _, resolved in ipairs(entries) do
    local id, entry = resolved.id, resolved.entry
    if not stance or Stances.Includes(stance, entry.spellID, id) then
      local frame
      if entry.mode == "aura" and entry.hideAbsent ~= false and CDM.NativeAvailable() then
        conditional[#conditional + 1] = entry
      else
        fixed = fixed + 1
        frame = Icons.Bind(row, fixed, which, id, entry, relayout)
        if entry.mode ~= "aura" then
          wanted[id] = true
          UpdateCooldown(frame)
        end
      end
      if stance then specs[#specs + 1] = {entry = entry, frame = frame} end
    end
  end
  Icons.RetireFrom(row, fixed + 1)
  if stance then
    CDM.SetEssentialFlow(row, specs, size, gap)
    return #specs > 0
  end
  row.nativeCount = #conditional
  CDM.SetNativeAuraGroups(row, conditional, size, gap, RH.db.width, "down")
  LayoutUtility()
end

local function Refresh()
  if not stack then return end
  if InCombatLockdown() then
    pendingLayout = true
    SelectStance()
    UpdateCooldowns()
    return
  end
  local db, wanted = RH.db, {}
  local essential, utility = Entries("essential"), Entries("utility")
  if not (db.enabled and db.cooldown.essential) then essential = {} end
  if not (db.enabled and db.cooldown.utility) then utility = {} end

  local hasEssential = false
  for _, stance in ipairs(Stances.order) do
    if Populate(rows[stance], "essential", stance, essential, wanted) then hasEssential = true end
  end
  stack:SetSize(db.width, db.cooldown.essentialSize)
  stack:SetShown(hasEssential)
  SelectStance()
  Populate(rows.utility, "utility", nil, utility, wanted)
  ArmRange(wanted)
end

RH.On("PLAYER_LOGIN", Build)
RH.AddRefresh(Refresh)
RH.On("SPELLS_CHANGED", Refresh)
RH.On("PLAYER_TALENT_UPDATE", Refresh)
RH.On("PLAYER_ENTERING_WORLD", Refresh)
for _, event in ipairs({"SPELL_UPDATE_COOLDOWN", "SPELL_UPDATE_CHARGES", "ACTIONBAR_UPDATE_COOLDOWN",
  "SPELL_UPDATE_USABLE", "SPELL_RANGE_CHECK_UPDATE", "PLAYER_TARGET_CHANGED"}) do
  RH.On(event, UpdateCooldowns)
end
RH.On("PLAYER_REGEN_ENABLED", function()
  if pendingLayout then pendingLayout = nil Refresh() end
end)
