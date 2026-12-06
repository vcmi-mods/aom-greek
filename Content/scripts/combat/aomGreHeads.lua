-- Growing heads (three Scylla forms): grows a head at the start of each round, up to addInfo.max (default 3); each head gives attack +val and one more retaliation.
-- Not during the round it was seared by Iolaus (AOM_GRE_SEARED).
local Base = require("battleEvent/battleEvent")
local G = require("aom-greek:combat/aomGreLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local HEADS = "AOM_GRE_HEADS"
function Script:onRoundStart(server, battle, unit)
	if not unit:isAlive() or unit:isGhost() then return end
	if unit:hasBonuses({ type = "AOM_GRE_SEARED" }) then return end
	local n = unit:getBonusesValue({ type = HEADS })
	if n >= (self.max or 3) then return end
	n = n + 1
	G.drop(server, battle, unit, HEADS)
	local old = unit:getBonuses({ type = "PRIMARY_SKILL", sourceID = "aomGreHeads" })
	if old:size() > 0 then server:removeUnitBonuses(battle, unit, old) end
	local r = unit:getBonuses({ type = "ADDITIONAL_RETALIATION", sourceID = "aomGreHeads" })
	if r:size() > 0 then server:removeUnitBonuses(battle, unit, r) end
	G.add(server, battle, unit, { type = "PRIMARY_SKILL", subtype = "attack", val = n * (self.val or 2), hidden = true, tag = "aomGreHeads" })
	G.add(server, battle, unit, { type = "ADDITIONAL_RETALIATION", val = n, hidden = true, tag = "aomGreHeads" })
	G.add(server, battle, unit, { type = HEADS, val = n })
	G.anim(server, battle, { unit }, G.FX.head, true)
	G.log(server, battle, 5, { G.name(unit) }, { n })
end
return Script
