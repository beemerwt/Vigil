local _, RH = ...
if not RH.supported then return end

local CDM = RH.CDM
local Widgets = RH.UIWidgets
local Label, Button = Widgets.NewLabel, Widgets.Button
local WHITE = "Interface\\Buttons\\WHITE8X8"
local TILE, STEP, COLUMNS = 42, 51, 10
local panel, body, scroller, search, status, saveButton, menu, details, drawer, confirm, ghost, mouseEvents
local presetButton, dropdownMenu, nameDialog
local sections, tilePools = {}, {}
local UpdateDetails, RenderDrawer
local tab = 1
local selected, dragging, closing = nil, nil, false
local pickupMode, clickArmed, suppressMouseUp, ignoreReleaseOnce
local built, rendering = false, false

local trackChoices = {{"cooldown", "Cooldown"}, {"aura", "Aura"}}
local unitChoices = {{"target", "Target"}, {"player", "Player"}, {"focus", "Focus"}, {"pet", "Pet"}}
local kindChoices = {{"debuff", "Debuff"}, {"buff", "Buff"}}
local casterChoices = {{"mine", "Mine"}, {"any", "Any"}}
local absentChoices = {
  {"hide", "Hide", "Show this aura only while active. In Essential, it takes no slot when absent and the visible icons stay centered."},
  {"dim", "Keep dim slot", "Keep a dim icon in its editor position. Draw the active aura and timer over it when present."},
  {"show", "Show", "Show the icon while the aura is absent. An enabled Timer Alert also shows it in the final seconds."},
}
local rowChoices = {{"essential", "Essential"}, {"utility", "Utility"}}
local alertEffects = {{"border", "Border"}, {"actionGlow", "Action Glow"}}

local function Paint(parent, color)
  return Widgets.Paint(parent, "BACKGROUND", color)
end

local function Input(parent, width, hint)
  local edit = CreateFrame("EditBox", nil, parent)
  edit:SetSize(width, 27)
  edit:SetAutoFocus(false)
  Widgets.StyleInput(edit)
  edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  edit:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  if hint then
    local text = Label(parent, hint, 10)
    text:SetPoint("BOTTOMLEFT", edit, "TOPLEFT", 0, 3)
  end
  return edit
end

local function SpellName(id)
  local info = id and RH.SpellInfo(id)
  return (info and RH.Plain(info.name)) or ("Spell " .. tostring(id or "?"))
end

local function EntryName(entry)
  return entry.label or SpellName(entry.spellID)
end

local function Notice(message)
  if status then status:SetText(message or "") end
end

local function CursorSound(kind)
  local sound = SOUNDKIT and SOUNDKIT[kind]
  if sound and PlaySound then PlaySound(sound) end
end

local function Same(a, b)
  if not a or not b then return false end
  if a.uid or b.uid then return a.uid ~= nil and a.uid == b.uid end
  if a.blizzard or b.blizzard then
    return a.blizzard and b.blizzard and a.cooldownID == b.cooldownID
  end
  return a.native and b.native and a.spellID == b.spellID
end

local function HiddenEntries()
  local result = {}
  local cfg = CDM.CurrentConfig()
  if not cfg then return result end
  for _, row in ipairs({"essential", "utility"}) do
    for _, spellID in ipairs(CDM.NativeIDs(row) or {}) do
      local override = cfg.nativeOverrides[spellID]
      if override and override.row == "hidden" then
        local entry = {spellID = spellID, row = "hidden", mode = override.mode or "cooldown",
          native = true, position = override.position or 100000}
        for key, value in pairs(override) do entry[key] = value end
        result[#result + 1] = entry
      end
    end
  end
  for _, entry in ipairs(cfg.entries) do
    if entry.row == "hidden" then result[#result + 1] = entry end
  end
  table.sort(result, function(a, b)
    return (a.position or 100000) < (b.position or 100000)
  end)
  return result
end

local function Entries(row)
  if row == "hidden" then return HiddenEntries() end
  return CDM.Entries(row)
end

local function FindSelected()
  if not selected then return nil end
  for _, row in ipairs({"essential", "utility", "hidden"}) do
    for _, entry in ipairs(Entries(row)) do
      if Same(selected, entry) then return entry end
    end
  end
end

local function CursorSpellID()
  if not GetCursorInfo then return nil end
  local kind, first, second, third = GetCursorInfo()
  if kind == "spell" then
    return type(third) == "number" and third or nil
  elseif kind == "petaction" then
    return first
  end
end

local function CanEdit()
  if InCombatLockdown and InCombatLockdown() then
    Notice("Edit cooldown entries after combat.")
    return false
  end
  return true
end

local function PositionFor(row, target, moving, after)
  local list = Entries(row)
  local filtered = {}
  for _, item in ipairs(list) do
    if not Same(item, moving) and not item.blizzard then filtered[#filtered + 1] = item end
  end
  local index = #filtered + 1
  if target then
    for i, item in ipairs(filtered) do
      if Same(item, target) then index = i + (after and 1 or 0) break end
    end
  end
  local previous, nextItem = filtered[index - 1], filtered[index]
  local before = previous and previous.position or 0
  local afterPosition = nextItem and nextItem.position or before + 100
  if afterPosition <= before then afterPosition = before + 1 end
  return (before + afterPosition) / 2
end

local function SelectTab(which)
  tab = which
  dropdownMenu:Hide()
  if menu then menu:Hide() end
  if details then details:Hide() end
  CDM.RenderEditor()
end

local function UpdateEntry(fields)
  if not CanEdit() then return false end
  local entry = FindSelected()
  if not entry then return false end
  local ok, reason = CDM.Update(entry, fields)
  if not ok then Notice(reason) return false end
  CDM.RenderEditor()
  return true
end

local function AddCopy(spellID, row, target, after)
  if not CanEdit() then return false end
  if type(spellID) ~= "number" then Notice("Drag a spell from the spellbook.") return false end
  local entry = {spellID = spellID, row = row, mode = "cooldown",
    position = PositionFor(row, target, nil, after)}
  if row == "essential" and RH.essentialAuraDefaults then
    for field, value in pairs(RH.essentialAuraDefaults[spellID] or {}) do entry[field] = value end
  end
  local ok, copy = CDM.Add(entry, true)
  if not ok then Notice(copy) return false end
  selected = copy
  CDM.RenderEditor()
  local valid = CDM.ValidateDraft()
  if not valid and details then CDM.ShowDetails(copy) end
  return true
end

local function MoveEntry(entry, row, target, after)
  if not CanEdit() then return false end
  if Same(entry, target) then return true end
  if entry.blizzard then return AddCopy(entry.spellID, row, target, after) end
  selected = entry
  return UpdateEntry({row = row, position = PositionFor(row, target, entry, after)})
end

local function DropSpell(row, target, after)
  if row ~= "essential" and row ~= "utility" then return end
  local spellID = CursorSpellID()
  if spellID and AddCopy(spellID, row, target, after) then
    suppressMouseUp = true
    if ClearCursor then ClearCursor() end
  end
end

local function Pointer()
  if not GetCursorPosition then return end
  local x, y = GetCursorPosition()
  local scale = UIParent.GetEffectiveScale and UIParent:GetEffectiveScale() or 1
  if type(x) == "number" and type(y) == "number" and type(scale) == "number" and scale > 0 then
    return x / scale, y / scale
  end
end

local function Contains(frame, x, y)
  if not frame or not frame:IsShown() or not frame.GetLeft then return false end
  local left, right, top, bottom = frame:GetLeft(), frame:GetRight(), frame:GetTop(), frame:GetBottom()
  return type(left) == "number" and type(right) == "number"
    and type(top) == "number" and type(bottom) == "number"
    and x >= left and x <= right and y >= bottom and y <= top
end

local function DropTarget()
  local x, y = Pointer()
  if not x or not Contains(scroller, x, y) then return end
  for _, overlay in ipairs({menu, details, drawer, confirm, dropdownMenu, nameDialog}) do
    if Contains(overlay, x, y) then return end
  end
  local foci
  local focusedRow
  if GetMouseFoci then foci = GetMouseFoci()
  elseif GetMouseFocus then foci = {GetMouseFocus()} end
  if type(foci) == "table" then
    for _, region in ipairs(foci) do
      local focus = region
      for _ = 1, 12 do
        if not focus then break end
        if focus.vigilDropRow and Contains(focus, x, y) then
          local target = focus.vigilEntry
          if target then
            return focus.vigilDropRow, target, x > (focus:GetLeft() + focus:GetRight()) / 2
          end
          focusedRow = focus.vigilDropRow
          break
        end
        focus = focus.GetParent and focus:GetParent()
      end
    end
  end
  for _, key in ipairs({"essential", "utility", "hidden"}) do
    local section = sections[key]
    if section and Contains(section.frame, x, y) then
      for _, tile in ipairs(tilePools[key]) do
        if Contains(tile, x, y) then
          return key, tile.vigilEntry, x > (tile:GetLeft() + tile:GetRight()) / 2
        end
      end
      return key
    end
  end
  return focusedRow
end

local function UpdateGhost()
  if not ghost or not ghost:IsShown() then return end
  local x, y = Pointer()
  if not x then return end
  ghost:ClearAllPoints()
  ghost:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x + 18, y - 18)
end

local function ClearPickup(redraw)
  if not dragging then return end
  dragging, pickupMode, clickArmed, ignoreReleaseOnce = nil, nil, nil, nil
  suppressMouseUp = true
  if ghost then ghost:Hide() end
  if mouseEvents then
    mouseEvents:UnregisterEvent("GLOBAL_MOUSE_DOWN")
    mouseEvents:UnregisterEvent("GLOBAL_MOUSE_UP")
  end
  if panel and panel.EnableKeyboard then panel:EnableKeyboard(false) end
  for _, pool in pairs(tilePools) do
    for _, tile in ipairs(pool) do tile.marker:Hide() end
  end
  if redraw then CDM.RenderEditor() end
end

local function BeginPickup(tile, mode)
  if dragging or not tile.vigilEntry or tile.vigilEntry.contextOnly or not CanEdit() then return end
  dragging, pickupMode, clickArmed = tile.vigilEntry, mode, false
  if GameTooltip then GameTooltip:Hide() end
  ghost.icon:SetTexture(tile.icon:GetTexture() or RH.SpellIcon(dragging.spellID)
    or "Interface\\Icons\\INV_Misc_QuestionMark")
  ghost:Show()
  UpdateGhost()
  tile:SetAlpha(0.28)
  CursorSound("UI_CURSOR_PICKUP_OBJECT")
  if panel.EnableKeyboard then panel:EnableKeyboard(true) end
  if mode == "click" then
    mouseEvents:RegisterEvent("GLOBAL_MOUSE_DOWN")
    mouseEvents:RegisterEvent("GLOBAL_MOUSE_UP")
  end
end

local function FinishDrag()
  if not dragging then return end
  local entry = dragging
  local row, target, after = DropTarget()
  ClearPickup(false)
  if row and MoveEntry(entry, row, target, after) then CursorSound("UI_CURSOR_DROP_OBJECT") end
  CDM.RenderEditor()
end

local function ReleaseDrag()
  if pickupMode ~= "drag" then return end
  if DropTarget() then FinishDrag() return end
  pickupMode, clickArmed, ignoreReleaseOnce = "click", false, true
  mouseEvents:RegisterEvent("GLOBAL_MOUSE_DOWN")
  mouseEvents:RegisterEvent("GLOBAL_MOUSE_UP")
end

local function ReceiveDrop(row, target)
  if pickupMode == "drag" then ReleaseDrag()
  elseif dragging then FinishDrag()
  else DropSpell(row, target) end
end

local function CreateTile(section)
  local tile = CreateFrame("Button", nil, section.grid)
  tile:SetSize(TILE, TILE)
  tile:RegisterForDrag("LeftButton")
  tile:EnableMouse(true)
  Paint(tile, {0, 0, 0, 1})
  tile.icon = tile:CreateTexture(nil, "ARTWORK")
  tile.icon:SetPoint("TOPLEFT", 1, -1)
  tile.icon:SetPoint("BOTTOMRIGHT", -1, 1)
  tile.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  tile.source = Label(tile, "", 9, true)
  tile.source:SetPoint("TOPLEFT", 3, -2)
  tile.source:SetTextColor(1, 0.68, 0.16)
  tile.mode = Label(tile, "", 9, true)
  tile.mode:SetPoint("BOTTOMRIGHT", -3, 2)
  tile.mode:SetTextColor(0.88, 0.91, 0.94)
  tile.marker = tile:CreateTexture(nil, "OVERLAY")
  tile.marker:SetTexture(WHITE)
  tile.marker:SetVertexColor(unpack(Widgets.Accent()))
  tile.marker:SetPoint("TOPLEFT", -3, 0)
  tile.marker:SetPoint("BOTTOMLEFT", -3, 0)
  tile.marker:SetWidth(2)
  tile.marker:Hide()
  tile:SetScript("OnEnter", function(self)
    if GameTooltip then
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(EntryName(self.vigilEntry))
      GameTooltip:AddLine((self.vigilEntry.contextOnly and "Cooldown ID " or "Spell ID ") .. self.vigilEntry.spellID, 0.75, 0.78, 0.82)
      GameTooltip:AddLine(self.vigilEntry.blizzard and "Blizzard: read-only" or
        (self.vigilEntry.native and "Blizzard baseline, Vigil controls" or "Vigil copy"), 1, 0.68, 0.16)
      if not self.vigilEntry.blizzard and not RH.Knows(self.vigilEntry.spellID) then
        GameTooltip:AddLine("Unavailable until learned", 1, 0.55, 0.45)
      end
      if not self.vigilEntry.blizzard then
        GameTooltip:AddLine(self.vigilEntry.mode == "aura" and "Tracks aura" or "Tracks spell cooldown", 0.8, 0.9, 1)
        GameTooltip:AddLine("Drag to move · Right-click for settings", 0.7, 0.75, 0.8)
      elseif not self.vigilEntry.contextOnly then
        GameTooltip:AddLine("Drag to add a Vigil copy", 0.7, 0.75, 0.8)
      end
      GameTooltip:Show()
    end
    if dragging then self.marker:Show() end
  end)
  tile:SetScript("OnLeave", function(self)
    if GameTooltip then GameTooltip:Hide() end
    self.marker:Hide()
  end)
  tile:SetScript("OnDragStart", function(self)
    BeginPickup(self, "drag")
  end)
  tile:SetScript("OnDragStop", function()
    if pickupMode == "drag" and (not IsMouseButtonDown or not IsMouseButtonDown("LeftButton")) then ReleaseDrag() end
  end)
  tile:SetScript("OnMouseDown", function()
    if not dragging then suppressMouseUp = nil else ignoreReleaseOnce = nil end
  end)
  tile:SetScript("OnReceiveDrag", function(self) ReceiveDrop(self.vigilDropRow, self.vigilEntry) end)
  tile:SetScript("OnMouseUp", function(self, button)
    if button == "RightButton" then
      if dragging then ClearPickup(true) else CDM.ShowMenu(self) end
    elseif button == "LeftButton" then
      if ignoreReleaseOnce then ignoreReleaseOnce = nil
      elseif pickupMode == "drag" then ReleaseDrag()
      elseif dragging then FinishDrag()
      elseif suppressMouseUp then suppressMouseUp = nil
      elseif GetCursorInfo and GetCursorInfo() then DropSpell(self.vigilDropRow, self.vigilEntry)
      else BeginPickup(self, "click") end
    end
  end)
  return tile
end

local function CreateSection(key, title)
  local frame = CreateFrame("Frame", nil, body)
  frame:SetWidth(544)
  frame:EnableMouse(true)
  frame.vigilDropRow = (key == "hidden" or key == "essential" or key == "utility") and key or nil
  local heading = Label(frame, title, 14, true)
  heading:SetPoint("TOPLEFT", 0, 0)
  if key == "essential" or key == "utility" then
    local add = Button(frame, "+", 24, function()
      drawer.targetRow = key
      drawer.target:SetValueText(Widgets.ChoiceText(rowChoices, key))
      drawer:Show()
      RenderDrawer()
    end, 22)
    add:SetPoint("TOPRIGHT", 0, 3)
    frame.add = add
  end
  local line = frame:CreateTexture(nil, "ARTWORK")
  line:SetTexture(WHITE)
  line:SetVertexColor(0.36, 0.41, 0.45, 1)
  line:SetPoint("TOPLEFT", 0, -21)
  line:SetPoint("TOPRIGHT", 0, -21)
  line:SetHeight(1)
  local grid = CreateFrame("Frame", nil, frame)
  grid:SetPoint("TOPLEFT", 0, -31)
  grid:SetSize(520, 45)
  grid:EnableMouse(true)
  grid.vigilDropRow = frame.vigilDropRow
  local empty = Label(grid, "", 12)
  empty:SetPoint("TOPLEFT", 4, -9)
  frame:SetScript("OnReceiveDrag", function() ReceiveDrop(frame.vigilDropRow) end)
  frame:SetScript("OnMouseUp", function(_, button) if button == "LeftButton" then ReceiveDrop(frame.vigilDropRow) end end)
  grid:SetScript("OnReceiveDrag", function() ReceiveDrop(grid.vigilDropRow) end)
  grid:SetScript("OnMouseUp", function(_, button) if button == "LeftButton" then ReceiveDrop(grid.vigilDropRow) end end)
  sections[key] = {frame = frame, grid = grid, heading = heading, empty = empty, title = title}
  tilePools[key] = {}
end

local function Filtered(entries, query)
  if not entries then return nil end
  if query == "" then return entries end
  local result = {}
  for _, entry in ipairs(entries) do
    if EntryName(entry):lower():find(query, 1, true)
      or tostring(entry.spellID):find(query, 1, true) then result[#result + 1] = entry end
  end
  return result
end

local function RenderSection(key, entries, y, query)
  local section = sections[key]
  local frame, grid, pool = section.frame, section.grid, tilePools[key]
  frame:ClearAllPoints()
  frame:SetPoint("TOPLEFT", body, "TOPLEFT", 0, y)
  frame:Show()
  for _, tile in ipairs(pool) do tile:Hide() end
  local filtered = Filtered(entries, query)
  local count = filtered and #filtered or 0
  section.heading:SetText(section.title .. (filtered and " (" .. count .. ")" or ""))
  section.empty:SetText(not filtered and "Blizzard category data unavailable" or count == 0 and "No spells" or "")
  section.empty:SetShown(count == 0)
  for index, entry in ipairs(filtered or {}) do
    if key == "buffs" or key == "bars" or key == "items" then entry.contextOnly = true end
    local tile = pool[index]
    if not tile then tile = CreateTile(section) pool[index] = tile end
    tile.vigilEntry = entry
    tile.vigilDropRow = section.frame.vigilDropRow
    tile:ClearAllPoints()
    tile:SetPoint("TOPLEFT", grid, "TOPLEFT", ((index - 1) % COLUMNS) * STEP, -math.floor((index - 1) / COLUMNS) * STEP)
    tile.icon:SetTexture(entry.icon or RH.SpellIcon(entry.spellID) or "Interface\\Icons\\INV_Misc_QuestionMark")
    local known = entry.blizzard or RH.Knows(entry.spellID)
    tile.icon:SetDesaturated(not known)
    tile:SetAlpha(dragging and Same(entry, dragging) and 0.28 or known and 1 or 0.55)
    tile.source:SetText(entry.blizzard and "B" or entry.native and "G" or "V")
    tile.mode:SetText(entry.blizzard and "" or entry.mode == "aura" and "A" or "C")
    tile:Show()
  end
  local lines = math.max(1, math.ceil(count / COLUMNS))
  local gridHeight = lines * STEP
  grid:SetHeight(gridHeight)
  local height = 31 + gridHeight + 13
  frame:SetHeight(height)
  return y - height - 16
end

local function ReadContext(categoryNames)
  return CDM.NativeContext(categoryNames)
end

local function HeldEntryExists()
  if not dragging then return true end
  local candidates
  if dragging.blizzard then
    candidates = ReadContext({"HiddenActive"}) or {}
    for _, entry in ipairs(candidates) do if Same(entry, dragging) then return true end end
    return false
  end
  for _, row in ipairs({"essential", "utility", "hidden"}) do
    candidates = Entries(row)
    for _, entry in ipairs(candidates) do if Same(entry, dragging) then return true end end
  end
  return false
end

function CDM.RenderEditor()
  if not built or rendering or not panel or not panel:IsShown() or not RH.db then return end
  if not CDM.HasDraft() then CDM.BeginDraft() end
  if not HeldEntryExists() then ClearPickup(false) end
  rendering = true
  local query = (search:GetText() or ""):lower()
  local y = -6
  for _, section in pairs(sections) do section.frame:Hide() end
  if tab == 1 then
    y = RenderSection("essential", Entries("essential"), y, query)
    y = RenderSection("utility", Entries("utility"), y, query)
  else
    y = RenderSection("buffs", ReadContext({"TrackedBuff"}), y, query)
    y = RenderSection("bars", ReadContext({"TrackedBar"}), y, query)
    y = RenderSection("items", ReadContext({"EquipSlotEssential", "EquipSlotTracked"}), y, query)
    local hidden = ReadContext({"HiddenActive"}) or {}
    for _, entry in ipairs(HiddenEntries()) do hidden[#hidden + 1] = entry end
    y = RenderSection("hidden", hidden, y, query)
  end
  body:SetHeight(math.max(1, -y + 12))
  if presetButton then presetButton:SetValueText(CDM.ActivePresetName()) end
  local valid, reason = CDM.ValidateDraft()
  saveButton:SetEnabled(valid and CDM.DraftChanged())
  saveButton:SetAlpha(valid and CDM.DraftChanged() and 1 or 0.45)
  if not valid then Notice(reason) end
  rendering = false
  if details and details:IsShown() and UpdateDetails then UpdateDetails() end
end

UpdateDetails = function()
  local entry = FindSelected()
  if not details then return end
  if not entry then details:Hide() return end
  details.title:SetText(SpellName(entry.spellID) .. (entry.native and "  [Game]" or "  [Vigil]"))
  details.mode:SetValueText(Widgets.ChoiceText(trackChoices, entry.mode or "cooldown"))
  local aura = entry.mode == "aura"
  local essentialAura = aura and entry.row == "essential"
  local whenAbsent = CDM.WhenAbsent(entry)
  local alert = essentialAura and entry.timerAlert == true
  for _, control in ipairs(details.auraControls) do control:SetShown(aura) end
  details.actionGlow:SetShown(essentialAura and not alert and whenAbsent ~= "show")
  details.actionGlow:SetValue(entry.actionGlow == true)
  details.timerAlert:SetShown(essentialAura)
  details.timerAlert:SetValue(alert)
  for _, control in ipairs(details.alertControls) do control:SetShown(alert) end
  if alert then
    details.alertSeconds:SetText(tostring(CDM.TimerAlertSeconds(entry)))
    details.alertEffect:SetValueText(Widgets.ChoiceText(alertEffects,
      entry.timerAlertEffect == "actionGlow" and "actionGlow" or "border"))
  end
  details:SetHeight(alert and 440 or essentialAura and 400 or 365)
  if aura then
    details.auraID:SetText(tostring(entry.auraID or entry.spellID))
    details.unit:SetValueText(Widgets.ChoiceText(unitChoices, entry.unit or "target"))
    details.kind:SetValueText(Widgets.ChoiceText(kindChoices, entry.auraKind or "debuff"))
    details.caster:SetValueText(Widgets.ChoiceText(casterChoices, entry.caster or "mine"))
    details.absent:SetValueText(Widgets.ChoiceText(absentChoices, whenAbsent))
  end
  details.remove:SetShown(not entry.native)
  details:Show()
end

function CDM.ShowDetails(entry)
  if dropdownMenu then dropdownMenu:Hide() end
  if entry and not entry.blizzard then selected = entry end
  if menu then menu:Hide() end
  UpdateDetails()
end

function CDM.ShowMenu(tile)
  if not tile or not tile.vigilEntry then return end
  local entry = tile.vigilEntry
  if entry.contextOnly then return end
  for _, child in ipairs({menu:GetChildren()}) do child:Hide() end
  local actions = {}
  if entry.blizzard then
    actions[#actions + 1] = {"Add to Essential", function() AddCopy(entry.spellID, "essential") end}
    actions[#actions + 1] = {"Add to Utility", function() AddCopy(entry.spellID, "utility") end}
  else
    actions[#actions + 1] = {"Tracking details", function() CDM.ShowDetails(entry) end}
    actions[#actions + 1] = {"Track " .. (entry.mode == "aura" and "cooldown" or "aura"), function()
      selected = entry
      if UpdateEntry({mode = entry.mode == "aura" and "cooldown" or "aura"}) then CDM.ShowDetails(entry) end
    end}
    for _, destination in ipairs({"essential", "utility", "hidden"}) do
      if destination ~= entry.row then
        local label = destination == "hidden" and "Not Displayed" or destination:sub(1, 1):upper() .. destination:sub(2)
        actions[#actions + 1] = {"Move to " .. label, function() MoveEntry(entry, destination) end}
      end
    end
    if entry.uid then
      actions[#actions + 1] = {"Remove Vigil copy", function()
        if not CanEdit() then return end
        CDM.Remove(entry.uid)
        if selected and Same(selected, entry) then selected = nil end
        CDM.RenderEditor()
      end}
    end
  end
  for index, action in ipairs(actions) do
    local item = menu.items[index]
    if not item then
      item = Button(menu, "", 190, nil, 27)
      item:SetPoint("TOPLEFT", 4, -4 - (index - 1) * 29)
      menu.items[index] = item
    end
    item:SetText(action[1])
    item:SetScript("OnClick", function() menu:Hide() action[2]() end)
    item:Show()
  end
  menu:SetHeight(#actions * 29 + 8)
  menu:ClearAllPoints()
  menu:SetPoint("TOPLEFT", tile, "TOPRIGHT", 4, 0)
  menu:Show()
end

local function PreferredSpellID(query)
  for id in pairs(RH.essentialAuraDefaults or {}) do
    if SpellName(id):lower() == query then return id end
  end
end

local function DrawerCandidates(query)
  local candidates, seen = {}, {}
  local function Add(id)
    if type(id) ~= "number" or seen[id] then return end
    seen[id] = true
    local name = SpellName(id)
    if name:lower():find(query, 1, true) or tostring(id):find(query, 1, true) then
      candidates[#candidates + 1] = {id = id, name = name}
    end
  end
  for _, row in ipairs({"essential", "utility"}) do
    for _, id in ipairs(CDM.NativeIDs(row) or {}) do Add(id) end
  end
  if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines
    and C_SpellBook.GetSpellBookSkillLineInfo and C_SpellBook.GetSpellBookItemInfo then
    local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
    local count = RH.Plain(RH.Safe(C_SpellBook.GetNumSpellBookSkillLines)) or 0
    for line = 1, math.min(count, 100) do
      local skill = RH.Safe(C_SpellBook.GetSpellBookSkillLineInfo, line)
      if type(skill) == "table" and not RH.IsSecret(skill) then
        local offset = RH.Plain(skill.itemIndexOffset) or 0
        local items = RH.Plain(skill.numSpellBookItems) or 0
        for index = offset + 1, offset + math.min(items, 300) do
          local info = RH.Safe(C_SpellBook.GetSpellBookItemInfo, index, bank)
          if type(info) == "table" and not RH.IsSecret(info) then
            Add(RH.Plain(info.spellID))
          end
        end
      end
    end
  end
  if RH.spells then for _, ranks in pairs(RH.spells) do Add(RH.KnownRank(ranks)) end end
  if RH.druidCatalogue then for _, item in ipairs(RH.druidCatalogue) do Add(item[1]) end end
  for id in pairs(RH.essentialAuraDefaults or {}) do Add(id) end
  local preferredID = PreferredSpellID(query)
  table.sort(candidates, function(a, b)
    if (a.id == preferredID) ~= (b.id == preferredID) then return a.id == preferredID end
    return a.name < b.name
  end)
  return candidates
end

RenderDrawer = function()
  if not drawer or not drawer:IsShown() then return end
  for _, button in ipairs(drawer.results) do button:Hide() end
  local query = (drawer.input:GetText() or ""):lower()
  if #query < 2 then return end
  local candidates = DrawerCandidates(query)
  for index = 1, math.min(7, #candidates) do
    local candidate = candidates[index]
    local button = drawer.results[index]
    if not button then
      button = Button(drawer, "", 300, function(self)
        if AddCopy(self.spellID, drawer.targetRow) then drawer:Hide() end
      end, 27)
      button:SetPoint("TOPLEFT", drawer.input, "BOTTOMLEFT", 0, -8 - (index - 1) * 29)
      drawer.results[index] = button
    end
    button.spellID = candidate.id
    button:SetText(candidate.name .. "  [" .. candidate.id .. "]")
    button:Show()
  end
end

local function CloseSaved()
  selected = nil
  if details then details:Hide() end
  if drawer then drawer:Hide() end
  if menu then menu:Hide() end
  if dropdownMenu then dropdownMenu:Hide() end
  if nameDialog then nameDialog:Hide() end
  closing = true
  panel:Hide()
  closing = false
end

local function Discard()
  ClearPickup(false)
  CDM.DiscardDraft()
  CloseSaved()
end

local function ShowNameDialog(title, initial, submit)
  nameDialog.title:SetText(title)
  nameDialog.input:SetText(initial or "")
  nameDialog.error:SetText("")
  nameDialog.submit = submit
  nameDialog:Show()
  nameDialog.input:SetFocus()
  nameDialog.input:HighlightText()
end

local function CommitDraft(after)
  ClearPickup(true)
  if not CanEdit() then return end
  if CDM.ActivePresetID() == CDM.BASELINE then
    ShowNameDialog("Save new cooldown preset", "", function(name)
      local ok, reason = CDM.SaveDraftAs(name)
      if not ok then return false, reason end
      after()
      return true
    end)
    return
  end
  local ok, reason = CDM.SaveDraft()
  if not ok then Notice(reason) return end
  after()
end

local function Save()
  CommitDraft(CloseSaved)
end

local function ShowConfirm(kind, action)
  confirm.kind = kind
  confirm.action = action
  if kind == "delete" then
    confirm.message:SetText("Delete this cooldown preset? Characters using it will return to Blizzard Baseline.")
    confirm.first:SetText("Delete")
    confirm.second:SetText("Keep preset")
    confirm.third:Hide()
  else
    confirm.message:SetText(kind == "switch" and "Save changes before switching presets?"
      or "Save your Vigil Cooldown Settings changes?")
    confirm.first:SetText("Save")
    confirm.second:SetText("Discard")
    confirm.third:SetText("Keep editing")
    confirm.third:Show()
  end
  confirm:Show()
end

local function RequestClose()
  ClearPickup(true)
  if CDM.DraftChanged() then ShowConfirm("close")
  else Discard() end
end

local function SwitchPreset(id)
  if id == CDM.ActivePresetID() then return end
  local function Apply()
    local ok, reason = CDM.SelectPreset(id)
    if not ok then Notice(reason) return end
    selected = nil
    CDM.BeginDraft()
    CDM.RenderEditor()
  end
  if CDM.DraftChanged() then ShowConfirm("switch", Apply) else Apply() end
end

local function ShowPresetChoices(items)
  dropdownMenu:Toggle(presetButton, items, function(item) item[1]() end, 9)
end

local function ShowLegacyMenu()
  local items = {}
  local names = {}
  for name in pairs(RH.store.profiles or {}) do names[#names + 1] = name end
  table.sort(names)
  for _, name in ipairs(names) do
    local source = name
    items[#items + 1] = {function()
      ShowNameDialog("Import from " .. source, source .. " Cooldowns", function(newName)
        local ok, reason = CDM.ImportLegacy(source, newName)
        if not ok then return false, reason end
        selected = nil
        CDM.BeginDraft()
        CDM.RenderEditor()
        return true
      end)
    end, source}
  end
  ShowPresetChoices(items)
end

local function ShowPresetMenu()
  local items = {}
  local active = CDM.ActivePresetID()
  for _, preset in ipairs(CDM.ListPresets()) do
    local id = preset.id
    items[#items + 1] = {function() SwitchPreset(id) end,
      (id == active and "*  " or "    ") .. preset.name}
  end
  items[#items + 1] = {function()
    ShowNameDialog("Save as new cooldown preset", "", function(name)
      local ok, reason = CDM.SaveDraftAs(name)
      if not ok then return false, reason end
      CDM.BeginDraft()
      CDM.RenderEditor()
      return true
    end)
  end, "+ Save as New Preset"}
  if active ~= CDM.BASELINE then
    items[#items + 1] = {function()
      ShowNameDialog("Rename cooldown preset", CDM.ActivePresetName(), function(name)
        local ok, reason = CDM.RenamePreset(active, name)
        if not ok then return false, reason end
        CDM.RenderEditor()
        return true
      end)
    end, "Rename Preset"}
    items[#items + 1] = {function()
      local function AskDelete()
        ShowConfirm("delete", function()
          local ok, reason = CDM.DeletePreset(active)
          if not ok then Notice(reason) return end
          selected = nil
          CDM.BeginDraft()
          CDM.RenderEditor()
        end)
      end
      if CDM.DraftChanged() then ShowConfirm("switch", AskDelete) else AskDelete() end
    end, "Delete Preset"}
  end
  items[#items + 1] = {function()
    if CDM.DraftChanged() then ShowConfirm("switch", ShowLegacyMenu)
    else ShowLegacyMenu() end
  end, "Import from HUD Profile..."}
  ShowPresetChoices(items)
end

local function Build()
  local ok, frame = pcall(CreateFrame, "Frame", "VigilCooldownEditor", UIParent, "BackdropTemplate")
  panel = ok and frame or CreateFrame("Frame", "VigilCooldownEditor", UIParent)
  panel:SetSize(600, 620)
  panel:SetPoint("CENTER")
  panel:SetFrameStrata("DIALOG")
  dropdownMenu = Widgets.CreateMenu(panel, "VigilCooldownEditorDropdown")
  panel:SetMovable(true)
  panel:EnableMouse(true)
  panel:RegisterForDrag("LeftButton")
  panel:SetScript("OnDragStart", panel.StartMoving)
  panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
  panel:SetScript("OnKeyDown", function(self, key)
    if self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(key ~= "ESCAPE") end
    if key == "ESCAPE" and not Widgets.DismissDropdown() and dragging then ClearPickup(true) end
  end)
  if panel.SetBackdrop then
    panel:SetBackdrop({bgFile = WHITE, edgeFile = WHITE, edgeSize = 1})
    panel:SetBackdropColor(0.07, 0.09, 0.11, 0.98)
    panel:SetBackdropBorderColor(0.48, 0.53, 0.57, 1)
  else Paint(panel, {0.07, 0.09, 0.11, 0.98}) end
  ghost = CreateFrame("Frame", nil, UIParent)
  ghost:SetSize(TILE, TILE)
  ghost:SetFrameStrata("TOOLTIP")
  ghost:EnableMouse(false)
  Paint(ghost, {0, 0, 0, 1})
  ghost.icon = ghost:CreateTexture(nil, "ARTWORK")
  ghost.icon:SetPoint("TOPLEFT", 1, -1)
  ghost.icon:SetPoint("BOTTOMRIGHT", -1, 1)
  ghost.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  ghost:Hide()
  mouseEvents = CreateFrame("Frame")
  mouseEvents:SetScript("OnEvent", function(_, event, button)
    if pickupMode ~= "click" then return end
    if event == "GLOBAL_MOUSE_DOWN" then
      ignoreReleaseOnce = nil
      if button == "LeftButton" and DropTarget() then clickArmed = true
      else ClearPickup(true) end
    elseif event == "GLOBAL_MOUSE_UP" and button == "LeftButton" and clickArmed then
      FinishDrag()
    end
  end)
  local title = Label(panel, "Cooldown Manager", 17, true)
  title:SetTextColor(unpack(Widgets.Accent()))
  title:SetPoint("TOPLEFT", 18, -17)
  local subtitle = Label(panel, "by Vigil", 11)
  subtitle:SetTextColor(0.64, 0.68, 0.73)
  subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)
  local close = Button(panel, "×", 28, RequestClose, 27)
  close:SetPoint("TOPRIGHT", -14, -12)
  local cooldownTab = Button(panel, "Cooldowns", 150, function() SelectTab(1) end, 29)
  cooldownTab:SetPoint("TOPLEFT", 18, -52)
  cooldownTab:SetScript("OnEnter", function() if dragging then SelectTab(1) end end)
  local buffTab = Button(panel, "Buffs and hidden", 150, function() SelectTab(2) end, 29)
  buffTab:SetPoint("LEFT", cooldownTab, "RIGHT", 7, 0)
  buffTab:SetScript("OnEnter", function() if dragging then SelectTab(2) end end)
  search = Input(panel, 310, "Search spells")
  search:SetPoint("TOPLEFT", 18, -105)
  search:SetScript("OnTextChanged", function() CDM.RenderEditor() end)
  scroller = CreateFrame("ScrollFrame", nil, panel)
  scroller:SetPoint("TOPLEFT", 18, -151)
  scroller:SetPoint("BOTTOMRIGHT", -34, 107)
  local scrollbar = Widgets.MakeScrollbar(panel, scroller)
  scrollbar:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -18, -151)
  scrollbar:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -18, 107)
  body = CreateFrame("Frame", nil, scroller)
  body:SetSize(548, 1)
  scroller:SetScrollChild(body)
  CreateSection("essential", "Essential Cooldowns")
  CreateSection("utility", "Utility Cooldowns")
  CreateSection("buffs", "Tracked Buffs")
  CreateSection("bars", "Tracked Bars")
  CreateSection("items", "Items")
  CreateSection("hidden", "Not Displayed")
  status = Label(panel, "Click or drag an icon to move it; drag spellbook spells to add copies.", 11)
  status:SetPoint("BOTTOMLEFT", 18, 60)
  status:SetWidth(564)
  status:SetWordWrap(true)
  local save = Button(panel, "Save", 92, Save, 29)
  save:SetPoint("BOTTOMRIGHT", -18, 14)
  saveButton = save
  local cancel = Button(panel, "Cancel", 92, Discard, 29)
  cancel:SetPoint("RIGHT", save, "LEFT", -7, 0)
  presetButton = Widgets.NewDropdown(panel, "", 248, ShowPresetMenu, 29)
  presetButton:SetPoint("BOTTOMLEFT", 18, 14)
  menu = CreateFrame("Frame", nil, panel)
  menu:SetSize(198, 40)
  menu:SetFrameStrata("TOOLTIP")
  Paint(menu, {0.08, 0.11, 0.14, 0.98})
  menu.items = {}
  menu:Hide()
  details = CreateFrame("Frame", nil, panel)
  details:SetSize(390, 365)
  details:SetPoint("CENTER", panel, "CENTER", 0, 4)
  details:SetFrameStrata("TOOLTIP")
  Paint(details, {0.08, 0.11, 0.14, 0.99})
  details.title = Label(details, "", 15, true)
  details.title:SetPoint("TOPLEFT", 16, -15)
  local detailsClose = Button(details, "×", 25, function() details:Hide() end, 25)
  detailsClose:SetPoint("TOPRIGHT", -12, -10)
  details.auraControls = {}
  local function TrackingChoice(field, title, y, choices, controls)
    local label = Label(details, title, 12)
    label:SetPoint("LEFT", details, "TOPLEFT", 16, y)
    local button = Widgets.NewDropdown(details, "", 160, function(self)
      dropdownMenu:Toggle(self, choices, function(choice) UpdateEntry({[field] = choice[1]}) end)
    end, 27)
    button:SetPoint("RIGHT", details, "TOPRIGHT", -16, y)
    if controls then
      controls[#controls + 1] = label
      controls[#controls + 1] = button
    end
    return button
  end
  details.mode = TrackingChoice("mode", "Track", -65, trackChoices)
  local auraLabel = Label(details, "Aura spell ID", 12)
  auraLabel:SetPoint("LEFT", details, "TOPLEFT", 16, -109)
  details.auraID = Input(details, 84)
  details.auraID:SetPoint("RIGHT", details, "TOPRIGHT", -105, -109)
  local auraSave = Button(details, "Set", 75, function()
    local id = tonumber(details.auraID:GetText())
    if not id or id <= 0 or id >= 10000000 or id ~= math.floor(id) then Notice("Enter a valid aura spell ID.") return end
    UpdateEntry({auraID = id})
  end, 27)
  auraSave:SetPoint("RIGHT", details, "TOPRIGHT", -16, -109)
  details.auraControls[#details.auraControls + 1] = auraLabel
  details.auraControls[#details.auraControls + 1] = details.auraID
  details.auraControls[#details.auraControls + 1] = auraSave
  details.unit = TrackingChoice("unit", "Unit", -147, unitChoices, details.auraControls)
  details.kind = TrackingChoice("auraKind", "Aura type", -185, kindChoices, details.auraControls)
  details.caster = TrackingChoice("caster", "Caster", -223, casterChoices, details.auraControls)
  details.absent = TrackingChoice("whenAbsent", "When absent", -261, absentChoices, details.auraControls)
  details.actionGlow = Widgets.NewCheckbox(details, "Action Glow", function(checked)
    if not UpdateEntry({actionGlow = checked}) then UpdateDetails() end
  end)
  details.actionGlow:SetPoint("RIGHT", details, "TOPRIGHT", -16, -304)
  details.timerAlert = Widgets.NewCheckbox(details, "Timer Alert", function(checked)
    if not UpdateEntry({timerAlert = checked}) then UpdateDetails() end
  end)
  details.timerAlert:SetPoint("LEFT", details, "TOPLEFT", 16, -304)
  local alertLabel = Label(details, "Seconds remaining", 12)
  alertLabel:SetPoint("LEFT", details, "TOPLEFT", 16, -342)
  details.alertSeconds = Input(details, 84)
  details.alertSeconds:SetPoint("RIGHT", details, "TOPRIGHT", -105, -342)
  local function SetAlertSeconds()
    local seconds = tonumber(details.alertSeconds:GetText())
    details.alertSeconds:ClearFocus()
    if not UpdateEntry({timerAlertSeconds = seconds or 0}) then UpdateDetails() end
  end
  details.alertSeconds:SetScript("OnEnterPressed", SetAlertSeconds)
  local alertSave = Button(details, "Set", 75, SetAlertSeconds, 27)
  alertSave:SetPoint("RIGHT", details, "TOPRIGHT", -16, -342)
  details.alertControls = {alertLabel, details.alertSeconds, alertSave}
  details.alertEffect = TrackingChoice("timerAlertEffect", "Alert effect", -380, alertEffects, details.alertControls)
  details.remove = Button(details, "Remove Vigil copy", 170, function()
    local entry = FindSelected()
    if not entry or not entry.uid or not CanEdit() then return end
    CDM.Remove(entry.uid)
    selected = nil
    details:Hide()
    CDM.RenderEditor()
  end, 27)
  details.remove:SetPoint("BOTTOMLEFT", 16, 16)
  details:Hide()
  drawer = CreateFrame("Frame", nil, panel)
  drawer:SetSize(345, 335)
  drawer:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -18, -143)
  drawer:SetFrameStrata("TOOLTIP")
  Paint(drawer, {0.08, 0.11, 0.14, 0.99})
  local drawerTitle = Label(drawer, "Add a spell", 14, true)
  drawerTitle:SetPoint("TOPLEFT", 16, -14)
  local drawerClose = Button(drawer, "×", 24, function() drawer:Hide() end, 24)
  drawerClose:SetPoint("TOPRIGHT", -12, -10)
  drawer.targetRow = "essential"
  drawer.target = Widgets.NewDropdown(drawer, "Essential", 120, function(self)
    dropdownMenu:Toggle(self, rowChoices, function(choice)
      drawer.targetRow = choice[1]
      self:SetValueText(choice[2])
    end)
  end, 27)
  drawer.target:SetPoint("TOPRIGHT", -16, -48)
  local rowLabel = Label(drawer, "Add to", 12)
  rowLabel:SetPoint("TOPLEFT", 16, -55)
  drawer.input = Input(drawer, 300, "Search name or enter one spell ID")
  drawer.input:SetPoint("TOPLEFT", 16, -94)
  drawer.input:SetScript("OnTextChanged", RenderDrawer)
  drawer.input:SetScript("OnEnterPressed", function(self)
    local value = self:GetText() or ""
    local id = tonumber(value) or PreferredSpellID(value:lower())
    if not id and C_Spell and C_Spell.GetSpellInfo then
      local info = RH.Safe(C_Spell.GetSpellInfo, value)
      id = info and RH.Plain(info.spellID)
    end
    if id and AddCopy(id, drawer.targetRow) then drawer:Hide() end
    self:ClearFocus()
  end)
  drawer.results = {}
  drawer:Hide()
  nameDialog = CreateFrame("Frame", nil, panel)
  nameDialog:SetSize(420, 165)
  nameDialog:SetPoint("CENTER", panel)
  nameDialog:SetFrameStrata("FULLSCREEN_DIALOG")
  Paint(nameDialog, {0.08, 0.11, 0.14, 1})
  nameDialog.title = Label(nameDialog, "", 14, true)
  nameDialog.title:SetPoint("TOPLEFT", 18, -17)
  nameDialog.input = Input(nameDialog, 380, "Preset name")
  nameDialog.input:SetPoint("TOPLEFT", 18, -64)
  nameDialog.error = Label(nameDialog, "", 11)
  nameDialog.error:SetTextColor(1, 0.52, 0.42)
  nameDialog.error:SetPoint("TOPLEFT", 18, -99)
  local function SubmitName()
    local ok, reason = nameDialog.submit(nameDialog.input:GetText())
    if ok then nameDialog:Hide() else nameDialog.error:SetText(reason or "Could not save preset.") end
  end
  nameDialog.input:SetScript("OnEnterPressed", SubmitName)
  local nameSave = Button(nameDialog, "Save", 95, SubmitName, 27)
  nameSave:SetPoint("BOTTOMRIGHT", -18, 14)
  local nameCancel = Button(nameDialog, "Cancel", 95, function() nameDialog:Hide() end, 27)
  nameCancel:SetPoint("RIGHT", nameSave, "LEFT", -7, 0)
  nameDialog:Hide()
  confirm = CreateFrame("Frame", nil, panel)
  confirm:SetSize(420, 155)
  confirm:SetPoint("CENTER", panel)
  confirm:SetFrameStrata("FULLSCREEN_DIALOG")
  Paint(confirm, {0.08, 0.11, 0.14, 1})
  confirm.message = Label(confirm, "", 13)
  confirm.message:SetPoint("TOPLEFT", 18, -20)
  confirm.message:SetWidth(385)
  confirm.message:SetWordWrap(true)
  confirm.first = Button(confirm, "Save", 115, function()
    local kind, action = confirm.kind, confirm.action
    confirm:Hide()
    if kind == "delete" then action()
    elseif kind == "switch" then CommitDraft(action)
    else Save() end
  end, 29)
  confirm.first:SetPoint("BOTTOMLEFT", 18, 18)
  confirm.second = Button(confirm, "Discard", 115, function()
    local kind, action = confirm.kind, confirm.action
    confirm:Hide()
    if kind == "close" then Discard()
    elseif kind == "switch" then CDM.DiscardDraft() action() end
  end, 29)
  confirm.second:SetPoint("LEFT", confirm.first, "RIGHT", 8, 0)
  confirm.third = Button(confirm, "Keep editing", 115, function() confirm:Hide() end, 29)
  confirm.third:SetPoint("LEFT", confirm.second, "RIGHT", 8, 0)
  confirm:Hide()
  panel:SetScript("OnHide", function(self)
    if closing then return end
    if nameDialog:IsShown() then self:Show() nameDialog:Hide() return end
    if dragging then
      ClearPickup(false)
      self:Show()
      CDM.RenderEditor()
      return
    end
    if CDM.DraftChanged() then self:Show() ShowConfirm("close")
    elseif CDM.HasDraft() then CDM.DiscardDraft() end
  end)
  panel:SetScript("OnUpdate", function()
    if not dragging then return end
    UpdateGhost()
    if not IsMouseButtonDown then return end
    local leftDown, rightDown = IsMouseButtonDown("LeftButton"), IsMouseButtonDown("RightButton")
    if pickupMode == "drag" and not leftDown then ReleaseDrag()
    elseif pickupMode == "click" then
      if not clickArmed and (leftDown or rightDown) then
        if leftDown and DropTarget() then clickArmed = true else ClearPickup(true) end
      elseif clickArmed and not leftDown then FinishDrag() end
    end
  end)
  panel:Hide()
  Widgets.SetWindowEscape("VigilCooldownEditor", true)
  built = true
end

function CDM.OpenEditor(spellID)
  if not built then Build() end
  if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.LoadAddOn
    and not RH.Plain(RH.Safe(C_AddOns.IsAddOnLoaded, "Blizzard_CooldownViewer"))
    and not (InCombatLockdown and InCombatLockdown()) then
    RH.Safe(C_AddOns.LoadAddOn, "Blizzard_CooldownViewer")
  end
  CDM.BeginDraft()
  if not panel:IsShown() then
    tab = 1
    search:SetText("")
  end
  panel:Show()
  if spellID then
    for _, row in ipairs({"essential", "utility", "hidden"}) do
      for _, entry in ipairs(Entries(row)) do
        if entry.native and entry.spellID == spellID then
          selected = entry
          tab = row == "hidden" and 2 or 1
          break
        end
      end
    end
  end
  CDM.RenderEditor()
  if selected then CDM.ShowDetails(selected) end
end

SLASH_VIGILCDM1 = "/vigilcdm"
SlashCmdList.VIGILCDM = function()
  CDM.OpenEditor()
end
