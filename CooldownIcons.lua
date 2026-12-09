local _, RH = ...
local Icons = {}
RH.CooldownIcons = Icons

local function ClearTimer(cooldown)
  if cooldown.Clear then cooldown:Clear() else cooldown:SetCooldown(0, 0) end
end

local function SetBinding(frame, id, tracking, policy)
  if frame.spell == id and frame.cooldownTracking == tracking then return false end
  if frame.spell and policy and policy.Reset then policy.Reset(frame) end
  ClearTimer(frame.cooldown)
  frame.spell, frame.cooldownTracking, frame.onCooldown = id, tracking, nil
  return true
end

local function CreateIcon(row, which, size)
  local frame = RH.NewIcon(row.holder, size, RH.CDM.EssentialIconTemplate(which))
  frame:EnableMouse(false)
  frame.cooldown = CreateFrame("Cooldown", nil, frame, "CooldownFrameTemplate")
  frame.cooldown:SetAllPoints(frame.texture)
  frame.cooldown:EnableMouse(false)
  if frame.cooldown.SetDrawEdge then frame.cooldown:SetDrawEdge(false) end
  if row.iconPolicy and row.iconPolicy.Decorate then row.iconPolicy.Decorate(frame) end
  return frame
end

-- Run class layout and cue setup before attaching a Lua aura, which can request reflow immediately.
function Icons.Bind(row, index, which, id, entry, relayout, prepare)
  local cfg = RH.db.cooldown
  local size = cfg[which .. "Size"]
  local frame = row.icons[index]
  if not frame then
    frame = CreateIcon(row, which, size)
    row.icons[index] = frame
  end

  local aura = entry.mode == "aura"
  local native = aura and RH.CDM.WhenAbsent(entry) ~= "show" and RH.CDM.NativeAvailable()
  local tracking = native and "nativeAura" or aura and "luaAura" or "cooldown"
  SetBinding(frame, id, tracking, row.iconPolicy)
  RH.CDM.UntrackAura(frame)
  if not native then RH.CDM.ClearNativeAuraSlot(frame) end

  frame:SetSize(size, size)
  frame.texture:SetTexture(RH.SpellIcon(id))
  frame.texture:SetAlpha(1)
  local auraBorderColors = cfg.auraBorderColors
  frame.rhAuraBorderColor = aura and auraBorderColors and auraBorderColors[entry.unit or "target"] or nil
  RH.Style.ApplyIcon(frame)
  if prepare then prepare(frame) end

  if native then
    frame.texture:SetVertexColor(1, 1, 1)
    frame.texture:SetDesaturated(false)
    frame:SetAlpha(1)
    frame.texture:SetAlpha(0.4)
    RH.CDM.TrackNativeAuraSlot(frame, entry, size)
  elseif aura then
    RH.CDM.TrackAura(frame, entry, relayout)
  end
  return frame
end

function Icons.RetireFrom(row, first)
  for index = first, #row.icons do
    local frame = row.icons[index]
    if frame.spell then
      frame:Hide()
      RH.CDM.UntrackAura(frame)
      RH.CDM.ClearNativeAuraSlot(frame)
      SetBinding(frame, nil, nil, row.iconPolicy)
      frame.rhAuraBorderColor = nil
    end
  end
end

-- An already bound spell icon can change spell without touching its row or aura layout.
function Icons.ReplaceSpell(frame, id)
  if SetBinding(frame, id, "cooldown") then frame.texture:SetTexture(RH.SpellIcon(id)) end
end

function Icons.ClassifyCooldown(enabled, active, onGCD, info)
  if enabled == false then return false end
  if active == nil then
    local duration = RH.Plain(info.duration)
    if type(duration) == "number" then return duration > 1.5 end
    return nil
  end
  return active == true and onGCD ~= true
end

local function ReadCooldown(id, classify)
  if not (C_Spell and C_Spell.GetSpellCooldown) then return nil end
  local info = RH.Safe(C_Spell.GetSpellCooldown, id)
  if type(info) ~= "table" or RH.IsSecret(info) then return nil end
  local enabled, active, onGCD = info.isEnabled, info.isActive, info.isOnGCD
  if RH.IsSecret(enabled) or RH.IsSecret(active) or RH.IsSecret(onGCD) then return nil, info end
  if classify then return classify(id, enabled, active, onGCD, info), info end
  return Icons.ClassifyCooldown(enabled, active, onGCD, info), info
end

function Icons.UpdateTimer(frame, classify)
  local cooldown, id = frame.cooldown, frame.spell
  local onCooldown, info = ReadCooldown(id, classify)
  if onCooldown == nil then onCooldown = frame.onCooldown or false end
  frame.onCooldown = onCooldown
  if not onCooldown then
    ClearTimer(cooldown)
    return false
  end

  if C_Spell and C_Spell.GetSpellCooldownDuration and cooldown.SetCooldownFromDurationObject then
    local duration = RH.Safe(C_Spell.GetSpellCooldownDuration, id, true)
    if type(duration) ~= "nil" and pcall(cooldown.SetCooldownFromDurationObject, cooldown, duration, true) then
      return true
    end
  end
  if info then
    local startTime, duration = RH.Plain(info.startTime), RH.Plain(info.duration)
    if type(startTime) == "number" and type(duration) == "number" then
      cooldown:SetCooldown(startTime, duration)
    end
  end
  return true
end
