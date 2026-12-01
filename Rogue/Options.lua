local _, RH = ...
if not RH.isRogue then return end

local UI = RH.OptionsUI
local Header, Note, Row, Button = UI.Header, UI.Note, UI.Row, UI.Button
local Toggle, Number, Choice = UI.Toggle, UI.Number, UI.Choice
local ColorSetting, Action, TextInput, NewLabel = UI.ColorSetting, UI.Action, UI.TextInput, UI.NewLabel

local function Hex(text)
  return tostring(text):gsub(".", function(char) return string.format("%02X", char:byte()) end)
end
local function Unhex(text)
  if #text % 2 ~= 0 or text:find("[^0-9A-F]") then return nil end
  return text:gsub("..", function(pair) return string.char(tonumber(pair, 16)) end)
end

local function ExportProfile()
  local entries = {}
  local function Visit(value, path)
    if type(value) == "table" then
      for key, child in pairs(value) do Visit(child, path == "" and tostring(key) or path .. "." .. tostring(key)) end
    else
      local kind = type(value) == "boolean" and "b" or type(value) == "number" and "n" or "s"
      entries[#entries + 1] = Hex(path) .. ":" .. kind .. ":" .. Hex(tostring(value))
    end
  end
  Visit(RH.db, "")
  table.sort(entries)
  return "VIG1:ROGUE:" .. table.concat(entries, ";")
end
RH.ExportProfile = ExportProfile

local function ImportProfile(code)
  if type(code) == "string" and code:sub(1, 6) == "RHUD1:" then
    code = "VIG1:ROGUE:" .. code:sub(7)
  end
  if type(code) ~= "string" or #code > 100000 or code:sub(1, 11) ~= "VIG1:ROGUE:" then return false end
  local data = RH.Copy(RH.defaults)
  data.cast = {}
  data.styleVersion = 0
  for entry in code:sub(12):gmatch("[^;]+") do
    local rawPath, kind, rawValue = entry:match("^([0-9A-F]+):([bns]):([0-9A-F]*)$")
    local path, stringValue = rawPath and Unhex(rawPath), rawValue and Unhex(rawValue)
    if not path or not stringValue or not path:match("^[%w_.]+$") then return false end
    local value
    if kind == "b" then value = stringValue == "true"
    elseif kind == "n" then value = tonumber(stringValue)
    else value = stringValue end
    if value == nil then return false end
    local target, pieces = data, {}
    for part in path:gmatch("[^.]+") do pieces[#pieces + 1] = tonumber(part) or part end
    if RH.defaults[pieces[1]] == nil and pieces[1] ~= "stealth" then return false end
    if pieces[1] ~= "stealth" then
      for i = 1, #pieces - 1 do
        if type(target[pieces[i]]) ~= "table" then target[pieces[i]] = {} end
        target = target[pieces[i]]
      end
      target[pieces[#pieces]] = value
    end
  end
  RH.MigrateStyle(data)
  RH.MigrateCast(data)
  RH.MigrateTheme(data)
  RH.Fill(data, RH.defaults)
  RH.NormalizeBarOrder(data)
  local baseName = "Imported " .. date("%Y%m%d-%H%M%S")
  local newName = baseName
  local suffix = 2
  while RH.store.profiles[newName] do
    newName = baseName .. " " .. suffix
    suffix = suffix + 1
  end
  RH.store.profiles[newName] = data
  RH.store.active = newName
  RH.db = data
  RH.db.profile = newName
  RH.Refresh()
  return true
end
RH.ImportProfile = ImportProfile

local function OrderPoison(key, step)
  local order = RH.db.poison.order
  for i, value in ipairs(order) do
    if value == key then
      local other = i + step
      if other >= 1 and other <= #order then order[i], order[other] = order[other], order[i] end
      RH.Refresh()
      RH.ShowOptions("poisons")
      return
    end
  end
end

local function OrderBar(key, step)
  local order = RH.db.barOrder
  for index, value in ipairs(order) do
    if value == key then
      local other = index + step
      if other < 1 or other > #order then return end
      order[index], order[other] = order[other], order[index]
      RH.Refresh()
      RH.ShowOptions("bars")
      return
    end
  end
end

local pages = {}
pages.welcome = function()
  Header("ROGUEHUD")
  Note("Energy, combo points, poison stock and weapon state, cooldown rows, and rogue combat cues in one movable HUD.")
  Note("The game's cooldown categories provide the default spell list. Use Vigil's Cooldown Manager for copies and tracking roles; known Rogue spells cover unavailable game categories.")
  Action("Move the HUD", RH.db.locked and "Unlock" or "Lock", function() RH.db.locked = not RH.db.locked RH.Refresh() RH.ShowOptions("welcome") end)
end

pages.general = function()
  Header("GENERAL")
  Toggle("Show Vigil", "enabled")
  local minimapRow = Row()
  UI.Checkbox(minimapRow, "Show minimap icon", RH.characterDB.minimapHidden ~= true, function(checked)
    RH.characterDB.minimapHidden = not checked
    RH.Refresh()
  end)
  Toggle("Lock position", "locked")
  Number("Horizontal position", "x", -1500, 1500, 1)
  Number("Vertical position", "y", -1000, 1000, 1)
  Number("Width", "width", 120, 700, 1, UI.EssentialRowTooltip)
  Number("Scale", "scale", 0.5, 2, 0.05)
  Number("Opacity", "alpha", 0.2, 1, 0.05)
  Choice("Theme", "theme", {{"default", "Default"}, {"dark", "Dark"}})
  UI.AccountAccent()
  Header("INTEGRATIONS")
  Toggle("EllesmereUI accent and mover", "ellesmere.enabled")
end

pages.appearance = function()
  Header("TEXTURES AND FONTS")
  Choice("Bar texture", "style.barTexture", {{"smooth", "Smooth"}, {"flat", "Flat"}, {"blizzard", "Blizzard"}})
  Choice("HUD font", "style.font", {{"Inter SemiBold", "Inter SemiBold"}, {"Inter Medium", "Inter Medium"}, {"Inter", "Inter"}, {"default", "Game default"}, {"friz", "Friz Quadrata"}, {"arial", "Arial Narrow"}})
  Number("General font size", "style.fontSize", 8, 24, 1)
  Choice("Font outline", "style.fontOutline", {{"", "None"}, {"OUTLINE", "Outline"}, {"THICKOUTLINE", "Thick outline"}})
  Header("BORDERS AND BACKGROUND")
  Number("Border size (pixels)", "style.borderSize", 0, 4, 1)
  ColorSetting("Border color", "style.borderColor")
  ColorSetting("Backdrop color", "style.backdropColor")
  Toggle("Drop shadow", "style.shadow")
  Header("ICONS")
  Choice("Icon shape", "style.iconShape", {{"square", "Square"}, {"rounded", "Rounded"}, {"circle", "Circle"}})
  Choice("Icon overlay", "style.iconOverlay", {{"none", "None"}, {"shade", "Shaded edges"}, {"gloss", "Gloss"}, {"both", "Shade and gloss"}})
  Number("Icon zoom", "style.iconZoom", 0, 0.25, 0.01)
  Toggle("Separate icon border", "style.ownIconBorder")
  Number("Icon border size (pixels)", "style.iconBorderSize", 0, 4, 1)
  ColorSetting("Icon border color", "style.iconBorderColor")
  Number("Cooldown swipe darkness", "style.swipeAlpha", 0, 1, 0.05)
  Header("RESOURCE COLORS")
  Note("Colors on this page edit the selected theme only. EllesmereUI can still supply the accent color.")
  local palette = RH.db.theme == "dark" and "darkColors" or "colors"
  for _, entry in ipairs({
    {"Energy", "energy"}, {"Health", "health"},
    {"Combo point 1", "combo1"}, {"Combo point 2", "combo2"},
    {"Combo point 3", "combo3"}, {"Combo point 4", "combo4"},
    {"Combo point 5", "combo5"}, {"Main-hand swing", "swingMain"},
    {"Off-hand swing", "swingOff"}, {"Text", "text"}, {"Accent", "accent"},
  }) do ColorSetting(entry[1], palette .. "." .. entry[2]) end
end

pages.bars = function()
  Header("BAR ORDER")
  Note("Top to bottom. Disabled bars keep their place in this list and take no HUD space.")
  local names = {
    essential = "Essential cooldowns", combo = "Combo Points",
    health = "Health", energy = "Energy", swing = "Swing lanes",
    utility = "Utility cooldowns",
  }
  for index, key in ipairs(RH.db.barOrder) do
    local frame = Row()
    local label = NewLabel(frame, names[key])
    label:SetPoint("LEFT", 30, 0)
    local down = Button(frame, "Down", 55, function() OrderBar(key, 1) end)
    down:SetPoint("RIGHT", -2, 0)
    down:SetEnabled(index < #RH.db.barOrder)
    local up = Button(frame, "Up", 55, function() OrderBar(key, -1) end)
    up:SetPoint("RIGHT", down, "LEFT", -5, 0)
    up:SetEnabled(index > 1)
    UI.OrderRow(frame, RH.db.barOrder, key, names[key])
  end
  Action("Restore default order", "Reset Order", function()
    RH.db.barOrder = RH.Copy(RH.defaults.barOrder)
    RH.Refresh()
    RH.ShowOptions("bars")
  end)
  Header("RESOURCE BARS")
  Number("Gap between HUD blocks", "stackGap", 0, 16, 1)
  Toggle("Energy bar", "energy.enabled")
  Number("Energy height", "energy.height", 1, 60, 1)
  Toggle("Energy number", "energy.text")
  Number("Energy text size", "energy.fontSize", 6, 40, 1)
  Toggle("Combo points", "combo.enabled")
  Number("Combo row height", "combo.height", 4, 30, 1)
  Number("Combo point gap", "combo.gap", 0, 16, 1)
  Toggle("Health bar", "health.enabled")
  Number("Health height", "health.height", 1, 60, 1)
  Toggle("Health text", "health.text")
  Choice("Health text format", "health.mode", {{"percent", "Percentage"}, {"current", "Current"}, {"both", "Both"}})
  Number("Health text size", "health.fontSize", 6, 40, 1)
  Header("HEALTH INDICATORS")
  Toggle("Combat gradient", "health.combatIndicator")
  ColorSetting("Combat gradient bottom", "health.combatBottom")
  ColorSetting("Combat gradient top", "health.combatTop")
  Toggle("PvP flag icon", "health.pvpIndicator")
  Toggle("Combat swords icon", "health.combatIcon")
  Header("SWING AND GCD")
  Toggle("Main-hand and off-hand swings", "swing.enabled")
  Toggle("Hide Blizzard ranged swing timer", "swing.hideBlizzardRanged")
  Number("Swing lane height", "swing.height", 1, 10, 1)
  Toggle("GCD border trail", "gcd.enabled")
  ColorSetting("GCD border color", "gcd.color")
end

pages.cast = function()
  Header("PLAYER CASTBAR")
  Note("A separate castbar for your casts and channels. It sits outside the HUD stack and replaces the game's player castbar while enabled.")
  Toggle("Show castbar", "cast.enabled")
  Choice("Placement", "cast.side", {{"BELOW", "Below HUD"}, {"ABOVE", "Above HUD"}})
  Number("Gap from HUD (screen pixels)", "cast.offset", 0, 200, 1)
  Number("Height", "cast.height", 12, 60, 1)
  Header("APPEARANCE")
  ColorSetting("Cast fill color", "cast.color")
  Choice("Texture", "cast.texture", {{"details", "Details Flat"}, {"flat", "Flat"}, {"smooth", "Smooth"}, {"blizzard", "Blizzard"}})
  Number("Text size", "cast.fontSize", 8, 24, 1)
  Choice("Spell name alignment", "cast.textAlign", {{"LEFT", "Left"}, {"CENTER", "Center"}, {"RIGHT", "Right"}})
  Number("Spell name horizontal offset (screen pixels)", "cast.textOffset", -200, 200, 1)
  Toggle("Show spell icon", "cast.icon")
  Number("Icon size", "cast.iconSize", 12, 80, 1)
  Number("Icon zoom", "cast.iconZoom", 0, 0.45, 0.01)
  Number("Icon gap (pixels)", "cast.iconGap", 0, 20, 1)
  Toggle("Show latency segment", "cast.latency")
end

pages.poisons = function()
  Header("POISONS")
  Note("Each badge counts the highest usable rank carried in your bags. Left click applies it to the main hand; right click applies it to the off hand.")
  Toggle("Show poison badges", "poison.enabled")
  Toggle("Show weapon status and time", "poison.showWeapon")
  Choice("Side", "poison.side", {{"LEFT", "Left"}, {"RIGHT", "Right"}})
  Number("Badge size", "poison.size", 20, 56, 1)
  Number("Badge gap", "poison.gap", 0, 16, 1)
  Number("Horizontal offset", "poison.x", -300, 300, 1)
  Number("Vertical offset", "poison.y", -300, 300, 1)
  Header("VISIBILITY AND ORDER")
  for _, key in ipairs(RH.db.poison.order) do
    Toggle(RH.poisons[key].name, "poison.visible." .. key)
    local frame = Row()
    local label = NewLabel(frame, RH.poisons[key].name .. " order")
    label:SetPoint("LEFT", 30, 0)
    local up = Button(frame, "Up", 55, function() OrderPoison(key, -1) end)
    up:SetPoint("RIGHT", -62, 0)
    local down = Button(frame, "Down", 55, function() OrderPoison(key, 1) end)
    down:SetPoint("RIGHT", -2, 0)
    UI.OrderRow(frame, RH.db.poison.order, key, RH.poisons[key].name)
  end
end

pages.cooldowns = function()
  Header("COOLDOWN ROWS")
  Toggle("Essential row", "cooldown.essential")
  Toggle("Utility row", "cooldown.utility")
  Action("Edit Blizzard-based entries and Vigil copies", "Open editor", function() RH.CDM.OpenEditor() end)
  Toggle("Hide Blizzard cooldown frames", "cooldown.hideNativeDisplay")
  Number("Essential icon size", "cooldown.essentialSize", 20, 56, 1, UI.EssentialRowTooltip)
  Number("Essential icon gap", "cooldown.essentialGap", 0, 16, 1, UI.EssentialRowTooltip)
  Number("Utility icon size", "cooldown.utilitySize", 20, 56, 1)
  Number("Utility icon gap", "cooldown.utilityGap", 0, 16, 1)
  Header("AURA BORDER COLORS")
  for _, unit in ipairs({"target", "focus", "player", "pet"}) do
    ColorSetting(unit:sub(1, 1):upper() .. unit:sub(2) .. " aura border", "cooldown.auraBorderColors." .. unit)
  end
  Header("ICON STATES")
  Toggle("Cooldown swipe", "cooldown.showSwipe")
  Toggle("Countdown numbers", "cooldown.showNumbers")
  Toggle("Grey out on cooldown", "cooldown.desaturate")
  Toggle("Tint when unusable or low on energy", "cooldown.dimUnusable")
  Toggle("Tint when out of range", "cooldown.outOfRange")
  Toggle("Only show on cooldown", "cooldown.hideReady")
  Note("Riposte is appended to Essential when learned. It appears during its cooldown or a detected post-parry opportunity, then closes its slot when hidden.")
  Number("Ready opacity", "cooldown.readyAlpha", 0, 1, 0.05)
  Number("Cooldown opacity", "cooldown.cooldownAlpha", 0, 1, 0.05)
  Note("When game categories are unavailable, known Rogue spells provide an automatic fallback.")
end

pages.hints = function()
  Header("ROTATION CUES")
  Toggle("Show cues", "hints.enabled")
  Note("Show cues also controls Riposte's red border during its post-parry opportunity. Riposte's icon visibility is unchanged.")
  Toggle("Slice and Dice expiry", "hints.slice")
  Toggle("Rupture expiry", "hints.rupture")
  Toggle("Finisher energy marks", "hints.energy")
  Number("Slice and Dice warning, seconds", "hints.sliceExpiry", 1, 15, 1)
  Number("Rupture warning, seconds", "hints.ruptureExpiry", 1, 15, 1)
end

pages.sounds = function()
  Header("CAST SOUNDS")
  Toggle("Enable custom cast sounds", "sounds.enabled")
  Note("One rule per line: spell ID, success or start, sound file path, channel. Files must be inside the game folder and use .ogg, .wav, or .mp3.")
  local lines = {}
  for _, rule in ipairs(RH.db.sounds.rules or {}) do
    lines[#lines + 1] = table.concat({rule.spell or 0, rule.when or "success", rule.path or "", rule.channel or "Master"}, ",")
  end
  TextInput("Rules, separated by semicolons", table.concat(lines, "; "), function(value)
    local rules = {}
    for line in value:gmatch("[^;]+") do
      local id, when, path, channel = line:match("^%s*(%d+)%s*,%s*(%w+)%s*,%s*([^,]+)%s*,%s*(%w+)%s*$")
      if id and (when == "start" or when == "success") and path and path:match("%.%w+$") then
        rules[#rules + 1] = {enabled = true, spell = tonumber(id), when = when, path = path, channel = channel}
      end
    end
    RH.db.sounds.rules = rules
    RH.Refresh()
  end)
end

pages.profiles = function()
  Header("PROFILES")
  Note("Profiles are independent of ForeverCatLitter. Changes save to the active profile immediately.")
  local names = {}
  for name in pairs(RH.store.profiles) do names[#names + 1] = name end
  table.sort(names)
  Note("Available: " .. table.concat(names, ", "))
  TextInput("Active profile", RH.store.active or "Default", function(name)
    if name == "" then return end
    if not RH.store.profiles[name] then RH.store.profiles[name] = RH.Copy(RH.db) end
    RH.store.active = name
    RH.db = RH.store.profiles[name]
    RH.Fill(RH.db, RH.defaults)
    RH.NormalizeBarOrder(RH.db)
    RH.db.profile = name
    RH.Refresh()
    RH.ShowOptions("profiles")
  end)
  Action("Reset active profile", "Reset", function()
    RH.store.profiles[RH.store.active] = RH.Copy(RH.defaults)
    RH.db = RH.store.profiles[RH.store.active]
    RH.db.profile = RH.store.active
    RH.Refresh()
    RH.ShowOptions("profiles")
  end)
  Action("Delete active profile", "Delete", function()
    local active = RH.store.active
    if active == "Default" then return end
    RH.store.profiles[active] = nil
    RH.store.active = "Default"
    RH.store.profiles.Default = RH.store.profiles.Default or RH.Copy(RH.defaults)
    RH.db = RH.store.profiles.Default
    RH.Refresh()
    RH.ShowOptions("profiles")
  end)
  local code = TextInput("Export / import code", ExportProfile(), function(value)
    if ImportProfile(value) then RH.Message("Profile imported") RH.ShowOptions("profiles")
    else RH.Message("Invalid profile code") end
  end)
  code:HookScript("OnEditFocusGained", function(self) self:HighlightText() end)
  Note("Press Enter in the code box to import. Exported codes can be copied with Ctrl+C.")
end

local order = {"welcome", "general", "appearance", "bars", "cast", "poisons", "cooldowns", "hints", "sounds", "profiles"}
local labels = {welcome = "Welcome", general = "General", appearance = "Appearance", bars = "Bars", cast = "Castbar", poisons = "Poisons", cooldowns = "Cooldowns", hints = "Cues", sounds = "Sounds", profiles = "Profiles"}

UI.RegisterPages(pages, order, labels)

SLASH_VIGIL1 = "/vigil"
SLASH_VIGIL2 = "/vhud"
SlashCmdList.VIGIL = function(msg)
  msg = (msg or ""):lower()
  if msg == "lock" then RH.db.locked = true RH.Message("HUD locked")
  elseif msg == "unlock" then RH.db.locked = false RH.Message("Drag the HUD to move it")
  elseif msg == "reset" then RH.db.x, RH.db.y = 0, -190 RH.Refresh()
  elseif msg == "preview" then RH.preview = not RH.preview RH.Refresh()
  elseif msg == "status" then RH.Message(RH.lastError or "No module errors reported")
  else RH.ShowOptions() end
end
