local _, RH = ...
if not RH.isMage then return end

local Health = RH.HUDHealth

local function Color(kind)
  if kind == "accent" and RH.db and RH.db.ellesmere.enabled then
    local eui = rawget(_G, "EllesmereUI")
    if type(eui) == "table" and type(eui.GetAccentColor) == "function" then
      local r, g, b = RH.Safe(eui.GetAccentColor)
      if type(r) == "number" and type(g) == "number" and type(b) == "number" then return r, g, b end
    end
  end
  local palette = RH.db and (RH.db.theme == "dark" and RH.db.darkColors or RH.db.colors)
  local c = palette and palette[kind]
  if c then return c[1], c[2], c[3], c[4] end
  return 0.16, 0.16, 0.19
end
RH.Color = Color

local WHITE = "Interface\\Buttons\\WHITE8X8"
function RH.NewText(parent, size, layer)
  local fs = parent:CreateFontString(nil, layer or "OVERLAY", "GameFontNormal")
  fs:SetFont(STANDARD_TEXT_FONT, size or 12, "")
  fs:SetTextColor(1, 1, 1)
  return fs
end

function RH.NewIcon(parent, size, template)
  local frame = CreateFrame("Frame", nil, parent, template)
  frame:SetSize(size, size)
  RH.Style.CreateIcon(frame)
  RH.Style.ApplyIcon(frame)
  return frame
end

local function Bar(parent, colorKind)
  local frame = CreateFrame("StatusBar", nil, parent)
  RH.Style.CreatePanel(frame)
  RH.Style.ApplyBar(frame)
  frame:SetStatusBarColor(Color(colorKind))
  frame:SetMinMaxValues(0, 100)
  return frame
end

local hud, mana, health
local manaText, healthText, healthPercentText
local UpdateManaPrediction
local combatGradient, pvpIcon, pvpAtlas

local function Build()
  hud = CreateFrame("Frame", "VigilFrame", UIParent)
  hud:SetSize(240, 72)
  hud:SetPoint("CENTER", UIParent, "CENTER", 0, -250)
  hud:SetFrameStrata("MEDIUM")
  hud:SetMovable(true)
  hud:EnableMouse(true)
  hud:RegisterForDrag("LeftButton")
  hud:SetScript("OnDragStart", function(self)
    if RH.db and not RH.db.locked and not InCombatLockdown() then self:StartMoving() end
  end)
  hud:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    if RH.db then
      local x, y = self:GetCenter()
      local px, py = UIParent:GetCenter()
      RH.db.x, RH.db.y = (x - px) / self:GetScale(), (y - py) / self:GetScale()
    end
  end)
  RH.hud = hud

  mana = Bar(hud, "mana")
  local manaOverlay = CreateFrame("Frame", nil, mana)
  manaOverlay:SetAllPoints(mana)
  manaOverlay:SetFrameLevel(mana:GetFrameLevel() + 8)
  manaText = RH.NewText(manaOverlay, 12)
  manaText:SetPoint("CENTER")
  RH.manaBar = mana
  RH.manaText = manaText
  health = Bar(hud, "health")
  combatGradient = health:CreateTexture(nil, "OVERLAY", nil, 3)
  combatGradient:SetTexture(WHITE)
  combatGradient:SetAllPoints(health)
  combatGradient:Hide()
  local healthOverlay = CreateFrame("Frame", nil, health)
  healthOverlay:SetAllPoints(health)
  healthOverlay:SetFrameLevel(health:GetFrameLevel() + 8)
  healthText = RH.NewText(healthOverlay, 12)
  healthText:SetPoint("CENTER")
  healthPercentText = RH.NewText(healthOverlay, 12)
  healthPercentText:SetPoint("RIGHT", health, "RIGHT", -4, 0)
  healthPercentText:SetJustifyH("RIGHT")
  healthPercentText:Hide()
  pvpIcon = healthOverlay:CreateTexture(nil, "OVERLAY", nil, 7)
  pvpIcon:SetPoint("LEFT", health, "RIGHT", 4, 0)
  pvpIcon:Hide()
  RH.healthBar = health
  RH.healthText = healthText
  RH.healthPercentText = healthPercentText

  RH.HUDPredictions.AttachHealth(health)
  UpdateManaPrediction = RH.HUDPredictions.AttachMana({mana = mana})
  RH.HUDGCD.Attach(mana, manaOverlay)
end

function RH.UpdateResources()
  if not RH.db or not RH.db.enabled then return end
  if RH.preview then
    mana:SetMinMaxValues(0, 100)
    mana:SetValue(65)
    manaText:SetText("65")
    health:SetMinMaxValues(0, 100)
    health:SetValue(75)
    Health.SetText(healthText, healthPercentText, 75, 75)
    UpdateManaPrediction()
    return
  end
  local manaType = Enum and Enum.PowerType and Enum.PowerType.Mana or 0
  local value, maximum = UnitPower("player", manaType), UnitPowerMax("player", manaType)
  if maximum ~= nil then mana:SetMinMaxValues(0, maximum) end
  if value ~= nil then
    mana:SetValue(value)
    local ok, formatted = pcall(string.format, "%s", value)
    manaText:SetText(ok and formatted or "")
  else manaText:SetText("") end
  local h, maxH = UnitHealth("player"), UnitHealthMax("player")
  if maxH then health:SetMinMaxValues(0, maxH) end
  if h then health:SetValue(h) end
  Health.SetText(healthText, healthPercentText, h, Health.Percent(h, maxH))
  UpdateManaPrediction()
end

local function StackGap()
  return RH.db.stackGap
end

local function PositionStack(updateCastbar)
  if not hud or not RH.db then return end
  local db = RH.db
  local frames = {
    essential = RH.cooldownRows and RH.cooldownRows.essential,
    health = health, mana = mana,
    utility = RH.cooldownRows and RH.cooldownRows.utility,
  }
  local heights = {
    health = db.health.height, mana = db.mana.height,
  }
  local visible = {
    health = db.health.enabled, mana = db.mana.enabled,
  }
  for _, key in ipairs({"essential", "utility"}) do
    local frame = frames[key]
    visible[key] = frame and frame:IsShown() or false
    heights[key] = frame and frame:GetHeight() or 0
  end
  local above, below = {}, {}
  for index, key in ipairs(db.barOrder) do
    if visible[key] and frames[key] then
      local list = index == 1 and above or below
      list[#list + 1] = key
    end
  end
  local positions = {}
  local function Place(key, top)
    positions[key] = top
    frames[key]:ClearAllPoints()
    frames[key]:SetPoint("TOP", hud, "TOP", 0, top)
  end
  local y, previous = 0, nil
  for _, key in ipairs(below) do
    if previous then y = y - heights[previous] - StackGap(previous, key) end
    Place(key, y)
    previous = key
  end
  local lower = below[1]
  local bottom = lower and StackGap(above[#above], lower) or 7
  for index = #above, 1, -1 do
    local key = above[index]
    local top = bottom + heights[key]
    Place(key, top)
    if index > 1 then bottom = top + StackGap(above[index - 1], key) end
  end
  for index, key in ipairs(db.barOrder) do
    if not visible[key] and frames[key] then
      local prior, nextKey
      for neighbor = index - 1, 1, -1 do
        local candidate = db.barOrder[neighbor]
        if positions[candidate] then prior = candidate break end
      end
      for neighbor = index + 1, #db.barOrder do
        local candidate = db.barOrder[neighbor]
        if positions[candidate] then nextKey = candidate break end
      end
      local top = prior and positions[prior] - heights[prior] - StackGap(prior, key)
        or nextKey and positions[nextKey] + StackGap(key, nextKey) + heights[key] or 0
      Place(key, top)
    end
  end
  local highest, lowest
  for key, top in pairs(positions) do
    if visible[key] then
      highest = math.max(highest or top, top)
      lowest = math.min(lowest or (top - heights[key]), top - heights[key])
    end
  end
  RH.hudStackTop = highest or 0
  RH.hudStackBottom = lowest or -hud:GetHeight()
  if updateCastbar and RH.PositionCastbar then RH.PositionCastbar() end
end
RH.ReflowHUDStack = function() PositionStack(false) end

function RH.UpdateHealthIndicators()
  if not health or not RH.db then return end
  local db = RH.db
  local visible = db.enabled and db.health.enabled
  local bottom, top = db.health.combatBottom, db.health.combatTop
  if combatGradient.SetGradient and CreateColor then
    combatGradient:SetGradient("VERTICAL",
      CreateColor(bottom[1], bottom[2], bottom[3], bottom[4]),
      CreateColor(top[1], top[2], top[3], top[4]))
  elseif combatGradient.SetGradientAlpha then
    combatGradient:SetGradientAlpha("VERTICAL",
      bottom[1], bottom[2], bottom[3], bottom[4],
      top[1], top[2], top[3], top[4])
  end
  local inCombat = UnitAffectingCombat and RH.Plain(RH.Safe(UnitAffectingCombat, "player")) == true
  combatGradient:SetShown(visible and db.health.combatIndicator and (RH.preview or inCombat))

  local faction = RH.Plain(RH.Safe(UnitFactionGroup, "player"))
  local atlas = faction == "Alliance" and "UI-HUD-UnitFrame-SmallCircle-Alliance"
    or faction == "Horde" and "UI-HUD-UnitFrame-SmallCircle-Horde" or nil
  if atlas and atlas ~= pvpAtlas then
    pvpIcon:SetAtlas(atlas, true)
    pvpAtlas = atlas
  end
  local flagged = UnitIsPVP and RH.Plain(RH.Safe(UnitIsPVP, "player")) == true
  pvpIcon:SetShown(visible and db.health.pvpIndicator and atlas ~= nil and (RH.preview or flagged))
end

function RH.UpdateManaColor()
  if not mana or not RH.db then return end
  if RH.db.omen.enabled and RH.clearcastingActive then mana:SetStatusBarColor(0.3, 0.9, 1)
  else mana:SetStatusBarColor(Color("mana")) end
end

local function Layout()
  if not hud or not RH.db then return end
  RH.UpdateHealthIndicators()
  if InCombatLockdown() then RH.layoutPending = true RH.UpdateGCD() return end
  RH.layoutRunning = true
  local db = RH.db
  hud:SetShown(db.enabled)
  if not db.enabled then RH.layoutRunning = false RH.UpdateGCD() return end
  hud:SetScale(db.scale)
  hud:SetAlpha(db.alpha)
  for _, bar in ipairs({mana, health}) do RH.Style.ApplyBar(bar) end
  health:SetStatusBarColor(Color("health"))
  RH.UpdateManaColor()
  RH.Style.Text(manaText, db.mana.fontSize)
  RH.Style.Text(healthText, db.health.fontSize)
  RH.Style.Text(healthPercentText, db.health.fontSize)
  local width = db.width
  local coreHeight = 0
  for _, key in ipairs({"mana", "health"}) do
    if db[key].enabled then coreHeight = coreHeight + db[key].height + db.stackGap end
  end
  hud:SetSize(width, math.max(coreHeight, 1))
  hud:ClearAllPoints()
  hud:SetPoint("CENTER", UIParent, "CENTER", db.x, db.y)

  mana:SetShown(db.mana.enabled)
  if db.mana.enabled then
    mana:SetSize(width, db.mana.height)
    manaText:SetShown(db.mana.text)
    RH.Style.Text(manaText, db.mana.fontSize)
  end
  health:SetShown(db.health.enabled)
  if db.health.enabled then
    health:SetSize(width, db.health.height)
    healthText:SetShown(db.health.text)
    local both = db.health.text and db.health.mode == "both"
    healthPercentText:SetShown(both)
    healthText:ClearAllPoints()
    if both then
      healthText:SetPoint("LEFT", health, "LEFT", 4, 0)
      healthText:SetJustifyH("LEFT")
    else
      healthText:SetPoint("CENTER", health, "CENTER")
      healthText:SetJustifyH("CENTER")
    end
    RH.Style.Text(healthText, db.health.fontSize)
    RH.Style.Text(healthPercentText, db.health.fontSize)
  end
  PositionStack(true)
  RH.layoutRunning = false
  RH.UpdateResources()
  RH.UpdateGCD()
end
RH.LayoutHUD = Layout

RH.On("PLAYER_LOGIN", Build)
RH.AddRefresh(Layout)
RH.On("UNIT_POWER_UPDATE", function(_, unit) if unit == "player" then RH.UpdateResources() end end)
RH.On("UNIT_POWER_FREQUENT", function(_, unit) if unit == "player" then RH.UpdateResources() end end)
RH.On("UNIT_MAXPOWER", function(_, unit) if unit == "player" then RH.UpdateResources() end end)
RH.On("UNIT_HEALTH", function(_, unit) if unit == "player" then RH.UpdateResources() end end)
RH.On("UNIT_MAXHEALTH", function(_, unit) if unit == "player" then RH.UpdateResources() end end)
RH.On("PLAYER_ENTERING_WORLD", RH.UpdateResources)
RH.On("PLAYER_ENTERING_WORLD", RH.UpdateHealthIndicators)
RH.On("ZONE_CHANGED_NEW_AREA", RH.UpdateHealthIndicators)
RH.On("PLAYER_FLAGS_CHANGED", RH.UpdateHealthIndicators)
RH.On("UNIT_FLAGS", function(_, unit) if unit == "player" then RH.UpdateHealthIndicators() end end)
RH.On("UNIT_FACTION", function(_, unit) if unit == "player" then RH.UpdateHealthIndicators() end end)
RH.On("PLAYER_REGEN_DISABLED", RH.UpdateHealthIndicators)
RH.On("PLAYER_REGEN_ENABLED", RH.UpdateHealthIndicators)
RH.HUDGCD.Register("mana")
RH.On("PLAYER_REGEN_ENABLED", function() if RH.layoutPending then RH.layoutPending = nil Layout() end end)
