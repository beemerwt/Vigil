local _, RH = ...
if not RH.isMage then return end

local TALENT_ID = 11213
local AURA_ID = 12536
local MISSILE_BARRAGE_AURA_ID = 400589
local MISSILE_BARRAGE_FOREVER_AURA_ID = 1326083
local ARCANE_MISSILES_ID = 5143
local MISSILE_BARRAGE_TEXTURE = 449486
local MISSILE_BARRAGE_WIDTH, MISSILE_BARRAGE_HEIGHT = 128, 256
local MISSILE_BARRAGE_OFFSET = 200
local CLEARCASTING_DURATION = 15
local CLEARCASTING_GLOW_KEY = "VigilMageClearcasting"
local costWatch = {116} -- Frostbolt
local normalCosts = {}
local talentKnown = false
local clearcastingSince
local glowHost, glowInitialized, glowVisible
local missileBarrageFrames = {}
local missileBarrageHost
local normalMissilesCost
local missileBarrageVisible
local colorEnabled
local elapsed = 0

RH.clearcastingActive = false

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

local function ManaCost(id)
  local costs = C_Spell and C_Spell.GetSpellPowerCost and RH.Safe(C_Spell.GetSpellPowerCost, id)
  if type(costs) ~= "table" or RH.IsSecret(costs) then return nil end
  local manaType = Enum and Enum.PowerType and Enum.PowerType.Mana or 0
  for _, entry in ipairs(costs) do
    if type(entry) == "table" and not RH.IsSecret(entry)
      and RH.Plain(entry.type) == manaType then return RH.Plain(entry.cost) end
  end
end

local function LearnCosts()
  talentKnown = RH.Knows(TALENT_ID)
  for _, base in ipairs(costWatch) do
    local id = Known(base)
    local cost = id and ManaCost(id)
    if type(cost) == "number" and cost > 0 then normalCosts[id] = cost end
  end
  local missiles = Known(ARCANE_MISSILES_ID)
  local cost = missiles and ManaCost(missiles)
  if type(cost) == "number" and cost > 0 then normalMissilesCost = cost end
end

local function ClearcastingFromCost()
  if not talentKnown then return nil end
  local paid = false
  for _, base in ipairs(costWatch) do
    local id = Known(base)
    local cost = id and ManaCost(id)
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
    and RH.Plain(RH.Safe(C_Secrets.ShouldSpellAuraBeSecret, AURA_ID))
  if restricted == true then return nil end
  local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, AURA_ID)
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

local function MissileBarrageFromAura()
  if not (C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID) then return nil end
  local restricted = C_Secrets and C_Secrets.ShouldSpellAuraBeSecret
    and RH.Plain(RH.Safe(C_Secrets.ShouldSpellAuraBeSecret, MISSILE_BARRAGE_AURA_ID))
  if restricted == true then return nil end
  local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, MISSILE_BARRAGE_AURA_ID)
  if not ok or RH.IsSecret(aura) or (issecrettable and issecrettable(aura)) then return nil end
  return aura ~= nil
end

local function MissileBarrageFromCost()
  local missiles = Known(ARCANE_MISSILES_ID)
  local missilesCost = missiles and ManaCost(missiles)
  if type(missilesCost) ~= "number" then return false end
  if missilesCost > 0 then
    normalMissilesCost = missilesCost
    return false
  end
  if not normalMissilesCost then return false end
  -- Clearcasting also makes Arcane Missiles free; Frostbolt must still cost mana.
  local frostbolt = Known(costWatch[1])
  local frostboltCost = frostbolt and ManaCost(frostbolt)
  return type(frostboltCost) == "number" and frostboltCost > 0
end

local function MissileBarrageActive()
  local fromAura = MissileBarrageFromAura()
  if fromAura ~= nil then return fromAura end
  return MissileBarrageFromCost()
end

local function LayoutGlow()
  if not glowHost or not RH.db or (InCombatLockdown and InCombatLockdown()) then return end
  local bar = RH.manaBar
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

function RH.UpdateMageCues()
  if not RH.db or not RH.manaBar then return end
  local active = ClearcastingActive()
  if RH.clearcastingActive ~= active or colorEnabled ~= RH.db.omen.enabled then
    RH.clearcastingActive = active
    colorEnabled = RH.db.omen.enabled
    RH.UpdateManaColor()
  end
  local showGlow = glowInitialized == true and active and RH.db.enabled and RH.db.mana.enabled
    and RH.db.omen.enabled and RH.manaBar:IsVisible()
  if glowHost and showGlow ~= glowVisible then
    glowHost:SetAlpha(showGlow and 1 or 0)
    glowVisible = showGlow
  end
  local barrageEnabled = RH.db.enabled and RH.db.missileBarrage.enabled
  if missileBarrageHost then
    missileBarrageHost:SetAlpha(barrageEnabled and not RH.preview and 1 or 0)
  end
  local showMissileBarrage = barrageEnabled and (RH.preview == true
    or (not missileBarrageHost and MissileBarrageActive()))
  if showMissileBarrage ~= missileBarrageVisible then
    for _, frame in ipairs(missileBarrageFrames) do frame:SetAlpha(showMissileBarrage and 1 or 0) end
    missileBarrageVisible = showMissileBarrage
  end
end

local function MissileBarrageTexture(frame, x)
  local texture = frame:CreateTexture(nil, "ARTWORK")
  texture:SetTexture(MISSILE_BARRAGE_TEXTURE)
  if x > 0 then texture:SetTexCoord(1, 0, 0, 1) end
  return texture
end

local function BuildNativeMissileBarrage()
  if not CustomAuraContainerAuraProcessingPolicy then return end
  local width = 2 * MISSILE_BARRAGE_OFFSET + MISSILE_BARRAGE_WIDTH
  local host = CreateFrame("Frame", nil, UIParent)
  host:SetFrameStrata("MEDIUM")
  host:SetSize(width, MISSILE_BARRAGE_HEIGHT)
  host:SetPoint("CENTER", UIParent, "CENTER")
  host:SetAlpha(0)
  local container = CreateFrame("AuraContainer", nil, host, "CustomAuraContainerTemplate")
  container:EnableMouse(false)
  container:SetEnabled(false)
  container:SetAllPoints(host)
  container:SetAuraProcessingPolicy(CustomAuraContainerAuraProcessingPolicy.None)
  -- The native slot controls visibility even when Lua cannot read the buff.
  container:AddAuraSlot("VigilMissileBarrage", "HELPFUL", {
    candidateFilters = {includeSpellIDs = {
      [MISSILE_BARRAGE_AURA_ID] = true,
      [MISSILE_BARRAGE_FOREVER_AURA_ID] = true,
    }},
    initializeFrame = function(button)
      button:EnableMouse(false)
      button:SetSize(width, MISSILE_BARRAGE_HEIGHT)
      button:ClearAllPoints()
      button:SetPoint("CENTER", container, "CENTER")
      for _, x in ipairs({-MISSILE_BARRAGE_OFFSET, MISSILE_BARRAGE_OFFSET}) do
        local texture = MissileBarrageTexture(button, x)
        texture:SetSize(MISSILE_BARRAGE_WIDTH, MISSILE_BARRAGE_HEIGHT)
        texture:SetPoint("CENTER", button, "CENTER", x, 0)
      end
    end,
  })
  container:SetUnit("player")
  container:SetEnabled(true)
  container:Show()
  missileBarrageHost = host
end

local function Build()
  glowHost = CreateFrame("Frame", nil, RH.hud)
  glowHost:SetAlpha(0)
  for _, x in ipairs({-MISSILE_BARRAGE_OFFSET, MISSILE_BARRAGE_OFFSET}) do
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetSize(MISSILE_BARRAGE_WIDTH, MISSILE_BARRAGE_HEIGHT)
    frame:SetPoint("CENTER", UIParent, "CENTER", x, 0)
    frame:SetFrameStrata("MEDIUM")
    frame:SetAlpha(0)
    MissileBarrageTexture(frame, x):SetAllPoints(frame)
    missileBarrageFrames[#missileBarrageFrames + 1] = frame
  end
  BuildNativeMissileBarrage()
  local ticker = CreateFrame("Frame", nil, RH.hud)
  ticker:SetScript("OnUpdate", function(_, delta)
    elapsed = elapsed + delta
    if elapsed >= 0.15 then elapsed = 0 RH.UpdateMageCues() end
  end)
  LearnCosts()
end

RH.On("PLAYER_LOGIN", Build)
RH.AddRefresh(function() LayoutGlow() RH.UpdateMageCues() end)
RH.On("PLAYER_REGEN_ENABLED", LayoutGlow)
RH.On("SPELLS_CHANGED", function() LearnCosts() RH.UpdateMageCues() end)
RH.On("UNIT_AURA", function(_, unit) if unit == "player" then RH.UpdateMageCues() end end)
RH.On("UNIT_POWER_UPDATE", function(_, unit) if unit == "player" then RH.UpdateMageCues() end end)
RH.On("UNIT_SPELLCAST_SUCCEEDED", function(_, unit)
  if unit == "player" and C_Timer and C_Timer.After then C_Timer.After(0.1, RH.UpdateMageCues) end
end)
