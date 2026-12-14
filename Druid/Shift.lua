local _, RH = ...
if not RH.isDruid then return end

local MANA = Enum.PowerType.Mana or 0
local forms = {cat = 768, bear = 5487, moonkin = 24858, travel = 783}
local label, powerLabel, powerPrefix, powerGroup, lastMaximum
local bands = {}
local function Cost(id)
  local costs = C_Spell and C_Spell.GetSpellPowerCost and RH.Safe(C_Spell.GetSpellPowerCost, id)
  if type(costs) ~= "table" or RH.IsSecret(costs) then return nil end
  for _, entry in ipairs(costs) do
    if type(entry) == "table" and RH.Plain(entry.type) == MANA then
      return RH.Plain(entry.cost)
    end
  end
end
local function TargetSpell()
  local id = forms[RH.formKind]
  if RH.formKind == "bear" and RH.Knows(9634) then return 9634 end
  if id and RH.Knows(id) then return id end
  for _, kind in ipairs({"cat", "bear", "moonkin", "travel"}) do
    if RH.Knows(forms[kind]) then return forms[kind] end
  end
end
local function Band(from, untilFraction)
  if not (C_CurveUtil and C_CurveUtil.CreateCurve and Enum.LuaCurveType and Enum.LuaCurveType.Step) then return nil end
  local ok, curve = pcall(function()
    local result = C_CurveUtil.CreateCurve()
    result:SetType(Enum.LuaCurveType.Step)
    result:AddPoint(0, from <= 0 and 1 or 0)
    if from > 0 then result:AddPoint(from, 1) end
    if untilFraction then result:AddPoint(untilFraction, 0) end
    return result
  end)
  return ok and curve or nil
end
local function ShowCount(holder, cost, mana)
  if not holder then return end
  for _, digit in pairs(holder.digits) do digit:SetAlpha(0) end
  local maxCount = math.max(1, math.min(20, RH.db.shift.maxCount or 9))
  if cost == 0 then holder:SetText(maxCount .. "+") return end
  if type(cost) ~= "number" or cost < 0 then holder:SetText("?") return end
  if type(mana) == "number" and not RH.IsSecret(mana) then
    holder:SetText(tostring(math.min(maxCount, math.floor(mana / cost))))
    return
  end
  if not lastMaximum or lastMaximum <= 0 or not UnitPowerPercent then
    holder:SetText("?")
    return
  end
  holder:SetText("")
  local key = cost .. ":" .. lastMaximum .. ":" .. maxCount
  if not bands[key] and not InCombatLockdown() then
    local set = {}
    for n = 0, maxCount do
      set[n] = Band(n * cost / lastMaximum, n < maxCount and (n + 1) * cost / lastMaximum or nil)
    end
    bands[key] = set
  end
  local set = bands[key]
  if not set then holder:SetText("?") return end
  for n, digit in pairs(holder.digits) do
    local curve = set[n]
    local alpha = curve and RH.Safe(UnitPowerPercent, "player", MANA, false, curve)
    if alpha ~= nil then digit:SetAlpha(alpha) else digit:SetAlpha(0) end
  end
end
local function Build()
  local frame = RH.NewIcon(RH.hud, 38)
  frame:SetSize(38, 38)
  frame:SetPoint("RIGHT", RH.hud, "LEFT", -4, 0)
  local value = RH.NewText(frame, 16)
  value:SetPoint("CENTER")
  value.digits = {}
  for n = 0, 20 do
    local digit = RH.NewText(frame, 16)
    digit:SetPoint("CENTER")
    digit:SetText(tostring(n))
    digit:SetAlpha(0)
    value.digits[n] = digit
  end
  label = value
  powerGroup = CreateFrame("Frame", nil, RH.hud)
  powerGroup:SetSize(48, 18)
  powerGroup:SetPoint("BOTTOM", frame, "TOP", 0, 3)
  powerPrefix = RH.NewText(powerGroup, 12)
  powerPrefix:SetText("SP")
  powerPrefix:SetPoint("RIGHT", powerGroup, "CENTER", -2, 0)
  local other = RH.NewText(powerGroup, 13)
  other:SetPoint("LEFT", powerGroup, "CENTER", 2, 0)
  other.digits = {}
  for n = 0, 20 do
    local digit = RH.NewText(powerGroup, 13)
    digit:SetText(tostring(n))
    digit:SetPoint("LEFT", powerGroup, "CENTER", 2, 0)
    digit:SetAlpha(0)
    other.digits[n] = digit
  end
  powerLabel = other
  RH.shiftFrame = frame
  RH.shiftingPowerLabel = powerLabel
  RH.shiftingPowerPrefix = powerPrefix
  RH.shiftingPowerGroup = powerGroup
end
function RH.UpdateShift()
  if not RH.db or not label then return end
  local shiftEnabled = RH.db.enabled and RH.db.shift.enabled
  RH.shiftFrame:SetShown(shiftEnabled)
  local shiftingPower = RH.db.shiftingPower or {}
  local powerKnown = RH.db.enabled and shiftingPower.enabled ~= false and RH.Knows(1322605)
    and (shiftingPower.catOnly == false or RH.formKind == "cat")
  powerLabel:SetShown(powerKnown)
  powerPrefix:SetShown(powerKnown)
  for _, digit in pairs(powerLabel.digits) do digit:SetShown(powerKnown) end
  if not shiftEnabled and not powerKnown then return end
  local maximum = RH.Plain(UnitPowerMax("player", MANA))
  if type(maximum) == "number" and maximum > 0 then lastMaximum = maximum end
  local mana = UnitPower("player", MANA)
  local spell = shiftEnabled and TargetSpell()
  RH.shiftFrame.texture:SetTexture(spell and RH.SpellIcon(spell) or nil)
  if shiftEnabled then ShowCount(label, spell and Cost(spell), mana) end
  if powerKnown then ShowCount(powerLabel, Cost(1322605), mana) end
end
RH.On("PLAYER_LOGIN", Build)
RH.AddRefresh(function()
  RH.Style.ApplyIcon(RH.shiftFrame)
  RH.UpdateShift()
end)
for _, event in ipairs({"UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_AURA", "SPELLS_CHANGED", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_TALENT_UPDATE", "UPDATE_SHAPESHIFT_FORM"}) do
  RH.On(event, function(_, unit)
    if event ~= "UNIT_POWER_UPDATE" and event ~= "UNIT_MAXPOWER" and event ~= "UNIT_AURA" or unit == "player" then RH.UpdateShift() end
  end)
end
