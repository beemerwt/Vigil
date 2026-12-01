local _, RH = ...
if not RH.isDruid then return end

local definitions = {
  cat = {
    {"Rip", 1079, "target", "HARMFUL", "aura", 5},
    {"Rake", 1822, "target", "HARMFUL", "aura", 2},
    {"Pounce", 9005, "target", "HARMFUL", "aura", 5},
    {"Faerie Fire", 770, "target", "HARMFUL", "aura", 5},
    {"Bite", 22568, nil, nil, "bite"},
    {"Shifting Power", 1322605, nil, nil, "shift"},
    {"Pool", 5221, nil, nil, "pool"},
  },
  bear = {
    {"Lacerate", 1328617, "target", "HARMFUL", "aura", 3},
    {"Faerie Fire", 770, "target", "HARMFUL", "aura", 3},
    {"Demoralizing Roar", 99, "target", "HARMFUL", "aura", 3},
    {"Primal Bite", 407995, nil, nil, "usable"},
    {"Maul", 6807, nil, nil, "usable"},
    {"Barkskin", 22812, nil, nil, "lowhealth"},
    {"Frenzied Regeneration", 22842, nil, nil, "lowhealth"},
  },
  moonkin = {
    {"Moonfire", 8921, "target", "HARMFUL", "aura", 1.5},
    {"Insect Swarm", 5570, "target", "HARMFUL", "aura", 1.5},
    {"Eclipse", 408255, "player", "HELPFUL", "eclipse"},
    {"Innervate", 29166, nil, nil, "lowmana"},
  },
  caster = {{"Faerie Fire", 770, "target", "HARMFUL", "aura", 5}},
  travel = {},
}
local elapsed = 0
local marks = {}
local glowHost, glowInitialized, glowVisible
local CLEARCASTING_GLOW_KEY = "VigilClearcasting"
local CLEARCASTING_DURATION = 15
local clearcastingSince
local normalCosts = {}
local costWatch = {
  cat = {5221, 1082, 1822},
  bear = {6807, 779},
  caster = {5176, 8921, 5185},
  moonkin = {5176, 8921, 5185},
  travel = {5176, 8921, 5185},
}
local auraRanks = {
  Rip = {1079, 9492, 9493, 9752, 9894, 9896},
  Rake = {1822, 1823, 1824, 9904},
  Pounce = {9007, 9824, 9826},
  Lacerate = {1328617, 1328616, 414644, 1235826, 1235827},
  ["Faerie Fire"] = {770, 778, 9749, 9907, 16857},
  ["Demoralizing Roar"] = {99, 1735, 9490, 9747, 9898},
  Moonfire = {8921, 8924, 8925, 8926, 8927, 8928, 8929, 9833, 9834, 9835},
  ["Insect Swarm"] = {5570, 24974, 24975, 24976, 24977},
}
local auraByIconID = {}
for name, ranks in pairs(auraRanks) do
  local icons = name == "Pounce" and {9005, 9823, 9827} or ranks
  for _, id in ipairs(icons) do auraByIconID[id] = name end
end
RH.clearcastingActive = false
local observedAuras = {}
local targetWasDead = false

local function ResetAuraState()
  for key in pairs(observedAuras) do observedAuras[key] = nil end
  targetWasDead = false
end

local function Aura(unit, filter, spell, ranks)
  local names, ids = {}, {}
  for _, id in ipairs(ranks or {spell}) do
    ids[id] = true
    local info = RH.SpellInfo(id)
    local name = info and RH.Plain(info.name)
    if name then names[name] = true end
  end
  if not next(names) then return nil end
  local unknown = false
  if C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName then
    for name in pairs(names) do
      local data = RH.Safe(C_UnitAuras.GetAuraDataBySpellName, unit, name, filter)
      if RH.IsSecret(data) then unknown = true
      elseif type(data) == "table" and not RH.IsSecret(data.name) then return data end
    end
  end
  if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
    for index = 1, 40 do
      local data = RH.Safe(C_UnitAuras.GetAuraDataByIndex, unit, index, filter)
      if not data then break end
      if RH.IsSecret(data) or (type(data) == "table" and RH.IsSecret(data.name)) then
        unknown = true
      elseif type(data) == "table" and (names[RH.Plain(data.name)] or ids[RH.Plain(data.spellId)]) then
        return data
      end
    end
  end
  if unknown then return {unknown = true} end
end
local function Remaining(aura)
  local expiry = aura and RH.Plain(aura.expirationTime)
  if type(expiry) == "number" and expiry > 0 then return math.max(0, expiry - GetTime()) end
end
local function Known(id)
  if RH.Knows(id) then return id end
  local info = RH.SpellInfo(id)
  local name = info and RH.Plain(info.name)
  if name and C_Spell and C_Spell.GetSpellInfo then
    local ranked = RH.Safe(C_Spell.GetSpellInfo, name)
    local other = type(ranked) == "table" and RH.Plain(ranked.spellID)
    if type(other) == "number" and RH.Knows(other) then return other end
  end
end
local function PlainPower(power)
  local value = RH.Plain(UnitPower("player", power))
  return type(value) == "number" and value or nil
end
local function HealthPercent()
  local health = RH.Plain(UnitHealth("player"))
  local maximum = RH.Plain(UnitHealthMax("player"))
  if type(health) == "number" and type(maximum) == "number" and maximum > 0 then return health / maximum * 100 end
end
local function Cost(id, kind)
  local costs = C_Spell and C_Spell.GetSpellPowerCost and RH.Safe(C_Spell.GetSpellPowerCost, id)
  if type(costs) ~= "table" or RH.IsSecret(costs) then return nil end
  for _, entry in ipairs(costs) do
    if type(entry) == "table" and RH.Plain(entry.type) == kind then return RH.Plain(entry.cost) end
  end
end
local function LearnClearcastingCosts()
  for form, ids in pairs(costWatch) do
    local power = form == "cat" and Enum.PowerType.Energy
      or form == "bear" and Enum.PowerType.Rage or Enum.PowerType.Mana
    for _, base in ipairs(ids) do
      local id = Known(base)
      local cost = id and Cost(id, power)
      if type(cost) == "number" and cost > 0 then normalCosts[id] = cost end
    end
  end
end
local function ClearcastingFromCost()
  local form = RH.formKind or "caster"
  local power = form == "cat" and Enum.PowerType.Energy
    or form == "bear" and Enum.PowerType.Rage or Enum.PowerType.Mana
  local paid = false
  for _, base in ipairs(costWatch[form] or costWatch.caster) do
    local id = Known(base)
    local cost = id and Cost(id, power)
    if type(cost) == "number" then
      if cost > 0 then normalCosts[id], paid = cost, true
      elseif cost == 0 and normalCosts[id] then return true end
    end
  end
  if paid then return false end
end
local function ClearcastingFromAura()
  if not (C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID) then return nil end
  local restricted = C_Secrets and C_Secrets.ShouldSpellAuraBeSecret
    and RH.Plain(RH.Safe(C_Secrets.ShouldSpellAuraBeSecret, 16870))
  if restricted == true then return nil end
  local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, 16870)
  if not ok or RH.IsSecret(aura) or (issecrettable and issecrettable(aura)) then return nil end
  return aura ~= nil
end
local function ClearcastingActive()
  if RH.preview then return true end
  local fromCost = ClearcastingFromCost()
  local fromAura = ClearcastingFromAura()
  local active = fromAura
  if active == nil or (active == false and fromCost == true
    and InCombatLockdown and InCombatLockdown()) then active = fromCost end
  if active == true then
    if not clearcastingSince then clearcastingSince = GetTime() end
  elseif active == false then
    clearcastingSince = nil
  elseif clearcastingSince and GetTime() - clearcastingSince <= CLEARCASTING_DURATION + 0.5 then
    return RH.clearcastingActive
  else
    clearcastingSince = nil
    active = false
  end
  return active == true
end

local function InitializeAuraButton(button, frame)
  button:EnableMouse(false)
  button:SetSize(frame:GetWidth(), frame:GetHeight())
  for _, region in ipairs({button:GetRegions()}) do region:SetAlpha(0) end
  local cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
  cooldown:SetAllPoints(button)
  cooldown:EnableMouse(false)
  if cooldown.SetDrawSwipe then cooldown:SetDrawSwipe(false) end
  if cooldown.SetDrawEdge then cooldown:SetDrawEdge(false) end
  if button.SetDurationCooldown then pcall(button.SetDurationCooldown, button, cooldown) end
  local stacks = button:CreateFontString(nil, "OVERLAY")
  RH.Style.Text(stacks, 10)
  stacks:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, 1)
  if button.SetApplicationCount then pcall(button.SetApplicationCount, button, stacks, {}) end
end
function RH.ConfigureDruidAuraTimer(frame, root, size)
  local name = root and (auraByIconID[root] or auraByIconID[frame.spell])
  frame.hasTargetAuraTimer = false
  if not name and not frame.auraContainer then return end
  if not (C_XMLUtil and C_XMLUtil.GetTemplateInfo
    and RH.Safe(C_XMLUtil.GetTemplateInfo, "CustomAuraContainerTemplate")) then return end
  if not frame.auraContainer then
    local ok, container = pcall(CreateFrame, "AuraContainer", nil, frame, "CustomAuraContainerTemplate")
    if not ok or not container then return end
    frame.auraContainer = container
    container:SetPoint("CENTER", frame, "CENTER")
    container:SetFrameLevel(frame.hintOverlay:GetFrameLevel() + 1)
    local added = pcall(container.AddAuraGroup, container, "target", "HARMFUL", {
      initializeFrame = function(button) InitializeAuraButton(button, frame) end,
      sortMethod = AuraContainerSortMethod and AuraContainerSortMethod.Default,
      sortDirection = AuraContainerSortDirection and AuraContainerSortDirection.Normal,
    })
    if not added then frame.auraContainer = nil container:Hide() return end
  end
  local container = frame.auraContainer
  if not container then return end
  container:SetSize(size, size)
  local ranks = name and auraRanks[name]
  local set = {}
  for _, id in ipairs(ranks or {}) do set[id] = true end
  local enabled = name ~= nil and RH.db.enabled and RH.db.hints.enabled
  local configured = pcall(function()
    container:SetUnit("target")
    container:SetAuraGroupFilterString("target", "HARMFUL")
    container:SetAuraGroupCandidateFilters("target", {includeSpellIDs = set})
    container:SetAuraGroupMaxFrameCount("target", enabled and 1 or 0)
    container:SetAuraGroupLayout("target", {elementWidth = size, elementHeight = size})
    if container.SetFlowLayoutAnchorPoint then container:SetFlowLayoutAnchorPoint("LEFT") end
    if container.SetFlowLayoutGrowthDirection and AnchorUtil and AnchorUtil.FlowDirection then
      container:SetFlowLayoutGrowthDirection(AnchorUtil.FlowDirection.Right, AnchorUtil.FlowDirection.Down)
    end
    container:SetFlowLayoutMaximumLineSize(size)
    container:SetEnabled(enabled)
  end)
  frame.hasTargetAuraTimer = configured and enabled
end
local function Ready(id)
  if not (C_Spell and C_Spell.IsSpellUsable) then return false end
  local usable = RH.Safe(C_Spell.IsSpellUsable, id)
  return RH.Plain(usable) == true
end
local function BleedImmune()
  if not (UnitExists and UnitExists("target") and UnitCreatureType) then return false end
  local _, typeID = RH.Safe(UnitCreatureType, "target")
  typeID = RH.Plain(typeID)
  return typeID == 4 or typeID == 6 or typeID == 9
end
local function Signal(entry)
  local mode = entry[5]
  local id = mode == "eclipse" and entry[2] or Known(entry[2])
  if not id then return false end
  if mode == "aura" then
    local aura = Aura(entry[3], entry[4], entry[2], auraRanks[entry[1]])
    if aura and aura.unknown then return false end
    if not aura then
      if (entry[1] == "Rip" or entry[1] == "Rake" or entry[1] == "Pounce" or entry[1] == "Lacerate") and BleedImmune() then
        return true, "X", false
      end
      local present = UnitExists and RH.Plain(RH.Safe(UnitExists, "target")) == true
      local fellOff = present and not targetWasDead and observedAuras[entry[1]] == true
      return true, fellOff and "!" or "", fellOff
    end
    local remaining = Remaining(aura)
    if not targetWasDead and (remaining == nil or remaining > 0) then observedAuras[entry[1]] = true end
    local stacks = RH.Plain(aura.applications)
    local text = remaining and tostring(math.ceil(remaining)) or ""
    if remaining and type(stacks) == "number" and stacks > 1 then text = text .. "/" .. stacks end
    if remaining and (entry[1] == "Faerie Fire" or entry[1] == "Demoralizing Roar")
      and RH.Plain(aura.sourceUnit) and RH.Plain(aura.sourceUnit) ~= "player" then
      text = text .. "+"
    end
    return true, text, false, aura
  end
  if mode == "bite" then
    local points = GetComboPoints and RH.Plain(RH.Safe(GetComboPoints, "player", "target"))
    local energy = PlainPower(Enum.PowerType.Energy)
    if type(points) ~= "number" or type(energy) ~= "number" then return false end
    if points >= 4 and Ready(id) then return true, tostring(points), true end
    return false
  end
  if mode == "shift" then
    local energy = PlainPower(Enum.PowerType.Energy)
    if type(energy) == "number" and energy <= 35 and Ready(id) then return true, "SP", true end
    return false
  end
  if mode == "pool" then
    local energy = PlainPower(Enum.PowerType.Energy)
    local cost = Cost(id, Enum.PowerType.Energy)
    if type(energy) == "number" and type(cost) == "number" and energy < cost then return true, "POOL", false end
    return false
  end
  if mode == "usable" then
    if Ready(id) then return true, "✓", true end
    return false
  end
  if mode == "lowrage" then
    local rage = PlainPower(Enum.PowerType.Rage)
    if type(rage) == "number" and rage < 15 and Ready(id) then return true, "LOW", false end
    return false
  end
  if mode == "lowhealth" then
    local pct = HealthPercent()
    if type(pct) == "number" and pct <= (entry[2] == 22812 and 45 or 35) and Ready(id) then
      return true, tostring(math.floor(pct)) .. "%", true
    end
    return false
  end
  if mode == "lowmana" then
    local mana = PlainPower(Enum.PowerType.Mana)
    local maximum = RH.Plain(UnitPowerMax("player", Enum.PowerType.Mana))
    if type(mana) == "number" and type(maximum) == "number" and maximum > 0 and mana / maximum <= 0.35 and Ready(id) then
      return true, "LOW", true
    end
    return false
  end
  if mode == "eclipse" then
    local aura = Aura("player", "HELPFUL", entry[2])
    if aura then return true, "E", true end
    return false
  end
  return false
end
local function Build()
  local ticker = CreateFrame("Frame", nil, RH.hud)
  glowHost = CreateFrame("Frame", nil, RH.hud)
  glowHost:SetAlpha(0)
  for i = 1, 2 do
    local mark = RH.energyBar:CreateTexture(nil, "OVERLAY")
    mark:SetTexture("Interface\\Buttons\\WHITE8X8")
    mark:SetVertexColor(i == 1 and 1 or 0.35, i == 1 and 0.55 or 0.7, 0.1, 0.9)
    mark:SetWidth(2)
    mark:Hide()
    marks[i] = mark
  end
  ticker:SetScript("OnUpdate", function(_, delta)
    elapsed = elapsed + delta
    if elapsed >= 0.15 then elapsed = 0 RH.UpdateDruidCues() end
  end)
end
local function LayoutClearcastingGlow()
  if not glowHost or not RH.db or (InCombatLockdown and InCombatLockdown()) then return end
  local bar = RH.energyBar
  local pixel = RH.Style.Pixel(bar)
  local width, height = bar:GetSize()
  local inset = math.min(((RH.db.style.borderSize or 0) + 1) * pixel,
    math.max(0, (math.min(width, height) - 2 * pixel) / 2))
  glowHost:ClearAllPoints()
  glowHost:SetPoint("TOPLEFT", bar, "TOPLEFT", inset, -inset)
  glowHost:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -inset, inset)
  glowHost:SetFrameLevel(RH.gcd:GetFrameLevel() + 1)
  if not glowInitialized and width > 2 * inset and height > 2 * inset then
    local glow = LibStub and LibStub("LibCustomGlow-1.0", true)
    if glow then
      glow.PixelGlow_Start(glowHost, nil, nil, nil, nil, nil, nil, nil, false,
        CLEARCASTING_GLOW_KEY, 1)
      glowInitialized = true
    end
  end
end
local function UpdateMarks()
  if not RH.db or not RH.energyBar then return end
  local kind = RH.formKind
  local powerType = kind == "cat" and Enum.PowerType.Energy or kind == "bear" and Enum.PowerType.Rage or Enum.PowerType.Mana
  local maximum = RH.Plain(UnitPowerMax("player", powerType))
  local ids
  if kind == "cat" then ids = {22568, 1322605}
  elseif kind == "bear" then ids = {6807, 407995}
  elseif kind == "moonkin" then ids = {29166}
  else ids = {} end
  for i, mark in ipairs(marks) do
    local amount
    if kind == "moonkin" then amount = maximum and maximum * 0.35
    elseif ids[i] then amount = Cost(ids[i], powerType) end
    if RH.db.hints.enabled and type(amount) == "number" and type(maximum) == "number" and maximum > 0 then
      mark:ClearAllPoints()
      mark:SetPoint("CENTER", RH.energyBar, "LEFT", RH.energyBar:GetWidth() * math.min(1, amount / maximum), 0)
      mark:SetHeight(RH.energyBar:GetHeight())
      mark:Show()
    else mark:Hide() end
  end
end
function RH.UpdateDruidCues()
  if not RH.energyBar or not RH.db then return end
  local targetDead = UnitIsDeadOrGhost and RH.Plain(RH.Safe(UnitIsDeadOrGhost, "target")) == true
  if targetDead and not targetWasDead then ResetAuraState() end
  targetWasDead = targetDead
  local active = ClearcastingActive()
  if RH.clearcastingActive ~= active then
    RH.clearcastingActive = active
    RH.UpdateEnergyColor()
  end
  local showGlow = glowInitialized == true and active and RH.db.enabled and RH.db.primary.enabled and RH.db.omen.enabled
    and RH.energyBar:IsVisible()
  if glowHost and showGlow ~= glowVisible then
    glowHost:SetAlpha(showGlow and 1 or 0)
    glowVisible = showGlow
  end
  local enabled = RH.db.enabled and RH.db.hints.enabled
  UpdateMarks()
  if RH.ForEachActiveDruidCooldownIcon then
    RH.ForEachActiveDruidCooldownIcon(function(frame)
      frame.hint:SetText("")
      if frame.sourceHint then frame.sourceHint:SetText("") end
      frame.auraCooldown:Hide()
      RH.Style.BorderColor(frame, RH.db.style.ownIconBorder and RH.db.style.iconBorderColor or RH.db.style.borderColor)
    end)
  end
  if not enabled then ResetAuraState() return end
  local list = definitions[RH.formKind] or definitions.caster
  for _, entry in ipairs(list) do
    local show, text, urgent, aura = Signal(entry)
    local icon = show and RH.DruidCueFrame and RH.DruidCueFrame(entry[2])
    if icon then
      local nativeTimer = entry[5] == "aura" and aura and icon.hasTargetAuraTimer
      icon.hint:SetText(nativeTimer and "" or text or "")
      if nativeTimer and icon.sourceHint and (entry[1] == "Faerie Fire" or entry[1] == "Demoralizing Roar") then
        local source = RH.Plain(aura.sourceUnit)
        if source and source ~= "player" then icon.sourceHint:SetText("+") end
      end
      if urgent and entry[5] == "aura" then RH.Style.BorderColor(icon, {1, 0.16, 0.14, 1}) end
      local auraID = aura and RH.Plain(aura.auraInstanceID)
      if auraID and C_UnitAuras and C_UnitAuras.GetAuraDuration
        and icon.auraCooldown.SetCooldownFromDurationObject then
        local duration = RH.Safe(C_UnitAuras.GetAuraDuration, entry[3], auraID)
        if duration and pcall(icon.auraCooldown.SetCooldownFromDurationObject,
          icon.auraCooldown, duration, true) then icon.auraCooldown:Show() end
      end
    end
  end
end
RH.On("PLAYER_LOGIN", function() Build() LearnClearcastingCosts() end)
RH.AddRefresh(function() LayoutClearcastingGlow() RH.UpdateDruidCues() end)
RH.On("PLAYER_REGEN_ENABLED", LayoutClearcastingGlow)
RH.On("PLAYER_TARGET_CHANGED", function() ResetAuraState() RH.UpdateDruidCues() end)
RH.On("SPELLS_CHANGED", function() LearnClearcastingCosts() RH.UpdateDruidCues() end)
RH.On("UNIT_SPELLCAST_SUCCEEDED", function(_, unit)
  if unit == "player" and C_Timer and C_Timer.After then C_Timer.After(0.1, RH.UpdateDruidCues) end
end)
for _, event in ipairs({"UNIT_AURA", "UNIT_POWER_UPDATE", "UNIT_HEALTH", "UNIT_FLAGS", "SPELL_UPDATE_COOLDOWN", "UPDATE_SHAPESHIFT_FORM"}) do
  RH.On(event, function(_, unit)
    if event ~= "UNIT_AURA" and event ~= "UNIT_POWER_UPDATE" and event ~= "UNIT_HEALTH" and event ~= "UNIT_FLAGS"
      or unit == "player" or unit == "target" then
      RH.UpdateDruidCues()
    end
  end)
end
