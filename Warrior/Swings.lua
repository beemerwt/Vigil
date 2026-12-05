local _, RH = ...
if not RH.isWarrior then return end

local Swings = {}
RH.WarriorSwings = Swings

local DUAL_WIELD = 674
local MAIN_SLOT, OFF_SLOT = INVSLOT_MAINHAND or 16, INVSLOT_OFFHAND or 17
local block
local main, off = {}, {}
local offEligible, elapsed = false, 0
local pendingItem

local function CanUseOffhand()
  local trained = RH.Plain(RH.Safe(CanDualWield))
  if type(trained) ~= "boolean" then trained = RH.Knows(DUAL_WIELD) end
  if not trained then return false end

  local weapon = RH.Plain(RH.Safe(C_PaperDollInfo and C_PaperDollInfo.OffhandHasWeapon))
  if type(weapon) == "boolean" then return weapon end
  local item = RH.Plain(RH.Safe(GetInventoryItemID, "player", OFF_SLOT))
  if not item then pendingItem = nil return false end
  local _, _, _, _, _, class = RH.Safe(C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant, item)
  class = RH.Plain(class)
  if class == nil and pendingItem ~= item then
    pendingItem = item
    RH.Safe(C_Item and C_Item.RequestLoadItemDataByID, item)
  end
  return class == (Enum and Enum.ItemClass and Enum.ItemClass.Weapon or 2)
end

local function Reset(hand)
  hand.started, hand.duration = nil, nil
end

local function Fill(hand, speed, now)
  local duration = hand.duration or RH.Plain(speed)
  if type(duration) == "number" and duration > 0 then
    hand.bar:SetMinMaxValues(0, duration)
    hand.bar:SetValue(hand.started and math.min(duration, math.max(0, now - hand.started)) or duration)
  else
    hand.bar:SetMinMaxValues(0, 1)
    hand.bar:SetValue(0)
  end
end

local function Update()
  if not block or not block:IsShown() or not RH.db.enabled then return end
  if RH.preview then
    main.bar:SetMinMaxValues(0, 1)
    main.bar:SetValue(0.65)
    if offEligible then
      off.bar:SetMinMaxValues(0, 1)
      off.bar:SetValue(0.30)
    end
    return
  end
  local mainSpeed, offSpeed = RH.Safe(UnitAttackSpeed, "player")
  local now = GetTime()
  Fill(main, mainSpeed, now)
  if offEligible then Fill(off, offSpeed, now) end
end

local function SetVisibility()
  local enabled = RH.db.enabled and RH.db.swing.enabled
  block:SetShown(enabled)
  main.bar:SetShown(enabled)
  off.bar:SetShown(enabled and offEligible)
  local height = main.bar:GetHeight()
  block:SetHeight(offEligible and 2 * height + 1 or height)
end

local function SetEligibility()
  local eligible = CanUseOffhand()
  if eligible == offEligible then return false end
  offEligible = eligible
  Reset(off)
  return true
end

local function RefreshEquipment()
  if not block then return end
  if SetEligibility() then
    SetVisibility()
    RH.ReflowHUDStack()
  end
  Update()
end

function Swings.Attach(holder, mainBar, offBar)
  block, main.bar, off.bar = holder, mainBar, offBar
  mainBar:SetPoint("TOP", block, "TOP")
  offBar:SetPoint("TOP", mainBar, "BOTTOM", 0, -1)
  block:SetScript("OnUpdate", function(_, delta)
    elapsed = elapsed + delta
    if elapsed < 0.05 then return end
    elapsed = 0
    Update()
  end)
end

function Swings.Layout()
  SetEligibility()
  local db = RH.db
  for _, bar in ipairs({main.bar, off.bar}) do
    bar:SetSize(db.width, db.swing.height)
    RH.Style.ApplyBar(bar)
  end
  main.bar:SetStatusBarColor(RH.Color("swingMain"))
  off.bar:SetStatusBarColor(RH.Color("swingOff"))
  block:SetWidth(db.width)
  SetVisibility()
  Update()
end

RH.On("PLAYER_SWING", function(_, duration, swingType)
  if not block then return end
  duration, swingType = RH.Plain(duration), RH.Plain(swingType)
  if type(duration) ~= "number" or duration <= 0 then return end
  local types = Enum and Enum.PlayerSwingType
  local hand
  if swingType == (types and types.MainHand or 0) then
    hand = main
  elseif swingType == (types and types.OffHand or 1) and offEligible then
    hand = off
  end
  if not hand then return end
  hand.started, hand.duration = GetTime(), duration
  Update()
end)
RH.On("PLAYER_ENTERING_WORLD", function()
  Reset(main)
  Reset(off)
  RefreshEquipment()
end)
RH.On("PLAYER_EQUIPMENT_CHANGED", function(_, slot)
  if slot == MAIN_SLOT then Reset(main)
  elseif slot == OFF_SLOT then
    Reset(off)
    pendingItem = nil
  else return end
  RefreshEquipment()
end)
RH.On("SPELLS_CHANGED", RefreshEquipment)
RH.On("LEARNED_SPELL_IN_SKILL_LINE", RefreshEquipment)
RH.On("GET_ITEM_INFO_RECEIVED", function(_, item)
  if pendingItem and RH.Plain(item) == pendingItem then
    RefreshEquipment()
  end
end)
