local _, RH = ...
if not (RH.isMage or RH.isPaladin) then return end

local UI = RH.OptionsUI
local Header, Note, Row, Button = UI.Header, UI.Note, UI.Row, UI.Button
local Toggle, Number, Choice = UI.Toggle, UI.Number, UI.Choice
local ColorSetting, Action, TextInput, NewLabel = UI.ColorSetting, UI.Action, UI.TextInput, UI.NewLabel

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
  Header(RH.isPaladin and "PALADIN" or "MAGEHUD")
  Note("Mana, optional health, cooldown rows, and a separate castbar in one movable HUD.")
  Note("The game's cooldown categories provide the default spell list. Use Vigil's Cooldown Manager to add copies and choose what each entry tracks.")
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
    {"Mana", "mana"}, {"Health", "health"}, {"Text", "text"}, {"Accent", "accent"},
  }) do ColorSetting(entry[1], palette .. "." .. entry[2]) end
end

pages.bars = function()
  Header("BAR ORDER")
  Note("Top to bottom. Disabled bars keep their place in this list and take no HUD space.")
  local names = {
    essential = "Essential cooldowns", health = "Health",
    mana = "Mana", seal = "Seal Timer", utility = "Utility cooldowns",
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
  Toggle("Mana bar", "mana.enabled")
  Number("Mana height", "mana.height", 1, 60, 1)
  Toggle("Mana number", "mana.text")
  Number("Mana text size", "mana.fontSize", 6, 40, 1)
  Toggle("Predict mana spent by casts", "mana.prediction")
  ColorSetting("Mana prediction color", "mana.predictionColor")
  Toggle("Health bar", "health.enabled")
  Number("Health height", "health.height", 1, 60, 1)
  Toggle("Health text", "health.text")
  Choice("Health text format", "health.mode", {{"percent", "Percentage"}, {"current", "Current"}, {"both", "Both"}})
  Number("Health text size", "health.fontSize", 6, 40, 1)
  Toggle("Predict incoming healing", "health.prediction")
  ColorSetting("Healing prediction color", "health.predictionColor")
  Header("INDICATORS")
  Toggle("Combat gradient", "health.combatIndicator")
  ColorSetting("Combat gradient bottom", "health.combatBottom")
  ColorSetting("Combat gradient top", "health.combatTop")
  UI.IndicatorOptions()
  Header("GLOBAL COOLDOWN")
  Toggle("GCD border trail", "gcd.enabled")
  ColorSetting("GCD border color", "gcd.color")
  if RH.isMage then
    Header("CLEARCASTING")
    Toggle("Clearcasting alert", "omen.enabled")
    Header("MISSILE BARRAGE")
    Toggle("Missile Barrage alert", "missileBarrage.enabled")
  else
    Header("PALADIN AURA")
    Toggle("Active Aura Icon", "paladinAura.enabled")
    Header("PALADIN SEAL")
    Toggle("Seal Timer", "paladinSeal.enabled")
    Number("Seal Timer Height", "paladinSeal.height", 1, 20, 1)
    Toggle("Seal Timer Action Glow", "paladinSeal.actionGlow")
    local threshold = RH.PaladinSealTimer
    local input
    input = TextInput("Glow Threshold (seconds)", tostring(threshold.GlowThreshold()), function(value)
      local seconds = tonumber(value)
      if threshold.ValidGlowThreshold(seconds) then
        RH.db.paladinSeal.glowThreshold = seconds
        RH.Refresh()
      else
        RH.Message("Enter a positive number of seconds.")
      end
      input:SetText(tostring(threshold.GlowThreshold()))
    end, "paladinSeal.glowThreshold")
    for _, seal in ipairs(RH.PaladinSeals) do
      ColorSetting(seal.label, "paladinSeal.colors." .. seal.key)
    end
  end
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

pages.cooldowns = function()
  Header("COOLDOWN ROWS")
  Toggle("Essential row", "cooldown.essential")
  Toggle("Utility row", "cooldown.utility")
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
  Toggle("Tint when unusable or low on mana", "cooldown.dimUnusable")
  Toggle("Tint when out of range", "cooldown.outOfRange")
  Toggle("Only show on cooldown", "cooldown.hideReady")
  Number("Ready opacity", "cooldown.readyAlpha", 0, 1, 0.05)
  Number("Cooldown opacity", "cooldown.cooldownAlpha", 0, 1, 0.05)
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
  if RH.isMage then
    Note("Profiles are independent of ForeverCatLitter. Changes save to the active profile immediately.")
  else
    Note("Changes save to the active Paladin profile immediately.")
  end
  local names = {}
  for name in pairs(RH.store.profiles) do names[#names + 1] = name end
  table.sort(names)
  Note("Available: " .. table.concat(names, ", "))
  TextInput("Active profile", RH.store.active or "Default", function(name)
    if RH.HUDProfiles.Switch(name) then RH.ShowOptions("profiles") end
  end)
  Action("Reset active profile", "Reset", function()
    RH.HUDProfiles.Reset()
    RH.ShowOptions("profiles")
  end)
  Action("Delete active profile", "Delete", function()
    if RH.HUDProfiles.Delete() then RH.ShowOptions("profiles") end
  end)
  local code = TextInput("Export / import code", RH.ExportProfile(), function(value)
    if RH.ImportProfile(value) then RH.Message("Profile imported") RH.ShowOptions("profiles")
    else RH.Message("Invalid profile code") end
  end)
  code:HookScript("OnEditFocusGained", function(self) self:HighlightText() end)
  Note("Press Enter in the code box to import. Exported codes can be copied with Ctrl+C.")
end

local order = {"welcome", "general", "appearance", "bars", "cast", "cooldowns", "sounds", "profiles"}
local labels = {welcome = "Welcome", general = "General", appearance = "Appearance", bars = "Bars", cast = "Castbar", cooldowns = "Cooldowns", sounds = "Sounds", profiles = "Profiles"}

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
