local _, RH = ...
if not RH.supported then return end

local frames = setmetatable({}, {__mode = "k"})
local auraAlertExpirations = setmetatable({}, {__mode = "k"})
local nativeTimerAlerts = setmetatable({}, {__mode = "k"})
local elapsedTime = 0
local ticker = CreateFrame("Frame")
local layoutTemplate = "DisableUntrustedLayoutScriptsTemplate"

local function IsEssentialAura(entry)
  return entry.row == "essential" and entry.mode == "aura"
end

local function UsesTimerAlert(entry)
  return IsEssentialAura(entry) and entry.timerAlert == true
end

local function UsesActionGlow(entry)
  return IsEssentialAura(entry) and entry.actionGlow == true and not UsesTimerAlert(entry)
    and RH.CDM.WhenAbsent(entry) ~= "show"
end

local function InAlertWindow(entry, remaining)
  return UsesTimerAlert(entry) and type(remaining) == "number" and remaining > 0
    and remaining <= RH.CDM.TimerAlertSeconds(entry)
end

local function CreateActionGlow(frame)
  local texture = frame:CreateTexture(nil, "OVERLAY", nil, 7)
  texture:SetAtlas("UI-HUD-ActionBar-Proc-Loop-Flipbook")
  texture:SetPoint("CENTER", frame, "CENTER")
  local animation = texture:CreateAnimationGroup()
  animation:SetLooping("REPEAT")
  local flipbook = animation:CreateAnimation("FlipBook")
  flipbook:SetTarget(texture)
  flipbook:SetDuration(1)
  flipbook:SetFlipBookRows(6)
  flipbook:SetFlipBookColumns(5)
  flipbook:SetFlipBookFrames(30)
  flipbook:SetFlipBookFrameWidth(0)
  flipbook:SetFlipBookFrameHeight(0)
  return texture, animation
end

local function SizeActionGlow(texture, iconSize)
  local size = iconSize * 1.4
  texture:SetSize(size, size)
end

local function PrepareActionGlow(frame)
  local texture, animation = CreateActionGlow(frame)
  texture:SetShown(false)
  frame.actionGlow = {texture = texture, animation = animation, shown = false}
  return frame.actionGlow
end

local function SetActionGlow(frame, shown, size)
  local glow = frame.actionGlow
  if not glow then
    if not shown then return end
    glow = PrepareActionGlow(frame)
  end
  if shown and glow.size ~= size then
    SizeActionGlow(glow.texture, size)
    glow.size = size
  end
  if glow.shown == shown then return end
  glow.shown = shown
  glow.texture:SetShown(shown)
  if shown then glow.animation:Play() else glow.animation:Stop() end
end

local function PrepareAlertBorder(frame, shown)
  local border = {shown = shown == true}
  for _, side in ipairs({"TOP", "BOTTOM", "LEFT", "RIGHT"}) do
    local edge = frame:CreateTexture(nil, "OVERLAY", nil, 6)
    edge:SetColorTexture(1, 0, 0, 1)
    if side == "TOP" or side == "BOTTOM" then
      local y = side == "TOP" and 1 or -1
      edge:SetPoint(side .. "LEFT", frame, side .. "LEFT", -1, y)
      edge:SetPoint(side .. "RIGHT", frame, side .. "RIGHT", 1, y)
      edge:SetHeight(2)
    else
      local x = side == "LEFT" and -1 or 1
      edge:SetPoint("TOP" .. side, frame, "TOP" .. side, x, 0)
      edge:SetPoint("BOTTOM" .. side, frame, "BOTTOM" .. side, x, 0)
      edge:SetWidth(2)
    end
    edge:SetShown(border.shown)
    border[#border + 1] = edge
  end
  frame.timerAlertBorder = border
  return border
end

local function SetAlertBorder(frame, shown)
  local border = frame.timerAlertBorder
  if not border then
    if not shown then return end
    border = PrepareAlertBorder(frame)
  end
  if border.shown == shown then return end
  border.shown = shown
  for _, edge in ipairs(border) do edge:SetShown(shown) end
end

local function SetAuraEffects(frame, entry, alert, size)
  alert = size ~= nil and alert
  local glow = entry.timerAlertEffect == "actionGlow"
  SetAlertBorder(frame, alert and not glow)
  SetActionGlow(frame, size ~= nil and UsesActionGlow(entry) or alert and glow, size)
end

local function Expiration(aura)
  local expires = RH.Plain(aura.expirationTime)
  if type(expires) == "number" and expires > 0 then return expires end
end

local function AuraFilter(entry)
  local filter = entry.auraKind == "buff" and "HELPFUL" or "HARMFUL"
  if entry.caster ~= "any" then filter = filter .. "|PLAYER" end
  return filter
end

local function AuraIDs(entry)
  local id = entry.auraID or entry.spellID
  local ranks = RH.auraRankIDs and RH.auraRankIDs[id] or {id}
  local ids = {}
  for _, rank in ipairs(ranks) do ids[rank] = true end
  for _, seal in ipairs(RH.PaladinSeals or {}) do
    for _, rank in ipairs(seal.ids) do
      if rank == id then
        for _, related in ipairs(seal.ids) do ids[related] = true end
        break
      end
    end
  end
  local info = RH.SpellInfo(id)
  local name = info and RH.Plain(info.name)
  if type(name) == "string" then
    for _, family in pairs(RH.spells or {}) do
      if type(family) == "table" then
        for _, rank in ipairs(family) do
          local rankInfo = RH.SpellInfo(rank)
          if rankInfo and RH.Plain(rankInfo.name) == name then ids[rank] = true end
        end
      end
    end
    for rank in pairs(RH.druidAuraRankIDs or {}) do
      local rankInfo = RH.SpellInfo(rank)
      if rankInfo and RH.Plain(rankInfo.name) == name then ids[rank] = true end
    end
  end
  return ids
end

local function Clear(cooldown)
  if cooldown.Clear then cooldown:Clear() else cooldown:SetCooldown(0, 0) end
end

local function Aura(entry)
  if RH.preview then return {preview = true} end
  local unit = entry.unit or "target"
  local info = RH.SpellInfo(entry.auraID or entry.spellID)
  local name = info and RH.Plain(info.name)
  if type(name) ~= "string" then return nil end
  local filter = AuraFilter(entry)
  local aura = C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName and
    RH.Safe(C_UnitAuras.GetAuraDataBySpellName, unit, name, filter)
  if type(aura) ~= "table" or RH.IsSecret(aura) then
    aura = nil
    if AuraUtil and AuraUtil.FindAuraByName then
      local foundName, _, _, _, duration, expiration = RH.Safe(AuraUtil.FindAuraByName, name, unit, filter)
      if RH.Plain(foundName) == name then
        aura = {name = name, duration = duration, expirationTime = expiration}
      end
    end
  end
  if not aura and C_UnitAuras and C_UnitAuras.GetUnitAuraBySpellID then
    local id = entry.auraID or entry.spellID
    local ranks = RH.auraRankIDs and RH.auraRankIDs[id] or {id}
    for _, rankID in ipairs(ranks) do
      local candidate = RH.Safe(C_UnitAuras.GetUnitAuraBySpellID, unit, rankID)
      if type(candidate) == "table" and not RH.IsSecret(candidate) then
        local candidateName = RH.Plain(candidate.name)
        local correctKind = entry.auraKind == "buff" and RH.Plain(candidate.isHelpful) == true
          or entry.auraKind ~= "buff" and RH.Plain(candidate.isHarmful) == true
        local correctCaster = entry.caster == "any" or RH.Plain(candidate.sourceUnit) == "player"
        if (candidateName == nil or candidateName == name) and correctKind and correctCaster then
          aura = candidate
          break
        end
      end
    end
  end
  if not aura then return nil end
  local auraName = RH.Plain(aura.name)
  if auraName ~= nil and auraName ~= name then return nil end
  local expires = Expiration(aura)
  if expires and expires <= GetTime() then return nil end
  return aura
end

local function ReadShowAuras(unit, filter)
  if not C_UnitAuras then return end
  if C_UnitAuras.GetUnitAuras then
    return RH.Safe(C_UnitAuras.GetUnitAuras, unit, filter)
  end
  if not C_UnitAuras.GetAuraDataByIndex then return end
  local auras = {}
  while true do
    local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, unit, #auras + 1, filter)
    if not ok or RH.IsSecret(aura) then return end
    if aura == nil then return auras end
    auras[#auras + 1] = aura
  end
end

local function FindShowAura(entry, ids, now)
  if RH.preview then
    if UsesTimerAlert(entry) then return {preview = true}, "present" end
    return nil, "absent"
  end
  local unit = entry.unit or "target"
  if UnitExists then
    local ok, exists = pcall(UnitExists, unit)
    if ok and not RH.IsSecret(exists) and not exists then return nil, "missingUnit" end
  end
  local auras = ReadShowAuras(unit, AuraFilter(entry))
  if RH.IsSecret(auras) or type(auras) ~= "table" then return nil, "unknown" end

  local selected, unknown
  for _, aura in ipairs(auras) do
    local spellID
    if not RH.IsSecret(aura) and type(aura) == "table" then spellID = RH.Plain(aura.spellId) end
    if type(spellID) ~= "number" then
      unknown = true
    elseif ids[spellID] then
      local expiration = Expiration(aura)
      if not expiration or expiration > now then
        if not selected or RH.Plain(RH.Safe(AuraUtil and AuraUtil.DefaultAuraCompare, aura, selected)) == true then
          selected = aura
        end
      end
    end
  end
  if selected then return selected, "present" end
  return nil, unknown and "unknown" or "absent"
end

function RH.CDM.TrackAura(frame, entry, relayout)
  frame.cdmEntry = entry
  frame.cdmRelayout = relayout
  frame.cdmShowAuraIDs = RH.CDM.WhenAbsent(entry) == "show" and AuraIDs(entry) or nil
  frames[frame] = true
  RH.CDM.UpdateAura(frame)
end

function RH.CDM.UntrackAura(frame)
  frames[frame] = nil
  auraAlertExpirations[frame] = nil
  frame.cdmEntry = nil
  frame.cdmRelayout = nil
  frame.cdmShowAuraIDs = nil
  frame.cdmAuraActive = nil
  frame.hiddenByAura = nil
  SetAlertBorder(frame, false)
  SetActionGlow(frame, false)
end

local function UpdateAuraCooldown(cooldown, entry, aura, now, show)
  if not aura then
    Clear(cooldown)
    return
  end
  if aura.preview then
    local remaining = UsesTimerAlert(entry) and math.min(6, RH.CDM.TimerAlertSeconds(entry)) or 6
    cooldown:SetCooldown(now + remaining - 8, 8)
    return remaining
  end

  local expiration = Expiration(aura)
  local remaining = expiration and expiration - now
  local duration = RH.Plain(aura.duration)
  local auraID = RH.Plain(aura.auraInstanceID)
  local setDuration = cooldown.SetCooldownFromDurationObject
  local object
  if type(auraID) == "number" and C_UnitAuras and (setDuration or show) then
    object = RH.Safe(C_UnitAuras.GetAuraDuration, entry.unit or "target", auraID)
  end

  local readable = RH.Plain(object)
  if remaining == nil and readable and UsesTimerAlert(entry) then
    remaining = RH.Plain(RH.Safe(readable.GetRemainingDuration, readable))
    if show and type(remaining) == "number" then
      if type(duration) ~= "number" then duration = RH.Plain(RH.Safe(readable.GetTotalDuration, readable)) end
      if type(duration) == "number" and duration > 0 then
        if remaining <= 0 then
          Clear(cooldown)
          return remaining, true
        end
        expiration = now + remaining
      end
    end
  end

  if setDuration and (RH.IsSecret(object) or object) and pcall(setDuration, cooldown, object, true) then
    return remaining
  end
  if type(duration) == "number" and duration > 0 and expiration then
    cooldown:SetCooldown(expiration - duration, duration)
  else
    Clear(cooldown)
  end
  return remaining
end

function RH.CDM.UpdateAura(frame)
  local entry = frame.cdmEntry
  if not entry or not frame.spell then return end
  local whenAbsent = RH.CDM.WhenAbsent(entry)
  local show = whenAbsent == "show"
  local aura, presence
  local now = GetTime()
  if show then aura, presence = FindShowAura(entry, frame.cdmShowAuraIDs, now)
  else aura = Aura(entry) end
  local cfg = RH.db and RH.db.cooldown
  if cfg then
    if frame.cooldown.SetDrawSwipe then frame.cooldown:SetDrawSwipe(cfg.showSwipe) end
    if frame.cooldown.SetHideCountdownNumbers then frame.cooldown:SetHideCountdownNumbers(not cfg.showNumbers) end
  end
  local remaining, expired = UpdateAuraCooldown(frame.cooldown, entry, aura, now, show)
  local active = aura ~= nil and not expired
  if expired then presence = "absent" end
  local hidden = not active and whenAbsent == "hide"
  local alert = InAlertWindow(entry, remaining)
  if show then
    hidden = presence == "missingUnit" or (active and not alert)
    alert = alert or (presence == "absent" and UsesTimerAlert(entry))
  end
  local changed = frame.hiddenByAura ~= hidden
  frame.cdmAuraActive = active
  frame.hiddenByAura = hidden
  frame.texture:SetVertexColor(1, 1, 1)
  frame.texture:SetDesaturated(false)
  frame:SetAlpha((active or show) and 1 or 0.4)
  auraAlertExpirations[frame] = not RH.preview and UsesTimerAlert(entry)
    and type(remaining) == "number" and remaining > 0 and now + remaining or nil
  SetAuraEffects(frame, entry, alert, (show or active) and cfg and cfg.essentialSize or nil)
  if changed and frame.cdmRelayout then frame.cdmRelayout() end
end

local function FindNativeAlertAura(alert)
  -- Match the native filter and default sort using readable spell IDs.
  local auras = C_UnitAuras and RH.Safe(C_UnitAuras.GetUnitAuras, alert.unit, alert.filter)
  if type(auras) ~= "table" or RH.IsSecret(auras) then return end
  local selected
  for _, aura in ipairs(auras) do
    if RH.IsSecret(aura) then return end
    local spellID = RH.Plain(aura.spellId)
    if not spellID then return end
    if alert.ids[spellID] then
      if not selected then
        selected = aura
      else
        local precedes = RH.Plain(RH.Safe(AuraUtil and AuraUtil.DefaultAuraCompare, aura, selected))
        if precedes == nil then return end
        if precedes then selected = aura end
      end
    end
  end
  return selected
end

local function NativeAlertCurve(seconds)
  local step = Enum and Enum.LuaCurveType and Enum.LuaCurveType.Step
  if not (step and C_CurveUtil and C_CurveUtil.EvaluateColorValueFromBoolean) then return end
  local curve = C_CurveUtil.CreateCurve and C_CurveUtil.CreateCurve()
  if not curve then return end
  curve:SetType(step)
  curve:AddPoint(0, 1)
  -- A step changes at its point. Put the falling edge just above the threshold
  -- so the configured time is included even if the curve stores float points.
  local after = seconds * (1 + 2 ^ -23)
  if after < math.huge then curve:AddPoint(after, 0) end
  return curve
end

local function HideNativeTimerAlert(alert)
  RH.Safe(alert.overlay.Hide, alert.overlay)
  if alert.animation then RH.Safe(alert.animation.Stop, alert.animation) end
end

local function SetNativeAlertAlpha(alert, value)
  if pcall(alert.overlay.SetAlpha, alert.overlay, value) then return end
  alert.unavailable = true
  HideNativeTimerAlert(alert)
end

local function UpdateNativeAlertEffects(alert, now)
  local duration = alert.duration
  if duration and alert.curve then
    local active = RH.Safe(duration.IsActive, duration)
    local alpha = RH.Safe(duration.EvaluateRemainingDuration, duration, alert.curve)
    -- Keep the activity flag and curve result inside the client's alpha APIs.
    local value = RH.Safe(C_CurveUtil.EvaluateColorValueFromBoolean, active, alpha, 0)
    if RH.IsSecret(value) or type(value) == "number" then
      SetNativeAlertAlpha(alert, value)
      return
    end
  end
  local remaining = alert.expiration and alert.expiration - now
  SetNativeAlertAlpha(alert, InAlertWindow(alert.entry, remaining) and 1 or 0)
end

local function UpdateUnit(unit)
  for frame in pairs(frames) do
    if frame.cdmEntry and (not unit or (frame.cdmEntry.unit or "target") == unit) then RH.CDM.UpdateAura(frame) end
  end
  for _, alert in pairs(nativeTimerAlerts) do
    if not alert.unavailable and (not unit or unit == alert.unit) then
      local aura = RH.Safe(FindNativeAlertAura, alert)
      alert.expiration = aura and Expiration(aura)
      alert.duration = nil
      if aura and not alert.expiration and alert.curve then
        local instanceID = RH.Plain(aura.auraInstanceID)
        if type(instanceID) == "number" then
          local duration = RH.Safe(C_UnitAuras.GetAuraDuration, alert.unit, instanceID)
          alert.duration = RH.Plain(duration)
        end
      end
      UpdateNativeAlertEffects(alert, GetTime())
    end
  end
end

ticker:SetScript("OnUpdate", function(_, elapsed)
  elapsedTime = elapsedTime + elapsed
  if elapsedTime >= 0.2 then
    elapsedTime = 0
    UpdateUnit()
  elseif next(auraAlertExpirations) or next(nativeTimerAlerts) then
    -- Update visibility each frame without polling aura data each frame.
    local now = GetTime()
    local cfg = RH.db and RH.db.cooldown
    for frame, expiration in pairs(auraAlertExpirations) do
      local entry = frame.cdmEntry
      local remaining = expiration - now
      local alert = InAlertWindow(entry, remaining)
      if frame.cdmShowAuraIDs then
        if remaining <= 0 or (alert and frame.hiddenByAura) then RH.CDM.UpdateAura(frame) end
      else
        SetAuraEffects(frame, entry, alert, cfg and cfg.essentialSize)
        if remaining <= 0 then auraAlertExpirations[frame] = nil end
      end
    end
    for _, alert in pairs(nativeTimerAlerts) do
      if not alert.unavailable and (alert.expiration or alert.duration) then UpdateNativeAlertEffects(alert, now) end
    end
  end
end)
RH.On("PLAYER_TARGET_CHANGED", function() UpdateUnit("target") end)
RH.On("PLAYER_FOCUS_CHANGED", function() UpdateUnit("focus") end)
RH.On("UNIT_PET", function() UpdateUnit("pet") end)
RH.On("UNIT_AURA", function(_, unit)
  unit = RH.Plain(unit)
  if type(unit) == "string" then UpdateUnit(unit) end
end)

-- AuraContainer makes the presence and duration decisions inside Blizzard's
-- restricted code. Lua cannot reliably read either value on secret-aura clients.
local retired
local nativeContainers = setmetatable({}, {__mode = "k"})

local function ClearTimerAlertFallback(container)
  local alert = nativeTimerAlerts[container]
  if not alert then return end
  nativeTimerAlerts[container] = nil
  HideNativeTimerAlert(alert)
  RH.Safe(alert.overlay.ClearAllPoints, alert.overlay)
end

local function Retire(container)
  if not container then return end
  container:SetEnabled(false)
  nativeContainers[container] = nil
  ClearTimerAlertFallback(container)
  container:Hide()
  container:ClearAllPoints()
  if not retired then retired = CreateFrame("Frame") retired:Hide() end
  container:SetParent(retired)
end

local function NativeButton(button, size, entry)
  button:SetSize(size, size)
  button:EnableMouse(false)
  button.rhAuraBorderColor = RH.db.cooldown.auraBorderColors
    and RH.db.cooldown.auraBorderColors[entry.unit or "target"]
  RH.Style.CreateIcon(button)
  button:SetIcon(button.texture)
  button.cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
  button.cooldown:EnableMouse(false)
  if button.cooldown.SetDrawEdge then button.cooldown:SetDrawEdge(false) end
  RH.Style.ApplyIcon(button)
  local cfg = RH.db.cooldown
  if button.cooldown.SetDrawSwipe then button.cooldown:SetDrawSwipe(cfg.showSwipe) end
  if button.cooldown.SetHideCountdownNumbers then
    button.cooldown:SetHideCountdownNumbers(not cfg.showNumbers)
  end
  button:SetDurationCooldown(button.cooldown)
  if UsesActionGlow(entry) and button.AddAuraShownAnimation then
    local texture, animation = CreateActionGlow(button)
    SizeActionGlow(texture, size)
    -- The native button starts and stops the loop with its aura visibility.
    button:AddAuraShownAnimation(animation)
  end
end

local function NativeTimerTextAvailable()
  return Enum and Enum.DurationTextBindingProperty and Enum.DurationTextBindingProperty.RemainingDuration
    and Enum.LuaCurveType and Enum.LuaCurveType.Step and C_StringUtil and C_StringUtil.CreateNumericRuleFormatter
    and C_CurveUtil and C_CurveUtil.CreateColorCurve and CreateColor
    and C_DurationUtil and C_DurationUtil.CreateDurationTextBinding
end

local function NativeTimerTextOptions(seconds, alertText, idleText, expiredText)
  local property = Enum.DurationTextBindingProperty.RemainingDuration
  local points = {{threshold = 0, format = alertText}}
  -- The formatter switches at its breakpoint. Put the empty range just past the threshold.
  local after = seconds * (1 + 2 ^ -23)
  if after < math.huge then points[#points + 1] = {threshold = after, format = idleText} end
  local formatter = C_StringUtil.CreateNumericRuleFormatter()
  formatter:SetBreakpoints(points)
  local invisible = C_CurveUtil.CreateColorCurve()
  invisible:SetType(Enum.LuaCurveType.Step)
  invisible:AddPoint(0, CreateColor(0, 0, 0, 0))
  local binding = C_DurationUtil.CreateDurationTextBinding()
  binding:SetExpiredText(expiredText or idleText)
  binding:SetZeroDurationText(idleText)
  binding:SetUpdateInterval(0)
  return {
    binding = binding,
    textFormat = {formatString = "{}", components = {{property = property, formatter = formatter}}},
    textColor = {curve = invisible, property = property},
  }
end
RH.CDM.NativeTimerTextAvailable = NativeTimerTextAvailable
RH.CDM.NativeTimerTextOptions = NativeTimerTextOptions

local function BindNativeTimerAlert(button, size, entry)
  local glow = entry.timerAlertEffect == "actionGlow"
  if not (NativeTimerTextAvailable() and button.SetDurationText) then return false end
  if glow and not button.AddAuraShownAnimation then return false end
  local margin = math.ceil(size * 0.2) + 4
  local fontSize = 64
  local fill = string.rep("W", math.ceil((size + 2 * margin) / (fontSize / 2)) + 1)
  local text = button:CreateFontString(nil, "BACKGROUND")
  text:SetFont(STANDARD_TEXT_FONT, fontSize, "")
  text:SetWordWrap(false)
  text:SetWidth(0)
  text:SetJustifyH("LEFT")
  text:SetPoint("LEFT", button, "LEFT", -margin, 0)

  local clip = CreateFrame("Frame", nil, button, layoutTemplate)
  clip:Hide()
  clip:SetClipsChildren(true)
  if clip.SetRoundLayoutToNearestPixel then clip:SetRoundLayoutToNearestPixel(true) end
  clip:SetFrameLevel(button.cooldown:GetFrameLevel() + 1)
  local artwork = CreateFrame("Frame", nil, clip)
  artwork:SetAllPoints(button)
  local animation
  if glow then
    local texture
    texture, animation = CreateActionGlow(artwork)
    SizeActionGlow(texture, size)
  else
    PrepareAlertBorder(artwork, true)
  end
  -- Blizzard sizes this clip through the formatted text. Lua never reads the timer or the width.
  clip:SetPoint("LEFT", text, "LEFT")
  clip:SetPoint("RIGHT", text, "RIGHT")
  clip:SetPoint("TOP", button, "TOP", 0, margin)
  clip:SetPoint("BOTTOM", button, "BOTTOM", 0, -margin)
  button:SetDurationText(text, NativeTimerTextOptions(RH.CDM.TimerAlertSeconds(entry), fill, ""))
  if animation then
    button:AddAuraShownAnimation(animation)
    animation:Play()
  end
  clip:Show()
  return true
end

local function CreateTimerAlertFallback(container, parent, anchor, size, entry, ids)
  -- Keep alpha updates off AuraButton descendants, which can become forbidden.
  local overlay = CreateFrame("Frame", nil, parent, layoutTemplate)
  overlay:Hide()
  overlay:SetSize(size, size)
  overlay:SetFrameLevel(container:GetFrameLevel() + 3)
  overlay:EnableMouse(false)
  overlay:SetAlpha(0)
  local animation
  if entry.timerAlertEffect == "actionGlow" then
    local texture
    texture, animation = CreateActionGlow(overlay)
    SizeActionGlow(texture, size)
  else
    PrepareAlertBorder(overlay, true)
  end
  if not pcall(overlay.SetPoint, overlay, "TOPLEFT", anchor, "TOPLEFT", 0, 0) then return end
  if animation then animation:Play() end
  overlay:Show()
  nativeTimerAlerts[container] = {overlay = overlay, animation = animation, entry = entry,
    curve = RH.Safe(NativeAlertCurve, RH.CDM.TimerAlertSeconds(entry)),
    unit = entry.unit or "target", filter = AuraFilter(entry), ids = ids}
end

local function InitializeNativeTimerAlert(button, container, parent, anchor, size, entry, ids)
  if not UsesTimerAlert(entry) then return end
  local ok, bound = pcall(BindNativeTimerAlert, button, size, entry)
  if ok and bound then
    ClearTimerAlertFallback(container)
  elseif not nativeTimerAlerts[container] then
    CreateTimerAlertFallback(container, parent, anchor, size, entry, ids)
  end
end

local function NativeEffectSignature(entry)
  if UsesTimerAlert(entry) then
    return (entry.timerAlertEffect == "actionGlow" and "actionGlow" or "border") .. ":" .. RH.CDM.TimerAlertSeconds(entry)
  end
  return UsesActionGlow(entry) and "glow" or "none"
end

local function NativeLayoutAvailable()
  return CustomAuraContainerAuraProcessingPolicy ~= nil
    and C_UnitAuras ~= nil and AnchorUtil ~= nil
    and AnchorUtil.FlowLayoutAxis ~= nil and AnchorUtil.FlowDirection ~= nil
end

function RH.CDM.NativeAvailable()
  return not RH.preview and NativeLayoutAvailable()
end

local function NativeShow(entry)
  -- A helpful aura on the player is always eligible for native spell-ID matching.
  return RH.CDM.WhenAbsent(entry) == "show" and entry.unit == "player" and entry.auraKind == "buff"
    and (not UsesTimerAlert(entry) or NativeTimerTextAvailable())
end

function RH.CDM.UsesNativeAuraGroup(entry, which)
  return entry.mode == "aura" and RH.CDM.NativeAvailable()
    and (RH.CDM.WhenAbsent(entry) == "hide" or (which == "essential" and NativeShow(entry)))
end

function RH.CDM.EssentialIconTemplate(which)
  -- A fixed icon created in preview can be reused in the native layout.
  if which == "essential" and NativeLayoutAvailable() then return layoutTemplate end
end

local function NativeStyleSignature()
  local style, cfg = RH.db.style, RH.db.cooldown
  local parts = {
    tostring(style.iconShape), tostring(style.iconZoom), tostring(style.iconOverlay),
    tostring(style.ownIconBorder), tostring(style.iconBorderSize), tostring(style.borderSize),
    table.concat(style.iconBorderColor or {}, ","), table.concat(style.borderColor or {}, ","),
    table.concat(style.backdropColor or {}, ","),
    tostring(style.swipeAlpha), tostring(cfg.showSwipe), tostring(cfg.showNumbers)}
  for _, unit in ipairs({"target", "focus", "player", "pet"}) do
    parts[#parts + 1] = table.concat(cfg.auraBorderColors and cfg.auraBorderColors[unit] or {}, ",")
  end
  return table.concat(parts, ":")
end

-- Each configured aura is one group member. Blizzard lays out only present
-- members and changes the container's size without a Lua visibility check.
function RH.CDM.SetNativeAuraGroups(row, entries, size, gap, width, growth)
  local signatures, units, groups = {}, {}, {}
  for _, entry in ipairs(entries) do
    local unit = entry.unit or "target"
    if not groups[unit] then groups[unit] = {} units[#units + 1] = unit end
    groups[unit][#groups[unit] + 1] = entry
    signatures[#signatures + 1] = table.concat({unit, entry.auraID or entry.spellID,
      entry.auraKind or "debuff", entry.caster or "mine"}, ":")
  end
  local signature = table.concat(signatures, "|") .. "/" .. size .. "/" .. gap
    .. "/" .. width .. "/" .. growth .. "/" .. NativeStyleSignature()
  if row.nativeSignature == signature then return end
  for _, container in ipairs(row.nativeContainers or {}) do Retire(container) end
  row.nativeContainers, row.nativeSignature = {}, signature
  if #entries == 0 or not RH.CDM.NativeAvailable() then return end
  local offset = gap
  for _, unit in ipairs(units) do
    local container = CreateFrame("AuraContainer", nil, row.nativeParent or RH.hud,
      "CustomAuraContainerTemplate, DisableUntrustedLayoutScriptsTemplate")
    container:SetEnabled(false)
    container:SetAuraProcessingPolicy(CustomAuraContainerAuraProcessingPolicy.None)
    container:SetSize(width, size)
    container:ClearAllPoints()
    if growth == "up" then
      container:SetPoint("BOTTOMLEFT", row.holder, "TOPLEFT", 0, offset)
    else
      container:SetPoint("TOPLEFT", row.holder, "BOTTOMLEFT", 0, -offset)
    end
    for index, entry in ipairs(groups[unit]) do
      local configured = entry
      local key = "Vigil" .. index
      container:AddAuraGroup(key, AuraFilter(configured), {
        maxFrameCount = 1,
        candidateFilters = {includeSpellIDs = AuraIDs(configured)},
        layout = {elementWidth = size, elementHeight = size,
          elementSpacing = gap, lineSpacing = gap, layoutIndex = index},
        initializeFrame = function(button) NativeButton(button, size, configured) end,
      })
    end
    container:SetUnit(unit)
    nativeContainers[container] = unit
    container:SetEnabled(true)
    container:Show()
    row.nativeContainers[#row.nativeContainers + 1] = container
    -- Different unit tokens require different containers. Reserve their
    -- maximum span; each unit's own members still close gaps dynamically.
    offset = offset + size * #groups[unit] + gap * (#groups[unit] - 1) + gap
  end
end

-- Essential uses two parallel chains. The visible one advances by a full
-- icon step for a present aura; the hidden one advances by half a step in
-- the opposite direction. Blizzard changes both native widths in combat,
-- so the visible chain starts half its live length left of the HUD centre.
-- No Lua code inspects those secret widths or aura presence.
local function FlowFrame(parent)
  local frame = CreateFrame("Frame", nil, parent, layoutTemplate)
  frame:EnableMouse(false)
  if frame.SetRoundLayoutToNearestPixel then frame:SetRoundLayoutToNearestPixel(false) end
  return frame
end

local function NewFlowAuraContainer(parent, elementWidth, size, growsLeft)
  local container = CreateFrame("AuraContainer", nil, parent,
    "CustomAuraContainerTemplate, " .. layoutTemplate)
  container:EnableMouse(false)
  container:SetEnabled(false)
  container:SetAuraProcessingPolicy(CustomAuraContainerAuraProcessingPolicy.None)
  container:SetSize(1, size)
  container:SetFlowLayoutAxis(AnchorUtil.FlowLayoutAxis.Horizontal)
  container:SetFlowLayoutAnchorPoint(growsLeft and "TOPRIGHT" or "TOPLEFT")
  container:SetFlowLayoutGrowthDirection(growsLeft and AnchorUtil.FlowDirection.Left
    or AnchorUtil.FlowDirection.Right, AnchorUtil.FlowDirection.Down)
  container:SetFlowLayoutPadding(0, 0, 0, 0)
  container:SetFlowLayoutMaximumLineSize(elementWidth + size + 2)
  if container.SetRoundLayoutToNearestPixel then container:SetRoundLayoutToNearestPixel(false) end
  return container
end

local function EnableFlowAura(container, entry)
  container:SetUnit(entry.unit or "target")
  nativeContainers[container] = entry.unit or "target"
  container:SetEnabled(true)
  container:Show()
end

local function BuildFlowAura(member, parent, elementWidth, size, shadow)
  local container = NewFlowAuraContainer(parent, elementWidth, size, shadow)
  member[shadow and "shadowAura" or "visibleAura"] = container
  local entry = member.entry
  local ids = AuraIDs(entry)
  container:AddAuraGroup("Vigil", AuraFilter(entry), {
    maxFrameCount = 1,
    candidateFilters = {includeSpellIDs = ids},
    layout = {elementWidth = elementWidth, elementHeight = size,
      elementSpacing = 0, lineSpacing = 0},
    initializeFrame = function(button)
      if shadow then
        button:SetSize(1, 1)
        button:SetAlpha(0)
        button:EnableMouse(false)
      else
        NativeButton(button, size, entry)
        InitializeNativeTimerAlert(button, container, parent, container, size, entry, ids)
      end
    end,
  })
  EnableFlowAura(container, entry)
end

local function BindShowCountdown(button, clip, artwork)
  if not button.SetDurationCooldown then return end
  local timerClip = FlowFrame(button)
  timerClip:SetAllPoints(clip)
  timerClip:SetClipsChildren(true)
  local timer = CreateFrame("Cooldown", nil, timerClip, "CooldownFrameTemplate, " .. layoutTemplate)
  timer:SetAllPoints(artwork.texture)
  timer:EnableMouse(false)
  if timer.SetDrawEdge then timer:SetDrawEdge(false) end
  local cfg = RH.db.cooldown
  if timer.SetDrawSwipe then timer:SetDrawSwipe(cfg.showSwipe) end
  if timer.SetHideCountdownNumbers then timer:SetHideCountdownNumbers(not cfg.showNumbers) end
  button:SetDurationCooldown(timer)
end

local function AddShowThreshold(span, parent, entry, ids, start, opposite, direction, advance, clip, artwork)
  local container = CreateFrame("AuraContainer", nil, parent, "CustomAuraContainerTemplate, " .. layoutTemplate)
  span.timer = container
  container:SetEnabled(false)
  container:EnableMouse(false)
  container:SetAuraProcessingPolicy(CustomAuraContainerAuraProcessingPolicy.None)
  container:SetPoint(start, span.edge, start)

  local edge = FlowFrame(parent)
  span.timerEdge = edge
  edge:SetSize(1, 1)
  edge:SetPoint(start, span.edge, start)
  container:AddAuraSlot("Vigil", AuraFilter(entry), {
    candidateFilters = {includeSpellIDs = ids},
    templateNames = {layoutTemplate},
    initializeFrame = function(button)
      button:EnableMouse(false)
      button:SetSize(1, 1)
      if button.SetDurationText then
        local text = button:CreateFontString(nil, "BACKGROUND")
        text:SetFont(STANDARD_TEXT_FONT, 32, "")
        text:SetWordWrap(false)
        text:SetWidth(0)
        text:SetJustifyH(direction > 0 and "LEFT" or "RIGHT")
        -- Both strings have a valid width. Subtract the idle width so only the alert adds space.
        text:SetText("WW")
        local alertWidth = text:GetStringWidth()
        text:SetText("W")
        local idleWidth = text:GetStringWidth()
        if alertWidth > idleWidth then
          local scale = advance / (alertWidth - idleWidth)
          text:SetScale(scale)
          text:SetPoint(start, button, start)
          -- The expired text keeps the slot open until the native group removes the aura.
          local ok = pcall(button.SetDurationText, button, text,
            NativeTimerTextOptions(RH.CDM.TimerAlertSeconds(entry), "WW", "W", "WW"))
          if ok then
            edge:SetPoint(start, text, opposite, -direction * idleWidth * scale, 0)
            if clip then RH.Safe(BindShowCountdown, button, clip, artwork) end
          end
        end
      end
      button:SetPoint(start, span.edge, start)
    end,
  })
  EnableFlowAura(container, entry)
  return edge
end

local function BuildShowSpan(member, key, parent, input, point, offset, advance, size, shadow, clip, artwork)
  local span = {}
  member[key] = span
  local direction = shadow and -1 or 1
  local start, opposite = shadow and "TOPRIGHT" or "TOPLEFT", shadow and "TOPLEFT" or "TOPRIGHT"
  local container = NewFlowAuraContainer(parent, advance + 1, size, not shadow)
  span.container = container
  -- The container grows back toward the input when the aura is present.
  container:SetPoint(opposite, input, point, offset + direction * advance, 0)
  span.edge = FlowFrame(parent)
  span.edge:SetSize(1, 1)
  span.edge:SetPoint(start, container, start, direction, 0)
  local entry, ids = member.entry, AuraIDs(member.entry)
  container:AddAuraGroup("Vigil", AuraFilter(entry), {
    maxFrameCount = 1,
    candidateFilters = {includeSpellIDs = ids},
    layout = {elementWidth = advance + 1, elementHeight = size, elementSpacing = 0, lineSpacing = 0},
    initializeFrame = function(button)
      button:SetAlpha(0)
      button:EnableMouse(false)
    end,
  })
  EnableFlowAura(container, entry)
  if UsesTimerAlert(entry) then
    return AddShowThreshold(span, parent, entry, ids, start, opposite, direction, advance, clip, artwork), start
  end
  return span.edge, start
end

local function BuildShowArtwork(member, parent, input, point, offset, size)
  local margin = math.ceil(size * 0.2) + 4
  local clip = FlowFrame(parent)
  member.showArtworkClip = clip
  clip:SetClipsChildren(true)
  local artwork = RH.NewIcon(clip, size, layoutTemplate)
  member.showArtwork = artwork
  artwork:EnableMouse(false)
  local entry = member.entry
  artwork.rhAuraBorderColor = RH.db.cooldown.auraBorderColors
    and RH.db.cooldown.auraBorderColors[entry.unit]
  RH.Style.ApplyIcon(artwork)
  artwork.texture:SetTexture(RH.SpellIcon(entry.spellID))
  SetAuraEffects(artwork, entry, UsesTimerAlert(entry), size)
  artwork:SetPoint("TOPLEFT", input, point, offset, 0)
  local edge = BuildShowSpan(member, "showClip", parent, input, point, offset - margin, size + 2 * margin, size,
    false, clip, artwork)
  clip:SetPoint("TOPLEFT", input, point, offset - margin, margin)
  clip:SetPoint("BOTTOMRIGHT", edge, "TOPLEFT", 0, -size - margin)
end

local function RefreshFlow(row, flow, isVisible)
  local step, half = flow.size + flow.gap, (flow.size + flow.gap) / 2
  for _, member in ipairs(flow.members) do
    if member.frame then
      local show = member.frame.spell and not member.frame.hiddenByAura
        and (not isVisible or isVisible(member.frame))
      -- Like native containers, spacers keep one unit for a valid anchor.
      -- The outgoing anchors subtract that unit from the row's advance.
      member.carrier:SetWidth(1 + (show and step or 0))
      member.shadowFrame:SetWidth(1 + (show and half or 0))
      member.frame:SetShown(show and true or false)
    end
  end
  row.holder:SetShown(#flow.members > 0)
  row.holder:SetSize(RH.db.width, flow.size)
end

local function ClearFlowFrame(frame)
  if not frame then return end
  frame:ClearAllPoints()
  frame:Hide()
end

local function ClearShowSpan(span)
  if not span then return end
  ClearFlowFrame(span.timerEdge)
  Retire(span.timer)
  ClearFlowFrame(span.edge)
  Retire(span.container)
end

local function ClearFlow(flow)
  -- Release dependents before the frames they are anchored to.
  for index = #flow.members, 1, -1 do
    local member = flow.members[index]
    if member.carrier then member.frame:ClearAllPoints() end
    ClearFlowFrame(member.carrier)
    Retire(member.visibleAura)
    if member.showArtwork then SetAuraEffects(member.showArtwork, member.entry, false) end
    ClearFlowFrame(member.showArtwork)
    ClearFlowFrame(member.showArtworkClip)
    ClearShowSpan(member.showClip)
    ClearShowSpan(member.showVisible)
  end
  ClearFlowFrame(flow.start)
  for index = #flow.members, 1, -1 do
    local member = flow.members[index]
    ClearFlowFrame(member.shadowFrame)
    Retire(member.shadowAura)
    ClearShowSpan(member.showShadow)
  end
  ClearFlowFrame(flow.center)
end

local function AnchorFlow(row, flow, specs)
  if #specs == 0 then return end
  local size, gap = flow.size, flow.gap
  flow.center = FlowFrame(row.holder)
  flow.center:SetSize(1, 1)
  flow.center:SetPoint("TOP", row.holder, "TOP", 0, 0)
  flow.start = FlowFrame(row.holder)
  flow.start:SetSize(1, 1)
  local half = (size + gap) / 2
  local previous, point, offset = flow.center, "TOP", 0
  for _, spec in ipairs(specs) do
    local member = {frame = spec.frame, entry = spec.entry}
    flow.members[#flow.members + 1] = member
    if spec.frame then
      member.shadowFrame = FlowFrame(row.holder)
      member.shadowFrame:SetSize(half + 1, 1)
      member.shadowFrame:SetPoint("TOPRIGHT", previous, point, offset, 0)
      previous, point, offset = member.shadowFrame, "TOPLEFT", 1
    elseif NativeShow(member.entry) then
      previous, point = BuildShowSpan(member, "showShadow", row.holder, previous, point, offset, half, size, true)
      offset = 0
    else
      BuildFlowAura(member, row.holder, half + 1, size, true)
      member.shadowAura:SetPoint("TOPRIGHT", previous, point, offset, 0)
      previous, point, offset = member.shadowAura, "TOPLEFT", 1
    end
  end
  -- The native step includes the configured trailing gap. Moving the start
  -- right by half that gap centres the visible artwork rather than the step.
  flow.start:SetPoint("TOPLEFT", previous, point, offset + gap / 2, 0)
  previous, point, offset = flow.start, "TOPLEFT", 0
  for _, member in ipairs(flow.members) do
    if member.frame then
      member.carrier = FlowFrame(row.holder)
      member.carrier:SetSize(size + gap + 1, size)
      member.carrier:SetPoint("TOPLEFT", previous, point, offset, 0)
      member.frame:ClearAllPoints()
      member.frame:SetPoint("TOPLEFT", member.carrier, "TOPLEFT", 0, 0)
      previous, point, offset = member.carrier, "TOPRIGHT", -1
    elseif NativeShow(member.entry) then
      BuildShowArtwork(member, row.holder, previous, point, offset, size)
      previous, point = BuildShowSpan(member, "showVisible", row.holder, previous, point, offset, size + gap, size, false)
      offset = 0
    else
      BuildFlowAura(member, row.holder, size + gap + 1, size, false)
      member.visibleAura:SetPoint("TOPLEFT", previous, point, offset, 0)
      previous, point, offset = member.visibleAura, "TOPRIGHT", -1
    end
  end
end

function RH.CDM.SetEssentialFlow(row, specs, size, gap)
  local parts = {tostring(size), tostring(gap), NativeStyleSignature()}
  for _, spec in ipairs(specs) do
    local entry = spec.entry
    parts[#parts + 1] = table.concat({spec.frame and "fixed" or "aura",
      tostring(spec.frame), tostring(entry.spellID), tostring(entry.auraID),
      tostring(entry.unit), tostring(entry.auraKind), tostring(entry.caster),
      RH.CDM.WhenAbsent(entry), spec.frame and "fixed" or NativeEffectSignature(entry)}, ":")
  end
  local signature = table.concat(parts, "|")
  if row.essentialFlow and row.essentialFlow.signature == signature then
    RefreshFlow(row, row.essentialFlow)
    return
  end
  local old = row.pendingEssentialFlow or row.essentialFlow
  if old then ClearFlow(old) end

  local flow = {signature = signature, members = {}, size = size, gap = gap}
  -- Keep failed builds available for cleanup without letting refresh reuse them.
  row.essentialFlow, row.pendingEssentialFlow = nil, flow
  AnchorFlow(row, flow, specs)
  RefreshFlow(row, flow)
  row.essentialFlow, row.pendingEssentialFlow = flow, nil
end

function RH.CDM.RefreshEssentialFlow(row, isVisible)
  local flow = row and row.essentialFlow
  if flow then RefreshFlow(row, flow, isVisible) end
end

function RH.CDM.ClearNativeAuraSlot(frame)
  Retire(frame.nativeAuraSlot)
  frame.nativeAuraSlot, frame.nativeAuraSignature = nil, nil
end

-- A fixed dim slot remains in the normal row. The native aura button draws
-- over it only while the matching aura is present.
function RH.CDM.TrackNativeAuraSlot(frame, entry, size)
  frame.cdmEntry = entry
  local signature = table.concat({entry.unit or "target", entry.auraID or entry.spellID,
    entry.auraKind or "debuff", entry.caster or "mine", size,
    NativeEffectSignature(entry), NativeStyleSignature()}, ":")
  if frame.nativeAuraSignature == signature then return end
  RH.CDM.ClearNativeAuraSlot(frame)
  local container = CreateFrame("AuraContainer", nil, frame, "CustomAuraContainerTemplate")
  container:SetSize(size, size)
  container:SetAllPoints(frame)
  container:SetEnabled(false)
  container:SetAuraProcessingPolicy(CustomAuraContainerAuraProcessingPolicy.None)
  local ids = AuraIDs(entry)
  container:AddAuraSlot("Vigil", AuraFilter(entry), {
    candidateFilters = {includeSpellIDs = ids},
    initializeFrame = function(button)
      NativeButton(button, size, entry)
      button:ClearAllPoints()
      button:SetPoint("CENTER", container, "CENTER")
      InitializeNativeTimerAlert(button, container, frame, frame, size, entry, ids)
    end,
  })
  container:SetUnit(entry.unit or "target")
  nativeContainers[container] = entry.unit or "target"
  container:SetEnabled(true)
  container:Show()
  frame.nativeAuraSlot, frame.nativeAuraSignature = container, signature
end

local function RefreshNativeUnit(unit)
  for container, watched in pairs(nativeContainers) do
    if watched == unit and container.UpdateAllAuras then
      pcall(container.UpdateAllAuras, container)
    end
  end
end
RH.On("PLAYER_TARGET_CHANGED", function() RefreshNativeUnit("target") end)
RH.On("PLAYER_FOCUS_CHANGED", function() RefreshNativeUnit("focus") end)
RH.On("UNIT_PET", function() RefreshNativeUnit("pet") end)
