-- Adjacent bonus (Orpheus' lyre, Hippolyta's belt): at the start of each round and after each move, gives adjacent allies a one-round bonus.
-- addInfo.kind: lyre = humanoid units deal +val% damage to myth units; belt = shooters deal +val% damage
local Base = require("battleEvent/battleEvent")
local G = require("aom-greek:combat/aomGreLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local function apply(self, server, battle, unit)
	if not unit:isAlive() or unit:isGhost() then return end
	local kind = self.kind or "lyre"
	local st = "aomGreAura_" .. kind
	local function ok(v)
		if not G.ally(battle, unit, v) then return false end
		if kind == "lyre" then return G.human(battle, v) end
		return v:isShooter()
	end
	for _, v in ipairs(G.around(battle, unit, ok)) do
		local old = v:getBonuses({ sourceID = st })
		if old:size() > 0 then server:removeUnitBonuses(battle, v, old) end
		if kind == "lyre" then
			G.add(server, battle, v, { type = "HATES_TRAIT", subtype = "AOM_MYTH", val = self.val or 25, turns = 1, tag = st, hidden = true })
		else
			G.add(server, battle, v, { type = "GENERAL_DAMAGE_PREMY", val = self.val or 10, turns = 1, tag = st, hidden = true })
		end
		G.add(server, battle, v, { type = kind == "lyre" and "AOM_GRE_LYRE" or "AOM_GRE_BELT", val = self.val or 10, turns = 1, tag = st })
	end
end
function Script:onBattleStart(server, battle, unit) apply(self, server, battle, unit) end
function Script:onRoundStart(server, battle, unit) apply(self, server, battle, unit) end
function Script:onAfterMove(server, battle, unit) apply(self, server, battle, unit) end
return Script
