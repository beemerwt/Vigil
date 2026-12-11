local _, RH = ...
if not RH.isPaladin then return end

local seals = {
  {key = "righteousness", label = "Seal of Righteousness", rgb = {255, 211, 77},
    ids = {20154, 21084, 20287, 20288, 20289, 20290, 20291, 20292, 20293}},
  {key = "crusader", label = "Seal of the Crusader", rgb = {255, 150, 61},
    ids = {21082, 20162, 20305, 20306, 20307, 20308}},
  {key = "fury", label = "Seal of Fury", rgb = {239, 68, 68},
    ids = {1311649, 1311656, 20163, 20419, 20421, 20422, 20423}},
  {key = "command", label = "Seal of Command", rgb = {192, 132, 252},
    ids = {20375, 20915, 20918, 20919, 20920}},
  {key = "justice", label = "Seal of Justice", rgb = {224, 224, 224},
    ids = {20164}},
  {key = "light", label = "Seal of Light", rgb = {101, 221, 128},
    ids = {20165, 20347, 20348, 20349}},
  {key = "wisdom", label = "Seal of Wisdom", rgb = {69, 154, 255},
    ids = {20166, 20356, 20357}},
}
RH.PaladinSeals = seals

local DEFAULT_GLOW_THRESHOLD = 2
RH.defaults.paladinSeal = {enabled = true, height = 3, colors = {}, actionGlow = false,
  glowThreshold = DEFAULT_GLOW_THRESHOLD}
for _, seal in ipairs(seals) do
  local r, g, b = unpack(seal.rgb)
  RH.defaults.paladinSeal.colors[seal.key] = {r / 255, g / 255, b / 255, 1}
end

local Timer = {}
RH.PaladinSealTimer = Timer

local track, live, preview, hasNative
local bars = {}
local alertHost, hasNativeAlert, alertButton, alertText, boundThreshold
local previewGlow, previewPulse

function Timer.ValidGlowThreshold(seconds)
  return type(seconds) == "number" and seconds > 0 and seconds < math.huge
end

function Timer.GlowThreshold()
  local seconds = RH.db.paladinSeal.glowThreshold
  return Timer.ValidGlowThreshold(seconds) and seconds or DEFAULT_GLOW_THRESHOLD
end

local function ColorBar(bar, key)
  bar:GetStatusBarTexture():SetTexture(track.rhBarTexture)
  bar:SetStatusBarColor(unpack(RH.db.paladinSeal.colors[key], 1, 4))
end

local function NewFill(parent, key)
  local bar = CreateFrame("StatusBar", nil, parent)
  bar:SetAllPoints(parent)
  bar:SetStatusBarTexture(track.rhBarTexture)
  bar:SetMinMaxValues(0, 1)
  bar:SetValue(0)
  ColorBar(bar, key)
  return bar
end

local function BuildSlots()
  local direction = Enum and Enum.StatusBarTimerDirection and Enum.StatusBarTimerDirection.RemainingTime
  local policy = CustomAuraContainerAuraProcessingPolicy
  if not direction or not policy then return end
  local container = CreateFrame("AuraContainer", nil, live, "CustomAuraContainerTemplate")
  container:EnableMouse(false)
  container:SetEnabled(false)
  container:SetAllPoints(live)
  container:SetAuraProcessingPolicy(policy.None)
  for _, seal in ipairs(seals) do
    local key = seal.key
    local ids = {}
    for _, id in ipairs(seal.ids) do ids[id] = true end
    container:AddAuraSlot("VigilPaladinSeal_" .. key, "HELPFUL", {
      candidateFilters = {includeSpellIDs = ids},
      initializeFrame = function(button)
        if not button.SetDurationBar then return end
        button:EnableMouse(false)
        button:ClearAllPoints()
        button:SetAllPoints(live)
        local bar = NewFill(button, key)
        -- The native bar value is display-only, including in protected combat.
        if pcall(button.SetDurationBar, button, bar, {direction = direction}) then
          bars[key] = bar
        end
      end,
    })
  end
  container:SetUnit("player")
  container:SetEnabled(true)
  container:Show()
  return true
end

local function UpdateVisibility()
  if not track then return end
  local enabled = RH.db.enabled and RH.db.paladinSeal.enabled
  local showAlert = enabled and RH.db.paladinSeal.actionGlow == true
  local showPreview = enabled and RH.preview == true
  track:SetShown(enabled)
  live:SetAlpha(enabled and hasNative and not RH.preview and 1 or 0)
  preview:SetShown(showPreview)
  alertHost:SetAlpha(showAlert and hasNativeAlert and not RH.preview
    and boundThreshold == Timer.GlowThreshold() and 1 or 0)
  local showPreviewGlow = showAlert and showPreview
  if previewGlow:IsShown() ~= showPreviewGlow then
    previewGlow:SetShown(showPreviewGlow)
    if showPreviewGlow then previewPulse:Play() else previewPulse:Stop() end
  end
end

local GLOW_OUTSET, GLOW_MARGIN = 2, 4
local ALERT_TEXT = string.rep("W", 64)

local function CreateGlow(parent)
  local glow = CreateFrame("Frame", nil, parent)
  glow:SetPoint("TOPLEFT", track, "TOPLEFT", -GLOW_OUTSET, GLOW_OUTSET)
  glow:SetPoint("BOTTOMRIGHT", track, "BOTTOMRIGHT", GLOW_OUTSET, -GLOW_OUTSET)
  for _, edge in ipairs({
    {"TOPLEFT", "TOPRIGHT", true}, {"BOTTOMLEFT", "BOTTOMRIGHT", true},
    {"TOPLEFT", "BOTTOMLEFT"}, {"TOPRIGHT", "BOTTOMRIGHT"},
  }) do
    local texture = glow:CreateTexture(nil, "OVERLAY")
    texture:SetColorTexture(1, 0.72, 0.19)
    texture:SetPoint(edge[1], glow, edge[1])
    texture:SetPoint(edge[2], glow, edge[2])
    if edge[3] then texture:SetHeight(2) else texture:SetWidth(2) end
  end
  local pulse = glow:CreateAnimationGroup()
  pulse:SetLooping("REPEAT")
  for index, alpha in ipairs({0.35, 1}) do
    local animation = pulse:CreateAnimation("Alpha")
    animation:SetOrder(index)
    animation:SetDuration(0.45)
    animation:SetFromAlpha(index == 1 and 1 or 0.35)
    animation:SetToAlpha(alpha)
  end
  return glow, pulse
end

local function BindAlert(seconds)
  if not alertButton or boundThreshold == seconds then return end
  boundThreshold = nil
  local ok = pcall(function()
    alertButton:SetDurationText(alertText, RH.CDM.NativeTimerTextOptions(seconds, ALERT_TEXT, ""))
  end)
  if ok then boundThreshold = seconds end
end

local function BuildAlertSlot()
  local policy = CustomAuraContainerAuraProcessingPolicy
  if not (policy and RH.CDM and RH.CDM.NativeTimerTextAvailable and RH.CDM.NativeTimerTextAvailable()) then return end
  local ids = {}
  for _, seal in ipairs(seals) do
    for _, id in ipairs(seal.ids) do ids[id] = true end
  end
  local container = CreateFrame("AuraContainer", nil, alertHost, "CustomAuraContainerTemplate")
  container:EnableMouse(false)
  container:SetEnabled(false)
  container:SetAllPoints(alertHost)
  container:SetAuraProcessingPolicy(policy.None)
  container:AddAuraSlot("VigilPaladinSealAlert", "HELPFUL", {
    candidateFilters = {includeSpellIDs = ids},
    initializeFrame = function(button)
      if not (button.SetDurationText and button.AddAuraShownAnimation) then return end
      button:EnableMouse(false)
      button:ClearAllPoints()
      button:SetAllPoints(alertHost)
      local text = button:CreateFontString(nil, "BACKGROUND")
      text:SetFont(STANDARD_TEXT_FONT, 64, "")
      text:SetWordWrap(false)
      text:SetWidth(0)
      text:SetJustifyH("LEFT")
      text:SetPoint("LEFT", button, "LEFT", -GLOW_MARGIN, 0)
      local clip = CreateFrame("Frame", nil, button, "DisableUntrustedLayoutScriptsTemplate")
      clip:SetClipsChildren(true)
      clip:SetPoint("LEFT", text, "LEFT")
      clip:SetPoint("RIGHT", text, "RIGHT")
      clip:SetPoint("TOP", button, "TOP", 0, GLOW_MARGIN)
      clip:SetPoint("BOTTOM", button, "BOTTOM", 0, -GLOW_MARGIN)
      local _, pulse = CreateGlow(clip)
      button:AddAuraShownAnimation(pulse)
      pulse:Play()
      alertButton, alertText = button, text
      -- The client controls the clip width through text. Lua never reads it.
      BindAlert(Timer.GlowThreshold())
      UpdateVisibility()
    end,
  })
  container:SetUnit("player")
  container:SetEnabled(true)
  container:Show()
  return true
end

function Timer.Create(parent)
  track = CreateFrame("StatusBar", nil, parent)
  RH.Style.ApplyBar(track)
  track:SetMinMaxValues(0, 1)
  track:SetValue(0)
  live = CreateFrame("Frame", nil, track)
  live:SetAlpha(0)
  preview = NewFill(track, "righteousness")
  preview:SetValue(0.5)
  preview:Hide()
  alertHost = CreateFrame("Frame", nil, track)
  alertHost:SetAllPoints(track)
  alertHost:SetFrameLevel(track:GetFrameLevel() + 4)
  alertHost:SetAlpha(0)
  previewGlow, previewPulse = CreateGlow(track)
  previewGlow:SetFrameLevel(alertHost:GetFrameLevel())
  previewGlow:Hide()
  hasNative = RH.Safe(BuildSlots)
  hasNativeAlert = RH.Safe(BuildAlertSlot)
  return track
end

function Timer.Layout()
  track:SetSize(RH.db.width, RH.db.paladinSeal.height)
  local inset = RH.Style.ApplyBar(track)
  for _, layer in ipairs({live, preview}) do
    layer:ClearAllPoints()
    layer:SetPoint("TOPLEFT", track, "TOPLEFT", inset, -inset)
    layer:SetPoint("BOTTOMRIGHT", track, "BOTTOMRIGHT", -inset, inset)
  end
  ColorBar(preview, "righteousness")
  for key, bar in pairs(bars) do pcall(ColorBar, bar, key) end
  if RH.db.paladinSeal.actionGlow then BindAlert(Timer.GlowThreshold()) end
  UpdateVisibility()
end

RH.AddRefresh(UpdateVisibility)
