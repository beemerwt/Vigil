local _, RH = ...
if not RH.supported then return end

local CDM = {}
RH.CDM = CDM
local draft, draftPresetID
CDM.BASELINE = "baseline"
local absentModes = {hide = true, dim = true, show = true}

function CDM.WhenAbsent(entry)
  if absentModes[entry.whenAbsent] then return entry.whenAbsent end
  return entry.hideAbsent == false and "dim" or "hide"
end

local function ValidAlertSeconds(seconds)
  return type(seconds) == "number" and seconds > 0 and seconds < math.huge
end

function CDM.TimerAlertSeconds(entry)
  return ValidAlertSeconds(entry.timerAlertSeconds) and entry.timerAlertSeconds or 2
end

local function ValidID(id)
  return type(id) == "number" and id > 0 and id < 10000000 and id == math.floor(id)
end

local function CopyEntry(entry)
  local copy = {}
  for key, value in pairs(entry) do copy[key] = value end
  return copy
end

function CDM.NativeIDs(which)
  if not (C_CooldownViewer and C_CooldownViewer.GetCooldownViewerCategorySet
    and C_CooldownViewer.GetCooldownViewerCooldownInfo and Enum and Enum.CooldownViewerCategory) then return nil end
  local category = Enum.CooldownViewerCategory[which == "essential" and "Essential" or "Utility"]
  if category == nil then return nil end
  local settings = _G.CooldownViewerSettings
  local provider = settings and settings.GetDataProvider and RH.Safe(settings.GetDataProvider, settings)
  local ids = provider and provider.GetDefaultOrderedCooldownIDs
    and RH.Safe(provider.GetDefaultOrderedCooldownIDs, provider)
  local fromProvider = type(ids) == "table" and not RH.IsSecret(ids)
    and provider.GetCooldownDefaults ~= nil
  if not fromProvider then ids = RH.Safe(C_CooldownViewer.GetCooldownViewerCategorySet, category, true) end
  if type(ids) ~= "table" or RH.IsSecret(ids) then return nil end
  local result, seen = {}, {}
  for _, cooldownID in ipairs(ids) do
    if not RH.IsSecret(cooldownID) then
      local defaults = fromProvider and provider.GetCooldownDefaults
        and RH.Safe(provider.GetCooldownDefaults, provider, cooldownID)
      local defaultCategory = defaults and RH.Plain(defaults.category)
      if not fromProvider or defaultCategory == category then
        local info = RH.Safe(C_CooldownViewer.GetCooldownViewerCooldownInfo, cooldownID)
        if type(info) == "table" and not RH.IsSecret(info) then
          local flags = RH.Plain(info.flags)
          local hiddenFlag = Enum.CooldownSetSpellFlags and Enum.CooldownSetSpellFlags.HideByDefault
          local hidden = not fromProvider and type(flags) == "number" and type(hiddenFlag) == "number"
            and bit and bit.band and bit.band(flags, hiddenFlag) ~= 0
          local spellID = RH.Plain(info.overrideSpellID) or RH.Plain(info.spellID)
          if not hidden and ValidID(spellID) and not seen[spellID] then
            seen[spellID] = true
            result[#result + 1] = spellID
          end
        end
      end
    end
  end
  return result
end

function CDM.NativeContext(categoryNames)
  local settings = _G.CooldownViewerSettings
  local provider = settings and settings.GetDataProvider and RH.Safe(settings.GetDataProvider, settings)
  local enums = Enum and Enum.CooldownViewerCategory
  if not (provider and provider.GetOrderedCooldownIDsForCategory and enums) then return nil end
  local result, seen = {}, {}
  for _, categoryName in ipairs(categoryNames) do
    local category = enums[categoryName]
    if category then
      local ids = RH.Safe(provider.GetOrderedCooldownIDsForCategory, provider, category, true)
      if type(ids) == "table" and not RH.IsSecret(ids) then
        for _, cooldownID in ipairs(ids) do
          if not RH.IsSecret(cooldownID) and not seen[cooldownID] then
            local info = provider.GetCooldownInfoForID and RH.Safe(provider.GetCooldownInfoForID, provider, cooldownID)
            if not info and C_CooldownViewer and C_CooldownViewer.GetCooldownViewerCooldownInfo then
              info = RH.Safe(C_CooldownViewer.GetCooldownViewerCooldownInfo, cooldownID)
            end
            if type(info) == "table" and not RH.IsSecret(info) then
              local spellID = RH.Plain(info.overrideSpellID) or RH.Plain(info.spellID)
              if ValidID(spellID) or ValidID(cooldownID) then
                local itemSlot = RH.Plain(info.equipSlot)
                result[#result + 1] = {spellID = ValidID(spellID) and spellID or cooldownID,
                  cooldownID = cooldownID, blizzard = true, contextOnly = not ValidID(spellID),
                  label = itemSlot and ("Equipment slot " .. tostring(itemSlot)) or nil}
                seen[cooldownID] = true
              end
            end
          end
        end
      end
    end
  end
  return result
end

local function Presets()
  if not RH.store then return nil end
  RH.store.cooldownPresets = type(RH.store.cooldownPresets) == "table" and RH.store.cooldownPresets or {}
  RH.store.nextCooldownPresetID = tonumber(RH.store.nextCooldownPresetID) or 1
  return RH.store.cooldownPresets
end

function CDM.ListPresets()
  local result = {{id = CDM.BASELINE, name = "Blizzard Baseline"}}
  for id, preset in pairs(Presets() or {}) do
    if type(preset) == "table" and type(preset.name) == "string" then
      result[#result + 1] = {id = id, name = preset.name}
    end
  end
  table.sort(result, function(a, b)
    if a.id == CDM.BASELINE then return true end
    if b.id == CDM.BASELINE then return false end
    return a.name:lower() < b.name:lower()
  end)
  return result
end

function CDM.ActivePresetID()
  local id = RH.characterDB and RH.characterDB.cooldownPresetID or CDM.BASELINE
  if id ~= CDM.BASELINE and not (Presets() and Presets()[id]) then
    id = CDM.BASELINE
    if RH.characterDB then RH.characterDB.cooldownPresetID = nil end
  end
  return id
end

function CDM.ActivePresetName()
  local id = CDM.ActivePresetID()
  return id == CDM.BASELINE and "Blizzard Baseline" or Presets()[id].name
end

local function SavedConfig()
  local id = CDM.ActivePresetID()
  return id == CDM.BASELINE and {entries = {}, nativeOverrides = {}, nextEntryID = 1}
    or Presets()[id]
end

local function EntryState(cfg)
  return {entries = cfg.entries or {}, nativeOverrides = cfg.nativeOverrides or {},
    nextEntryID = cfg.nextEntryID or 1, suppressNative = cfg.suppressNative}
end

local function Config()
  if draft and draftPresetID ~= CDM.ActivePresetID() then draft, draftPresetID = nil, nil end
  local cfg = draft or (RH.db and SavedConfig())
  if not cfg then return nil end
  cfg.entries = type(cfg.entries) == "table" and cfg.entries or {}
  cfg.nativeOverrides = type(cfg.nativeOverrides) == "table" and cfg.nativeOverrides or {}
  cfg.nextEntryID = tonumber(cfg.nextEntryID) or 1
  return cfg
end
CDM.CurrentConfig = Config

local function CanChange()
  if InCombatLockdown and InCombatLockdown() then return false, "Edit cooldown presets after combat." end
  return true
end

local function CanChangeEntries()
  local ok, reason = CanChange()
  if not ok then return false, reason end
  if not draft and CDM.ActivePresetID() == CDM.BASELINE then
    return false, "Save the Blizzard baseline as a new preset."
  end
  return true
end

local function Equal(a, b)
  if type(a) ~= type(b) then return false end
  if type(a) ~= "table" then return a == b end
  for key, value in pairs(a) do if not Equal(value, b[key]) then return false end end
  for key in pairs(b) do if a[key] == nil then return false end end
  return true
end

function CDM.BeginDraft()
  if not RH.db then return false end
  local id = CDM.ActivePresetID()
  if draft and draftPresetID == id then return true end
  draftPresetID = id
  draft = RH.Copy(EntryState(SavedConfig()))
  return true
end

function CDM.HasDraft()
  return draft ~= nil and draftPresetID == CDM.ActivePresetID()
end

function CDM.DraftChanged()
  return CDM.HasDraft() and not Equal(draft, EntryState(SavedConfig())) or false
end

function CDM.DiscardDraft()
  draft, draftPresetID = nil, nil
  RH.Refresh()
end

function CDM.RevertDraft()
  if not CDM.HasDraft() then return end
  draft = RH.Copy(EntryState(SavedConfig()))
  RH.Refresh()
end

function CDM.ResetDraft()
  if not CDM.HasDraft() then return false end
  draft.entries, draft.nativeOverrides = {}, {}
  draft.nextEntryID, draft.suppressNative = 1, nil
  RH.Refresh()
  return true
end

function CDM.ValidateDraft()
  if not CDM.HasDraft() then return false, "No editor draft is open." end
  local seen = {}
  for _, row in ipairs({"essential", "utility"}) do
    for _, entry in ipairs(CDM.Entries(row)) do
      local signature = CDM.Signature(entry)
      if seen[signature] then return false, "Change or remove the duplicate tracking role before saving." end
      seen[signature] = true
    end
  end
  for _, entry in ipairs(draft.entries) do
    if entry.row == "hidden" then
      local signature = CDM.Signature(entry)
      if seen[signature] then return false, "Change or remove the duplicate tracking role before saving." end
      seen[signature] = true
    end
  end
  for _, row in ipairs({"essential", "utility"}) do
    for _, spellID in ipairs(CDM.NativeIDs(row) or {}) do
      local override = draft.nativeOverrides[spellID]
      if override and override.row == "hidden" then
        local signature = CDM.Signature({spellID = spellID, row = "hidden", mode = override.mode,
          auraID = override.auraID, unit = override.unit, auraKind = override.auraKind,
          caster = override.caster})
        if seen[signature] then return false, "Change or remove the duplicate tracking role before saving." end
        seen[signature] = true
      end
    end
  end
  return true
end

function CDM.SaveDraft()
  local canChange, changeReason = CanChange()
  if not canChange then return false, changeReason end
  if CDM.ActivePresetID() == CDM.BASELINE then return false, "Save the Blizzard baseline as a new preset." end
  local valid, reason = CDM.ValidateDraft()
  if not valid then return false, reason end
  local saved = SavedConfig()
  saved.entries = RH.Copy(draft.entries)
  saved.nativeOverrides = RH.Copy(draft.nativeOverrides)
  saved.nextEntryID = draft.nextEntryID
  saved.suppressNative = draft.suppressNative
  draft, draftPresetID = nil, nil
  RH.Refresh()
  return true
end

local function ValidName(name, exceptID)
  name = type(name) == "string" and name:match("^%s*(.-)%s*$") or nil
  if not name or name == "" or #name > 50 then return nil, "Enter a name of 1 to 50 characters." end
  if name:lower() == "blizzard baseline" then return nil, "That name is reserved." end
  for id, preset in pairs(Presets() or {}) do
    if id ~= exceptID and preset.name:lower() == name:lower() then return nil, "A preset with that name exists." end
  end
  return name
end

local function NextPresetID(presets)
  local id = RH.store.nextCooldownPresetID
  while presets[id] do id = id + 1 end
  RH.store.nextCooldownPresetID = id + 1
  return id
end

function CDM.SaveDraftAs(name)
  local canChange, changeReason = CanChange()
  if not canChange then return false, changeReason end
  local valid, reason = CDM.ValidateDraft()
  if not valid then return false, reason end
  name, reason = ValidName(name)
  if not name then return false, reason end
  local presets = Presets()
  local id = NextPresetID(presets)
  presets[id] = {name = name, entries = RH.Copy(draft.entries),
    nativeOverrides = RH.Copy(draft.nativeOverrides), nextEntryID = draft.nextEntryID,
    suppressNative = draft.suppressNative}
  draft, draftPresetID = nil, nil
  RH.characterDB.cooldownPresetID = id
  RH.Refresh()
  return true, id
end

function CDM.SelectPreset(id)
  local canChange, changeReason = CanChange()
  if not canChange then return false, changeReason end
  if id ~= CDM.BASELINE and not (Presets() and Presets()[id]) then return false, "Preset unavailable." end
  draft, draftPresetID = nil, nil
  RH.characterDB.cooldownPresetID = id == CDM.BASELINE and nil or id
  RH.Refresh()
  return true
end

function CDM.RenamePreset(id, name)
  local preset = Presets() and Presets()[id]
  if not preset then return false, "Choose a custom preset." end
  local reason
  name, reason = ValidName(name, id)
  if not name then return false, reason end
  preset.name = name
  return true
end

function CDM.DeletePreset(id)
  local canChange, changeReason = CanChange()
  if not canChange then return false, changeReason end
  local presets = Presets()
  if not presets or not presets[id] then return false, "Choose a custom preset." end
  local wasActive = RH.characterDB and RH.characterDB.cooldownPresetID == id
  local sorted = CDM.ListPresets()
  local nextID
  for index, item in ipairs(sorted) do
    if item.id == id then
      nextID = sorted[index + 1] and sorted[index + 1].id or sorted[2] and sorted[2].id
      break
    end
  end
  if nextID == id then nextID = nil end
  presets[id] = nil
  if wasActive then
    RH.characterDB.cooldownPresetID = nextID
  end
  draft, draftPresetID = nil, nil
  RH.Refresh()
  return true
end

function CDM.ImportLegacy(hudProfileName, newName)
  local canChange, changeReason = CanChange()
  if not canChange then return false, changeReason end
  local source = RH.store and RH.store.profiles and RH.store.profiles[hudProfileName]
  if not source or type(source.cooldown) ~= "table" then return false, "HUD profile unavailable." end
  local reason
  newName, reason = ValidName(newName)
  if not newName then return false, reason end
  local legacy = RH.Copy(source.cooldown)
  CDM.Migrate(legacy)
  local presets = Presets()
  local id = NextPresetID(presets)
  presets[id] = {name = newName, entries = RH.Copy(legacy.entries or {}),
    nativeOverrides = RH.Copy(legacy.nativeOverrides or {}),
    nextEntryID = legacy.nextEntryID or 1, suppressNative = legacy.suppressNative}
  CDM.SelectPreset(id)
  return true, id
end

function CDM.Migrate(cfg)
  if type(cfg) ~= "table" or cfg.entriesVersion == 1 then return end
  cfg.entries = type(cfg.entries) == "table" and cfg.entries or {}
  local function Append(ids, row)
    for _, id in ipairs(ids or {}) do
      if ValidID(id) then
        local found = false
        if not cfg.suppressNative then
          for _, nativeID in ipairs(CDM.NativeIDs(row) or {}) do
            if nativeID == id then found = true break end
          end
        end
        for _, existing in ipairs(cfg.entries) do
          if existing.spellID == id and existing.row == row and existing.mode == "cooldown" then found = true break end
        end
        if not found then
          cfg.entries[#cfg.entries + 1] = {uid = cfg.nextEntryID or 1, spellID = id,
            row = row, mode = "cooldown", position = 100000}
          cfg.nextEntryID = (cfg.nextEntryID or 1) + 1
        end
      end
    end
  end
  if cfg.source == "custom" then
    cfg.suppressNative = true
    Append(cfg.customEssential, "essential")
    Append(cfg.customUtility, "utility")
  elseif cfg.source == "curated" then
    cfg.suppressNative = true
    if RH.isRogue and RH.spells then
      for _, row in ipairs({"essential", "utility"}) do
        local names = row == "essential" and RH.essentialFallback or RH.utilityFallback
        for _, key in ipairs(names) do Append({RH.spells[key][1]}, row) end
      end
    elseif RH.isDruid and RH.druidCatalogue then
      for _, entry in ipairs(RH.druidCatalogue) do
        if entry[2] then Append({entry[1]}, entry[2]) end
      end
    end
  end
  Append(cfg.extraEssential, "essential")
  Append(cfg.extraUtility, "utility")
  cfg.source, cfg.hidden = nil, nil
  cfg.extraEssential, cfg.extraUtility = nil, nil
  cfg.customEssential, cfg.customUtility = nil, nil
  cfg.entriesVersion = 1
end

function CDM.Signature(entry)
  if entry.mode ~= "aura" then
    return table.concat({entry.spellID or 0, entry.row or "", "cooldown"}, ":")
  end
  return table.concat({entry.spellID or 0, entry.row or "", entry.mode or "cooldown",
    entry.auraID or 0, entry.unit or "target", entry.auraKind or "debuff",
    entry.caster or "mine"}, ":")
end
local Signature = CDM.Signature

function CDM.Add(entry, allowDuplicate)
  local canChange, changeReason = CanChangeEntries()
  if not canChange then return false, changeReason end
  local cfg = Config()
  if not cfg or not ValidID(entry.spellID) then return false, "Choose a valid spell ID." end
  if entry.row ~= "essential" and entry.row ~= "utility" and entry.row ~= "hidden" then return false, "Choose a row." end
  entry.mode = entry.mode == "aura" and "aura" or "cooldown"
  if entry.mode == "aura" then
    entry.auraID = ValidID(entry.auraID) and entry.auraID or entry.spellID
    if entry.unit ~= "player" and entry.unit ~= "target" and entry.unit ~= "focus" and entry.unit ~= "pet" then entry.unit = "target" end
    entry.auraKind = entry.auraKind == "buff" and "buff" or "debuff"
    entry.caster = entry.caster == "any" and "any" or "mine"
    entry.hideAbsent = entry.hideAbsent ~= false
  end
  local signature = Signature(entry)
  if not allowDuplicate then
    for _, existing in ipairs(cfg.entries) do
      if Signature(existing) == signature then return false, "That tracking entry already exists." end
    end
    for _, existing in ipairs(CDM.Entries(entry.row)) do
      if Signature(existing) == signature then return false, "That tracking entry already exists." end
    end
  end
  local copy = CopyEntry(entry)
  copy.uid = cfg.nextEntryID
  cfg.nextEntryID = cfg.nextEntryID + 1
  copy.position = tonumber(copy.position) or 100000
  cfg.entries[#cfg.entries + 1] = copy
  RH.Refresh()
  return true, copy
end

function CDM.Remove(uid)
  local canChange, changeReason = CanChangeEntries()
  if not canChange then return false, changeReason end
  local cfg = Config()
  if not cfg then return end
  for index, entry in ipairs(cfg.entries) do
    if entry.uid == uid then table.remove(cfg.entries, index) RH.Refresh() return true end
  end
end

function CDM.Move(uid, row, position)
  local canChange, changeReason = CanChangeEntries()
  if not canChange then return false, changeReason end
  local cfg = Config()
  if not cfg then return end
  for _, entry in ipairs(cfg.entries) do
    if entry.uid == uid then
      entry.row, entry.position = row, tonumber(position) or 100000
      RH.Refresh()
      return
    end
  end
end

function CDM.Override(spellID, fields)
  local canChange, changeReason = CanChangeEntries()
  if not canChange then return false, changeReason end
  local cfg = Config()
  if not cfg or not ValidID(spellID) then return end
  local override = cfg.nativeOverrides[spellID] or {}
  for key, value in pairs(fields) do override[key] = value end
  cfg.nativeOverrides[spellID] = override
  RH.Refresh()
end

function CDM.Update(entry, fields)
  local canChange, changeReason = CanChangeEntries()
  if not canChange then return false, changeReason end
  local cfg = Config()
  if not cfg or not entry then return false end
  if fields.timerAlertSeconds ~= nil and not ValidAlertSeconds(fields.timerAlertSeconds) then
    return false, "Enter a positive number of seconds."
  end
  if fields.whenAbsent ~= nil and not absentModes[fields.whenAbsent] then
    return false, "Choose when to show the aura icon."
  end
  local target
  if entry.uid then
    for _, owned in ipairs(cfg.entries) do if owned.uid == entry.uid then target = owned break end end
  else
    target = cfg.nativeOverrides[entry.spellID] or {}
  end
  if not target then return false end
  local candidate = CopyEntry(target)
  for key, value in pairs(fields) do candidate[key] = value end
  candidate.spellID = entry.spellID
  candidate.mode = candidate.mode == "aura" and "aura" or "cooldown"
  candidate.row = candidate.row or entry.row
  if candidate.row ~= "essential" and candidate.row ~= "utility" and candidate.row ~= "hidden" then
    return false, "Choose a row."
  end
  if candidate.mode == "aura" then
    if candidate.auraID ~= nil and not ValidID(candidate.auraID) then return false, "Choose a valid aura spell ID." end
    candidate.auraID = candidate.auraID or candidate.spellID
    candidate.unit = candidate.unit or "target"
    if candidate.unit ~= "player" and candidate.unit ~= "target" and candidate.unit ~= "focus" and candidate.unit ~= "pet" then return false, "Choose a unit." end
    candidate.auraKind = candidate.auraKind or "debuff"
    if candidate.auraKind ~= "buff" and candidate.auraKind ~= "debuff" then return false, "Choose buff or debuff." end
    candidate.caster = candidate.caster or "mine"
    if candidate.caster ~= "mine" and candidate.caster ~= "any" then return false, "Choose a caster filter." end
    if candidate.hideAbsent == nil then candidate.hideAbsent = true end
  end
  local signature = Signature(candidate)
  for _, row in ipairs({"essential", "utility"}) do
    for _, existing in ipairs(CDM.Entries(row)) do
      local same = entry.uid and existing.uid == entry.uid or
        entry.native and existing.native and existing.spellID == entry.spellID
      if not CDM.HasDraft() and not same and Signature(existing) == signature then
        return false, "That tracking entry already exists."
      end
    end
  end
  for key in pairs(fields) do target[key] = candidate[key] end
  if candidate.mode == "aura" then
    target.auraID, target.unit, target.auraKind, target.caster =
      candidate.auraID, candidate.unit, candidate.auraKind, candidate.caster
    target.hideAbsent = candidate.hideAbsent
  end
  if not entry.uid then cfg.nativeOverrides[entry.spellID] = target end
  RH.Refresh()
  return true
end

function CDM.Entries(which, fallback)
  local cfg = Config()
  if not cfg then return {}, "unavailable" end
  local native = CDM.NativeIDs(which)
  local status = native and (#native > 0 and "ready" or "empty") or "unavailable"
  if not native then native = fallback or {} end
  local result, serial = {}, 0
  if not cfg.suppressNative then
    for _, spellID in ipairs(native) do
      local override = cfg.nativeOverrides[spellID]
      if not override or (override.row or which) == which then
        serial = serial + 1
        local entry = {spellID = spellID, row = which, mode = "cooldown", native = true, position = serial * 100}
        if override then for key, value in pairs(override) do entry[key] = value end end
        result[#result + 1] = entry
      end
    end
  end
  -- Entries moved from the other native category retain their explicit Vigil placement.
  local other = which == "essential" and "utility" or "essential"
  local otherIDs = CDM.NativeIDs(other) or {}
  for _, spellID in ipairs(otherIDs) do
    local override = cfg.nativeOverrides[spellID]
    if override and override.row == which then
      local entry = {spellID = spellID, row = which, mode = "cooldown", native = true,
        position = override.position or 100000}
      for key, value in pairs(override) do entry[key] = value end
      result[#result + 1] = entry
    end
  end
  for _, entry in ipairs(cfg.entries) do
    if entry.row == which then result[#result + 1] = CopyEntry(entry) end
  end
  table.sort(result, function(a, b)
    if a.position ~= b.position then return a.position < b.position end
    if a.native ~= b.native then return a.native == true end
    return (a.uid or a.spellID) < (b.uid or b.spellID)
  end)
  return result, status
end

local monitor = CreateFrame("Frame")
local elapsedTime, lastOrder = 0, nil
monitor:SetScript("OnUpdate", function(_, elapsed)
  elapsedTime = elapsedTime + elapsed
  if elapsedTime < 1 or not RH.db then return end
  elapsedTime = 0
  local essential, utility = CDM.NativeIDs("essential"), CDM.NativeIDs("utility")
  local order = table.concat(essential or {}, ",") .. "|" .. table.concat(utility or {}, ",")
  if lastOrder == nil then lastOrder = order return end
  if lastOrder ~= order and not (InCombatLockdown and InCombatLockdown()) then
    lastOrder = order
    RH.Refresh()
    if CDM.RenderEditor then CDM.RenderEditor() end
  end
end)
