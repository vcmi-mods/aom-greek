-- Shell burst (Carcinos): when killed, nearby enemies take "last number to fall x max health of one x val%" damage.
local Base = require("battleEvent/battleEvent")
local G = require("aom-greek:combat/aomGreLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

function Script:onAfterAttacked(server, battle, unit, attacker, payload)
	if unit:isAlive() then return end
	local e = self:ownEntry(unit, payload)
	if e == nil or (e.killed or 0) <= 0 then return end
	local hp = math.floor(e.killed * unit:getMaxHealth() * (self.val or 50) / 100)
	if hp <= 0 then return end
	local vs = G.around(battle, unit, function(v) return G.foe(battle, unit, v) and not v:isInvincible() end)
	if #vs == 0 then return end
	G.anim(server, battle, vs, G.FX.burst, false)
	local list = {}
	for _, v in ipairs(vs) do list[#list + 1] = { u = v, hp = hp } end
	local total = G.hurt(server, battle, list)
	if total > 0 then G.log(server, battle, 17, { G.name(unit) }, { #vs, total }) end
end
return Script
