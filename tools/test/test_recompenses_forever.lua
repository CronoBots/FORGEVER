-- Récompenses de quêtes de donjon que QuestieDB ne connaît pas encore (20/12/2026, relecture « Butin et boss ») :
-- objets de Forever d'après forever.warcraftdb.com, en plus de ceux de QuestieDB ; quêtes absentes ajoutées entières.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, info)
  print((ok and "OK     " or "ÉCHEC  ") .. label .. (info ~= nil and (" · " .. tostring(info)) or "")); if not ok then fails = fails + 1 end
end
local function has(t, x) for _, v in ipairs(t) do if v == x then return true end end end
local r = ns.QuestRewardIds(96395)
check("Une rancune ancestrale : cape et pantalon", has(r, 279899) and has(r, 279900), table.concat(r, ","))
local r2 = ns.QuestRewardIds(4126)
check("Hurley Blackbreath : les trois de QuestieDB et le chapeau de Ragnar, sans doublon", #r2 == 4 and has(r2, 270123) and has(r2, 11964), table.concat(r2, ","))
local r3 = ns.QuestRewardIds(95809)
check("Tissé de cœur : potions et sacoche", #r3 == 4 and has(r3, 1710) and has(r3, 280766), table.concat(r3, ","))
check("quête sans ajout : inchangée", #ns.QuestRewardIds(377) == 3)
check("quête inconnue : rien", #ns.QuestRewardIds(1) == 0)
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) end
