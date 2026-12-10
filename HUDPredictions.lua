local _, RH = ...
if not RH.supported then return end

local Predictions = {}
RH.HUDPredictions = Predictions

local WHITE = "Interface\\Buttons\\WHITE8X8"

local function PlainValue(value)
  return not RH.IsSecret(value) and type(value) == "number" and value or nil
end

local function BarInset(bar)
  return math.max(0, RH.db.style.borderSize or 0) * RH.Style.Pixel(bar)
end

local function DrawHealing(bar, overlay, current, amount, maximum, color)
  local inset = BarInset(bar)
  local width, height = bar:GetWidth() - 2 * inset, bar:GetHeight() - 2 * inset
  local from = math.max(0, math.min(1, current / maximum))
  local to = math.max(0, math.min(1, (current + amount) / maximum))
  if width <= 0 or height <= 0 or to <= from then return end
  overlay:ClearAllPoints()
  overlay:SetPoint("TOPLEFT", bar, "TOPLEFT", inset + width * from, -inset)
  overlay:SetSize(width * (to - from), height)
  overlay:SetVertexColor(color[1], color[2], color[3], color[4] or 1)
  overlay:Show()
end

local function AttachNativeHealing(bar, effects)
  local absorbMode = Enum and Enum.UnitHealAbsorbMode and Enum.UnitHealAbsorbMode.ReducedByIncomingHeals
  local clampMode = Enum and Enum.UnitIncomingHealClampMode and Enum.UnitIncomingHealClampMode.MissingHealth
  if not (CreateUnitHealPredictionCalculator and UnitGetDetailedHealPrediction and absorbMode and clampMode) then return end

  local calculator = CreateUnitHealPredictionCalculator()
  calculator:SetHealAbsorbMode(absorbMode)
  calculator:SetIncomingHealClampMode(clampMode)
  calculator:SetIncomingHealOverflowPercent(1)

  local clip = CreateFrame("Frame", nil, bar)
  clip:SetPoint("CENTER", bar, "CENTER")
  clip:SetClipsChildren(true)
  clip:SetFrameLevel(effects:GetFrameLevel() + 1)
  local prediction = CreateFrame("StatusBar", nil, clip)
  prediction:SetStatusBarTexture(WHITE)
  prediction:Hide()

  local healthFill, lastWidth, lastHeight
  local function Draw(color)
    local inset = BarInset(bar)
    local width, height = bar:GetWidth() - 2 * inset, bar:GetHeight() - 2 * inset
    if width <= 0 or height <= 0 then return end

    local fill = bar:GetStatusBarTexture()
    if healthFill ~= fill then
      prediction:ClearAllPoints()
      prediction:SetPoint("LEFT", fill, "RIGHT")
      healthFill = fill
    end
    if width ~= lastWidth or height ~= lastHeight then
      clip:SetSize(width, height)
      prediction:SetSize(width, height)
      lastWidth, lastHeight = width, height
    end

    -- The calculator and status bar can use protected values without Lua arithmetic.
    UnitGetDetailedHealPrediction("player", nil, calculator)
    local incoming = calculator:GetIncomingHeals()
    prediction:SetMinMaxValues(0, calculator:GetMaximumHealth())
    prediction:SetValue(incoming)
    prediction:SetStatusBarColor(color[1], color[2], color[3], color[4] or 1)
    prediction:Show()
  end
  return prediction, Draw
end

function Predictions.AttachHealth(bar, effects)
  effects = effects or bar
  local overlay = effects:CreateTexture(nil, "OVERLAY", nil, 4)
  overlay:SetTexture(WHITE)
  overlay:Hide()
  local native, DrawNative = RH.Safe(AttachNativeHealing, bar, effects)

  local function Update()
    overlay:Hide()
    if native then native:Hide() end
    local db = RH.db
    if not (db and db.enabled and db.health.enabled and db.health.prediction and bar:IsShown()) then return end
    local color = db.health.predictionColor
    if RH.preview then
      DrawHealing(bar, overlay, 75, 17, 100, color)
      return
    end
    if native and pcall(DrawNative, color) then return end
    local incoming = PlainValue(RH.Safe(UnitGetIncomingHeals, "player"))
    if not incoming or incoming <= 0 then return end
    local current = PlainValue(RH.Safe(UnitHealth, "player"))
    local maximum = PlainValue(RH.Safe(UnitHealthMax, "player"))
    local absorbs = PlainValue(RH.Safe(UnitGetTotalHealAbsorbs, "player")) or 0
    if current and maximum and maximum > 0 then
      DrawHealing(bar, overlay, current, math.max(0, incoming - absorbs), maximum, color)
    end
  end

  RH.AddRefresh(Update)
  RH.On("PLAYER_ENTERING_WORLD", Update)
  RH.On("PLAYER_REGEN_ENABLED", Update)
  for _, event in ipairs({"UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_HEAL_PREDICTION", "UNIT_HEAL_ABSORB_AMOUNT_CHANGED"}) do
    RH.On(event, function(_, unit) if unit == "player" then Update() end end)
  end
end

local MANA = Enum and Enum.PowerType and Enum.PowerType.Mana or 0
local castEndEvents = {
  UNIT_SPELLCAST_STOP = true,
  UNIT_SPELLCAST_FAILED = true,
  UNIT_SPELLCAST_INTERRUPTED = true,
  UNIT_SPELLCAST_CHANNEL_STOP = true,
  UNIT_SPELLCAST_EMPOWER_STOP = true,
}

local function ManaCost(spellID)
  if not spellID then return end
  local costs = RH.Safe(C_Spell and C_Spell.GetSpellPowerCost, spellID)
  if RH.IsSecret(costs) or type(costs) ~= "table" then return end
  for _, entry in ipairs(costs) do
    if not RH.IsSecret(entry) and type(entry) == "table" and RH.Plain(entry.type) == MANA then
      local requiredAura = PlainValue(entry.requiredAuraID)
      if not RH.IsSecret(entry.requiredAuraID) and
        (requiredAura == nil or requiredAura == 0 or RH.Plain(entry.hasRequiredAura) == true) then
        return PlainValue(entry.cost), PlainValue(entry.costPerSec)
      end
    end
  end
end

local function CurrentManaCost(maximum)
  -- RH.Safe only forwards eight results. Select the casting spell ID inside the protected call.
  local castName, castSpell = RH.Safe(function()
    local name, _, _, _, _, _, _, _, spellID = UnitCastingInfo("player")
    return name, spellID
  end)
  if castName ~= nil then
    local cost = ManaCost(PlainValue(castSpell))
    return cost
  end

  local channelName, _, _, startMS, endMS, _, _, spellID = RH.Safe(UnitChannelInfo, "player")
  if channelName == nil then return end
  startMS, endMS = PlainValue(startMS), PlainValue(endMS)
  if not startMS or not endMS or endMS <= startMS then return end
  local _, costPerSec = ManaCost(PlainValue(spellID))
  if not costPerSec or costPerSec <= 0 then return end
  return costPerSec / 100 * maximum * math.max(0, endMS / 1000 - GetTime()), true
end

local function ManaOverlay(bar)
  local clip = CreateFrame("Frame", nil, bar)
  clip:SetClipsChildren(true)
  clip:SetFrameLevel(bar:GetFrameLevel() + 1)
  local overlay = clip:CreateTexture(nil, "ARTWORK")
  overlay:SetTexture(WHITE)
  overlay:SetPoint("TOPRIGHT", clip, "TOPRIGHT")
  overlay:SetPoint("BOTTOMRIGHT", clip, "BOTTOMRIGHT")
  overlay:Hide()
  return {bar = bar, clip = clip, overlay = overlay}
end

function Predictions.AttachMana(bars, selectHost)
  local hosts = {}
  for key, bar in pairs(bars) do hosts[key] = ManaOverlay(bar) end
  local ticker = CreateFrame("Frame", nil, RH.hud)
  ticker:Hide()
  local active, cachedMaximum

  local function Update()
    if active then active.overlay:Hide() end
    ticker:Hide()
    local db = RH.db
    if not (db and db.enabled and db.mana.prediction) then return end
    local key = selectHost and selectHost() or "mana"
    active = hosts[key]
    local bar = active.bar
    if not (db[key].enabled and bar:IsShown()) then return end
    local width = bar:GetWidth() - 2 * BarInset(bar)
    if width <= 0 or bar:GetHeight() <= 0 then return end

    local cost, maximum, channel
    if RH.preview then
      cost, maximum = 20, 100
    else
      maximum = PlainValue(RH.Safe(UnitPowerMax, "player", MANA))
      if maximum and maximum > 0 then cachedMaximum = maximum else maximum = cachedMaximum end
      if not maximum then return end
      cost, channel = CurrentManaCost(maximum)
    end
    if not cost or cost <= 0 then return end

    local texture = bar:GetStatusBarTexture()
    if active.texture ~= texture then
      active.clip:ClearAllPoints()
      active.clip:SetAllPoints(texture)
      active.texture = texture
    end
    local color = db.mana.predictionColor
    active.overlay:SetWidth(math.min(1, cost / maximum) * width)
    active.overlay:SetVertexColor(color[1], color[2], color[3], color[4] or 1)
    active.overlay:Show()
    if channel then ticker:Show() end
  end

  local elapsed = 0
  ticker:SetScript("OnUpdate", function(_, delta)
    elapsed = elapsed + delta
    if elapsed < 0.05 then return end
    elapsed = 0
    Update()
  end)
  RH.AddRefresh(Update)
  local function OnCastEvent(event, unit)
    if unit ~= "player" then return end
    Update()
    -- Cast info can still expose the old spell when a terminal event arrives.
    if castEndEvents[event] and active and active.overlay:IsShown() and not RH.preview and C_Timer and C_Timer.After then
      C_Timer.After(0.1, Update)
    end
  end
  for _, event in ipairs({
    "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED",
    "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP",
    "UNIT_SPELLCAST_CHANNEL_UPDATE", "UNIT_SPELLCAST_EMPOWER_START", "UNIT_SPELLCAST_EMPOWER_STOP",
  }) do
    RH.On(event, OnCastEvent)
  end
  return Update
end
