-- Role templates on every client language: lua5.1 tests/templates_spec.lua
-- StatTrim.lua is loaded outside the game; rows carry English or German names (mocked global strings).
-- luacheck: ignore 111 112 113 121 122 211 212

local function dummy()
	return setmetatable({}, { __index = function(t, k)
		local f = function() return dummy() end
		rawset(t, k, f)
		return f
	end })
end
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
CreateFrame = dummy
UIParent, GameTooltip = dummy(), dummy()
SlashCmdList = {}
UnitClass = function() return "Warrior", "WARRIOR" end
hooksecurefunc = function() end
C_Timer = { After = function() end, NewTicker = dummy }

local function eq(a, b, what) if a ~= b then error(what .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2) end end

-- global string -> { English, German }
local G = { SPELL_STAT1_NAME = { "Strength", "Stärke" }, SPELL_STAT2_NAME = { "Agility", "Beweglichkeit" },
	SPELL_STAT3_NAME = { "Stamina", "Ausdauer" }, SPELL_STAT4_NAME = { "Intellect", "Intelligenz" },
	ARMOR = { "Armor", "Rüstung" }, DEFENSE = { "Defense", "Verteidigung" }, STAT_DODGE = { "Dodge", "Ausweichen" },
	STAT_PARRY = { "Parry", "Parieren" }, STAT_HIT_CHANCE = { "Hit Chance", "Trefferchance" } }

local function run(i)
	for k, v in pairs(G) do _G[k] = v[i] end
	local ns = {}
	assert(loadfile("Locales.lua"))("StatTrim", ns)
	ns.ILVL_ROW, ns.ILVL_POSITIONS, ns.ILvlPlaces = "Item Level", {}, {}
	assert(loadfile("StatTrim.lua"))("StatTrim", ns)
	local known = { cats = { "A", "B" }, stats = {
		A = { G.SPELL_STAT1_NAME[i], G.SPELL_STAT3_NAME[i], G.SPELL_STAT4_NAME[i] },
		B = { G.ARMOR[i], G.DEFENSE[i], G.STAT_DODGE[i], G.STAT_PARRY[i], G.STAT_HIT_CHANCE[i] } } }
	return ns.Templates, known
end

for i = 1, 2 do
	local T, known = run(i)
	local tank = T.list[1]
	local show, rows = T.resolve(tank, known)
	eq(#rows, 6, "tank rows")
	for _, id in ipairs({ "SPELL_STAT3_NAME", "ARMOR", "DEFENSE", "STAT_DODGE", "STAT_PARRY", "STAT_HIT_CHANCE" }) do
		eq(show[G[id][i]:lower()], true, "tank keeps " .. id)
	end
	eq(show[G.SPELL_STAT1_NAME[i]:lower()], nil, "tank hides strength")
	-- no row matches: nothing to apply
	local _, none = T.resolve(tank, { cats = { "A" }, stats = { A = { "?" } } })
	eq(#none, 0, "no match")
	-- a profile saved with English names keeps its rows
	local saved = { stamina = true }
	T.localize(saved)
	eq(saved[G.SPELL_STAT3_NAME[i]:lower()], true, "saved English profile")
	eq(saved.stamina, true, "English name stays")
end
print("templates_spec: ok")
