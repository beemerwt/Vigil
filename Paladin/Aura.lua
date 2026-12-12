local _, RH = ...
if not RH.isPaladin then return end

local icon

local function SelectedAuraTexture()
  -- WoW Forever can show the same stance texture for different active auras.
  local count = RH.Plain(RH.Safe(GetNumShapeshiftForms))
  if type(count) ~= "number" then return end
  for index = 1, count do
    local _, active, _, spellID = RH.Safe(GetShapeshiftFormInfo, index)
    if RH.Plain(active) == true then
      spellID = RH.Plain(spellID)
      if type(spellID) ~= "number" or spellID <= 0 then return end
      local _, originalIconID = RH.Safe(C_Spell and C_Spell.GetSpellTexture, spellID)
      originalIconID = RH.Plain(originalIconID)
      if type(originalIconID) == "number" and originalIconID > 0 then return originalIconID end
      return
    end
  end
end

local function Update()
  if not icon or not RH.db then return end
  local texture
  if RH.db.enabled and RH.db.paladinAura.enabled then
    if RH.preview then texture = RH.previewIcon
    else texture = SelectedAuraTexture() end
  end
  icon.texture:SetTexture(texture)
  icon:SetShown(texture ~= nil)
end

RH.On("PLAYER_LOGIN", function()
  icon = RH.NewIcon(RH.hud, 38)
  icon:SetPoint("RIGHT", RH.hud, "LEFT", -4, 0)
  icon:Hide()
end)

RH.AddRefresh(function()
  if not icon then return end
  RH.Style.ApplyIcon(icon)
  Update()
end)

for _, event in ipairs({"PLAYER_ENTERING_WORLD", "UPDATE_SHAPESHIFT_FORM", "UPDATE_SHAPESHIFT_FORMS",
  "UPDATE_SHAPESHIFT_USABLE", "PLAYER_REGEN_ENABLED"}) do
  RH.On(event, Update)
end
