local _, RH = ...
if not RH.supported then return end

local SECTION_GAP = 20
local button, spacer, reference, flat

local function menuAnchor(menu)
  local pool = menu.buttonPool
  if not (pool and pool.EnumerateActive) then return end
  local shop, options, indexes
  indexes = {}
  for candidate in pool:EnumerateActive() do
    local label = candidate.GetText and candidate:GetText()
    if BLIZZARD_STORE and label == BLIZZARD_STORE then shop = candidate end
    if GAMEMENU_OPTIONS and label == GAMEMENU_OPTIONS then options = candidate end
    if type(candidate.layoutIndex) == "number" then
      indexes[#indexes + 1] = candidate.layoutIndex
    end
  end
  local anchor = shop or options
  if not (anchor and type(anchor.layoutIndex) == "number") then return end
  local following = anchor.layoutIndex + 1
  for _, index in ipairs(indexes) do
    if index > anchor.layoutIndex and index < following then following = index end
  end
  return anchor, following
end

local function inSection(index, first, last)
  return type(index) == "number" and first < index and index < last
end

local function nativeParts(frame)
  local found, visible = false, false
  for _, key in ipairs({ "Left", "Middle", "Center", "Right" }) do
    local part = frame[key]
    if part and part.GetAlpha then
      found = true
      if part:GetAlpha() > 0 and part:IsShown() then visible = true end
    end
  end
  return found, visible
end

local function copyFont(target, source)
  local mine, theirs = target:GetFontString(), source:GetFontString()
  if not (mine and theirs) then return end
  local path, size, flags = theirs:GetFont()
  if path then mine:SetFont(path, size, flags or "") end
  local red, green, blue, alpha = theirs:GetTextColor()
  if red then mine:SetTextColor(red, green, blue, alpha or 1) end
end

local function copyStateArt(target, source)
  for _, state in ipairs({ "Normal", "Pushed", "Highlight", "Disabled" }) do
    local sourceArt = source["Get" .. state .. "Texture"](source)
    local texture = sourceArt and sourceArt:GetTexture()
    if texture then
      target["Set" .. state .. "Texture"](target, texture)
      local targetArt = target["Get" .. state .. "Texture"](target)
      if targetArt then
        targetArt:SetTexCoord(sourceArt:GetTexCoord())
        local blend = sourceArt:GetBlendMode()
        if blend then targetArt:SetBlendMode(blend) end
      end
    end
  end
end

local function flatStyle(target)
  if flat then return flat end
  local inset = CreateFrame("Frame", nil, target)
  inset:SetPoint("TOPLEFT", 2, -2)
  inset:SetPoint("BOTTOMRIGHT", -2, 2)
  inset:SetFrameLevel(target:GetFrameLevel())
  local background = inset:CreateTexture(nil, "BACKGROUND")
  background:SetAllPoints()
  local borders = {}
  for i, points in ipairs({
    { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" },
    { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" },
  }) do
    local edge = inset:CreateTexture(nil, "OVERLAY")
    edge:SetPoint(points[1])
    edge:SetPoint(points[2])
    if i <= 2 then edge:SetHeight(1) else edge:SetWidth(1) end
    borders[#borders + 1] = edge
  end
  local highlight = target:CreateTexture(nil, "HIGHLIGHT")
  highlight:SetAllPoints(inset)
  highlight:SetColorTexture(1, 1, 1, 0.1)
  flat = { inset = inset, background = background, borders = borders, highlight = highlight }
  return flat
end

local function mirror(source)
  if not (button and source) then return end
  local width, height = source:GetSize()
  if width > 0 and height > 0 then button:SetSize(width, height) end
  copyFont(button, source)

  local found, visible = nativeParts(source)
  local skinned = found and not visible
  local engine = type(ElvUI) == "table" and ElvUI[1]
  if skinned and source.backdrop and engine and type(engine.GetModule) == "function" then
    local ok, skins = pcall(engine.GetModule, engine, "Skins", true)
    if ok and skins and type(skins.HandleButton) == "function" and
      pcall(skins.HandleButton, skins, button, nil, nil, nil, true) then
      copyFont(button, source)
      if flat then flat.inset:Hide(); flat.highlight:Hide() end
      return
    end
  end

  local art = source:GetNormalTexture()
  if skinned and art and art:GetTexture() then
    for _, key in ipairs({ "Left", "Middle", "Center", "Right" }) do
      local part = button[key]
      if part and part.SetAlpha then part:SetAlpha(0) end
    end
    copyStateArt(button, source)
    if flat then flat.inset:Hide(); flat.highlight:Hide() end
    return
  end

  local sourceTextures, targetTextures = {}, {}
  for _, region in ipairs({ source:GetRegions() }) do
    if region:IsObjectType("Texture") then sourceTextures[#sourceTextures + 1] = region end
  end
  for _, region in ipairs({ button:GetRegions() }) do
    if region:IsObjectType("Texture") and (not flat or region ~= flat.highlight) then
      targetTextures[#targetTextures + 1] = region
    end
  end
  for i, region in ipairs(targetTextures) do
    region:SetAlpha(skinned and sourceTextures[i] and sourceTextures[i]:GetAlpha() or 1)
  end
  if not skinned then
    if flat then flat.inset:Hide(); flat.highlight:Hide() end
    return
  end

  local style = flatStyle(button)
  local colors = type(EllesmereUIDB) == "table" and EllesmereUIDB.popupMenuButtonBackgroundColor
  if type(colors) ~= "table" then colors = nil end
  style.background:SetColorTexture(colors and colors.r or 0.1, colors and colors.g or 0.1,
    colors and colors.b or 0.1, colors and colors.a or 0.8)
  local themed = type(EllesmereUI) == "table" and
    type(EllesmereUI._applyBlizzardConfiguredBorder) == "function" and
    pcall(EllesmereUI._applyBlizzardConfiguredBorder, style.inset, "popupMenuButton", 1)
  for _, edge in ipairs(style.borders) do
    if themed then edge:Hide() else edge:SetColorTexture(1, 1, 1, 0.08); edge:Show() end
  end
  style.inset:Show()
  style.highlight:Show()
end

local function makeButton(menu)
  if button then return end
  local template = type(menu.buttonTemplate) == "string" and menu.buttonTemplate or "MainMenuFrameButtonTemplate"
  button = CreateFrame("Button", "VigilGameMenuButton", UIParent, template)
  button:SetParent(menu)
  button:SetText("Vigil")
  button:SetScript("OnClick", function()
    if HideUIPanel then HideUIPanel(menu) else menu:Hide() end
    RH.ShowOptions()
  end)
  button:Hide()
end

local function reserve(menu, index, height)
  if not spacer then
    spacer = CreateFrame("Frame", nil, UIParent)
    spacer:SetParent(menu)
  end
  spacer:SetSize(1, height)
  spacer.layoutIndex = index
  spacer.topPadding = nil
  spacer:Show()
end

local function place(menu)
  local anchor, following = menuAnchor(menu)
  if not anchor then
    if button then button:Hide() end
    if spacer then spacer:Hide() end
    return
  end
  makeButton(menu)
  local first = anchor.layoutIndex
  local polestar = _G.PolestarGameMenuButton
  local polestarUI = _G.Polestar and Polestar.UI and Polestar.UI.GameMenu
  local polestarSpacer = polestarUI and polestarUI.Spacer and polestarUI.Spacer()
  local underPolestar = polestar and polestar:IsShown() and
    (inSection(polestar.layoutIndex, first, following) or
      (polestarSpacer and polestarSpacer:IsShown() and
        inSection(polestarSpacer.layoutIndex, first, following)))

  button:ClearAllPoints()
  if underPolestar and inSection(polestar.layoutIndex, first, following) then
    -- Polestar is itself in the menu's vertical layout.
    button.layoutIndex = (polestar.layoutIndex + following) / 2
    button.topPadding = nil
    if spacer then spacer:Hide() end
  elseif underPolestar then
    -- Polestar follows another addon's external button; reserve our own row.
    button.layoutIndex = nil
    button.topPadding = nil
    button:SetPoint("TOP", polestar, "BOTTOM")
    mirror(polestar)
    reserve(menu, (polestarSpacer.layoutIndex + following) / 2, button:GetHeight())
  else
    button.layoutIndex = (first + following) / 2
    button.topPadding = SECTION_GAP
    if spacer then spacer:Hide() end
  end
  reference = underPolestar and polestar or anchor
  mirror(reference)
  button:Show()
end

RH.On("PLAYER_LOGIN", function()
  local menu = _G.GameMenuFrame
  if not (menu and type(rawget(menu, "InitButtons")) == "function") then return end
  hooksecurefunc(menu, "InitButtons", place)
  menu:HookScript("OnShow", function()
    if button and button:IsShown() then mirror(reference) end
  end)
  if type(menu.Layout) == "function" then
    hooksecurefunc(menu, "Layout", function()
      if button and button:IsShown() then mirror(reference) end
    end)
  end
end)
