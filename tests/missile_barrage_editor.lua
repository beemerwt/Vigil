-- Run with luajit tests/missile_barrage_editor.lua [case].
-- Blizzard's generated SpellDocumentation and SpellBookDocumentation describe
-- numeric and name lookup, name-based overrides, and enumerated spellbook items.
-- The same-name result below is adversarial fixture data, not a claim about
-- exactly what WoW Forever returns for that name or lists in the spellbook.
local spellInfo = {
  [1459] = {spellID = 1459, name = "Arcane Intellect"},
  [400588] = {spellID = 400588, name = "Missile Barrage"},
  [400589] = {spellID = 400589, name = "Missile Barrage"},
}
C_Spell = {GetSpellInfo = function(identifier)
  if identifier == "Missile Barrage" then return spellInfo[400589] end
  return spellInfo[identifier]
end}
Enum = {SpellBookSpellBank = {Player = 0}}
local book = {400589, 1459}
C_SpellBook = {
  GetNumSpellBookSkillLines = function() return 1 end,
  GetSpellBookSkillLineInfo = function() return {itemIndexOffset = 0, numSpellBookItems = #book} end,
  GetSpellBookItemInfo = function(index) return spellInfo[book[index]] end,
}

-- Model the widget event and visibility boundary. Rendering calls have no
-- effect in the harness. The editor, model, and widgets are the real modules.
local frames = {}
local methods = {}
function methods:SetScript(event, handler) self.scripts[event] = handler end
function methods:HookScript(event, handler)
  local previous = self.scripts[event]
  self.scripts[event] = function(...)
    if previous then previous(...) end
    handler(...)
  end
end
function methods:Fire(event, ...)
  if event == "OnClick" and self.kind == "CheckButton" then self:SetChecked(not self:GetChecked()) end
  if self.scripts[event] then self.scripts[event](self, ...) end
end
function methods:SetChecked(value) self.checked = value end
function methods:GetChecked() return self.checked end
function methods:IsEnabled() return true end
function methods:GetStringWidth() return #self:GetText() * 6 end
function methods:SetShown(shown)
  if self.shown == shown then return end
  self.shown = shown
  self:Fire(shown and "OnShow" or "OnHide")
end
function methods:Show() self:SetShown(true) end
function methods:Hide() self:SetShown(false) end
function methods:IsShown() return self.shown end
function methods:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
function methods:SetText(value)
  if self.fontString then self.fontString:SetText(value) return end
  self.text = value
  if self.kind == "EditBox" then self:Fire("OnTextChanged", false) end
end
function methods:GetText() return self.fontString and self.fontString:GetText() or self.text end
function methods:SetFontString(fontString) self.fontString = fontString end
function methods:SetPoint(_, relativeTo, _, _, y) self.relativeTo, self.offsetY = relativeTo, y end
function methods:CreateTexture() return CreateFrame("Texture", nil, self) end
function methods:CreateFontString() return CreateFrame("FontString", nil, self) end
function methods:GetParent() return self.parent end
function methods:GetVerticalScroll() return 0 end
function methods:GetVerticalScrollRange() return 0 end
function methods:GetHeight() return 0 end
function methods:GetWidth() return self.width or 0 end
function methods:SetSize(width) self.width = width end
function methods:SetWidth(width) self.width = width end
function methods:GetFrameLevel() return 0 end
function methods:GetBottom() return nil end
function methods:HasFocus() return false end
for name in ([[
  ClearAllPoints ClearFocus EnableKeyboard EnableMouse EnableMouseWheel RegisterEvent RegisterForDrag RegisterForClicks
  SetAllPoints SetAlpha SetAutoFocus SetBlendMode SetClampedToScreen SetDesaturated
  SetEnabled SetFont SetFrameLevel SetFrameStrata SetHeight SetJustifyH SetMovable SetPropagateKeyboardInput SetScrollChild
  SetTexCoord SetTextColor SetTexture SetVertexColor SetVerticalScroll SetWordWrap UnregisterAllEvents
]]):gmatch("%S+") do
  methods[name] = function() end
end
CreateFrame = function(kind, name, parent)
  local frame = setmetatable({kind = kind, parent = parent, shown = true, text = "", scripts = {}},
    {__index = methods})
  frames[#frames + 1] = frame
  if name then _G[name] = frame end
  return frame
end
UIParent = CreateFrame("Frame")
SlashCmdList = {}
UISpecialFrames = {}
C_Timer = {After = function() end}

local function Copy(value)
  if type(value) ~= "table" then return value end
  local result = {}
  for key, field in pairs(value) do result[key] = Copy(field) end
  return result
end

local function OpenEditor(store)
  frames = {}
  local RH = {
    supported = true, isMage = true, db = {cooldown = {}},
    characterDB = {cooldownPresetID = 1}, store = store or {cooldownPresets = {{name = "Test"}}},
    Copy = Copy, Safe = function(fn, ...) return fn(...) end,
    Plain = function(value) return value end, IsSecret = function() return false end,
    SpellInfo = C_Spell.GetSpellInfo, SpellIcon = function(id) return id end,
    Knows = function(id) return id == 400588 or id == 1459 end,
    Refresh = function() end, On = function() end, AddRefresh = function() end,
  }
  for _, path in ipairs({"UIWidgets.lua", "CooldownModel.lua", "CooldownEditor.lua", "CooldownIcons.lua", "Mage/Cooldowns.lua"}) do
    assert(loadfile(path))("Vigil", RH)
  end
  RH.CDM.OpenEditor()
  return RH.CDM, RH.store
end

local function FindVisible(kind, text, parent)
  for _, frame in ipairs(frames) do
    if frame.kind == kind and frame:IsVisible() and (not parent or frame:GetParent() == parent)
      and (not text or frame:GetText() == text) then return frame end
  end
end

local function Visible(kind, text, parent)
  local frame = FindVisible(kind, text, parent)
  if frame then return frame end
  error(("No visible %s with text %s"):format(kind, tostring(text)))
end

local function OpenAddDrawer(row)
  local heading = Visible("FontString", row == "utility" and "Utility Cooldowns (0)" or "Essential Cooldowns (0)")
  Visible("Button", "+", heading:GetParent()):Fire("OnClick")
  local title = Visible("FontString", "Add a spell")
  return Visible("EditBox", nil, title:GetParent())
end

local function AddFromPicker(value, click, row)
  local input = OpenAddDrawer(row)
  input:SetText(value)
  if click then
    local firstResult
    -- The result buttons are anchored below the input in top-to-bottom order.
    for _, frame in ipairs(frames) do
      if frame.kind == "Button" and frame.relativeTo == input and frame:IsVisible()
        and (not firstResult or frame.offsetY > firstResult.offsetY) then
        firstResult = frame
      end
    end
    assert(firstResult, "no matching spell was shown")
    assert(firstResult:GetText() == "Missile Barrage  [400588]", "first result was " .. firstResult:GetText())
    firstResult:Fire("OnClick")
  else
    input:Fire("OnEnterPressed")
  end
end

local function AssertBarrage(entry)
  assert(entry and entry.spellID == 400588, "expected the Missile Barrage talent, got " .. tostring(entry and entry.spellID))
  assert(entry.mode == "aura", "expected Aura tracking, got " .. tostring(entry.mode))
  assert(entry.auraID == 400589 and entry.unit == "player" and entry.auraKind == "buff",
    "expected the Missile Barrage proc as a player buff")
  assert(entry.caster == "any" and entry.hideAbsent == true, "expected Any caster and Hide when absent")
end

local function AssertBarrageCooldown(entry)
  assert(entry and entry.mode == "cooldown" and entry.spellID == 400588,
    "Missile Barrage cooldown should use entry spell ID 400588")
end

local cases = {
  {"read legacy When absent settings", function(cdm)
    AddFromPicker("400588")
    local entry = cdm.Entries("essential")[1]
    cdm.ShowDetails(entry)
    Visible("FontString", "Hide")
    assert(cdm.Update(entry, {hideAbsent = false}))
    cdm.ShowDetails(entry)
    Visible("FontString", "Keep dim slot")
  end},
  {"save Show when absent", function(cdm, store)
    AddFromPicker("400588")
    cdm.ShowDetails(cdm.Entries("essential")[1])
    Visible("FontString", "Action Glow"):GetParent():Fire("OnClick")
    Visible("FontString", "Hide"):GetParent():Fire("OnClick")
    Visible("Button", "Show"):Fire("OnClick")
    assert(not FindVisible("FontString", "Action Glow"), "Show should hide standalone Action Glow")
    Visible("Button", "Save"):Fire("OnClick")
    cdm = OpenEditor(Copy(store))
    cdm.ShowDetails(cdm.Entries("essential")[1])
    assert(not FindVisible("FontString", "Action Glow"), "reopening should restore Show")
    Visible("FontString", "Show"):GetParent():Fire("OnClick")
    Visible("Button", "Keep dim slot"):Fire("OnClick")
    assert(Visible("FontString", "Action Glow"):GetParent():GetChecked(),
      "switching back should restore the saved glow")
  end},
  {"save an Essential aura Timer Alert", function(cdm, store)
    AddFromPicker("400588")
    cdm.ShowDetails(cdm.Entries("essential")[1])
    local box = Visible("FontString", "Timer Alert"):GetParent()
    assert(not box:GetChecked(), "Timer Alert should start unchecked")
    box:Fire("OnClick")
    local function FindThreshold(seconds)
      for _, frame in ipairs(frames) do
        if frame.kind == "EditBox" and frame:GetParent() == box:GetParent() and frame:IsVisible()
          and frame:GetText() == seconds then return frame end
      end
    end
    local threshold = assert(FindThreshold("2"), "the threshold should start at two seconds")
    threshold:SetText("0")
    threshold:Fire("OnEnterPressed")
    assert(FindThreshold("2"), "a zero threshold should leave the saved value intact")
    threshold:SetText("1.5")
    threshold:Fire("OnEnterPressed")
    Visible("FontString", "Border"):GetParent():Fire("OnClick")
    Visible("Button", "Action Glow"):Fire("OnClick")
    Visible("Button", "Save"):Fire("OnClick")
    cdm = OpenEditor(Copy(store))
    cdm.ShowDetails(cdm.Entries("essential")[1])
    box = Visible("FontString", "Timer Alert"):GetParent()
    assert(box:GetChecked(), "the saved alert should survive reloading")
    assert(FindThreshold("1.5"), "the decimal threshold should survive reloading")
    assert(Visible("FontString", "Action Glow"):GetParent().kind == "Button",
      "the selected effect should survive reloading")
    local entry = cdm.Entries("essential")[1]
    assert(cdm.Update(entry, {row = "utility"}))
    cdm.ShowDetails(entry)
    assert(not FindVisible("FontString", "Timer Alert"), "Utility aura details should hide the alert")
    assert(cdm.Update(entry, {row = "essential", mode = "cooldown"}))
    cdm.ShowDetails(entry)
    assert(not FindVisible("FontString", "Timer Alert"), "cooldown details should hide the alert")
    assert(cdm.Update(entry, {mode = "aura"}))
    cdm.ShowDetails(entry)
    assert(Visible("FontString", "Timer Alert"):GetParent():GetChecked() and FindThreshold("1.5"),
      "returning to Essential aura tracking should restore the alert settings")
  end},
  {"save Action Glow", function(cdm, store)
    AddFromPicker("400588")
    cdm.ShowDetails(cdm.Entries("essential")[1])
    local box = Visible("FontString", "Action Glow"):GetParent()
    assert(box.kind == "CheckButton" and not box:GetChecked(), "Action Glow should start unchecked")
    box:Fire("OnClick")
    Visible("Button", "Save"):Fire("OnClick")
    cdm = OpenEditor(Copy(store))
    cdm.ShowDetails(cdm.Entries("essential")[1])
    assert(Visible("FontString", "Action Glow"):GetParent():GetChecked(), "the saved glow should survive reloading")
  end},
  {"keep Action Glow per entry and discard edits", function(cdm)
    AddFromPicker("400588")
    local barrage = cdm.Entries("essential")[1]
    local added, intellect = cdm.Add({spellID = 1459, row = "essential", mode = "aura"})
    assert(added)
    cdm.ShowDetails(barrage)
    Visible("FontString", "Action Glow"):GetParent():Fire("OnClick")
    cdm.ShowDetails(intellect)
    assert(not Visible("FontString", "Action Glow"):GetParent():GetChecked(), "another aura should keep its own choice")
    Visible("Button", "Save"):Fire("OnClick")
    cdm.OpenEditor()
    cdm.ShowDetails(barrage)
    Visible("FontString", "Action Glow"):GetParent():Fire("OnClick")
    Visible("Button", "Cancel"):Fire("OnClick")
    cdm.OpenEditor()
    cdm.ShowDetails(barrage)
    assert(Visible("FontString", "Action Glow"):GetParent():GetChecked(), "Cancel should restore the saved checkmark")
  end},
  {"remember Action Glow outside Essential aura tracking", function(cdm)
    AddFromPicker("400588")
    local entry = cdm.Entries("essential")[1]
    cdm.ShowDetails(entry)
    Visible("FontString", "Action Glow"):GetParent():Fire("OnClick")
    for _, fields in ipairs({{row = "utility"}, {row = "hidden"}, {row = "essential", mode = "cooldown"}}) do
      assert(cdm.Update(entry, fields))
      cdm.ShowDetails(entry)
      assert(not FindVisible("FontString", "Action Glow"), "the checkbox should be limited to Essential aura tracking")
    end
    Visible("Button", "Save"):Fire("OnClick")
    cdm.OpenEditor()
    assert(cdm.Update(entry, {mode = "aura"}))
    cdm.ShowDetails(entry)
    assert(Visible("FontString", "Action Glow"):GetParent():GetChecked(), "restoring aura tracking should restore the glow")
  end},
  {"rank", function(cdm)
    AddFromPicker("Missile Barrage", true)
    AssertBarrage(cdm.Entries("essential")[1])
  end},
  {"enter", function(cdm)
    AddFromPicker("Missile Barrage")
    AssertBarrage(cdm.Entries("essential")[1])
  end},
  {"numeric", function(cdm)
    AddFromPicker("400588")
    AssertBarrage(cdm.Entries("essential")[1])
  end},
  {"edit and save", function(cdm)
    AddFromPicker("400588")
    local entry = cdm.Entries("essential")[1]
    cdm.ShowDetails(entry)
    local label = Visible("FontString", "Aura spell ID")
    Visible("EditBox", nil, label:GetParent()):SetText("1326083")
    Visible("Button", "Set", label:GetParent()):Fire("OnClick")
    Visible("Button", "Save"):Fire("OnClick")
    assert(not cdm.HasDraft(), "saving should close the editor draft")
    local saved = cdm.Entries("essential")[1]
    assert(saved.spellID == 400588 and saved.auraID == 1326083 and saved.mode == "aura",
      "the manually chosen aura spell ID should be saved")
  end},
  {"ordinary cooldown", function(cdm)
    AddFromPicker("1459")
    local entry = cdm.Entries("essential")[1]
    assert(entry.spellID == 1459 and entry.mode == "cooldown", "Arcane Intellect should use normal creation")
  end},
  {"explicit proc ID", function(cdm)
    AddFromPicker("400589")
    local entry = cdm.Entries("essential")[1]
    assert(entry.spellID == 400589 and entry.mode == "cooldown", "a numeric entry should preserve the explicit ID")
  end},
  {"utility cooldown by click", function(cdm)
    AddFromPicker("Missile Barrage", true, "utility")
    AssertBarrageCooldown(cdm.Entries("utility")[1])
  end},
  {"utility cooldown by name", function(cdm)
    AddFromPicker("Missile Barrage", false, "utility")
    AssertBarrageCooldown(cdm.Entries("utility")[1])
  end},
  {"switch to cooldown", function(cdm)
    AddFromPicker("400588")
    local entry = cdm.Entries("essential")[1]
    AssertBarrage(entry)
    assert(cdm.Update(entry, {mode = "cooldown"}))
    Visible("Button", "Save"):Fire("OnClick")
    assert(not cdm.HasDraft(), "saving should close the editor draft")
    AssertBarrageCooldown(cdm.Entries("essential")[1])
  end},
  {"save Action Glow for a Blizzard entry", function(_, store)
    Enum.CooldownViewerCategory = {Essential = 0, Utility = 1}
    C_CooldownViewer = {
      GetCooldownViewerCategorySet = function(category) return category == 0 and {1} or {} end,
      GetCooldownViewerCooldownInfo = function() return {spellID = 1459} end,
    }
    local cdm = OpenEditor(store)
    local entry = cdm.Entries("essential")[1]
    assert(entry.native and cdm.Update(entry, {mode = "aura"}))
    cdm.ShowDetails(entry)
    local box = Visible("FontString", "Action Glow"):GetParent()
    assert(not box:GetChecked(), "an existing Blizzard entry should start unchecked")
    box:Fire("OnClick")
    Visible("Button", "Save"):Fire("OnClick")
    cdm = OpenEditor(Copy(store))
    cdm.OpenEditor(1459)
    assert(Visible("FontString", "Action Glow"):GetParent():GetChecked(), "a Blizzard entry should keep its saved checkmark")
    C_CooldownViewer, Enum.CooldownViewerCategory = nil, nil
  end},
}
for _, case in ipairs(cases) do
  if not arg[1] or arg[1] == case[1] then
    case[2](OpenEditor())
    print("PASS: " .. case[1])
  end
end
