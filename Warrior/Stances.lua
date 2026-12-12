local _, RH = ...
if not RH.isWarrior then return end

local Stances = {order = {"battle", "defensive", "berserker"}}
RH.WarriorStances = Stances

local byFormID = {[17] = "battle", [18] = "defensive", [19] = "berserker"}
local bySpellID = {[2457] = "battle", [71] = "defensive", [2458] = "berserker"}

local battle = {battle = true}
local defensive = {defensive = true}
local berserker = {berserker = true}
local battleDefensive = {battle = true, defensive = true}
local battleBerserker = {battle = true, berserker = true}

-- Restrictions from the Forever spellbook, including all ranks for each family.
local families = {
  {battle, {100, 6178, 11578}}, -- Charge
  {battle, {7384, 7887, 11584, 11585}}, -- Overpower
  {battle, {694, 7400, 7402, 20559, 20560}}, -- Mocking Blow
  {battle, {20230}}, -- Retaliation
  {battle, {12292}}, -- Sweeping Strikes
  {battle, {1310222}}, -- Spearing Strike
  {battleDefensive, {772, 6546, 6547, 6548, 11572, 11573, 11574}}, -- Rend
  {battleDefensive, {6343, 8198, 8204, 8205, 11580, 11581}}, -- Thunder Clap
  {battleDefensive, {72, 1671, 1672}}, -- Shield Bash
  {battleDefensive, {1240287, 1240288, 1240289, 1240290}}, -- Vanguard Charge
  {battleBerserker, {1715, 7372, 7373}}, -- Hamstring
  {battleBerserker, {5308, 20658, 20660, 20661, 20662}}, -- Execute
  {defensive, {355}}, -- Taunt
  {defensive, {2565}}, -- Shield Block
  {defensive, {676}}, -- Disarm
  {defensive, {871}}, -- Shield Wall
  {defensive, {6572, 6574, 7379, 11600, 11601, 25288}}, -- Revenge
  {berserker, {18499}}, -- Berserker Rage
  {berserker, {1680}}, -- Whirlwind
  {berserker, {1719}}, -- Recklessness
  {berserker, {20252, 20616, 20617}}, -- Intercept
  {berserker, {6552, 6554}}, -- Pummel
}
local restrictions, ranks = {}, {}
for _, family in ipairs(families) do
  for _, id in ipairs(family[2]) do
    restrictions[id] = family[1]
    if #family[2] > 1 then ranks[id] = family[2] end
  end
end
for _, family in ipairs({
  {6673, 5242, 6192, 11549, 11550, 11551, 25289}, -- Battle Shout
  {23881, 23892, 23893, 23894}, -- Bloodthirst
  {845, 7369, 11608, 11609, 20569}, -- Cleave
  {1160, 6190, 11554, 11555, 11556}, -- Demoralizing Shout
  {78, 284, 285, 1608, 11564, 11565, 11566, 11567, 25286}, -- Heroic Strike
  {12294, 21551, 21552, 21553}, -- Mortal Strike
  {23922, 23923, 23924, 23925}, -- Shield Slam
  {1240193, 1464, 8820, 11604, 11605}, -- Slam
  {7386, 7405, 8380, 11596, 11597}, -- Sunder Armor
}) do
  for _, id in ipairs(family) do ranks[id] = family end
end

function Stances.KnownRank(id)
  return RH.KnownRank(ranks[id])
end

local charge = {[100] = true, [6178] = true, [11578] = true}

function Stances.Includes(stance, entryID, resolvedID)
  local allowed = restrictions[resolvedID] or restrictions[entryID]
  if stance == "defensive" and (charge[entryID] or charge[resolvedID]) and RH.Knows(1310317) then return true end
  return not allowed or allowed[stance] == true
end

local function Detect()
  local id = RH.Plain(RH.Safe(GetShapeshiftFormID))
  if byFormID[id] then return byFormID[id] end
  local count = RH.Plain(RH.Safe(GetNumShapeshiftForms))
  if type(count) ~= "number" then return end
  for index = 1, count do
    local _, active, _, spell = RH.Safe(GetShapeshiftFormInfo, index)
    if RH.Plain(active) == true then return bySpellID[RH.Plain(spell)] end
  end
end

local function Update()
  local stance = Detect()
  if stance and stance ~= Stances.active then
    Stances.active = stance
    if Stances.OnChanged then Stances.OnChanged() end
  end
end

local function Changed()
  Update()
  if C_Timer and C_Timer.After then C_Timer.After(0.2, Update) end
end

RH.On("PLAYER_LOGIN", Update)
RH.On("PLAYER_ENTERING_WORLD", Changed)
RH.On("UPDATE_SHAPESHIFT_FORM", Changed)
RH.On("UPDATE_SHAPESHIFT_FORMS", Changed)
