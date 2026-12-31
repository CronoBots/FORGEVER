-- Le menu rangé (31/12/2026, « regarde le menu horizontal/vertical de chaque onglet », choix « les cinq points », « sans
-- rien perdre mais en optimisant tout ») : onglets du haut dans l'ordre où on joue, petits titres de groupe dans
-- Personnage et Guilde, Équipement trié par usage, Monde qui reçoit deux pages. Et surtout : aucune page perdue.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function clean(s) return (tostring(s or ""):gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
UnitClass = function() return "Chasseur", "HUNTER" end
GetGuildInfo = function() return "Les Testeurs" end
ns:SetConfort("achievements", true) -- (coupés au départ : leurs pages ne sont là qu'une fois allumés)
MockFrame.SetSize = function(self, w, h) rawset(self, "_sw", w); rawset(self, "_sh", h) end
MockFrame.SetPoint = function(self, ...) rawset(self, "_lastPoint", { ... }) end
ns:ShowHub("home")
local hub = WFOHubFrame
local HX = ns.HubEnv and ns.HubEnv.HX or ns._HX
local S = ns._SUBJECTS.perso
local function isMark(k) return k == "-" or k:sub(1, 1) == "#" end
local function row() local t = {}; for _, o in ipairs(hub.topNav.row) do t[#t + 1] = o.b and clean(o.b.label._text) or o.title and ("#" .. o.title) or "|" end return table.concat(t, " ") end
local function tab(k) local b = hub.tabButtons[k]; b._scripts.OnClick(b, "LeftButton"); RunTimers() end

-- 1. Rien de perdu : toutes les pages du menu d'avant y sont encore, chacune une seule fois
local BEFORE = { "home", "talents", "trainer", "cquests", "reps", "achievements", "heritage", "attune", "books", "collection", "crates", "reals", "bags", "chars",
  "gear", "enchants", "sets", "upgrades", "wish", "lookup", "transmog", "pets", "craftsum", "recipes", "learn", "plan", "find", "shop", "cost", "ah",
  "instances", "saves", "skull", "g:speed", "pvp", "pvpshop", "g:pvp", "rares",
  "g:overview", "g:members", "g:map", "g:me", "g:events", "g:att", "g:gear", "g:bank", "g:artisans", "g:ach" }
local at, twice, n = {}, {}, 0
for _, s in ipairs(S) do for _, k in ipairs(s[4]) do if not isMark(k) then n = n + 1; if at[k] then twice[#twice + 1] = k end; at[k] = s[1] end end end
local lost = {}
for _, k in ipairs(BEFORE) do if not at[k] then lost[#lost + 1] = k end end
check("aucune page perdue", #lost == 0, table.concat(lost, " "))
check("aucune page en double, aucune en plus", #twice == 0 and n == #BEFORE, n .. " / " .. #BEFORE .. " " .. table.concat(twice, " "))
local shown = {}
for _, s in ipairs(S) do
  tab(s[1])
  for _, k in ipairs(s[4]) do if not isMark(k) and k ~= "recipes" and not (hub.navButtons[k] and hub.navButtons[k]:IsShown()) then shown[#shown + 1] = k end end
end
check("chaque page a sa ligne à gauche dans son onglet", #shown == 0, table.concat(shown, " ")) -- (Recettes : une ligne par métier)

-- 2. En haut : dans l'ordre où on joue
local tabs = {}
for _, b in ipairs(hub.tabRow) do tabs[#tabs + 1] = b.subject[1] end
check("onglets : toi, équipement, familiers, donjons, JcJ, métiers, HV, monde, guilde", table.concat(tabs, " ") == "home char gear pets dungeons pvp crafts auction world guild", table.concat(tabs, " "))

-- 3. Personnage : quatre petits titres, plus de trait
tab("char"); tab("char")
check("Personnage : quatre groupes titrés",
  row() == "#Ta classe Talents Sorts à apprendre Quêtes de classe #Progression Réputations Harmonisations Hauts faits Héritage #Collections Montures et mascottes Livres Caisses Réaux de Terremine #Sacs et personnages Sacs et banque Mes persos", row())
local heads = {}
for _, o in ipairs(hub.topNav.row) do if o.head then heads[#heads + 1] = o.head end end
check("les titres sont écrits en capitales, visibles", #heads == 4 and heads[1]._shown and heads[1]._text == "TA CLASSE" and heads[4]._text == "SACS ET PERSONNAGES", heads[1] and heads[1]._text)
check("la première page s'ouvre, pas le titre", hub.page == "talents", hub.page)
-- Les lignes descendent sans se chevaucher et restent assez hautes pour être lues
local hMin, yLast, down, yPrev = 99, 0, true, 1
for _, o in ipairs(hub.topNav.row) do
  if o.b then
    hMin = math.min(hMin, rawget(o.b, "_sh") or 0)
    yLast = (rawget(o.b, "_lastPoint") or {})[3] or 0
    if yLast >= yPrev then down = false end
    yPrev = yLast
  end
end
check("treize lignes et quatre titres : chaque ligne garde au moins 26 de haut", hMin >= 26, hMin)
check("une ligne sous l'autre, la dernière dans la fenêtre", down and yLast - hMin > -(774 - 56 - 38), yLast)

-- 4. Un groupe entièrement éteint : son titre part avec lui ; un groupe à moitié éteint garde le sien
for _, k in ipairs({ "collection", "books", "crates", "reals" }) do ns:SetConfort("page:" .. k, false) end
ns:ShowHub("talents")
check("groupe éteint : plus de titre « Collections »", not row():find("#Collections", 1, true) and row():find("#Progression", 1, true) ~= nil, row())
ns:SetConfort("page:books", true); ns:ShowHub("talents")
check("une page rallumée : le titre revient avec elle", row():find("#Collections Livres #Sacs et personnages", 1, true) ~= nil, row())
for _, k in ipairs({ "collection", "crates", "reals" }) do ns:SetConfort("page:" .. k, true) end

-- 5. Menu replié : les titres ne tiennent pas, un trait fin tient leur place
ns.db.navCollapsed = true; ns:ShowHub("talents"); ns._PlaceNav(); ns._FitTopNav(hub.topNav)
local hid, lines = 0, 0
for _, o in ipairs(hub.topNav.row) do if o.head then if not o.head._shown then hid = hid + 1 end; if o.line and o.line._shown then lines = lines + 1 end end end
check("replié : quatre titres cachés, quatre traits", hid == 4 and lines == 4, hid .. " / " .. lines)
ns.db.navCollapsed = nil; ns:ShowHub("talents"); ns._PlaceNav(); ns._FitTopNav(hub.topNav)
hid, lines = 0, 0
for _, o in ipairs(hub.topNav.row) do if o.head then if o.head._shown then hid = hid + 1 end; if o.line and o.line._shown then lines = lines + 1 end end end
check("déplié : les titres reviennent, sans trait", hid == 4 and lines == 0, hid .. " / " .. lines)

-- 6. Équipement : ce qu'on regarde le plus d'abord
tab("gear"); tab("gear")
check("Équipement : porté et à améliorer, puis ce qui se pose dessus, puis le reste",
  row() == "Équipement Améliorations Liste de souhaits | Mes enchantements Ensembles De raid De donjon JcJ Fabriqués Du monde | Tous les objets Transmo", row())

-- 7. Monde : trois pages ; Donjons et Métiers ne les ont plus
tab("world"); tab("world")
check("Monde : rares, monstres à marquer, où trouver", row() == "Rares et coffres Monstres à marquer Où trouver", row())
check("ces pages sont rangées dans Monde", at.skull == "world" and at.find == "world" and at.rares == "world")
ns:ShowHub("skull"); check("« Monstres à marquer » allume l'onglet Monde", hub.subject and hub.subject[1] == "world" and hub.page == "skull", hub.subject and hub.subject[1])
ns:ShowHub("find"); check("« Où trouver » allume l'onglet Monde", hub.subject and hub.subject[1] == "world" and hub.page == "find", hub.subject and hub.subject[1])

-- 8. Guilde : quatre groupes titrés
tab("guild"); tab("guild")
check("Guilde : quatre groupes titrés",
  row() == "Vue d'ensemble #Membres Membres Carte Ma fiche #Raids Prochains raids Accès aux raids Équipement #Métiers et banque Banque Artisans #Classements Hauts faits", row())

-- 9. JcJ : les traits restent (chaque page a ses sous-lignes)
tab("pvp"); tab("pvp")
check("JcJ : un trait entre ses trois pages et leurs sous-lignes", select(2, row():gsub("|", "")) == 2 and row():find("^Mon JcJ") ~= nil, row())

print(fails == 0 and "MENU CINQ POINTS OK" or (fails .. " échec(s)"))
if fails > 0 then error(fails .. " échec(s)") end
