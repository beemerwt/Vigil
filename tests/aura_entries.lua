-- Run from the Vigil directory with: luajit tests/aura_entries.lua
local function EntriesFor(class, entries, preview)
  local RH = {
    isMage = class == "Mage", isRogue = class == "Rogue", isDruid = class == "Druid",
    preview = preview, cooldownRows = {}, essentialFallback = {}, utilityFallback = {},
    spells = {}, formKind = "caster",
    CDM = {
      Entries = function() return entries, "ready" end,
      CurrentConfig = function() return {suppressNative = true, nativeOverrides = {}} end,
    },
    Knows = function() return false end,
    BestKnownForID = function() return nil end,
    KnownRank = function() return nil end,
    SpellInfo = function(id)
      local names = {[122] = "Frost Nova", [865] = "Frost Nova", [118] = "Polymorph"}
      return {name = names[id] or tostring(id)}
    end,
    Plain = function(value) return value end,
    On = function() end, AddRefresh = function() end,
  }
  assert(loadfile("CooldownIcons.lua"))("Vigil", RH)
  assert(loadfile(class .. "/Cooldowns.lua"))("Vigil", RH)
  return RH.CooldownEntries("essential", "caster")
end

local mageEntries = {
  {uid = 1, spellID = 122, auraID = 865, mode = "aura", row = "essential"},
  {uid = 2, spellID = 118, auraID = 118, mode = "aura", row = "essential"},
  {uid = 3, spellID = 118, mode = "cooldown", row = "essential"},
}
local live = EntriesFor("Mage", mageEntries, false)
local preview = EntriesFor("Mage", mageEntries, true)
assert(#live == 2 and live[1].uid == 1 and live[2].uid == 2,
  "Live Mage must keep configured Frost Nova and Polymorph aura entries")
assert(#preview == 3, "Preview should also show the unlearned cooldown entry")

for _, class in ipairs({"Rogue", "Druid"}) do
  local entries = {
    {uid = 1, spellID = 118, auraID = 118, mode = "aura", row = "essential"},
    {uid = 2, spellID = 118, mode = "cooldown", row = "essential"},
  }
  local result = EntriesFor(class, entries, false)
  local selected = result[1] and (result[1].cdmEntry or result[1])
  assert(#result == 1 and selected.uid == 1,
    class .. " must keep an unlearned aura entry while filtering an unlearned cooldown")
end

print("PASS: aura entries survive live filtering for Mage, Rogue, and Druid")
