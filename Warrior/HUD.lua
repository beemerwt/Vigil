local _, RH = ...
if not RH.isWarrior then return end

local Health = RH.HUDHealth
local hud, rage, health, swing
local rageText, healthText, healthPercentText
local layoutPending

function RH.Color(kind)
  local palette = RH.db.theme == "dark" and RH.db.darkColors or RH.db.colors
  return unpack(palette[kind])
end

function RH.NewText(parent, size, layer)
  local text = parent:CreateFontString(nil, layer or "OVERLAY", "GameFontNormal")
  text:SetFont(STANDARD_TEXT_FONT, size or 12, "")
  text:SetTextColor(1, 1, 1)
  return text
end

function RH.NewIcon(parent, size, template)
  local icon = CreateFrame("Frame", nil, parent, template)
  icon:SetSize(size, size)
  RH.Style.CreateIcon(icon)
  RH.Style.ApplyIcon(icon)
  return icon
end

local function Bar(parent)
  local frame = CreateFrame("StatusBar", nil, parent)
  RH.Style.CreatePanel(frame)
  frame:SetMinMaxValues(0, 100)
  return frame
end

local function Overlay(bar)
  local frame = CreateFrame("Frame", nil, bar)
  frame:SetAllPoints(bar)
  frame:SetFrameLevel(bar:GetFrameLevel() + 8)
  return frame
end

local function Build()
  hud = CreateFrame("Frame", "VigilFrame", UIParent)
  hud:SetFrameStrata("MEDIUM")
  hud:SetMovable(true)
  hud:EnableMouse(true)
  hud:RegisterForDrag("LeftButton")
  hud:SetScript("OnDragStart", function(self)
    if not RH.db.locked and not InCombatLockdown() then self:StartMoving() end
  end)
  hud:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local x, y = self:GetCenter()
    local px, py = UIParent:GetCenter()
    RH.db.x, RH.db.y = (x - px) / self:GetScale(), (y - py) / self:GetScale()
  end)
  RH.hud = hud

  rage, health = Bar(hud), Bar(hud)
  local rageOverlay, healthOverlay = Overlay(rage), Overlay(health)
  rageText = RH.NewText(rageOverlay, 12)
  rageText:SetPoint("CENTER")
  healthText = RH.NewText(healthOverlay, 12)
  healthPercentText = RH.NewText(healthOverlay, 12)
  healthPercentText:SetPoint("RIGHT", health, "RIGHT", -4, 0)
  healthPercentText:SetJustifyH("RIGHT")
  Health.AttachIndicators(hud, health, healthOverlay, rage, "rage")

  RH.rageBar, RH.rageText = rage, rageText
  RH.healthBar, RH.healthText, RH.healthPercentText = health, healthText, healthPercentText
  RH.HUDPredictions.AttachHealth(health)
  RH.HUDGCD.Attach(rage, rageOverlay)
  swing = CreateFrame("Frame", nil, hud)
  RH.swingMain, RH.swingOff = Bar(swing), Bar(swing)
  RH.WarriorSwings.Attach(swing, RH.swingMain, RH.swingOff)
end

local function SetBarValue(bar, value, maximum)
  if maximum ~= nil then bar:SetMinMaxValues(0, maximum) end
  if value ~= nil then bar:SetValue(value) else bar:SetValue(0) end
end

local function UpdateResources()
  if not hud or not RH.db.enabled then return end
  local powerType = Enum and Enum.PowerType and Enum.PowerType.Rage or 1
  local power, maxPower, hp, maxHP
  if RH.preview then
    power, maxPower, hp, maxHP = 65, 100, 75, 100
  else
    power, maxPower = RH.Safe(UnitPower, "player", powerType), RH.Safe(UnitPowerMax, "player", powerType)
    hp, maxHP = RH.Safe(UnitHealth, "player"), RH.Safe(UnitHealthMax, "player")
  end
  SetBarValue(rage, power, maxPower)
  SetBarValue(health, hp, maxHP)
  if RH.IsSecret(power) then
    rageText:SetFormattedText("%d", power)
  else
    rageText:SetText(type(power) == "number" and tostring(power) or "")
  end
  Health.SetText(healthText, healthPercentText, hp, RH.preview and 75 or Health.Percent(hp, maxHP))
end

function RH.ReflowHUDStack()
  if not hud then return end
  local db, rows = RH.db, RH.cooldownRows or {}
  local frames = {essential = rows.essential, health = health, rage = rage, swing = swing, utility = rows.utility}
  local top, bottom = 0, 0
  local hasLowerBar = false
  for index, key in ipairs(db.barOrder) do
    local frame = frames[key]
    if frame then
      local height = frame:GetHeight()
      local y = bottom
      if index == 1 then
        y = db.stackGap + height
      elseif hasLowerBar and frame:IsShown() then
        y = bottom - db.stackGap
      end
      frame:ClearAllPoints()
      frame:SetPoint("TOP", hud, "TOP", 0, y)
      if frame:IsShown() then
        top = math.max(top, y)
        if index > 1 then bottom, hasLowerBar = y - height, true end
      end
    end
  end
  RH.hudStackTop, RH.hudStackBottom = top, bottom
  if RH.PositionCastbar then RH.PositionCastbar() end
end

local function LayoutBar(frame, name)
  local db, cfg = RH.db, RH.db[name]
  frame:SetShown(cfg.enabled)
  frame:SetSize(db.width, cfg.height)
  RH.Style.ApplyBar(frame)
  frame:SetStatusBarColor(RH.Color(name))
end

function RH.LayoutHUD()
  if not hud then return end
  if InCombatLockdown() then layoutPending = true RH.UpdateGCD() return end

  local db = RH.db
  hud:SetShown(db.enabled)
  hud:SetScale(db.scale)
  hud:SetAlpha(db.alpha)
  hud:SetSize(db.width, math.max(1, (db.rage.enabled and db.rage.height + db.stackGap or 0)
    + (db.health.enabled and db.health.height + db.stackGap or 0)))
  hud:ClearAllPoints()
  hud:SetPoint("CENTER", UIParent, "CENTER", db.x, db.y)
  LayoutBar(rage, "rage")
  LayoutBar(health, "health")
  rageText:SetShown(db.rage.text)
  healthText:SetShown(db.health.text)
  local both = db.health.text and db.health.mode == "both"
  healthPercentText:SetShown(both)
  healthText:ClearAllPoints()
  if both then
    healthText:SetPoint("LEFT", health, "LEFT", 4, 0)
    healthText:SetJustifyH("LEFT")
  else
    healthText:SetPoint("CENTER")
    healthText:SetJustifyH("CENTER")
  end
  RH.Style.Text(rageText, db.rage.fontSize)
  RH.Style.Text(healthText, db.health.fontSize)
  RH.Style.Text(healthPercentText, db.health.fontSize)
  RH.WarriorSwings.Layout()
  RH.ReflowHUDStack()
  UpdateResources()
  RH.UpdateGCD()
end

RH.On("PLAYER_LOGIN", Build)
RH.AddRefresh(RH.LayoutHUD)
RH.On("PLAYER_ENTERING_WORLD", UpdateResources)
for _, event in ipairs({"UNIT_POWER_UPDATE", "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER", "UNIT_HEALTH", "UNIT_MAXHEALTH"}) do
  RH.On(event, function(_, unit) if unit == "player" then UpdateResources() end end)
end
RH.HUDGCD.Register("rage")
RH.On("PLAYER_REGEN_ENABLED", function()
  if layoutPending then layoutPending = nil RH.LayoutHUD() end
end)
