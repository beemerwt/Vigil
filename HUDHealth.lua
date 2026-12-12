local _, RH = ...
if not RH.supported then return end

local Health = {}
RH.HUDHealth = Health

local pvpIcon, pvpAtlas, combatIcon
local indicatorHUD, healthBar, resourceBar, resourceKey

function Health.AttachIndicators(hud, bar, healthOverlay, resource, key)
  indicatorHUD, healthBar, resourceBar, resourceKey = hud, bar, resource, key
  pvpIcon = healthOverlay:CreateTexture(nil, "OVERLAY", nil, 7)
  pvpIcon:SetPoint("LEFT", bar, "RIGHT", 4, 0)
  pvpIcon:Hide()

  local combatOverlay = CreateFrame("Frame", nil, hud)
  combatOverlay:SetAllPoints(hud)
  combatOverlay:SetFrameLevel(healthOverlay:GetFrameLevel())
  combatIcon = combatOverlay:CreateTexture(nil, "OVERLAY", nil, 7)
  combatIcon:SetAtlas("combat_swords-icon", true)
  combatIcon:Hide()
end

local function UpdatePvPFlag(db)
  local faction = RH.Plain(RH.Safe(UnitFactionGroup, "player"))
  local atlas = faction == "Alliance" and "UI-HUD-UnitFrame-SmallCircle-Alliance"
    or faction == "Horde" and "UI-HUD-UnitFrame-SmallCircle-Horde" or nil
  if atlas and atlas ~= pvpAtlas then
    pvpIcon:SetAtlas(atlas, true)
    pvpAtlas = atlas
  end
  local flagged = UnitIsPVP and RH.Plain(RH.Safe(UnitIsPVP, "player")) == true
  local shown = not not (atlas and db.enabled and db.health.enabled
    and RH.globalSettings.pvpIndicator and (RH.preview or flagged))
  pvpIcon:SetShown(shown)
end

local function PositionCombatIcon(db)
  combatIcon:ClearAllPoints()
  local healthEnabled, resourceEnabled = db.health.enabled, db[resourceKey].enabled
  if pvpIcon:IsShown() then
    combatIcon:SetPoint("TOPLEFT", pvpIcon, "BOTTOMLEFT", 0, -2)
  elseif (RH.isDruid or RH.isRogue) and healthEnabled == resourceEnabled then
    local gap = db.stackGap
    local aboveHealth = db.combo.enabled and db.combo.height + gap or 0
    local gapMidpoint = -aboveHealth - db.health.height - gap / 2
    combatIcon:SetPoint("LEFT", indicatorHUD, "TOPRIGHT", 4, gapMidpoint)
  else
    local anchor = healthEnabled and healthBar or resourceEnabled and resourceBar or indicatorHUD
    combatIcon:SetPoint("LEFT", anchor, "RIGHT", 4, 0)
  end
end

local function UpdateIndicators()
  if not pvpIcon then return end
  local db = RH.db
  UpdatePvPFlag(db)
  local inCombat = UnitAffectingCombat and RH.Plain(RH.Safe(UnitAffectingCombat, "player")) == true
  local showCombat = db.enabled and RH.globalSettings.combatIcon and (RH.preview or inCombat)
  combatIcon:SetShown(not not showCombat)
  if showCombat then PositionCombatIcon(db) end
end

RH.AddRefresh(UpdateIndicators)
for _, event in ipairs({"PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_FLAGS_CHANGED",
  "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED"}) do
  RH.On(event, UpdateIndicators)
end
for _, event in ipairs({"UNIT_FLAGS", "UNIT_FACTION"}) do
  RH.On(event, function(_, unit) if unit == "player" then UpdateIndicators() end end)
end

function Health.Percent(value, maximum)
  if UnitHealthPercent and CurveConstants and CurveConstants.ScaleTo100 then
    local percent = RH.Safe(UnitHealthPercent, "player", true, CurveConstants.ScaleTo100)
    if percent ~= nil then return percent end
  end
  local plainValue, plainMaximum = RH.Plain(value), RH.Plain(maximum)
  if type(plainValue) == "number" and type(plainMaximum) == "number" and plainMaximum > 0 then
    return plainValue / plainMaximum * 100
  end
end

local function CurrentHealthText(value)
  if value == nil then return "" end
  if RH.IsSecret(value) then
    local abbreviated = RH.Safe(AbbreviateLargeNumbers, value)
    if abbreviated ~= nil then return abbreviated end
    local ok, digits = pcall(string.format, "%d", value)
    return ok and digits or ""
  end
  if type(value) ~= "number" then return "" end
  if value >= 100000 then return tostring(math.floor(value / 1000)) .. " K" end
  return string.format("%d", value)
end

function Health.SetText(currentText, percentText, value, percent)
  local shownPercent = ""
  if percent ~= nil then
    local ok, formatted = pcall(string.format, "%.0f%%", percent)
    if ok then shownPercent = formatted end
  end
  local mode = RH.db.health.mode
  if mode == "both" then
    currentText:SetText(CurrentHealthText(value))
    percentText:SetText(shownPercent)
  elseif mode == "current" then
    currentText:SetText(CurrentHealthText(value))
    percentText:SetText("")
  else
    currentText:SetText(shownPercent)
    percentText:SetText("")
  end
end
