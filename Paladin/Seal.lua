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

RH.defaults.paladinSeal = {enabled = true, colors = {}}
for _, seal in ipairs(seals) do
  local r, g, b = unpack(seal.rgb)
  RH.defaults.paladinSeal.colors[seal.key] = {r / 255, g / 255, b / 255, 1}
end

local host
local artworkBySeal = {}

local function ApplyArtwork(key, artwork)
  local bar = RH.healthBar
  local currentFill = bar:GetStatusBarTexture()
  if currentFill ~= artwork.fill then
    artwork.tint:ClearAllPoints()
    artwork.tint:SetAllPoints(currentFill)
    artwork.fill = currentFill
  end
  artwork.tint:SetTexture(bar.rhBarTexture)
  artwork.tint:SetVertexColor(unpack(RH.db.paladinSeal.colors[key], 1, 4))
end

local function BuildSlot(parent, bar)
  local container = CreateFrame("AuraContainer", nil, parent, "CustomAuraContainerTemplate")
  container:EnableMouse(false)
  container:SetEnabled(false)
  container:SetAllPoints(parent)
  container:SetAuraProcessingPolicy(CustomAuraContainerAuraProcessingPolicy.None)
  -- Each seal's native button can show its color without Lua reading the active aura.
  for _, seal in ipairs(seals) do
    local key = seal.key
    local ids = {}
    for _, id in ipairs(seal.ids) do ids[id] = true end
    container:AddAuraSlot("VigilPaladinSeal_" .. key, "HELPFUL", {
      candidateFilters = {includeSpellIDs = ids},
      initializeFrame = function(button)
        button:EnableMouse(false)
        button:SetFrameLevel(bar:GetFrameLevel() + 2)
        button:ClearAllPoints()
        button:SetAllPoints(parent)
        local artwork = {tint = button:CreateTexture(nil, "ARTWORK")}
        ApplyArtwork(key, artwork)
        artworkBySeal[key] = artwork
      end,
    })
  end
  container:SetUnit("player")
  container:SetEnabled(true)
  container:Show()
  return true
end

local function Build()
  local bar = RH.healthBar
  if not bar or not CustomAuraContainerAuraProcessingPolicy then return end
  local parent = CreateFrame("Frame", nil, bar)
  parent:EnableMouse(false)
  parent:SetFrameLevel(bar:GetFrameLevel() + 1)
  parent:SetAllPoints(bar)
  parent:SetAlpha(0)
  if RH.Safe(BuildSlot, parent, bar) then host = parent end
end

local function Refresh()
  if not host or not RH.db then return end
  local enabled = RH.db.enabled and RH.db.health.enabled and RH.db.paladinSeal.enabled
  -- Leave the native buttons alone in combat. The plain parent can still hide the tint.
  if enabled and not InCombatLockdown() then
    for key, artwork in pairs(artworkBySeal) do
      pcall(ApplyArtwork, key, artwork)
    end
  end
  host:SetAlpha(enabled and 1 or 0)
end

RH.On("PLAYER_LOGIN", Build)
RH.AddRefresh(Refresh)
RH.On("PLAYER_REGEN_ENABLED", Refresh)
