local _, RH = ...
if not RH.isMage then return end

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

local hud, mana, health, gcd
local manaText, healthText, healthPercentText
local manaPrediction, manaPredictionClip, healthPrediction
local cachedManaMax
local predictionChannel, predictionElapsed = false, 0
local combatGradient, pvpIcon, pvpAtlas
local gcdEdges = {}
local gcdSpark
local gcdStart, gcdDuration, gcdEnd, gcdNamedAt, gcdEstimated = nil, nil, 0, 0, false

local function StopGCD()
  gcd:SetScript("OnUpdate", nil)
  gcd:Hide()
  for _, edge in ipairs(gcdEdges) do edge:Hide() end
  gcdSpark:Hide()
  gcdStart, gcdDuration, gcdEnd, gcdEstimated = nil, nil, 0, false
end

local function DrawGCD(progress)
  local width, height = mana:GetWidth(), mana:GetHeight()
  local pixel = RH.Style.Pixel(mana)
  local thickness = (RH.db.style.borderSize or 0) * pixel
  if thickness <= 0 or width <= 0 or height <= 0 then
    for _, edge in ipairs(gcdEdges) do edge:Hide() end
    gcdSpark:Hide()
    return
  end
  local color = RH.db.gcd.color
  local distance = math.max(0, math.min(1, progress)) * 2 * (width + height)
  local remaining = distance
  for index, edge in ipairs(gcdEdges) do
    local span = (index == 1 or index == 3) and width or height
    local covered = math.min(span, remaining)
    remaining = math.max(0, remaining - span)
    if covered <= 0 then
      edge:Hide()
    else
      edge:ClearAllPoints()
      if index == 1 then
        edge:SetPoint("TOPLEFT", gcd, "TOPLEFT")
        edge:SetSize(covered, thickness)
      elseif index == 2 then
        edge:SetPoint("TOPRIGHT", gcd, "TOPRIGHT")
        edge:SetSize(thickness, covered)
      elseif index == 3 then
        edge:SetPoint("BOTTOMRIGHT", gcd, "BOTTOMRIGHT")
        edge:SetSize(covered, thickness)
      else
        edge:SetPoint("BOTTOMLEFT", gcd, "BOTTOMLEFT")
        edge:SetSize(thickness, covered)
      end
      edge:SetVertexColor(color[1], color[2], color[3], color[4] or 1)
      edge:Show()
    end
  end
  local half = thickness / 2
  local innerWidth, innerHeight = math.max(0, width - thickness), math.max(0, height - thickness)
  gcdSpark:ClearAllPoints()
  if distance <= width then
    gcdSpark:SetPoint("CENTER", gcd, "TOPLEFT", half + distance / width * innerWidth, -half)
  elseif distance <= width + height then
    gcdSpark:SetPoint("CENTER", gcd, "TOPRIGHT", -half, -half - (distance - width) / height * innerHeight)
  elseif distance <= 2 * width + height then
    gcdSpark:SetPoint("CENTER", gcd, "BOTTOMRIGHT", -half - (distance - width - height) / width * innerWidth, half)
  else
    gcdSpark:SetPoint("CENTER", gcd, "BOTTOMLEFT", half, half + (distance - 2 * width - height) / height * innerHeight)
  end
  local size = math.max(5 * pixel, 5 * thickness)
  gcdSpark:SetSize(size, size)
  gcdSpark:SetVertexColor(color[1], color[2], color[3], color[4] or 1)
  gcdSpark:Show()
end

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
  manaPredictionClip = CreateFrame("Frame", nil, mana)
  manaPredictionClip:SetAllPoints(mana:GetStatusBarTexture())
  manaPredictionClip:SetClipsChildren(true)
  manaPredictionClip:SetFrameLevel(mana:GetFrameLevel() + 1)
  manaPrediction = manaPredictionClip:CreateTexture(nil, "ARTWORK")
  manaPrediction:SetTexture(WHITE)
  manaPrediction:Hide()
  local manaOverlay = CreateFrame("Frame", nil, mana)
  manaOverlay:SetAllPoints(mana)
  manaOverlay:SetFrameLevel(mana:GetFrameLevel() + 8)
  manaText = RH.NewText(manaOverlay, 12)
  manaText:SetPoint("CENTER")
  RH.manaBar = mana
  RH.manaText = manaText
  RH.manaPrediction = manaPrediction
  mana:SetScript("OnUpdate", function(_, elapsed)
    if not predictionChannel then return end
    predictionElapsed = predictionElapsed + elapsed
    if predictionElapsed >= 0.05 then predictionElapsed = 0 RH.UpdatePredictions() end
  end)
  health = Bar(hud, "health")
  healthPrediction = health:CreateTexture(nil, "OVERLAY", nil, 4)
  healthPrediction:SetTexture(WHITE)
  healthPrediction:Hide()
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

  gcd = CreateFrame("Frame", nil, mana)
  gcd:SetAllPoints(mana)
  gcd:SetFrameLevel(manaOverlay:GetFrameLevel() + 1)
  for index = 1, 4 do
    local edge = gcd:CreateTexture(nil, "OVERLAY")
    edge:SetTexture(WHITE)
    if edge.SetSnapToPixelGrid then edge:SetSnapToPixelGrid(false) edge:SetTexelSnappingBias(0) end
    edge:Hide()
    gcdEdges[index] = edge
  end
  gcdSpark = gcd:CreateTexture(nil, "OVERLAY", nil, 1)
  gcdSpark:SetTexture("Interface\\AddOns\\Vigil\\Media\\gcd_glow")
  gcdSpark:SetBlendMode("ADD")
  if gcdSpark.SetSnapToPixelGrid then gcdSpark:SetSnapToPixelGrid(false) gcdSpark:SetTexelSnappingBias(0) end
  gcdSpark:Hide()
  gcd:Hide()
  RH.gcd = gcd
end

local function PlainValue(v)
  return not RH.IsSecret(v) and type(v) == "number" and v or nil
end

local function DrawPrediction(bar, region, startValue, amount, maximum, color)
  if not startValue or not amount or not maximum or maximum <= 0 then region:Hide() return end
  local inset = math.max(0, RH.db.style.borderSize or 0) * RH.Style.Pixel(bar)
  local width = bar:GetWidth() - 2 * inset
  local height = bar:GetHeight() - 2 * inset
  local from = math.max(0, math.min(1, startValue / maximum))
  local to = math.max(0, math.min(1, (startValue + amount) / maximum))
  if width <= 0 or height <= 0 or to <= from then region:Hide() return end
  region:ClearAllPoints()
  region:SetPoint("TOPLEFT", bar, "TOPLEFT", inset + width * from, -inset)
  region:SetSize(width * (to - from), height)
  region:SetVertexColor(color[1], color[2], color[3], color[4] or 1)
  region:Show()
end

local function DrawManaPrediction(cost, maximum, color)
  if not cost or cost <= 0 or not maximum or maximum <= 0 then manaPrediction:Hide() return end
  local inset = math.max(0, RH.db.style.borderSize or 0) * RH.Style.Pixel(mana)
  local width = mana:GetWidth() - 2 * inset
  if width <= 0 then manaPrediction:Hide() return end
  manaPrediction:ClearAllPoints()
  manaPrediction:SetPoint("TOPRIGHT", manaPredictionClip, "TOPRIGHT")
  manaPrediction:SetPoint("BOTTOMRIGHT", manaPredictionClip, "BOTTOMRIGHT")
  manaPrediction:SetWidth(math.min(1, cost / maximum) * width)
  manaPrediction:SetVertexColor(color[1], color[2], color[3], color[4] or 1)
  manaPrediction:Show()
end

local function ManaCost(spellID)
  if not (C_Spell and C_Spell.GetSpellPowerCost) or not spellID then return nil end
  local costs = RH.Safe(C_Spell.GetSpellPowerCost, spellID)
  if type(costs) ~= "table" or RH.IsSecret(costs) then return nil end
  local manaType = Enum and Enum.PowerType and Enum.PowerType.Mana or 0
  for _, entry in ipairs(costs) do
    if type(entry) == "table" and not RH.IsSecret(entry) and RH.Plain(entry.type) == manaType then
      local requiredAura = PlainValue(entry.requiredAuraID)
      local hasAura = RH.Plain(entry.hasRequiredAura)
      if not RH.IsSecret(entry.requiredAuraID) and
        (requiredAura == nil or requiredAura == 0 or hasAura == true) then
        return PlainValue(entry.cost), PlainValue(entry.costPerSec)
      end
    end
  end
end

function RH.UpdatePredictions()
  if not (manaPrediction and healthPrediction and RH.db) then return end
  local db = RH.db
  predictionChannel = false
  manaPrediction:Hide()
  healthPrediction:Hide()
  if not db.enabled then return end
  if RH.preview then
    if db.mana.enabled and db.mana.prediction then
      DrawManaPrediction(20, 100, db.mana.predictionColor)
    end
    if db.health.enabled and db.health.prediction then
      DrawPrediction(health, healthPrediction, 75, 17, 100, db.health.predictionColor)
    end
    return
  end
  if db.health.enabled and db.health.prediction and UnitGetIncomingHeals then
    local current = PlainValue(RH.Safe(UnitHealth, "player"))
    local maximum = PlainValue(RH.Safe(UnitHealthMax, "player"))
    local incoming = PlainValue(RH.Safe(UnitGetIncomingHeals, "player"))
    local absorbs = UnitGetTotalHealAbsorbs and PlainValue(RH.Safe(UnitGetTotalHealAbsorbs, "player")) or 0
    if incoming and absorbs then
      DrawPrediction(health, healthPrediction, current, math.max(0, incoming - absorbs), maximum,
        db.health.predictionColor)
    end
  end
  if not (db.mana.enabled and db.mana.prediction) then return end
  local manaType = Enum and Enum.PowerType and Enum.PowerType.Mana or 0
  local maximum = PlainValue(RH.Safe(UnitPowerMax, "player", manaType))
  if maximum and maximum > 0 then cachedManaMax = maximum else maximum = cachedManaMax end
  if not maximum then return end
  local castName, castSpell = RH.Safe(function()
    local name, _, _, _, _, _, _, _, spellID = UnitCastingInfo("player")
    return name, spellID
  end)
  local channel = false
  local startTime, endTime
  if not castName then
    castName, castSpell, startTime, endTime = RH.Safe(function()
      local name, _, _, startMS, endMS, _, _, spellID = UnitChannelInfo("player")
      return name, spellID, startMS, endMS
    end)
    channel = castName ~= nil
  end
  if not castName then return end
  local cost, costPerSec = ManaCost(RH.Plain(castSpell))
  if channel then
    predictionChannel = true
    startTime, endTime = PlainValue(startTime), PlainValue(endTime)
    if not startTime or not endTime or endTime <= startTime then return end
    if costPerSec and costPerSec > 0 then
      cost = costPerSec / 100 * maximum * math.max(0, endTime / 1000 - GetTime())
    else return end
  end
  if not cost or cost <= 0 then return end
  DrawManaPrediction(cost, maximum, db.mana.predictionColor)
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

local function HealthText(value, percent)
  local shownPercent = ""
  if percent ~= nil then
    local ok, formatted = pcall(string.format, "%.0f%%", percent)
    if ok then shownPercent = formatted end
  end
  local mode = RH.db.health.mode
  if mode == "both" then
    healthText:SetText(CurrentHealthText(value))
    healthPercentText:SetText(shownPercent)
  elseif mode == "current" then
    healthText:SetText(CurrentHealthText(value))
    healthPercentText:SetText("")
  else
    healthText:SetText(shownPercent)
    healthPercentText:SetText("")
  end
end

function RH.UpdateResources()
  if not RH.db or not RH.db.enabled then return end
  if RH.preview then
    mana:SetMinMaxValues(0, 100)
    mana:SetValue(65)
    manaText:SetText("65")
    health:SetMinMaxValues(0, 100)
    health:SetValue(75)
    HealthText(75, 75)
    RH.UpdatePredictions()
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
  local percent
  if UnitHealthPercent and CurveConstants and CurveConstants.ScaleTo100 then
    percent = RH.Safe(UnitHealthPercent, "player", true, CurveConstants.ScaleTo100)
  end
  if percent == nil then
    local plainH, plainMaxH = PlainValue(h), PlainValue(maxH)
    if plainH and plainMaxH and plainMaxH > 0 then percent = plainH / plainMaxH * 100 end
  end
  HealthText(h, percent)
  RH.UpdatePredictions()
end

function RH.UpdateGCD()
  if not gcd or not RH.db then return end
  if not RH.db.enabled or not RH.db.mana.enabled or not RH.db.gcd.enabled
    or (RH.db.style.borderSize or 0) <= 0 then StopGCD() return end
  if RH.preview then
    StopGCD()
    gcd:Show()
    DrawGCD(0.4)
    return
  end
  local info = C_Spell and C_Spell.GetSpellCooldown and RH.Safe(C_Spell.GetSpellCooldown, 29515)
  if type(info) ~= "table" or RH.IsSecret(info) or RH.Plain(info.isActive) ~= true then
    StopGCD()
    return
  end
  local now = GetTime()
  local exactStart, exactDuration = PlainValue(info.startTime), PlainValue(info.duration)
  local hasExact = exactStart and exactStart > 0 and exactDuration and exactDuration > 0 and exactDuration <= 2
  if gcdStart and now < gcdEnd and (not hasExact or exactStart == gcdStart) then return end
  gcdStart = hasExact and exactStart or now
  gcdDuration = hasExact and exactDuration or 1
  gcdEstimated = not hasExact
  gcdEnd = gcdStart + gcdDuration
  if gcdEnd <= now then StopGCD() return end
  gcd:Show()
  DrawGCD((now - gcdStart) / gcdDuration)
  gcd:SetScript("OnUpdate", function()
    local progress = (GetTime() - gcdStart) / gcdDuration
    if progress >= 1 then StopGCD() else DrawGCD(progress) end
  end)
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
  manaPredictionClip:ClearAllPoints()
  manaPredictionClip:SetAllPoints(mana:GetStatusBarTexture())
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
RH.On("UNIT_HEAL_PREDICTION", function(_, unit) if unit == "player" then RH.UpdatePredictions() end end)
RH.On("UNIT_HEAL_ABSORB_AMOUNT_CHANGED", function(_, unit) if unit == "player" then RH.UpdatePredictions() end end)
for _, event in ipairs({
  "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED",
  "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP",
  "UNIT_SPELLCAST_CHANNEL_UPDATE", "UNIT_SPELLCAST_EMPOWER_START", "UNIT_SPELLCAST_EMPOWER_STOP",
}) do
  RH.On(event, function(_, unit) if unit == "player" then RH.UpdatePredictions() end end)
end
RH.On("PLAYER_ENTERING_WORLD", RH.UpdateResources)
RH.On("PLAYER_ENTERING_WORLD", RH.UpdateHealthIndicators)
RH.On("ZONE_CHANGED_NEW_AREA", RH.UpdateHealthIndicators)
RH.On("PLAYER_FLAGS_CHANGED", RH.UpdateHealthIndicators)
RH.On("UNIT_FLAGS", function(_, unit) if unit == "player" then RH.UpdateHealthIndicators() end end)
RH.On("UNIT_FACTION", function(_, unit) if unit == "player" then RH.UpdateHealthIndicators() end end)
RH.On("PLAYER_REGEN_DISABLED", RH.UpdateHealthIndicators)
RH.On("PLAYER_REGEN_ENABLED", RH.UpdateHealthIndicators)
RH.On("SPELL_UPDATE_COOLDOWN", function(_, spellID)
  if spellID ~= nil and not RH.IsSecret(spellID) then gcdNamedAt = GetTime() end
  RH.UpdateGCD()
end)
RH.On("UNIT_SPELLCAST_SUCCEEDED", function(_, unit, _, spellID)
  if unit ~= "player" or not RH.db or not RH.db.gcd.enabled then return end
  local now = GetTime()
  RH.UpdateGCD()
  if not gcdStart or now - gcdStart < 0.4 or spellID == nil or RH.IsSecret(spellID) then return end
  local info = C_Spell and C_Spell.GetSpellCooldown and RH.Safe(C_Spell.GetSpellCooldown, spellID)
  if type(info) ~= "table" or RH.IsSecret(info) or RH.Plain(info.isOnGCD) ~= true then return end
  gcdStart, gcdEnd = nil, 0
  RH.UpdateGCD()
  if gcdStart and gcdEstimated and now - gcdNamedAt <= 0.3 then
    gcdStart = gcdNamedAt
    gcdEnd = gcdStart + gcdDuration
  end
end)
RH.On("PLAYER_REGEN_ENABLED", function() if RH.layoutPending then RH.layoutPending = nil Layout() end end)
