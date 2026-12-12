-- Run from the Vigil directory with: luajit tests/profiles.lua
local classes = {MAGE = "Mage", ROGUE = "Rogue", DRUID = "Druid", WARRIOR = "Warrior", PALADIN = "Paladin"}

local function Start(class, saved)
  UnitClass = function() return classes[class], class end
  SlashCmdList = {}
  VigilDB = {classes = saved}
  VigilCharacterDB = nil
  date = function() return "20261204-080000" end

  local onEvent
  CreateFrame = function()
    return {
      RegisterEvent = function() end,
      SetScript = function(_, _, callback) onEvent = callback end,
    }
  end

  local session = {refreshes = 0, controls = {}, messages = {}}
  DEFAULT_CHAT_FRAME = {
    AddMessage = function(_, message) session.messages[#session.messages + 1] = message end,
  }
  local addon = {}
  local pages
  addon.OptionsUI = {
    Header = function() end,
    Note = function() end,
    RegisterPages = function(registered) pages = registered end,
    Action = function(label, _, callback) session.controls[label] = {submit = callback} end,
    TextInput = function(label, value, callback)
      session.controls[label] = {value = value, submit = callback}
      return {HookScript = function() end}
    end,
  }
  addon.ShowOptions = function(page) pages[page]() end

  local options = (class == "PALADIN" and "Mage" or classes[class]) .. "/Options.lua"
  for path in io.lines("Vigil.toc") do
    if path == "Core.lua" or path == "HUDProfiles.lua" or path == "Paladin/Seal.lua" or path == options then
      assert(loadfile(path))("Vigil", addon)
    end
  end
  addon.On("PLAYER_LOGIN", function()
    session.loginProfile = addon.db
    session.refreshesAtLogin = session.refreshes
  end)
  addon.AddRefresh(function()
    session.refreshes = session.refreshes + 1
    session.visibleProfile = addon.db
  end)
  onEvent(nil, "PLAYER_LOGIN")
  addon.ShowOptions("profiles")
  return session
end

local function TestDeleteFallback(class)
  local default = {profile = "Stale", width = 290}
  local custom = {width = 345}
  local store = {
    active = "Custom", profiles = {Default = default, Custom = custom},
    sharedDefaultsVersion = 1,
  }
  local session = Start(class, {[class] = store})
  assert(session.loginProfile == custom and session.refreshesAtLogin == 0 and session.refreshes == 1,
    class .. " login listeners must see the selected saved profile before refresh")
  session.controls["Delete active profile"].submit()
  assert(session.controls["Active profile"].value == "Default"
    and session.visibleProfile == default and store.profiles.Custom == nil,
    class .. " deleting the active profile must select the saved Default")
  local code = session.controls["Export / import code"].value
  assert(code:find("70726F66696C65:s:44656661756C74", 1, true),
    class .. " deleting the active profile must export the name Default")
  session.controls["Delete active profile"].submit()
  assert(store.profiles.Default == default and session.refreshes == 2,
    class .. " Default cannot be deleted or trigger a refresh from a no-op")

  local onlyCustom = {
    active = "Custom", profiles = {Custom = {width = 345}}, sharedDefaultsVersion = 1,
  }
  session = Start(class, {[class] = onlyCustom})
  session.controls["Delete active profile"].submit()
  assert(session.controls["Active profile"].value == "Default" and session.visibleProfile.width == 240
    and session.refreshes == 2, class .. " deleting the only saved profile must create Default")
end

-- Sample settings serialized by the original Vigil exporter for each class.
local sampleFields = "636173742E73696465:s:41424F5645;656E61626C6564:b:66616C7365;"
  .. "6865616C74682E686569676874:n:3234;70726F66696C65:s:53616D706C65;"
  .. "7374796C652E626F72646572436F6C6F722E31:n:302E35;"
local function SampleCode(class)
  local rogueVersion = class == "ROGUE" and "7374796C6556657273696F6E:n:32;" or ""
  return "VIG1:" .. class .. ":" .. sampleFields .. rogueVersion .. "7769647468:n:333135"
end

local function TestOperations(class)
  local otherClass = class == "MAGE" and "ROGUE" or "MAGE"
  local otherStore = {active = "Other", profiles = {Other = {width = 451}}}
  local session = Start(class, {[otherClass] = otherStore})
  local initial = session.visibleProfile
  session.controls["Active profile"].submit("Copy")
  assert(session.visibleProfile ~= initial and session.visibleProfile.width == initial.width
    and session.controls["Active profile"].value == "Copy", class .. " create must clone the active settings")
  session.visibleProfile.width = 400
  session.controls["Active profile"].submit("Default")
  assert(session.visibleProfile == initial, class .. " switch must restore existing settings")
  session.controls["Active profile"].submit("Copy")
  assert(session.visibleProfile.width == 400, class .. " edits must stay with the copied profile")
  session.controls["Reset active profile"].submit()
  assert(session.visibleProfile.width == initial.width and session.controls["Active profile"].value == "Copy"
    and session.refreshes == 5, class .. " reset must retain the name and each operation must refresh once")
  assert(otherStore.active == "Other" and otherStore.profiles.Other.width == 451
    and next(otherStore.profiles, "Other") == nil, class .. " operations must stay in the current class")
end

local function TestCodeCompatibility(class)
  local session = Start(class)
  session.controls["Export / import code"].submit(SampleCode(class))
  local data = session.visibleProfile
  assert(data.width == 315 and data.health.height == 24 and data.enabled == false
    and data.cast.side == "ABOVE" and data.style.borderColor[1] == 0.5,
    class .. " a code from the original Vigil exporter must import its saved values")
  assert(session.controls["Active profile"].value == "Imported 20261204-080000",
    class .. " import must activate a timestamped profile")
  local code = session.controls["Export / import code"].value
  local prefix = "VIG1:" .. class .. ":"
  assert(code:sub(1, #prefix) == prefix, class .. " export must identify its class")
  local previous = ""
  for field in code:sub(#prefix + 1):gmatch("[^;]+") do
    assert(previous < field, class .. " export fields must be sorted")
    previous = field
  end
  session.controls["Export / import code"].submit(code)
  assert(session.visibleProfile.width == 315 and session.visibleProfile.health.height == 24
    and session.controls["Active profile"].value == "Imported 20261204-080000 2"
    and session.refreshes == 3, class .. " same-timestamp import must create and activate a new profile")
  local reexport = session.controls["Export / import code"].value
  local nameField = "70726F66696C65:s:496D706F727465642032303236313230342D303830303030"
  assert(reexport == code:gsub(nameField, nameField .. "2032"),
    class .. " export must remain identical after round trip except for the generated name")
end

local function TestLegacyImports()
  local mage = Start("MAGE")
  mage.controls["Export / import code"].submit("MHUD1:6865616C74682E686569676874:n:38;"
    .. "7374796C652E666F6E744F75746C696E65:s:4F55544C494E45")
  assert(mage.visibleProfile.health.height == 18 and mage.visibleProfile.style.fontOutline == "",
    "Mage legacy imports must migrate old health height and font outline")

  local rogue = Start("ROGUE")
  rogue.controls["Export / import code"].submit("RHUD1:636173742E656E61626C6564:b:66616C7365;"
    .. "737465616C74682E656E61626C6564:b:74727565;7468656D65:s:726F677565;7769647468:n:333030")
  local data = rogue.visibleProfile
  assert(data.stealth == nil and data.styleVersion == 2 and data.width == 240
    and data.cast.enabled == false and data.cast.side == "ABOVE" and data.theme == "default",
    "Rogue legacy imports must ignore stealth and run style, Castbar and theme migrations")
end

local function TestRejectedImports(class)
  local store = {profiles = {}, sharedDefaultsVersion = 1}
  local session = Start(class, {[class] = store})
  local export = session.controls["Export / import code"]
  local initial = session.visibleProfile
  local otherClass = class == "MAGE" and "DRUID" or "MAGE"
  local prefix = "VIG1:" .. class .. ":"
  local width = "7769647468:n:333135"
  for _, code in ipairs({
    SampleCode(otherClass),
    prefix .. width .. ";bad",
    prefix .. width .. ";6865616C7468:n:37",
    prefix .. "77696474682E686569676874:n:37",
  }) do
    local messageCount = #session.messages
    export.submit(code)
    local message = session.messages[messageCount + 1] or ""
    assert(message:find("Invalid profile code", 1, true) and session.visibleProfile == initial
      and session.controls["Active profile"].value == "Default" and next(store.profiles, "Default") == nil
      and session.controls["Export / import code"].value == export.value and session.refreshes == 1,
      class .. " must reject invalid imports without activating, saving or refreshing")
  end
end

for class in pairs(classes) do
  TestDeleteFallback(class)
  TestOperations(class)
  TestCodeCompatibility(class)
  TestRejectedImports(class)
end
TestLegacyImports()
local warrior = Start("WARRIOR")
warrior.visibleProfile.rage.height = 31
warrior.visibleProfile.swing.height = 5
warrior.controls["Active profile"].submit("Tank")
local warriorCode = warrior.controls["Export / import code"]
assert(warriorCode.value:find("VIG1:WARRIOR:", 1, true) == 1)
warriorCode.submit(warriorCode.value)
assert(warrior.visibleProfile.rage.height == 31 and warrior.visibleProfile.swing.height == 5,
  "Warrior profile round-trip must retain rage and swing settings")
local oldPaladin = Start("PALADIN", {PALADIN = {profiles = {
  Default = {paladinSeal = {enabled = false, color = {0.2, 0.4, 0.8, 1}}},
}}})
assert(not oldPaladin.visibleProfile.paladinSeal.enabled and oldPaladin.visibleProfile.paladinSeal.color == nil
  and oldPaladin.visibleProfile.paladinSeal.colors.righteousness[2] == 211 / 255,
  "old Paladin profiles must keep the toggle and receive the new per-seal defaults")

local orderedPaladin = Start("PALADIN", {PALADIN = {profiles = {
  Default = {barOrder = {"mana", "utility", "essential", "health"},
    paladinSeal = {enabled = false, colors = {command = {0.1, 0.2, 0.3, 1}}}},
  Reordered = {barOrder = {"seal", "health", "mana", "essential", "utility"}},
}}})
assert(table.concat(orderedPaladin.visibleProfile.barOrder, ",") == "mana,seal,utility,essential,health")
assert(not orderedPaladin.visibleProfile.paladinSeal.enabled and orderedPaladin.visibleProfile.paladinSeal.height == 3
  and orderedPaladin.visibleProfile.paladinSeal.colors.command[3] == 0.3)
orderedPaladin.controls["Active profile"].submit("Reordered")
assert(orderedPaladin.visibleProfile.barOrder[1] == "seal", "an existing seal timer position must stay in place")

local legacyFallback = Start("PALADIN", {PALADIN = {active = "Custom", profiles = {
  Default = {barOrder = {"health", "mana", "essential", "utility"}},
  Custom = {},
}}})
legacyFallback.controls["Delete active profile"].submit()
assert(legacyFallback.visibleProfile.paladinSeal.height == 3
  and table.concat(legacyFallback.visibleProfile.barOrder, ",") == "health,mana,seal,essential,utility",
  "deleting a custom profile must prepare the legacy Default before refreshing")

local paladin = Start("PALADIN")
paladin.controls["Active profile"].submit("Holy")
paladin.visibleProfile.paladinAura.enabled = false
paladin.visibleProfile.paladinSeal.enabled = false
paladin.visibleProfile.paladinSeal.height = 7
paladin.visibleProfile.paladinSeal.actionGlow = true
paladin.visibleProfile.paladinSeal.glowThreshold = 2.75
paladin.visibleProfile.paladinSeal.colors.command = {0.2, 0.4, 0.8, 1}
paladin.visibleProfile.mana.height = 27
paladin.controls["Active profile"].submit("Default")
assert(paladin.visibleProfile.paladinAura.enabled, "the aura toggle should be scoped to the active profile")
assert(paladin.visibleProfile.paladinSeal.enabled and paladin.visibleProfile.paladinSeal.colors.command[1] == 192 / 255,
  "the seal fill toggle and color should be scoped to the active profile")
assert(not paladin.visibleProfile.paladinSeal.actionGlow and paladin.visibleProfile.paladinSeal.glowThreshold == 2)
paladin.controls["Active profile"].submit("Holy")
local paladinCode = paladin.controls["Export / import code"]
assert(paladinCode.value:find("VIG1:PALADIN:", 1, true) == 1)
paladinCode.submit(paladinCode.value)
assert(not paladin.visibleProfile.paladinAura.enabled and paladin.visibleProfile.mana.height == 27,
  "Paladin profile round-trip must retain mana and aura settings")
assert(not paladin.visibleProfile.paladinSeal.enabled and paladin.visibleProfile.paladinSeal.height == 7
  and paladin.visibleProfile.paladinSeal.colors.command[3] == 0.8,
  "Paladin profile round-trip must retain the seal timer toggle, height, and color")
assert(paladin.visibleProfile.paladinSeal.actionGlow and paladin.visibleProfile.paladinSeal.glowThreshold == 2.75)
print("PASS: deleting an active HUD profile falls back to Default across all classes")
print("PASS: HUD profile operations, Vigil exports and legacy imports")
print("PASS: invalid HUD profile imports leave saved profiles and active state intact")
