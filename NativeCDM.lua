local _, RH = ...
if not RH.supported then return end

local CVAR = "cooldownViewerEnabled"
local pending = false
local function IsOn()
  local value = C_CVar and C_CVar.GetCVarBool and RH.Safe(C_CVar.GetCVarBool, CVAR)
  return RH.Plain(value) == true
end
local function Set(value)
  if not C_CVar or not C_CVar.SetCVar then return false end
  return pcall(C_CVar.SetCVar, CVAR, value)
end
local function Hide()
  if not RH.db or not RH.db.enabled or not RH.db.cooldown.hideNativeDisplay or not IsOn() then return end
  if InCombatLockdown() then pending = true return end
  local restore = VigilDB.nativeRestore or {}
  VigilDB.nativeRestore = restore
  local character = UnitGUID("player") or "unknown"
  if Set("0") then restore[character] = true end
end
local function Restore()
  if not VigilDB or type(VigilDB.nativeRestore) ~= "table" then return end
  local character = UnitGUID("player") or "unknown"
  if VigilDB.nativeRestore[character] and Set("1") then
    VigilDB.nativeRestore[character] = nil
  end
end
RH.On("PLAYER_LOGIN", function()
  if VigilDB and type(VigilDB.nativeRestore) == "table" then
    local character = UnitGUID("player") or "unknown"
    if VigilDB.nativeRestore[character] then Restore() end
  end
  Hide()
end)
RH.On("PLAYER_REGEN_ENABLED", function() if pending then pending = false Hide() end end)
RH.On("PLAYER_LOGOUT", Restore)
RH.AddRefresh(function()
  if RH.db and RH.db.enabled and RH.db.cooldown.hideNativeDisplay then Hide() else Restore() end
end)
