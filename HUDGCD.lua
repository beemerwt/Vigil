local _, RH = ...
if not RH.supported then return end

local GCD = {}
RH.HUDGCD = GCD

local WHITE = "Interface\\Buttons\\WHITE8X8"
local host, hostSetting, gcd, gcdSpark
local gcdEdges = {}
local gcdStart, gcdDuration, gcdEnd, gcdNamedAt, gcdEstimated = nil, nil, 0, 0, false

local function StopGCD()
  gcd:SetScript("OnUpdate", nil)
  gcd:Hide()
  for _, edge in ipairs(gcdEdges) do edge:Hide() end
  gcdSpark:Hide()
  gcdStart, gcdDuration, gcdEnd, gcdEstimated = nil, nil, 0, false
end

local function DrawGCD(progress)
  local width, height = host:GetWidth(), host:GetHeight()
  local pixel = RH.Style.Pixel(host)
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

function GCD.Attach(bar, overlay)
  host = bar
  gcd = CreateFrame("Frame", nil, bar)
  gcd:SetAllPoints(bar)
  gcd:SetFrameLevel(overlay:GetFrameLevel() + 1)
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

function RH.UpdateGCD()
  if not gcd or not RH.db then return end
  if not RH.db.enabled or not RH.db[hostSetting].enabled or not RH.db.gcd.enabled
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

function GCD.Register(setting)
  hostSetting = setting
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
end
