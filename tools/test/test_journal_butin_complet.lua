-- Pages de donjon complétées (20/12/2026, « Il faut tjrs combler avant de passer à autre chose ») : butin partagé entre
-- boss, trolls de l'autel, Pusillin, Piccolo, récompenses sombrelances du niveau 28, tous les boss de chaque recette,
-- chemises et cartouchière. Vérifié sur Wowhead Forever (« Lâché par »).
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
-- Boss de toutes les pages (ailes comprises) : PNJ -> objets montrés
local all
local function page()
  if all then return all end
  local t = {}
  for z in pairs(ns:InstanceIndex()) do
    do
      for _, g in ipairs(ns:InstanceContent(z)) do
        if g.kind == "boss" then t[g.npc] = t[g.npc] or {}; for _, e in ipairs(g.items) do t[g.npc][e.d.id] = true end end
      end
    end
  end
  all = t
  return t
end
local st = page(1477)
for _, npc in ipairs({ 5712, 5713, 5714, 5715, 5716, 5717 }) do
  check("temple : l'ensemble Atal'ai sur le troll " .. npc, st[npc] and st[npc][10783] and st[npc][10788], npc)
end
check("trolls nommés", ns.NpcName(5712) == "Zolo" and ns.NpcName(5717) == "Mijan")
local sc = page(2057)
for _, npc in ipairs({ 10901, 10504, 11261, 10507, 10502 }) do
  local n = 0; for id in pairs(sc[npc] or {}) do if sc[10505] and sc[10505][id] then n = n + 1 end end
  check("Scholomance : butin commun de la salle aussi chez " .. npc, n >= 27, n)
end
local dm = page(2557)
check("Pusillin : babiole d'obsidienne et spallières de démonrapide", dm[14354] and dm[14354][18316] and dm[14354][18320])
local sl = page(2017)
check("Forresten : Piccolo de la flamme ardente", sl[10558] and sl[10558][13379])
local cape = ns.DBItem(272078)
check("cape sombrelance du niveau 28 : honoré, niveau 28", cape and cape.req == 28 and tostring(cape.src) == "r:2798:6", cape and (tostring(cape.req) .. " " .. tostring(cape.src)))
for _, id in ipairs({ 272082, 272086, 272090, 272094 }) do check("récompense sombrelance " .. id .. " : révéré", ns.DBItem(id) and tostring(ns.DBItem(id).src) == "r:2798:7") end
-- Recettes : tous les boss (avant : 4 au plus)
local d = tostring(ns.RECIPE_DROPS[1252274])
check("plans de jambières en mailles argentées du protecteur : Gelihast et Hamhock aussi", d:find("b6243", 1, true) and d:find("b1717", 1, true), d)
local function has(list, item) for _, x in ipairs(list) do if x.d.id == item then return true end end end
check("Ombrecroc : les recettes du palefroi gangrené sur la page du destrier de l'ombre", has(ns._BossRecipes(3865), 251361), #ns._BossRecipes(3865))
check("chemises et cartouchière rangées chez leur boss", ns.BOSS_OTHER_LOOT[9056][1] == 11840 and ns.BOSS_OTHER_LOOT[11261][1] == 14617 and ns.BOSS_OTHER_LOOT[9543][1] == 2663)
if fails > 0 then error(fails .. " échec(s)") end
print("BUTIN DES PAGES COMPLET OK")
