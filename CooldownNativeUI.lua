local _, RH = ...
if not RH.supported then return end

-- This adds a Vigil entry point to compatible Blizzard editor item frames. It never
-- writes to Blizzard's data provider or changes the native cooldown item frames.
local scanElapsed = 0
local ticker = CreateFrame("Frame")

local function Scan(frame, depth)
  if depth > 8 or not frame then return end
  if frame.IsForbidden and RH.Plain(RH.Safe(frame.IsForbidden, frame)) == true then return end
  if frame.GetCooldownID and not frame.VigilEditorButton then
    local cooldownID = RH.Plain(RH.Safe(frame.GetCooldownID, frame))
    local info = cooldownID and C_CooldownViewer and C_CooldownViewer.GetCooldownViewerCooldownInfo
      and RH.Safe(C_CooldownViewer.GetCooldownViewerCooldownInfo, cooldownID)
    local spellID = info and (RH.Plain(info.overrideSpellID) or RH.Plain(info.spellID))
    local width = frame.GetWidth and RH.Plain(RH.Safe(frame.GetWidth, frame))
    local height = frame.GetHeight and RH.Plain(RH.Safe(frame.GetHeight, frame))
    if type(spellID) == "number" and type(width) == "number" and width >= 90
      and type(height) == "number" and height >= 24 then
      local ok, button = pcall(CreateFrame, "Button", nil, frame)
      if not ok or not button then return end
      button:SetSize(25, 20)
      button:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -2, 2)
      local label = button:CreateFontString(nil, "OVERLAY")
      label:SetFont("Interface\\AddOns\\Vigil\\Media\\Fonts\\Inter-Regular.ttf", 10, "")
      label:SetTextColor(1, 0.7, 0.2)
      label:SetPoint("CENTER")
      label:SetText("+V")
      button:SetScript("OnClick", function()
        local current = RH.Plain(RH.Safe(frame.GetCooldownID, frame))
        local currentInfo = current and RH.Safe(C_CooldownViewer.GetCooldownViewerCooldownInfo, current)
        local currentSpell = currentInfo and (RH.Plain(currentInfo.overrideSpellID) or RH.Plain(currentInfo.spellID))
        RH.CDM.OpenEditor(currentSpell)
      end)
      button:SetScript("OnEnter", function()
        if GameTooltip then
          GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
          GameTooltip:SetText("Edit Vigil tracking")
          GameTooltip:Show()
        end
      end)
      button:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
      frame.VigilEditorButton = button
    end
  end
  if frame.GetChildren then
    local ok, children = pcall(function() return {frame:GetChildren()} end)
    if not ok then return end
    for _, child in ipairs(children) do Scan(child, depth + 1) end
  end
end

ticker:SetScript("OnUpdate", function(_, elapsed)
  if InCombatLockdown and InCombatLockdown() then return end
  scanElapsed = scanElapsed + elapsed
  if scanElapsed < 1 then return end
  scanElapsed = 0
  local settings = _G.CooldownViewerSettings
  if settings and settings.IsShown and settings:IsShown() then
    Scan(settings, 0)
  end
end)
