local _, RH = ...
if not RH.supported then return end

local Widgets = {}
RH.UIWidgets = Widgets

local FONT = "Interface\\AddOns\\Vigil\\Media\\Fonts\\Inter-Regular.ttf"
local BOLD = "Interface\\AddOns\\Vigil\\Media\\Fonts\\Inter-SemiBold.ttf"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local MEDIA = "Interface\\AddOns\\Vigil\\Media\\"

function Widgets.Pixel(frame)
  return RH.Style and RH.Style.Pixel and RH.Style.Pixel(frame) or 1
end

function Widgets.Snap(value, frame)
  local pixel = Widgets.Pixel(frame)
  return math.floor(value / pixel + 0.5) * pixel
end

function Widgets.Paint(parent, layer, color)
  local texture = parent:CreateTexture(nil, layer or "BACKGROUND")
  texture:SetTexture(WHITE)
  texture:SetVertexColor(unpack(color))
  texture:SetAllPoints()
  return texture
end

function Widgets.Accent()
  local mode = VigilDB and VigilDB.settingsUI and VigilDB.settingsUI.accent or "amber"
  if mode == "class" and RAID_CLASS_COLORS and RAID_CLASS_COLORS[RH.class] then
    local color = RAID_CLASS_COLORS[RH.class]
    return {color.r, color.g, color.b}
  end
  return {1, 0.62, 0.16}
end

function Widgets.NewLabel(parent, value, size, bold)
  local label = parent:CreateFontString(nil, "OVERLAY")
  label:SetFont(bold and BOLD or FONT, size or 12)
  label:SetTextColor(0.87, 0.89, 0.92)
  label:SetJustifyH("LEFT")
  label:SetText(value or "")
  return label
end

function Widgets.StyleInput(edit)
  edit:SetFont(FONT, 12, "")
  edit:SetTextColor(0.90, 0.92, 0.95)
  if edit.SetTextInsets then edit:SetTextInsets(2, 2, 0, 3) end
  local line = edit:CreateTexture(nil, "ARTWORK")
  line:SetTexture(WHITE)
  line:SetPoint("BOTTOMLEFT")
  line:SetPoint("BOTTOMRIGHT")
  line:SetHeight(1)
  local hovered = false
  local function Update()
    if edit:HasFocus() then line:SetVertexColor(unpack(Widgets.Accent()))
    elseif hovered then line:SetVertexColor(0.88, 0.90, 0.94)
    else line:SetVertexColor(0.38, 0.42, 0.47) end
  end
  edit:HookScript("OnEnter", function() hovered = true Update() end)
  edit:HookScript("OnLeave", function() hovered = false Update() end)
  edit:HookScript("OnEditFocusGained", Update)
  edit:HookScript("OnEditFocusLost", Update)
  Update()
  return edit
end

function Widgets.MakeScrollbar(parent, scroller)
  local bar = CreateFrame("Frame", nil, parent)
  bar:SetWidth(8)
  bar.overflowEnabled = true
  local track = bar:CreateTexture(nil, "BACKGROUND")
  track:SetTexture(WHITE)
  track:SetVertexColor(0.23, 0.27, 0.31, 0.8)
  track:SetAllPoints()
  local thumb = CreateFrame("Button", nil, bar)
  thumb:SetWidth(8)
  local middle = thumb:CreateTexture(nil, "ARTWORK")
  middle:SetTexture(WHITE)
  middle:SetVertexColor(0.94, 0.95, 0.97)
  middle:SetPoint("TOPLEFT", 0, -4)
  middle:SetPoint("BOTTOMRIGHT", 0, 4)
  for _, point in ipairs({"TOP", "BOTTOM"}) do
    local cap = thumb:CreateTexture(nil, "ARTWORK")
    cap:SetTexture(MEDIA .. "mask_circle")
    cap:SetVertexColor(0.94, 0.95, 0.97)
    cap:SetSize(8, 8)
    cap:SetPoint(point, thumb, point)
  end
  local range, travel, dragging, dragY, dragScroll = 0, 0, false, 0, 0
  local normalizing = false
  local function ScrollTo(value)
    local offset = math.max(0, math.min(range, Widgets.Snap(value, scroller)))
    if math.abs(offset - scroller:GetVerticalScroll()) > 0.0001 then
      normalizing = true
      scroller:SetVerticalScroll(offset)
      normalizing = false
    end
    return offset
  end
  local function Update()
    local rawRange = math.max(0, scroller:GetVerticalScrollRange() or 0)
    range = bar.overflowEnabled and rawRange > Widgets.Pixel(scroller) / 2 and rawRange or 0
    local offset = scroller:GetVerticalScroll()
    if not normalizing then offset = ScrollTo(offset) end
    local height = bar:GetHeight() or 0
    bar:SetShown(range > 0 and height > 0)
    if range <= 0 or height <= 0 then return end
    local size = math.min(height, math.max(Widgets.Pixel(bar), Widgets.Snap(math.max(24, math.min(96, height * height / (height + range))), bar)))
    thumb:SetHeight(size)
    travel = height - size
    thumb:ClearAllPoints()
    thumb:SetPoint("TOP", bar, "TOP", 0, -math.min(travel, Widgets.Snap(travel * offset / range, bar)))
  end
  scroller:HookScript("OnScrollRangeChanged", Update)
  scroller:HookScript("OnVerticalScroll", Update)
  bar:SetScript("OnSizeChanged", Update)
  scroller:EnableMouseWheel(true)
  local function Wheel(_, delta)
    if not dragging and range > 0 then ScrollTo(scroller:GetVerticalScroll() - delta * 32) end
  end
  scroller:SetScript("OnMouseWheel", Wheel)
  bar:EnableMouse(true)
  bar:EnableMouseWheel(true)
  bar:SetScript("OnMouseWheel", Wheel)
  thumb:EnableMouseWheel(true)
  thumb:SetScript("OnMouseWheel", Wheel)
  thumb:RegisterForDrag("LeftButton")
  thumb:SetScript("OnDragStart", function()
    dragging = true
    local _, y = GetCursorPosition()
    dragY = y / UIParent:GetEffectiveScale()
    dragScroll = scroller:GetVerticalScroll()
    thumb:SetScript("OnUpdate", function()
      if not dragging or travel <= 0 then return end
      local _, currentY = GetCursorPosition()
      local offset = dragY - currentY / UIParent:GetEffectiveScale()
      ScrollTo(dragScroll + offset * range / travel)
    end)
  end)
  thumb:SetScript("OnDragStop", function()
    dragging = false
    thumb:SetScript("OnUpdate", nil)
  end)
  bar.Update = Update
  bar.Wheel = Wheel
  bar.SetOverflowEnabled = function(_, enabled)
    bar.overflowEnabled = enabled
    Update()
  end
  return bar
end

local function StyleButton(button)
  Widgets.Paint(button, "BACKGROUND", {0.19, 0.22, 0.26, 1})
  local hover = Widgets.Paint(button, "HIGHLIGHT", {0.28, 0.32, 0.37, 0.75})
  hover:SetBlendMode("BLEND")
end

function Widgets.Button(parent, value, width, callback, height)
  local button = CreateFrame("Button", nil, parent)
  button:SetSize(width or 110, height or 26)
  StyleButton(button)
  local label = Widgets.NewLabel(button, value, 11, true)
  label:SetPoint("CENTER")
  label:SetJustifyH("CENTER")
  button:SetFontString(label)
  button:SetScript("OnClick", callback)
  return button
end

function Widgets.NewCheckbox(parent, value, onClick, accent)
  local box = CreateFrame("CheckButton", nil, parent)
  box:SetHeight(28)
  local border = box:CreateTexture(nil, "ARTWORK")
  border:SetTexture(WHITE)
  border:SetSize(18, 18)
  border:SetPoint("LEFT")
  local fill = box:CreateTexture(nil, "ARTWORK", nil, 1)
  fill:SetTexture(WHITE)
  fill:SetVertexColor(0.09, 0.11, 0.13)
  fill:SetSize(16, 16)
  fill:SetPoint("CENTER", border)
  local check = box:CreateTexture(nil, "OVERLAY")
  check:SetTexture(MEDIA .. "checkmark")
  check:SetVertexColor(unpack(accent or Widgets.Accent()))
  check:SetSize(14, 14)
  check:SetPoint("CENTER", border)
  local label = Widgets.NewLabel(box, value)
  label:SetPoint("LEFT", border, "RIGHT", 9, 0)
  box:SetWidth(27 + label:GetStringWidth())
  local function Update(self)
    check:SetShown(self:GetChecked() == true)
    if self:IsEnabled() then border:SetVertexColor(0.49, 0.53, 0.58)
    else border:SetVertexColor(0.32, 0.35, 0.39) end
  end
  box.SetValue = function(self, checked)
    self:SetChecked(checked)
    Update(self)
  end
  box:HookScript("OnEnable", Update)
  box:HookScript("OnDisable", Update)
  box:SetScript("OnClick", function(self)
    Update(self)
    onClick(self:GetChecked() == true)
  end)
  Update(box)
  return box, check
end

function Widgets.NewDropdown(parent, value, width, onClick, height)
  local button = CreateFrame("Button", nil, parent)
  button:SetSize(width or 170, height or 26)
  StyleButton(button)
  local arrowArea = CreateFrame("Frame", nil, button)
  arrowArea:SetPoint("TOPRIGHT")
  arrowArea:SetPoint("BOTTOMRIGHT")
  arrowArea:SetWidth(26)
  Widgets.Paint(arrowArea, "BACKGROUND", {0.15, 0.18, 0.21, 1})
  arrowArea:EnableMouse(false)
  local arrow = arrowArea:CreateTexture(nil, "ARTWORK")
  arrow:SetTexture(MEDIA .. "chevron_down")
  arrow:SetSize(10, 6)
  arrow:SetPoint("CENTER")
  local label = Widgets.NewLabel(button, value, 11, true)
  label:SetPoint("LEFT", 10, 0)
  label:SetPoint("RIGHT", arrowArea, "LEFT", -4, 0)
  label:SetJustifyH("LEFT")
  button.SetValueText = function(_, text) label:SetText(text) end
  button:SetScript("OnClick", onClick)
  return button
end

local function CursorWithin(frame)
  if not frame or not frame:IsVisible() then return false end
  local left, right, top, bottom = frame:GetLeft(), frame:GetRight(), frame:GetTop(), frame:GetBottom()
  if not (left and right and top and bottom) then return false end
  local x, y = GetCursorPosition()
  local scale = UIParent:GetEffectiveScale()
  x, y = x / scale, y / scale
  return x >= left and x <= right and y >= bottom and y <= top
end

function Widgets.ChoiceText(choices, value)
  for _, choice in ipairs(choices) do
    if choice[1] == value then return choice[2] end
  end
  return tostring(value)
end

local activeMenu
local escapeWindows = {}

local function SetSpecialFrame(name, enabled)
  if type(UISpecialFrames) ~= "table" then return end
  for index, frameName in ipairs(UISpecialFrames) do
    if frameName == name then
      if not enabled then table.remove(UISpecialFrames, index) end
      return
    end
  end
  if enabled then UISpecialFrames[#UISpecialFrames + 1] = name end
end

function Widgets.SetWindowEscape(name, enabled)
  escapeWindows[name] = enabled
  SetSpecialFrame(name, enabled and not activeMenu)
end

function Widgets.DismissDropdown()
  if not activeMenu then return false end
  activeMenu:Hide()
  return true
end

local function UseMenuKeyboard(menu)
  if menu:IsVisible() and menu.SetPropagateKeyboardInput and not (InCombatLockdown and InCombatLockdown()) then
    menu:EnableKeyboard(true)
    if pcall(menu.SetPropagateKeyboardInput, menu, true) then return end
  end
  menu:EnableKeyboard(false)
end

local function HideTip(item)
  if GameTooltip and GameTooltip:GetOwner() == item then GameTooltip:Hide() end
end

function Widgets.CreateMenu(owner, name)
  local menu = CreateFrame("Frame", name, owner)
  menu:Hide()
  menu:SetFrameStrata("TOOLTIP")
  menu:SetClampedToScreen(true)
  menu:EnableMouse(true)
  Widgets.Paint(menu, "BACKGROUND", {0.10, 0.12, 0.15, 0.98})

  local scroller = CreateFrame("ScrollFrame", nil, menu)
  local body = CreateFrame("Frame", nil, scroller)
  scroller:SetScrollChild(body)
  local bar = Widgets.MakeScrollbar(menu, scroller)
  bar:SetPoint("TOPRIGHT", -5, -5)
  bar:SetPoint("BOTTOMRIGHT", -5, 5)
  local items = {}
  local anchor, onSelect

  menu:SetScript("OnShow", function(self)
    activeMenu = self
    -- Native Escape hides all listed windows. Leave only the popup registered
    -- among Vigil windows while it is open, including during combat.
    for window in pairs(escapeWindows) do SetSpecialFrame(window, false) end
    SetSpecialFrame(name, true)
    self:RegisterEvent("GLOBAL_MOUSE_DOWN")
    self:RegisterEvent("PLAYER_REGEN_DISABLED")
    self:RegisterEvent("PLAYER_REGEN_ENABLED")
    UseMenuKeyboard(self)
  end)
  menu:SetScript("OnHide", function(self)
    self:UnregisterAllEvents()
    self:EnableKeyboard(false)
    anchor, onSelect = nil, nil
    for _, item in ipairs(items) do HideTip(item) end
    if activeMenu == self then activeMenu = nil end
    -- The native Escape handler can still be iterating UISpecialFrames.
    C_Timer.After(0, function()
      if activeMenu ~= self then SetSpecialFrame(name, false) end
      for window, enabled in pairs(escapeWindows) do
        SetSpecialFrame(window, enabled and not activeMenu)
      end
    end)
  end)
  menu:SetScript("OnKeyDown", function(self, key)
    local escape = key == "ESCAPE"
    if not pcall(self.SetPropagateKeyboardInput, self, not escape) then self:EnableKeyboard(false) end
    if escape then self:Hide() end
  end)
  menu:SetScript("OnEvent", function(self, event)
    if event == "GLOBAL_MOUSE_DOWN" then
      if not CursorWithin(self) and not CursorWithin(anchor) then self:Hide() end
    else
      UseMenuKeyboard(self)
    end
  end)
  menu:SetScript("OnUpdate", function(self)
    if not anchor or not anchor:IsVisible() then self:Hide() end
  end)
  owner:HookScript("OnHide", function() menu:Hide() end)

  function menu:Toggle(trigger, choices, selectChoice, maxRows)
    if self:IsVisible() and anchor == trigger then self:Hide() return end
    Widgets.DismissDropdown()
    if #choices == 0 then return end
    local focus = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
    if focus and focus.ClearFocus then focus:ClearFocus() end
    anchor, onSelect = trigger, selectChoice
    local visible = math.min(maxRows or 4, #choices)
    local overflow = #choices > visible
    local width = trigger:GetWidth()
    local contentWidth = width - (overflow and 22 or 8)
    self:SetSize(width, visible * 28 + 8)
    self:SetFrameLevel(trigger:GetFrameLevel() + 10)
    scroller:ClearAllPoints()
    scroller:SetPoint("TOPLEFT", 4, -4)
    scroller:SetPoint("BOTTOMRIGHT", overflow and -18 or -4, 4)
    body:SetSize(contentWidth, #choices * 28)
    self:ClearAllPoints()
    local bottom, ownerBottom = trigger:GetBottom(), owner:GetBottom()
    if bottom and ownerBottom and bottom - ownerBottom < self:GetHeight() + 4 then
      self:SetPoint("BOTTOMRIGHT", trigger, "TOPRIGHT", 0, 2)
    else
      self:SetPoint("TOPRIGHT", trigger, "BOTTOMRIGHT", 0, -2)
    end
    for index, choice in ipairs(choices) do
      local item = items[index]
      if not item then
        item = Widgets.Button(body, "", contentWidth, function(button)
          local callback, selected = onSelect, button.choice
          self:Hide()
          callback(selected)
        end)
        item:SetPoint("TOPLEFT", 0, -(index - 1) * 28)
        item:EnableMouseWheel(true)
        item:SetScript("OnMouseWheel", bar.Wheel)
        item:SetScript("OnEnter", function(button)
          if not GameTooltip or not button.choice[3] then return end
          GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
          GameTooltip:SetText(button.choice[2])
          GameTooltip:AddLine(button.choice[3], 0.8, 0.9, 1, true)
          GameTooltip:Show()
        end)
        item:SetScript("OnLeave", HideTip)
        items[index] = item
      end
      item.choice = choice
      item:SetWidth(contentWidth)
      item:SetText(choice[2])
      item:Show()
    end
    for index = #choices + 1, #items do items[index]:Hide() end
    scroller:SetVerticalScroll(0)
    self:Show()
    if scroller.UpdateScrollChildRect then scroller:UpdateScrollChildRect() end
    bar:SetOverflowEnabled(overflow)
  end
  return menu
end
