local _, RH = ...
if not RH.supported then return end

local UI = {}
RH.OptionsUI = UI

local FONT = "Interface\\AddOns\\Vigil\\Media\\Fonts\\Inter-Regular.ttf"
local BOLD = "Interface\\AddOns\\Vigil\\Media\\Fonts\\Inter-SemiBold.ttf"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local MEDIA = "Interface\\AddOns\\Vigil\\Media\\"
local window, scroll, content, searchBox, previewButton
local pages, order, labels, selectedPage = nil, nil, nil, "welcome"
local rows, rowY, currentPage, section = {}, -12, nil, nil
local olderWindows, focusedInput, childEscape, hookedPicker = {}, nil, false, nil
local suppressSearch, dragSource, dragTarget, dropLine = false, nil, nil, nil
local orderGroups = {}
local controls = {}
local accent = {1, 0.62, 0.16}
local menu

local function Pixel(frame)
  return RH.Style and RH.Style.Pixel and RH.Style.Pixel(frame) or 1
end

local function Snap(value, frame)
  local pixel = Pixel(frame)
  return math.floor(value / pixel + 0.5) * pixel
end

local function Paint(parent, layer, color)
  local texture = parent:CreateTexture(nil, layer or "BACKGROUND")
  texture:SetTexture(WHITE)
  texture:SetVertexColor(unpack(color))
  texture:SetAllPoints()
  return texture
end

local function Accent()
  local mode = VigilDB and VigilDB.settingsUI and VigilDB.settingsUI.accent or "amber"
  if mode == "class" and RAID_CLASS_COLORS and RAID_CLASS_COLORS[RH.class] then
    local color = RAID_CLASS_COLORS[RH.class]
    return {color.r, color.g, color.b}
  end
  return {1, 0.62, 0.16}
end

local function ApplyAccent()
  accent = Accent()
  if window and window.accentLine then window.accentLine:SetVertexColor(unpack(accent)) end
  if window and window.title then window.title:SetTextColor(unpack(accent)) end
  if window and window.sidebarButtons then
    for key, button in pairs(window.sidebarButtons) do
      button:GetFontString():SetTextColor(unpack(key == selectedPage and accent or {0.76, 0.79, 0.84}))
    end
  end
  for _, frame in ipairs(rows) do
    if frame.checkMark then frame.checkMark:SetVertexColor(unpack(accent)) end
  end
end

function UI.NewLabel(parent, value, size, bold)
  local label = parent:CreateFontString(nil, "OVERLAY")
  label:SetFont(bold and BOLD or FONT, size or 12)
  label:SetTextColor(0.87, 0.89, 0.92)
  label:SetJustifyH("LEFT")
  label:SetText(value or "")
  return label
end

local function MarkChildEscape()
  childEscape = true
  if window then
    window:SetScript("OnUpdate", function(self)
      childEscape = false
      self:SetScript("OnUpdate", nil)
    end)
  end
end

local function TrackInput(edit)
  edit:HookScript("OnEditFocusGained", function(self) focusedInput = self end)
  edit:HookScript("OnEditFocusLost", function(self) if focusedInput == self then focusedInput = nil end end)
end

local function StyleInput(edit)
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
    if edit:HasFocus() then line:SetVertexColor(unpack(accent))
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

local function MakeScrollbar(parent, scroller)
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
    local offset = math.max(0, math.min(range, Snap(value, scroller)))
    if math.abs(offset - scroller:GetVerticalScroll()) > 0.0001 then
      normalizing = true
      scroller:SetVerticalScroll(offset)
      normalizing = false
    end
    return offset
  end
  local function Update()
    local rawRange = math.max(0, scroller:GetVerticalScrollRange() or 0)
    range = bar.overflowEnabled and rawRange > Pixel(scroller) / 2 and rawRange or 0
    local offset = scroller:GetVerticalScroll()
    if not normalizing then offset = ScrollTo(offset) end
    local height = bar:GetHeight() or 0
    bar:SetShown(range > 0 and height > 0)
    if range <= 0 or height <= 0 then return end
    local size = math.min(height, math.max(Pixel(bar), Snap(math.max(24, math.min(96, height * height / (height + range))), bar)))
    thumb:SetHeight(size)
    travel = height - size
    thumb:ClearAllPoints()
    thumb:SetPoint("TOP", bar, "TOP", 0, -math.min(travel, Snap(travel * offset / range, bar)))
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

local function TrackColorPicker()
  if not (ColorPickerFrame and ColorPickerFrame.HookScript) or hookedPicker == ColorPickerFrame then return end
  hookedPicker = ColorPickerFrame
  hookedPicker:HookScript("OnHide", function() if window and window:IsShown() then MarkChildEscape() end end)
end

local function PathGet(path)
  local value = RH.db
  for part in path:gmatch("[^.]+") do value = type(value) == "table" and value[part] or nil end
  return value
end

local function Dependency(path)
  local root, child = path:match("^([^.]+)%.(.+)$")
  if not root then return {} end
  local required = {}
  local parents = {cast = true, health = true, energy = true, mana = true, primary = true,
    secondary = true, combo = true, swing = true, gcd = true, poison = true,
    hints = true, sounds = true, shift = true, omen = true}
  if parents[root] and child ~= "enabled" then required[#required + 1] = root .. ".enabled" end
  if root == "style" and (child == "iconBorderSize" or child == "iconBorderColor") then
    required[#required + 1] = "style.ownIconBorder"
  end
  if root == "health" and (child == "combatBottom" or child == "combatTop") then
    required[#required + 1] = "health.combatIndicator"
  end
  if root == "health" and child == "predictionColor" then required[#required + 1] = "health.prediction" end
  if root == "mana" and child == "predictionColor" then required[#required + 1] = "mana.prediction" end
  if root == "cast" and (child == "iconSize" or child == "iconZoom" or child == "iconGap") then
    required[#required + 1] = "cast.icon"
  end
  if root == "cooldown" then
    if child == "essentialSize" or child == "essentialGap" then required[#required + 1] = "cooldown.essential" end
    if child == "utilitySize" or child == "utilityGap" then required[#required + 1] = "cooldown.utility" end
  end
  return required
end

local function RefreshDependencies()
  for _, entry in ipairs(controls) do
    if entry.frame:IsShown() then
      local enabled = true
      for _, parentPath in ipairs(entry.parents) do
        if PathGet(parentPath) ~= true then enabled = false break end
      end
      entry.frame:SetAlpha(enabled and 1 or 0.46)
      for _, control in ipairs(entry.inputs) do
        if control.SetEnabled then control:SetEnabled(enabled) else control:EnableMouse(enabled) end
      end
    end
  end
end

local function PathSet(path, value)
  local target, last = RH.db, nil
  for part in path:gmatch("[^.]+") do
    if last then target = target[last] end
    last = part
  end
  if type(target) == "table" then
    target[last] = value
    RH.Refresh()
    RefreshDependencies()
  end
end

function UI.Row(height)
  local frame = CreateFrame("Frame", nil, content)
  frame:SetPoint("TOPLEFT", content, "TOPLEFT", 14, rowY)
  frame:SetPoint("TOPRIGHT", content, "TOPRIGHT", -14, rowY)
  frame:SetHeight(height or 34)
  frame.rowHeight = height or 34
  frame.page = currentPage
  frame.section = section
  frame.kind = "custom"
  rows[#rows + 1] = frame
  rowY = rowY - frame.rowHeight - 6
  content:SetHeight(math.max(1, -rowY + 20))
  return frame
end

function UI.Header(value, isPage)
  if not isPage then section = value end
  local frame = UI.Row(isPage and 38 or 34)
  frame.kind = isPage and "page" or "header"
  frame.section = value
  local title = UI.NewLabel(frame, value, isPage and 17 or 13, true)
  title:SetPoint("BOTTOMLEFT", 2, 4)
  title:SetTextColor(unpack(accent))
  return frame
end

function UI.Note(value)
  local frame = UI.Row(44)
  frame.kind = "note"
  local label = UI.NewLabel(frame, value, 11)
  label:SetTextColor(0.64, 0.68, 0.73)
  label:SetPoint("TOPLEFT", 2, -2)
  label:SetPoint("TOPRIGHT", -4, -2)
  label:SetWordWrap(true)
end

function UI.Button(parent, value, width, callback)
  local button = CreateFrame("Button", nil, parent)
  button:SetSize(width or 110, 26)
  Paint(button, "BACKGROUND", {0.19, 0.22, 0.26, 1})
  local hover = Paint(button, "HIGHLIGHT", {0.28, 0.32, 0.37, 0.75})
  hover:SetBlendMode("BLEND")
  local label = UI.NewLabel(button, value, 11, true)
  label:SetPoint("CENTER")
  label:SetJustifyH("CENTER")
  button:SetFontString(label)
  button:SetScript("OnClick", callback)
  return button
end

local function Register(frame, label, path, ...)
  frame.kind = "setting"
  frame.searchText = (label .. " " .. (labels and labels[currentPage] or "") .. " " .. (section or "")):lower()
  controls[#controls + 1] = {frame = frame, parents = path and Dependency(path) or {}, inputs = {...}}
end

function UI.Checkbox(frame, label, checked, onClick)
  frame.kind = "setting"
  frame.searchText = (label .. " " .. (labels and labels[currentPage] or "") .. " " .. (section or "")):lower()
  local box = CreateFrame("CheckButton", nil, frame)
  box:SetPoint("LEFT", 2, 0)
  box:SetHeight(28)
  box:SetChecked(checked)
  local border = box:CreateTexture(nil, "ARTWORK")
  border:SetTexture(WHITE)
  border:SetVertexColor(0.49, 0.53, 0.58)
  border:SetSize(18, 18)
  border:SetPoint("LEFT")
  local fill = box:CreateTexture(nil, "ARTWORK")
  fill:SetTexture(WHITE)
  fill:SetVertexColor(0.09, 0.11, 0.13)
  fill:SetSize(16, 16)
  fill:SetPoint("CENTER", border)
  local check = box:CreateTexture(nil, "OVERLAY")
  check:SetTexture(MEDIA .. "checkmark")
  check:SetVertexColor(unpack(accent))
  check:SetSize(14, 14)
  check:SetPoint("CENTER", border)
  local text = UI.NewLabel(box, label)
  text:SetPoint("LEFT", border, "RIGHT", 9, 0)
  box:SetWidth(27 + text:GetStringWidth())
  local function Update(self)
    check:SetShown(self:GetChecked() == true)
    border:SetVertexColor(self:IsEnabled() and 0.49 or 0.32, self:IsEnabled() and 0.53 or 0.35, self:IsEnabled() and 0.58 or 0.39)
  end
  box:SetScript("OnClick", function(self) Update(self) onClick(self:GetChecked() == true) end)
  box:HookScript("OnEnable", Update)
  box:HookScript("OnDisable", Update)
  Update(box)
  frame.checkMark = check
  return box
end

function UI.Toggle(label, path)
  local frame = UI.Row()
  local box = UI.Checkbox(frame, label, PathGet(path) == true, function(value) PathSet(path, value) end)
  Register(frame, label, path, box)
end

local function Round(value, minValue, maxValue, step)
  value = math.max(minValue, math.min(maxValue, value))
  if step and step > 0 then value = minValue + math.floor((value - minValue) / step + 0.5) * step end
  return math.max(minValue, math.min(maxValue, math.floor(value * 1000 + 0.5) / 1000))
end

UI.EssentialRowTooltip = "Essential icons keep your chosen size and gap in one centered row. The row never wraps or shrinks; it can extend beyond the HUD width."

function UI.Number(label, path, minValue, maxValue, step, tooltip)
  local frame = UI.Row(53)
  local text = UI.NewLabel(frame, label)
  local edit = CreateFrame("EditBox", nil, frame)
  StyleInput(edit)
  TrackInput(edit)
  edit:SetSize(61, 21)
  edit:SetAutoFocus(false)
  edit:SetText(tostring(PathGet(path) or 0))
  local slider = CreateFrame("Slider", nil, frame)
  slider:SetOrientation("HORIZONTAL")
  slider:SetMinMaxValues(minValue, maxValue)
  slider:SetValueStep(step or 1)
  if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
  slider:SetSize(200, 16)
  local track = slider:CreateTexture(nil, "BACKGROUND")
  track:SetTexture(WHITE)
  track:SetVertexColor(0.22, 0.26, 0.30)
  track:SetPoint("LEFT", 0, 0)
  track:SetPoint("RIGHT", 0, 0)
  track:SetHeight(4)
  local thumb = slider:CreateTexture(nil, "OVERLAY")
  thumb:SetTexture(WHITE)
  thumb:SetVertexColor(unpack(accent))
  thumb:SetSize(9, 16)
  slider:SetThumbTexture(thumb)
  slider:SetValue(PathGet(path) or minValue)
  slider:SetScript("OnValueChanged", function(_, raw)
    local value = Round(raw, minValue, maxValue, step)
    if value ~= PathGet(path) then PathSet(path, value) end
    if not edit:HasFocus() then edit:SetText(tostring(value)) end
  end)
  edit:SetScript("OnEnterPressed", function(self)
    local value = tonumber(self:GetText())
    if value then
      value = Round(value, minValue, maxValue, step)
      PathSet(path, value)
      slider:SetValue(value)
    end
    self:SetText(tostring(PathGet(path) or 0))
    self:ClearFocus()
  end)
  edit:SetScript("OnEscapePressed", function(self)
    MarkChildEscape()
    self:SetText(tostring(PathGet(path) or 0))
    self:ClearFocus()
  end)
  if tooltip then
    local function ShowTip(self)
      if not GameTooltip then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(label)
      GameTooltip:AddLine(tooltip, 0.8, 0.9, 1, true)
      GameTooltip:Show()
    end
    local function HideTip() if GameTooltip then GameTooltip:Hide() end end
    slider:HookScript("OnEnter", ShowTip)
    slider:HookScript("OnLeave", HideTip)
    edit:HookScript("OnEnter", ShowTip)
    edit:HookScript("OnLeave", HideTip)
  end
  local function AlignPixels()
    local _, centerY = slider:GetCenter()
    if not centerY then return end
    local delta = Snap(centerY, slider) - centerY
    if math.abs(delta) > 0.0001 then
      local _, _, _, _, y = slider:GetPoint(1)
      slider:ClearAllPoints()
      slider:SetPoint("RIGHT", edit, "LEFT", -12, (y or 0) + delta)
    end
    local pixel = Pixel(slider)
    track:SetHeight(math.max(pixel, Snap(4, slider)))
    thumb:SetSize(math.max(pixel, Snap(9, slider)), math.max(pixel, Snap(16, slider)))
  end
  frame.AlignPixels = AlignPixels
  local function Layout()
    local width = frame:GetWidth() or 0
    if width <= 0 then return end
    local labelWidth = text:GetStringWidth()
    local available = width - labelWidth - 89
    local inline = available >= 120
    text:ClearAllPoints()
    edit:ClearAllPoints()
    slider:ClearAllPoints()
    if inline then
      text:SetPoint("LEFT", 2, 0)
      edit:SetPoint("RIGHT", -2, 0)
      slider:SetWidth(math.min(200, available))
    else
      text:SetPoint("TOPLEFT", 2, -2)
      edit:SetPoint("BOTTOMRIGHT", -2, 3)
      slider:SetWidth(math.min(200, math.max(120, width - 79)))
    end
    slider:SetPoint("RIGHT", edit, "LEFT", -12, 0)
    AlignPixels()
  end
  frame:SetScript("OnSizeChanged", Layout)
  Layout()
  Register(frame, label, path, slider, edit)
end

local function AlignVisibleSliders()
  for _, frame in ipairs(rows) do
    if frame.AlignPixels and frame:IsShown() then frame:AlignPixels() end
  end
end

local function HideMenu()
  if menu then menu:Hide() menu.activeAnchor = nil end
end

local function CursorWithin(frame)
  if not frame or not frame:IsShown() then return false end
  local left, right, top, bottom = frame:GetLeft(), frame:GetRight(), frame:GetTop(), frame:GetBottom()
  if not (left and right and top and bottom) then return false end
  local x, y = GetCursorPosition()
  local scale = UIParent:GetEffectiveScale()
  x, y = x / scale, y / scale
  return x >= left and x <= right and y >= bottom and y <= top
end

local function NewDropdown(parent, value, width, onClick)
  local button = CreateFrame("Button", nil, parent)
  button:SetSize(width or 170, 26)
  Paint(button, "BACKGROUND", {0.19, 0.22, 0.26, 1})
  local hover = Paint(button, "HIGHLIGHT", {0.28, 0.32, 0.37, 0.75})
  hover:SetBlendMode("BLEND")
  local arrowArea = CreateFrame("Frame", nil, button)
  arrowArea:SetPoint("TOPRIGHT")
  arrowArea:SetPoint("BOTTOMRIGHT")
  arrowArea:SetWidth(26)
  Paint(arrowArea, "BACKGROUND", {0.15, 0.18, 0.21, 1})
  arrowArea:EnableMouse(false)
  local arrow = arrowArea:CreateTexture(nil, "ARTWORK")
  arrow:SetTexture(MEDIA .. "chevron_down")
  arrow:SetSize(10, 6)
  arrow:SetPoint("CENTER")
  local label = UI.NewLabel(button, value, 11, true)
  label:SetPoint("LEFT", 10, 0)
  label:SetPoint("RIGHT", arrowArea, "LEFT", -4, 0)
  label:SetJustifyH("LEFT")
  button.SetValueText = function(_, text) label:SetText(text) end
  button:SetScript("OnClick", onClick)
  return button
end

local function ShowMenu(anchor, options, onSelect)
  if menu and menu:IsShown() and menu.activeAnchor == anchor then HideMenu() return end
  if not menu then
    menu = CreateFrame("Frame", "VigilOptionsDropdown", window)
    menu:SetFrameStrata("TOOLTIP")
    Paint(menu, "BACKGROUND", {0.10, 0.12, 0.15, 0.98})
    menu:SetScript("OnShow", function()
      if type(UISpecialFrames) == "table" then UISpecialFrames[#UISpecialFrames + 1] = "VigilOptionsDropdown" end
    end)
    menu:SetScript("OnHide", function()
      menu.activeAnchor = nil
      if type(UISpecialFrames) == "table" then
        for i = #UISpecialFrames, 1, -1 do
          if UISpecialFrames[i] == "VigilOptionsDropdown" then table.remove(UISpecialFrames, i) end
        end
      end
    end)
    menu.scroller = CreateFrame("ScrollFrame", nil, menu)
    menu.scroller:SetPoint("TOPLEFT", 4, -4)
    menu.scroller:SetPoint("BOTTOMRIGHT", -4, 4)
    menu.body = CreateFrame("Frame", nil, menu.scroller)
    menu.scroller:SetScrollChild(menu.body)
    menu.bar = MakeScrollbar(menu, menu.scroller)
    menu.bar:SetPoint("TOPRIGHT", -5, -5)
    menu.bar:SetPoint("BOTTOMRIGHT", -5, 5)
    menu.items = {}
    menu:SetScript("OnUpdate", function(self)
      if not IsMouseButtonDown then return end
      local pressed = IsMouseButtonDown("LeftButton") or IsMouseButtonDown("RightButton")
      if pressed and not self.mouseDown and not CursorWithin(self) and not CursorWithin(self.activeAnchor) then
        HideMenu()
      end
      self.mouseDown = pressed
    end)
  end
  HideMenu()
  menu.activeAnchor = anchor
  local visible = math.min(4, #options)
  local overflow = #options > visible
  menu.bar:SetOverflowEnabled(overflow)
  menu:SetSize(170, visible * 28 + 8)
  menu.scroller:ClearAllPoints()
  menu.scroller:SetPoint("TOPLEFT", 4, -4)
  menu.scroller:SetPoint("BOTTOMRIGHT", overflow and -18 or -4, 4)
  menu.body:SetSize(overflow and 148 or 162, #options * 28)
  menu:ClearAllPoints()
  local roomBelow = anchor:GetBottom() - window:GetBottom()
  if roomBelow < menu:GetHeight() + 4 then
    menu:SetPoint("BOTTOMRIGHT", anchor, "TOPRIGHT", 0, 2)
  else
    menu:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -2)
  end
  for index, option in ipairs(options) do
    local item = menu.items[index]
    if not item then
      item = UI.Button(menu.body, option[2], 162, function() end)
      item:SetPoint("TOPLEFT", 0, -(index - 1) * 28)
      item:EnableMouseWheel(true)
      item:SetScript("OnMouseWheel", menu.bar.Wheel)
      menu.items[index] = item
    end
    item:SetWidth(overflow and 148 or 162)
    item:SetText(option[2])
    item:SetScript("OnClick", function() HideMenu() onSelect(option) end)
    item:Show()
  end
  for index = #options + 1, #menu.items do menu.items[index]:Hide() end
  menu.scroller:SetVerticalScroll(0)
  menu.mouseDown = IsMouseButtonDown and (IsMouseButtonDown("LeftButton") or IsMouseButtonDown("RightButton")) or false
  menu:Show()
  if menu.scroller.UpdateScrollChildRect then menu.scroller:UpdateScrollChildRect() end
  menu.bar:Update()
end

function UI.Choice(label, path, options)
  local frame = UI.Row()
  local text = UI.NewLabel(frame, label)
  text:SetPoint("LEFT", 2, 0)
  local function LabelFor(value)
    for _, option in ipairs(options) do if option[1] == value then return option[2] end end
    return tostring(value)
  end
  local button = NewDropdown(frame, LabelFor(PathGet(path)), 170, function(self)
    ShowMenu(self, options, function(option)
        PathSet(path, option[1])
        self:SetValueText(LabelFor(option[1]))
    end)
  end)
  button:SetPoint("RIGHT", -2, 0)
  Register(frame, label, path, button)
end

function UI.ColorSetting(label, path)
  local frame = UI.Row()
  local text = UI.NewLabel(frame, label)
  text:SetPoint("LEFT", 2, 0)
  local function Current() return PathGet(path) or {1, 1, 1, 1} end
  local button = UI.Button(frame, "Choose", 105, function()
    if not ColorPickerFrame then return end
    TrackColorPicker()
    local source = Current()
    local old = {source[1], source[2], source[3], source[4] or 1}
    local function Save()
      local r, g, b = ColorPickerFrame:GetColorRGB()
      local a = ColorPickerFrame.GetColorAlpha and ColorPickerFrame:GetColorAlpha() or old[4]
      PathSet(path, {r, g, b, a or 1})
      frame.swatch:SetVertexColor(r, g, b, a or 1)
    end
    local info = {r = old[1], g = old[2], b = old[3], opacity = old[4], hasOpacity = true,
      swatchFunc = Save, opacityFunc = Save,
      cancelFunc = function()
        PathSet(path, old)
        frame.swatch:SetVertexColor(old[1], old[2], old[3], old[4])
      end}
    if ColorPickerFrame.SetupColorPickerAndShow then ColorPickerFrame:SetupColorPickerAndShow(info)
    else
      ColorPickerFrame.func, ColorPickerFrame.opacityFunc = Save, Save
      ColorPickerFrame.cancelFunc = info.cancelFunc
      ColorPickerFrame.hasOpacity, ColorPickerFrame.opacity = true, 1 - old[4]
      ColorPickerFrame:SetColorRGB(old[1], old[2], old[3])
      ColorPickerFrame:Show()
    end
  end)
  button:SetPoint("RIGHT", -2, 0)
  local swatch = frame:CreateTexture(nil, "ARTWORK")
  swatch:SetTexture(WHITE)
  swatch:SetSize(22, 22)
  swatch:SetPoint("RIGHT", button, "LEFT", -9, 0)
  local color = Current()
  swatch:SetVertexColor(color[1], color[2], color[3], color[4] or 1)
  frame.swatch = swatch
  Register(frame, label, path, button)
end

local pendingAction
local function Confirm(label, callback)
  if not StaticPopupDialogs or not StaticPopup_Show then callback() return end
  pendingAction = callback
  StaticPopupDialogs.VIGIL_PROFILE_CONFIRM = {
    text = label .. "? This cannot be undone.", button1 = YES, button2 = NO,
    OnAccept = function() local action = pendingAction pendingAction = nil if action then action() end end,
    OnCancel = function() pendingAction = nil end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
  }
  StaticPopup_Show("VIGIL_PROFILE_CONFIRM")
end

function UI.Action(label, buttonText, callback)
  local frame = UI.Row()
  frame.kind = "action"
  local text = UI.NewLabel(frame, label)
  text:SetPoint("LEFT", 2, 0)
  local action = callback
  if label == "Reset active profile" or label == "Delete active profile" then
    action = function() Confirm(label, callback) end
  end
  local button = UI.Button(frame, buttonText, 112, action)
  button:SetPoint("RIGHT", -2, 0)
  return button
end

function UI.TextInput(label, value, onSave)
  local frame = UI.Row(53)
  frame.kind = currentPage == "profiles" and "action" or "setting"
  frame.searchText = (label .. " " .. (labels and labels[currentPage] or "") .. " " .. (section or "")):lower()
  local title = UI.NewLabel(frame, label, 11)
  title:SetPoint("TOPLEFT", 2, -2)
  local edit = CreateFrame("EditBox", nil, frame)
  StyleInput(edit)
  TrackInput(edit)
  edit:SetAutoFocus(false)
  if edit.SetMaxLetters then edit:SetMaxLetters(0) end
  edit:SetPoint("BOTTOMLEFT", 8, 2)
  edit:SetPoint("BOTTOMRIGHT", -8, 2)
  edit:SetHeight(21)
  edit:SetText(value or "")
  edit:SetScript("OnEnterPressed", function(self) onSave(self:GetText()) self:ClearFocus() end)
  edit:SetScript("OnEscapePressed", function(self) MarkChildEscape() self:ClearFocus() end)
  if currentPage == "sounds" then
    controls[#controls + 1] = {frame = frame, parents = {"sounds.enabled"}, inputs = {edit}}
  end
  return edit
end

function UI.AccountAccent()
  UI.Header("WINDOW")
  local frame = UI.Row()
  frame.kind = "setting"
  frame.searchText = "settings accent window general vigil amber auto class"
  local label = UI.NewLabel(frame, "Settings accent")
  label:SetPoint("LEFT", 2, 0)
  local button = NewDropdown(frame, "", 170, function(self)
    ShowMenu(self, {{"amber", "Vigil Amber"}, {"class", "Auto Class"}}, function(option)
        VigilDB.settingsUI.accent = option[1]
        self:SetValueText(option[2])
        ApplyAccent()
        RH.ShowOptions("general")
    end)
  end)
  button:SetValueText(VigilDB.settingsUI.accent == "class" and "Auto Class" or "Vigil Amber")
  button:SetPoint("RIGHT", -2, 0)
end

function UI.OrderRow(frame, list, key, label)
  frame.kind = "setting"
  frame.searchText = ((label or key) .. " order " .. (labels[currentPage] or "") .. " " .. (section or "")):lower()
  local group = currentPage == "poisons" and "poisons" or "bars"
  orderGroups[group] = orderGroups[group] or {}
  local groupRows = orderGroups[group]
  groupRows[#groupRows + 1] = {frame = frame, list = list, key = key}
  local handle = UI.Button(frame, "||", 22, function() end)
  handle:SetPoint("LEFT", 0, 0)
  handle:RegisterForDrag("LeftButton")
  handle:SetScript("OnDragStart", function()
    dragSource = {group = group, key = key, list = list}
    dragTarget = nil
    if not dropLine then
      dropLine = window:CreateTexture(nil, "OVERLAY")
      dropLine:SetTexture(WHITE)
      dropLine:SetHeight(2)
    end
    dropLine:SetVertexColor(unpack(accent))
    handle:SetScript("OnUpdate", function()
      local _, cursorY = GetCursorPosition()
      cursorY = cursorY / UIParent:GetEffectiveScale()
      for index, item in ipairs(groupRows) do
        local top, bottom = item.frame:GetTop(), item.frame:GetBottom()
        if item.frame:IsShown() and top and bottom and cursorY <= top and cursorY >= bottom then
          local before = cursorY >= (top + bottom) / 2
          dragTarget = before and index or index + 1
          dropLine:ClearAllPoints()
          dropLine:SetPoint("LEFT", item.frame, before and "TOPLEFT" or "BOTTOMLEFT")
          dropLine:SetPoint("RIGHT", item.frame, before and "TOPRIGHT" or "BOTTOMRIGHT")
          dropLine:Show()
          return
        end
      end
      dragTarget = nil
      dropLine:Hide()
    end)
  end)
  handle:SetScript("OnDragStop", function()
    handle:SetScript("OnUpdate", nil)
    if dropLine then dropLine:Hide() end
    if dragSource and dragTarget then
      local sourceIndex
      for index, value in ipairs(list) do if value == key then sourceIndex = index break end end
      if sourceIndex then
        local destination = dragTarget
        if destination > sourceIndex then destination = destination - 1 end
        destination = math.max(1, math.min(#list, destination))
        if destination ~= sourceIndex then
          table.remove(list, sourceIndex)
          table.insert(list, destination, key)
          RH.Refresh()
          RH.ShowOptions(group == "poisons" and "poisons" or "bars")
        end
      end
    end
    dragSource, dragTarget = nil, nil
  end)
  if group == "poisons" then
    controls[#controls + 1] = {frame = frame, parents = {"poison.enabled"}, inputs = {frame:GetChildren()}}
  end
end

local function NativeEscape(enabled)
  if type(UISpecialFrames) ~= "table" then return end
  for i = #UISpecialFrames, 1, -1 do
    if UISpecialFrames[i] == "VigilOptions" or UISpecialFrames[i] == "VigilOptionsDropdown" then
      table.remove(UISpecialFrames, i)
    end
  end
  if enabled then UISpecialFrames[#UISpecialFrames + 1] = "VigilOptions" end
  if menu and menu:IsShown() then UISpecialFrames[#UISpecialFrames + 1] = "VigilOptionsDropdown" end
end

local function RememberOlderWindows()
  olderWindows = {}
  local function Add(frame)
    if frame and frame ~= window and frame.IsShown and frame:IsShown() then olderWindows[frame] = true end
  end
  if type(UISpecialFrames) == "table" then
    for _, name in ipairs(UISpecialFrames) do Add(_G[name]) end
  end
  for _, slot in ipairs({"left", "center", "doublewide", "fullscreen"}) do Add(UIParent[slot]) end
  Add(SettingsPanel)
  Add(GameMenuFrame)
end

local function OlderWindowOpen()
  for frame in pairs(olderWindows) do
    if frame:IsShown() then return true end
    olderWindows[frame] = nil
  end
  return false
end

local function UseNativeEscape()
  window:EnableKeyboard(false)
  NativeEscape(true)
end

local function UseKeyboardEscape()
  if (InCombatLockdown and InCombatLockdown()) or not window.SetPropagateKeyboardInput then
    UseNativeEscape()
    return
  end
  window:EnableKeyboard(true)
  if not pcall(window.SetPropagateKeyboardInput, window, true) then UseNativeEscape() return end
  NativeEscape(false)
end

local function Geometry()
  local state = VigilDB.settingsUI
  local maxWidth = math.max(420, UIParent:GetWidth() - 24)
  local maxHeight = math.max(320, UIParent:GetHeight() - 24)
  local minWidth, minHeight = math.min(620, maxWidth), math.min(480, maxHeight)
  if window.SetResizeBounds then window:SetResizeBounds(minWidth, minHeight, maxWidth, maxHeight)
  elseif window.SetMinResize then window:SetMinResize(minWidth, minHeight) end
  local width = math.min(maxWidth, math.max(minWidth, tonumber(state.width) or 720))
  local height = math.min(maxHeight, math.max(minHeight, tonumber(state.height) or 600))
  local x = math.max(-(UIParent:GetWidth() - width) / 2, math.min((UIParent:GetWidth() - width) / 2, tonumber(state.x) or 0))
  local y = math.max(-(UIParent:GetHeight() - height) / 2, math.min((UIParent:GetHeight() - height) / 2, tonumber(state.y) or 0))
  window:SetSize(width, height)
  window:ClearAllPoints()
  window:SetPoint("CENTER", UIParent, "CENTER", x, y)
end

local function SaveGeometry()
  local state = VigilDB.settingsUI
  state.width, state.height = window:GetSize()
  local x, y = window:GetCenter()
  local cx, cy = UIParent:GetCenter()
  if x and cx then state.x, state.y = x - cx, y - cy end
  Geometry()
end

local function DetectCustomLabels()
  for _, frame in ipairs(rows) do
    if frame.kind == "custom" then
      local value = ""
      for _, region in ipairs({frame:GetRegions()}) do
        if region.GetText and region:GetText() then value = value .. " " .. region:GetText() end
      end
      frame.searchText = (value .. " " .. (labels[frame.page] or "") .. " " .. (frame.section or "")):lower()
    end
  end
end

local function Filter(query)
  query = query:lower():match("^%s*(.-)%s*$")
  local matchingPages, matchingSections, matches = {}, {}, 0
  for _, frame in ipairs(rows) do
    if frame.kind == "setting" or (frame.kind == "custom" and frame.searchText and frame.searchText ~= "") then
      frame.match = frame.searchText:find(query, 1, true) ~= nil
      if frame.match then
        matchingPages[frame.page] = true
        matchingSections[frame.page .. "|" .. (frame.section or "")] = true
        matches = matches + 1
      end
    end
  end
  local y = -12
  for _, frame in ipairs(rows) do
    local show = frame.match or frame.kind == "page" and matchingPages[frame.page]
      or frame.kind == "header" and matchingSections[frame.page .. "|" .. (frame.section or "")]
    frame:SetShown(show and true or false)
    if show then
      frame:ClearAllPoints()
      frame:SetPoint("TOPLEFT", content, "TOPLEFT", 14, y)
      frame:SetPoint("TOPRIGHT", content, "TOPRIGHT", -14, y)
      y = y - frame.rowHeight - 6
    end
  end
  content:SetHeight(math.max(1, -y + 20))
  if window.empty then window.empty:SetShown(matches == 0) end
  RefreshDependencies()
  if scroll.bar then scroll.bar:Update() end
  AlignVisibleSliders()
end

local function Rebuild()
  if not window or not RH.db then return end
  HideMenu()
  if content then content:Hide() end
  content = CreateFrame("Frame", nil, scroll)
  content:SetSize(math.max(1, scroll:GetWidth()), 1)
  scroll:SetScrollChild(content)
  rows, controls, orderGroups = {}, {}, {}
  rowY = -12
  local query = searchBox and searchBox:GetText() or ""
  if query ~= "" then
    for _, key in ipairs(order) do
      currentPage, section = key, nil
      UI.Header(labels[key], true)
      pages[key]()
    end
    DetectCustomLabels()
    Filter(query)
  else
    currentPage, section = selectedPage, nil
    pages[selectedPage]()
    DetectCustomLabels()
    RefreshDependencies()
    if window.empty then window.empty:Hide() end
  end
  ApplyAccent()
  scroll:SetVerticalScroll(0)
  if scroll.bar then scroll.bar:Update() end
  AlignVisibleSliders()
end

local function UpdateSearch()
  if suppressSearch or not window or not content then return end
  local query = searchBox:GetText()
  if query == "" then Rebuild()
  elseif content.searchMode then Filter(query)
  else Rebuild() content.searchMode = true end
end

local function CreateWindow()
  VigilDB.settingsUI = type(VigilDB.settingsUI) == "table" and VigilDB.settingsUI or {}
  if VigilDB.settingsUI.accent ~= "class" then VigilDB.settingsUI.accent = "amber" end
  window = CreateFrame("Frame", "VigilOptions", UIParent)
  window:SetFrameStrata("DIALOG")
  window:SetMovable(true)
  window:SetResizable(true)
  window:EnableMouse(true)
  Paint(window, "BACKGROUND", {0.075, 0.087, 0.105, 0.98})
  local header = CreateFrame("Frame", nil, window)
  header:SetPoint("TOPLEFT")
  header:SetPoint("TOPRIGHT")
  header:SetHeight(44)
  Paint(header, "BACKGROUND", {0.12, 0.14, 0.17, 1})
  header:EnableMouse(true)
  header:RegisterForDrag("LeftButton")
  header:SetScript("OnDragStart", function() window:StartMoving() end)
  header:SetScript("OnDragStop", function() window:StopMovingOrSizing() SaveGeometry() end)
  local line = header:CreateTexture(nil, "ARTWORK")
  line:SetTexture(WHITE)
  line:SetPoint("BOTTOMLEFT")
  line:SetPoint("BOTTOMRIGHT")
  line:SetHeight(2)
  window.accentLine = line
  local title = UI.NewLabel(header, "VIGIL", 17, true)
  title:SetPoint("LEFT", 18, 0)
  window.title = title
  local close = UI.Button(header, "X", 28, function() window:Hide() end)
  close:SetPoint("RIGHT", -10, 0)
  previewButton = UI.Button(header, "Preview HUD", 112, function(self)
    RH.preview = not RH.preview
    RH.Refresh()
    self:SetText(RH.preview and "Stop Preview" or "Preview HUD")
  end)
  previewButton:SetPoint("RIGHT", close, "LEFT", -8, 0)
  local sidebar = CreateFrame("Frame", nil, window)
  sidebar:SetPoint("TOPLEFT", 0, -46)
  sidebar:SetPoint("BOTTOMLEFT", 0, 0)
  sidebar:SetWidth(166)
  Paint(sidebar, "BACKGROUND", {0.095, 0.11, 0.135, 1})
  window.sidebarButtons = {}
  for index, key in ipairs(order) do
    local button = UI.Button(sidebar, labels[key], 146, function()
      selectedPage = key
      suppressSearch = true
      searchBox:SetText("")
      suppressSearch = false
      Rebuild()
    end)
    button:SetPoint("TOPLEFT", 10, -12 - (index - 1) * 34)
    window.sidebarButtons[key] = button
  end
  searchBox = CreateFrame("EditBox", nil, window)
  StyleInput(searchBox)
  TrackInput(searchBox)
  searchBox:SetAutoFocus(false)
  searchBox:SetPoint("TOPLEFT", 184, -64)
  searchBox:SetPoint("TOPRIGHT", -28, -64)
  searchBox:SetHeight(24)
  searchBox:SetScript("OnTextChanged", UpdateSearch)
  searchBox:SetScript("OnEscapePressed", function(self) MarkChildEscape() self:SetText("") self:ClearFocus() end)
  local searchLabel = UI.NewLabel(window, "Search all settings", 10)
  searchLabel:SetTextColor(0.62, 0.66, 0.72)
  searchLabel:SetPoint("TOPLEFT", window, "TOPLEFT", 188, -48)
  scroll = CreateFrame("ScrollFrame", nil, window)
  scroll:SetPoint("TOPLEFT", 174, -102)
  scroll:SetPoint("BOTTOMRIGHT", -38, 18)
  local scrollbar = MakeScrollbar(window, scroll)
  scroll.bar = scrollbar
  scrollbar:SetPoint("TOPRIGHT", window, "TOPRIGHT", -17, -102)
  scrollbar:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -17, 18)
  scroll:HookScript("OnVerticalScroll", AlignVisibleSliders)
  scroll:SetScript("OnSizeChanged", function(self)
    if content then content:SetWidth(math.max(1, self:GetWidth())) end
    scrollbar:Update()
    AlignVisibleSliders()
  end)
  local empty = UI.NewLabel(window, "No matching settings", 13)
  empty:SetPoint("CENTER", scroll, "CENTER")
  empty:Hide()
  window.empty = empty
  local grip = CreateFrame("Button", nil, window)
  grip:SetSize(22, 22)
  grip:SetPoint("BOTTOMRIGHT", -2, 2)
  local gripText = UI.NewLabel(grip, "///", 13, true)
  gripText:SetPoint("CENTER")
  grip:EnableMouse(true)
  grip:RegisterForDrag("LeftButton")
  grip:SetScript("OnDragStart", function() window:StartSizing("BOTTOMRIGHT") end)
  grip:SetScript("OnDragStop", function() window:StopMovingOrSizing() SaveGeometry() end)
  window:SetScript("OnShow", function()
    UseKeyboardEscape()
    scrollbar:Update()
    AlignVisibleSliders()
  end)
  window:SetScript("OnHide", function(self)
    self:EnableKeyboard(false)
    olderWindows, focusedInput, childEscape = {}, nil, false
    self:SetScript("OnUpdate", nil)
    HideMenu()
    if RH.preview then RH.preview = false RH.Refresh() end
    if previewButton then previewButton:SetText("Preview HUD") end
  end)
  window:SetScript("OnKeyDown", function(self, key)
    if key == "ESCAPE" and menu and menu:IsShown() then
      HideMenu()
      if self.SetPropagateKeyboardInput then pcall(self.SetPropagateKeyboardInput, self, false) end
      return
    end
    local pass = key ~= "ESCAPE" or childEscape
      or (focusedInput and focusedInput.HasFocus and focusedInput:HasFocus())
      or (ColorPickerFrame and ColorPickerFrame:IsShown()) or OlderWindowOpen()
    if not pcall(self.SetPropagateKeyboardInput, self, pass and true or false) then
      UseNativeEscape()
      if key == "ESCAPE" and not pass then self:Hide() end
      return
    end
    if key == "ESCAPE" and not pass then self:Hide() end
  end)
  window:RegisterEvent("PLAYER_REGEN_DISABLED")
  window:RegisterEvent("PLAYER_REGEN_ENABLED")
  window:RegisterEvent("DISPLAY_SIZE_CHANGED")
  window:RegisterEvent("UI_SCALE_CHANGED")
  window:SetScript("OnEvent", function(self, event)
    if event == "DISPLAY_SIZE_CHANGED" or event == "UI_SCALE_CHANGED" then
      Geometry()
      scrollbar:Update()
      AlignVisibleSliders()
    elseif not self:IsShown() then
      if event == "PLAYER_REGEN_ENABLED" then NativeEscape(false) end
    elseif event == "PLAYER_REGEN_DISABLED" then UseNativeEscape()
    else UseKeyboardEscape() end
  end)
  TrackColorPicker()
  Geometry()
  window:Hide()
  Rebuild()
end

function UI.RegisterPages(classPages, pageOrder, pageLabels)
  pages, order, labels = classPages, pageOrder, pageLabels
end

function RH.ShowOptions(which)
  if not window then return end
  if which and pages[which] then selectedPage = which end
  suppressSearch = true
  searchBox:SetText("")
  suppressSearch = false
  Rebuild()
  if not window:IsShown() then RememberOlderWindows() end
  window:Show()
end

function RH.ToggleOptions()
  if not window then return end
  if window:IsShown() then window:Hide() else RH.ShowOptions() end
end

RH.On("PLAYER_LOGIN", CreateWindow)
RH.AddRefresh(function()
  if previewButton then previewButton:SetText(RH.preview and "Stop Preview" or "Preview HUD") end
end)
