local _, RH = ...
if not RH.supported then return end

local Health = {}
RH.HUDHealth = Health

function Health.Percent(value, maximum)
  if UnitHealthPercent and CurveConstants and CurveConstants.ScaleTo100 then
    local percent = RH.Safe(UnitHealthPercent, "player", true, CurveConstants.ScaleTo100)
    if percent ~= nil then return percent end
  end
  local plainValue, plainMaximum = RH.Plain(value), RH.Plain(maximum)
  if type(plainValue) == "number" and type(plainMaximum) == "number" and plainMaximum > 0 then
    return plainValue / plainMaximum * 100
  end
end

local function CurrentHealthText(value)
  if value == nil then return "" end
  if RH.IsSecret(value) then
    local abbreviated = RH.Safe(AbbreviateLargeNumbers, value)
    if abbreviated ~= nil then return abbreviated end
    local ok, digits = pcall(string.format, "%d", value)
    return ok and digits or ""
  end
  if type(value) ~= "number" then return "" end
  if value >= 100000 then return tostring(math.floor(value / 1000)) .. " K" end
  return string.format("%d", value)
end

function Health.SetText(currentText, percentText, value, percent)
  local shownPercent = ""
  if percent ~= nil then
    local ok, formatted = pcall(string.format, "%.0f%%", percent)
    if ok then shownPercent = formatted end
  end
  local mode = RH.db.health.mode
  if mode == "both" then
    currentText:SetText(CurrentHealthText(value))
    percentText:SetText(shownPercent)
  elseif mode == "current" then
    currentText:SetText(CurrentHealthText(value))
    percentText:SetText("")
  else
    currentText:SetText(shownPercent)
    percentText:SetText("")
  end
end
