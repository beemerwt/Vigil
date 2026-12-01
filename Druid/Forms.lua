local _, RH = ...
if not RH.isDruid then return end

local byFormID = { [1] = "cat", [5] = "bear", [8] = "bear", [31] = "moonkin", [35] = "moonkin", [3] = "travel", [4] = "travel" }
local bySpellID = { [768] = "cat", [5487] = "bear", [9634] = "bear", [24858] = "moonkin", [783] = "travel", [1066] = "travel" }

local function Detect()
  local id = GetShapeshiftFormID and RH.Plain(RH.Safe(GetShapeshiftFormID))
  if id and byFormID[id] then return byFormID[id] end
  local count = GetNumShapeshiftForms and RH.Plain(RH.Safe(GetNumShapeshiftForms))
  if type(count) == "number" then
    for i = 1, count do
      local _, active, _, spell = RH.Safe(GetShapeshiftFormInfo, i)
      if RH.Plain(active) == true and bySpellID[RH.Plain(spell)] then return bySpellID[spell] end
    end
  end
  local power = UnitPowerType and RH.Plain(RH.Safe(UnitPowerType, "player"))
  if power == (Enum.PowerType.Energy or 3) then return "cat" end
  if power == (Enum.PowerType.Rage or 1) then return "bear" end
  return "caster"
end

function RH.FormPowerType()
  local kind = RH.formKind
  if kind == "cat" then return Enum.PowerType.Energy or 3, "energy" end
  if kind == "bear" then return Enum.PowerType.Rage or 1, "rage" end
  return Enum.PowerType.Mana or 0, "mana"
end

function RH.UpdateForm()
  local kind = Detect()
  if kind ~= RH.formKind then
    RH.formKind = kind
    if RH.SetDruidEssentialForm then RH.SetDruidEssentialForm() end
    if RH.LayoutHUD then RH.LayoutHUD() end
    if RH.RebuildCooldowns then RH.RebuildCooldowns() end
    if RH.UpdateResources then RH.UpdateResources() end
    if RH.UpdateDruidCues then RH.UpdateDruidCues() end
  end
end

RH.formKind = "caster"
local function Changed()
  RH.UpdateForm()
  if C_Timer and C_Timer.After then C_Timer.After(0.2, RH.UpdateForm) end
end
RH.On("PLAYER_ENTERING_WORLD", Changed)
RH.On("UPDATE_SHAPESHIFT_FORM", Changed)
RH.On("UPDATE_SHAPESHIFT_FORMS", Changed)
RH.On("UNIT_DISPLAYPOWER", function(_, unit) if unit == "player" then Changed() end end)
