-- Héritage (19/12/2026 : « garder les points d'héritage mais faire un guide d'évolution pour aider à obtenir les points,
-- complet ») : les défis du jeu lus par ses fonctions (comme sa fenêtre Blizzard_LegacySystem), le parcours et ses
-- récompenses, et le guide d'évolution : chaque défi à faire avec où tu en es et quoi faire.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function clean(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()

-- Le jeu : catégories et défis (numéros réels de Forever : Aventure 15596, Kalimdor 14778, Artisanat 15586, Forge 15588,
-- Classes 15568, Mage 15579, Joueur contre Joueur 15595, Rangs 15597)
local CATS = { [15596] = { "Aventure", -1 }, [14778] = { "Kalimdor", 15596 }, [15586] = { "Artisanat", -1 }, [15588] = { "Forge", 15586 },
  [15568] = { "Classes", -1 }, [15579] = { "Mage", 15568 }, [15595] = { "Joueur contre Joueur", -1 }, [15597] = { "Rangs", 15595 },
  [1] = { "Statistiques", -1 }, [2] = { "Combat", 1 } }
local ACH = {
  [15596] = { { 62054, "Seigneur Valthalak tué", "Terminer la suite de quêtes…", false } },
  [14778] = { { 776, "Exploration de la forêt d'Elwynn", "Explorer la forêt d'Elwynn…", true, 12, 11, 26 }, { 62355, "Exploration de Mulgore", "Explorer Mulgore…", false } },
  [15588] = { { 62015, "Forgeron (compagnon)", "Atteindre 150 points de compétence en forge pour la première fois.", false } },
  [15579] = { { 61994, "Mage novice", "Atteindre le niveau 25 pour la première fois avec un ou une mage.", false } },
  [15597] = { { 62043, "Rang 10", "Atteindre le rang de champion.", false } },
  [2] = { { 9001, "Morts totales" } },
}
local BYID = {}
for _, l in pairs(ACH) do for _, a in ipairs(l) do BYID[a[1]] = a end end
local CRIT = { [62355] = { { "Pic Rouge-Nuage", true }, { "Le lac Pierre-Ventre", false }, { "Le camp Narache", false } },
  [62015] = { { "Forge", false, 120, 150, 1 } }, [62054] = { { "Une proposition sérieuse", true }, { "Garder le meilleur pour la fin", false } } }
function GetCategoryList() return { 15596, 14778, 15586, 15588, 15568, 15579, 15595, 15597 } end
function GetStatisticsCategoryList() return { 2 } end
function GetCategoryInfo(id) local c = CATS[id]; if c then return c[1], c[2], 0 end end
function GetCategoryNumAchievements(id) local l = ACH[id] or {}; local d = 0; for _, a in ipairs(l) do if a[4] then d = d + 1 end end return #l, d, #l - d end
function GetAchievementInfo(a, b)
  local x = b and (ACH[a] or {})[b] or (not b and BYID[a])
  if not x then return nil end
  return x[1], x[2], 0, x[4] or false, x[6], x[5], x[7], x[3], 0, 136243, "", false, x[4] and true or false
end
function GetAchievementNumCriteria(id) return #(CRIT[id] or {}) end
function GetAchievementCriteriaInfo(id, i) local c = CRIT[id][i]; return c[1], 0, c[2], c[3] or 0, c[4] or 1, "", c[5] or 0 end
function GetLatestCompletedAchievements() return 776 end
function GetStatistic(id) return id == 9001 and "42" or "--" end
-- Points de chaque défi et parcours (C_Traits, C_MajorFactions, faction 2802)
C_Traits = C_Traits or {}
C_Traits.GetTraitCurrencyForAchievement = function(_, id) return ({ [776] = 5, [62355] = 5, [62015] = 10, [61994] = 15, [62043] = 20, [62054] = 25 })[id] end
C_Traits.GetMaxAvailableTraitCurrency = function() return 300 end
Constants = Constants or {}
Constants.LegacyConsts = { LEGACY_POINTS_TRAIT_CURRENCY_ID = 4225, LEGACY_REWARD_TRACK_FACTION_ID = 2802 }
C_MajorFactions = { GetCurrentRenownLevel = function() return 12 end, GetRenownLevels = function() return { { level = 10 }, { level = 15 }, { level = 20 } } end,
  GetRenownRewardsForLevel = function(_, l) return { { name = "Récompense " .. l, icon = 1 } } end }
-- Ton reroll mage niveau 18
ns:MyChars()["Zelina Hurlesang"] = { class = "MAGE", level = 18 }

local hub
ns:ShowHub("heritage"); hub = WFOHubFrame
local function navKeys() local t = {}; for _, o in ipairs(hub.topNav.row) do if o.b then t[#t + 1] = o.b.key end end return table.concat(t, " ") end
check("à gauche, sous Héritage : guide, catégories du jeu", navKeys():find("heritage her:guide her:cat:15596 her:cat:15586 her:cat:15568 her:cat:15595", 1, true) ~= nil and hub.navButtons.heritage.bar:IsShown(), navKeys())
hub.navButtons["her:guide"]._scripts.OnClick(hub.navButtons["her:guide"])
check("clic sur le guide : sa ligne allumée, pas celle d'Héritage", hub.secView == "her:guide" and hub.navButtons["her:guide"].bar:IsShown() and not hub.navButtons.heritage.bar:IsShown())
ns:ShowHub("home"); check("ailleurs : plus de catégories", hub.navButtons["her:guide"] == nil)
ns:ShowHub("her:summary")
check("entrée Héritage dans le menu du personnage", hub.page == "heritage" and hub.navButtons.heritage ~= nil and hub.side == "perso")
local function shownRows()
  local out = {}
  for _, r in ipairs(hub.rows) do if r._shown then out[#out + 1] = clean(r.isHead and (r.data.header or r.head._text) or r.name._text) .. " | " .. clean(r.isHead and (r.data.count and tostring(r.data.count) or "") or (r.sub and r.sub._text or "")) .. " | " .. clean(r.right2 and r.right2._text or "") end end
  return table.concat(out, "\n")
end
local sum = shownRows()
check("résumé : tes points sur le total, prochaines récompenses", clean(ns._HeroFrame.title._text) == "12 points d'héritage / 300" and sum:find("Récompense 15 | Récompense à 15 points (encore 3)", 1, true) and not sum:find("Récompense 10", 1, true), sum)
check("résumé : défis obtenus sur le total (singulier)", clean(ns._HeroFrame.stats[1].value._text) == "1 / 6", ns._HeroFrame.stats[1].value._text)

ns:ShowHub("her:guide")
local g = shownRows()
check("guide : points à gagner dans le sous-titre", clean(hub.pageSub._text):find("5 défis à faire, 75 points", 1, true) ~= nil, hub.pageSub._text)
check("exploration : lieux qui manquent", g:find("Exploration de Mulgore | 2 lieux à découvrir : Le lac Pierre-Ventre, Le camp Narache", 1, true) ~= nil, g)
check("classe : ton reroll et son niveau", g:find("Mage novice | Zelina, ton mage, est niveau 18 sur 25.", 1, true) ~= nil, g)
check("métier pas sur ce personnage : le meilleur de ton compte", g:find("Forgeron (compagnon) | Meilleur niveau sur ton compte : 120 / 150.", 1, true) ~= nil, g)
check("rang : où tu en es", g:find("Rang 10 | Ton rang :", 1, true) ~= nil, g)
check("aventure : l'étape suivante", g:find("Seigneur Valthalak tué | Étape suivante : Garder le meilleur pour la fin", 1, true) ~= nil, g)
check("obtenus absents du guide", g:find("forêt d'Elwynn", 1, true) == nil, g)
-- Clic : le détail
check("guide : les plus proches de la fin en tête, une seule fois", hub.list[1].header == "Les plus proches de la fin" and hub.list[2].title == "Forgeron (compagnon)" and select(2, g:gsub("Forgeron %(compagnon%)", "")) == 1, g)
for _, r in ipairs(hub.rows) do if r._shown and r.data and r.data.title == "Rang 10" then r.data.onClick() end end
check("déplié : conseils sourcés", shownRows():find("150 points de rang", 1, true) ~= nil, shownRows())

ns:ShowHub("her:cat:15596")
local av = shownRows()
check("commencé : ce qui reste est nommé", av:find("Reste : Le lac Pierre-Ventre, Le camp Narache", 1, true) ~= nil, av)
check("catégorie Aventure, sous-catégorie Kalimdor", clean(hub.pageTitle._text) == "Aventure" and av:find("Kalimdor | 1 / 2", 1, true) ~= nil, av)
do -- (pour l'accueil : obtenus, en tout, points obtenus, points qui restent)
  local d, all, pts, left = ns.HeritageTotals()
  check("totaux de l'accueil : 1 sur 6, 5 points, encore 75", d == 1 and all == 6 and pts == 5 and left == 75, table.concat({ d, all, pts, left }, " "))
end
-- Fiche du haut (25/12/2026) : le compte des lieux, pas leurs noms, qui étaient coupés
ACH[15588] = {}; ns:ShowHub("her:summary")
local brief = {}
for _, r in ipairs(ns._HeroFrame.side.rows) do if r.x and r.x.title == "Exploration de Mulgore" then brief = clean(r.x.sub) end end
check("fiche du haut : « 2 lieux à découvrir », sans les noms", brief == "2 lieux à découvrir", brief)
print(fails == 0 and "OK" or "")
if fails > 0 then error(fails .. " échec(s)") end
