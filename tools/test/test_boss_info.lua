-- Lot A1 (revue OneForAll, 12/12/2026) : niveau, type et description des boss sur leur page ; boss d'un seul camp marqués,
-- et laissés de côté pour l'autre camp (fenêtre du donjon, fin de la course) ; niveau et type appris en jeu
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local SIDE = "Horde"
UnitFactionGroup = function() return SIDE, SIDE end
MockFrame.SetPoint = function(f, ...) f._pt = { ... } end -- (place gardée : le butin sous la description)

-- Données
local n = 0; for _ in pairs(ns.BOSS_INFO) do n = n + 1 end
check("plus de 300 boss connus", n > 300, n)
local g = ns.BossInfo(7273)
check("Gahz'rilla : niveau, type, appelé, description en français", g and g.level == "46" and g.type == "Bête" and g.summoned and g.desc:find("Marteau de Zul'Farrak", 1, true) ~= nil,
  g and (tostring(g.level) .. " " .. tostring(g.type) .. " " .. tostring(g.desc)))
check("… son rang : Invoqué", ns.BossRank(7273) == "Invoqué", ns.BossRank(7273))
check("… la ligne : « Niveau 46 · Bête · Invoqué »", clean(ns.BossInfoLine(7273)) == "Niveau 46  ·  Bête  ·  Invoqué", ns.BossInfoLine(7273))
check("un boss sans rien de spécial : Élite", ns.BossRank(639) == "Élite", ns.BossRank(639))
check("Baelog (Nains perdus) : Horde seulement", ns.BossRank(6906) == "Horde seulement")
check("… pas l'autre camp pour la Horde", ns.BossOtherSide(6906) == false)
SIDE = "Alliance"
check("… l'autre camp pour l'Alliance", ns.BossOtherSide(6906) == true)
local bad = {}
for id, d in pairs(ns.BOSS_DESC) do if d[1]:lower():find("vous") or d[1] == d[2] then bad[#bad + 1] = id end end
check("descriptions traduites, au tutoiement", #bad == 0, table.concat(bad, " "))
for id, x in pairs(ns.INST_QUEST_EXTRA) do if x.start and (x.start[2] == "" or x.start[2] == x.start[3]) then bad[#bad + 1] = id end end
check("où trouver l'objet qui commence une quête : traduit", #bad == 0, table.concat(bad, " "))

-- Page d'un boss : la ligne du bandeau et la description
SIDE = "Horde"
ns:ShowHub("home")
local hub = WFOHubFrame
hub.instSel = 1176; hub.instTab = "boss"; hub.instBoss = 7273; ns:ShowHub("instances")
local v = hub.instView
v.GetHeight = function() return 740 end -- (hauteur de la page dans la fenêtre de départ)
local sub = clean(v.banner.sub._text)
check("bandeau : niveau, type et rang avant le butin", sub:find("^Niveau 46  ·  Bête  ·  Invoqué  ·  ") ~= nil, sub)
-- (28/12/2026) boss en 3D : bandeau haut, la description y entre, à droite du modèle ; 3D coupée : sous le bandeau
local bd = rawget(v.banner, "desc")
check("boss en 3D : la description dans le bandeau", rawget(v, "big3d") == true and bd and bd._shown and bd._text:find("bassin", 1, true) ~= nil and not v.bossDesc._shown)
ns.db.boss3d = false; ns:ShowHub("instances")
check("3D coupée : description sous le bandeau", v.bossDesc and v.bossDesc._shown and v.bossDesc._text:find("bassin", 1, true) ~= nil and not bd._shown)
ns.db.boss3d = nil; ns:ShowHub("instances")
local st, t3 = rawget(v, "stage"), rawget(v, "toggle3d")
check("le modèle montre le boss choisi, le portrait rond lui laisse la place", st._shown and st.npc == 7273 and not v.banner.portrait._shown and t3._shown and t3.active == true)
t3._scripts.OnClick(t3)
check("bouton « 3D » : un clic revient au portrait, gardé pour le compte", ns.db.boss3d == false and not st._shown and v.banner.portrait._shown and rawget(v, "big3d") == false and t3.active == false)
t3._scripts.OnClick(t3)
check("… un autre clic remet la 3D", ns.db.boss3d == true and st._shown and rawget(v, "big3d") == true)
hub.instBoss = 7795; ns:ShowHub("instances")
check("autre boss : le modèle change", st.npc == 7795, st.npc)
ns.db.boss3d = nil
local y
for _, c in ipairs(v.loot) do if c._shown then y = c._pt and c._pt[5]; break end end
check("le butin descend sous la description", y and y < -94, y)
local row
for _, r in ipairs(v.bossRows) do if r._shown and r.npc == 7273 then row = clean(r.sub._text) end end
check("liste : le niveau devant le butin", row and row:find("^niv%. 46 · ") ~= nil, row)
-- Un boss sans description : rien sous le bandeau, le butin à sa place
local other
for _, r in ipairs(v.bossRows) do if r._shown and r.npc ~= 7273 and not (ns.BOSS_DESC[r.npc]) then other = r.npc end end
hub.instBoss = other; ns:ShowHub("instances")
check("boss sans description : rien sous le bandeau", not v.bossDesc._shown)
for _, c in ipairs(v.loot) do if c._shown then y = c._pt and c._pt[5]; break end end
-- (sous le bandeau : ses sorts d'abord, une rangée d'icônes de 28 px, puis le butin)
local nAb = #ns.BossAbilities(other)
-- (28/12/2026) boss en 3D : bandeau de 216 px, les sorts dedans, le butin 12 px dessous ; 3D coupée : comme avant
-- (puis : bandeau sur toute la largeur, les boss et les sorts dessous)
check("… boss en 3D : le butin sous le bandeau haut, ses sorts et le titre « Butin »", (nAb == 0 and y == -260) or (nAb > 0 and y <= -260 - 24 - 28 - 10 and y >= -260 - 24 - 4 * 28 - 10), y)
local bp, r1 = v.banner._pt, nil
for _, r in ipairs(v.bossRows) do if r._shown then r1 = r; break end end
check("bandeau sur toute la largeur, la liste des boss dessous", bp[4] == 0 and bp[5] == 0 and r1 and r1._pt[5] == -(216 + 10 + 34) and v.bossHead._pt[5] == -(216 + 10 + 10), r1 and r1._pt[5])
-- (28/12/2026, « l'image d'instance en background et une disposition ultra professionnelle »)
local bk = rawget(v, "backdrop")
-- (capture du 28/12 : le titre du jeu au milieu du fond) écran de chargement : seule la bande du milieu, sans titre ni barre
do
  local tc
  local probe = { SetTexture = function() end, SetVertexColor = function() end, SetColorTexture = function() end, SetTexCoord = function(_, l, r, t, b) tc = { l, r, t, b } end }
  ns._InstParts.art(probe, 1176, 1160, 740, true)
  check("fond de page : l'écran de chargement sans son titre ni sa barre", tc and tc[3] >= 0.36 - 1e-6 and tc[4] <= 0.84 + 1e-6, tc and (tc[3] .. " " .. tc[4]))
  ns._InstParts.art(probe, 1176, 300, 200)
  check("… ailleurs (cartes de la liste) : l'image entière comme avant", tc and tc[3] < 0.36, tc and tc[3])
end
check("l'image du donjon derrière toute la page, deux panneaux dessus", bk and bk.art._shown and bk.veil._shown and bk.left._shown and bk.right._shown
  and bk.left._pt[5] == -226 and bk.right._pt[4] == 284 and not v.banner.art._shown and not v.banner.shade._shown)
check("titres de section : boss, butin (et techniques s'il en a)", v.bossHead._text == "BOSS" and bk.hLoot._shown and bk.hLoot._text == "BUTIN" and bk.hSpell._shown == (nAb > 0))
local ab = rawget(v, "abilIcons") or {}
check("ses sorts sous le bandeau, avec leur nom", nAb == 0 or (ab[1]._shown and ab[1]._pt[5] == -260 and bk.hSpell._pt[5] == -236 and ab[1].n ~= nil), ab[1] and ab[1]._pt and ab[1]._pt[5])
v.GetHeight = function() return 440 end; ns:ShowHub("instances")
for _, r in ipairs(v.bossRows) do if r._shown then r1 = r; break end end
check("… la liste des boss remonte", r1._pt[5] == -(150 + 10 + 34), r1._pt[5])
v.GetHeight = function() return 740 end; ns:ShowHub("instances")
-- (28/12/2026, capture : le boss en 3D restait sur l'onglet Quêtes, qui se sert du même bandeau)
hub.instTab = "quests"; ns:ShowHub("instances")
local st2, tg2 = rawget(v, "stage"), rawget(v, "toggle3d")
check("onglet Quêtes : plus de boss en 3D ni de bouton « 3D »", st2 and not st2._shown and not tg2._shown)
check("… même fond et deux panneaux, sans les titres de la page d'un boss", bk.art._shown and bk.veil._shown and bk.left._shown and bk.right._shown and bk.left._pt[5] == 0
  and not bk.hLoot._shown and not bk.hSpell._shown and not v.banner.art._shown)
hub.instTab = "loot"; ns:ShowHub("instances")
check("« Tout le butin » : l'image du donjon derrière la liste", rawget(hub, "scrollArt") and hub.scrollArt._shown and hub.scrollVeil._shown)
ns:ShowHub("home")
check("… autre page : elle s'efface", not hub.scrollArt._shown and not hub.scrollVeil._shown)
ns:ShowHub("instances")
hub.instTab = "boss"; ns:ShowHub("instances")
check("… retour aux boss : le modèle revient", st2._shown and tg2._shown)
ns.db.boss3d = false; ns:ShowHub("instances")
for _, c in ipairs(v.loot) do if c._shown then y = c._pt and c._pt[5]; break end end
check("… 3D coupée : le butin juste sous le bandeau et ses sorts", (nAb == 0 and y == -94) or (nAb > 0 and y < -94 and y >= -94 - 4 * 28 - 4), y)
ns.db.boss3d = nil
-- (28/12/2026, capture : « il y a moyen de mieux faire ») sous le butin, la place du boss sur un petit plan du donjon
v.GetHeight = function() return 1600 end -- (assez haut pour que tout le butin tienne)
hub.instSel, hub.instBoss = 1176, 7273; ns:ShowHub("instances")
local mm = rawget(v, "miniMap")
local mc = mm and rawget(mm, "carte")
local focus, others = nil, 0
for _, p in ipairs(mc and mc.pins or {}) do if p._shown then if p.focus == true then focus = p elseif p.npc then others = others + 1 end end end
check("petit plan sous le butin : ce boss mis en avant, les autres autour, centré sur lui", mm and mm._shown and mm.title._shown and mm.open._shown and mc.mini == true
  and focus and focus.npc == 7273 and focus.name._shown and others >= 5 and mc.zoom == 2 and mc.center ~= false, others)
check("… ses réglages et son indication restent au grand plan", not mc.chips[1]._shown and not mc.hint._shown and not mc.fit._shown)
mm.open._scripts.OnClick(mm.open)
check("« Toute la carte » : l'onglet Carte, le petit plan s'efface", hub.instTab == "map" and not mm._shown and not mm.title._shown)
hub.instSel, hub.instTab, hub.instBoss = 16842, "boss", false; ns:ShowHub("instances")
check("boss sans place connue : pas de petit plan", not mm._shown and not mm.title._shown and not mm.open._shown)
v.GetHeight = function() return 740 end
-- Uldaman, Nains perdus : marqués, en rouge pour l'Alliance
hub.instSel = 1337; hub.instBoss = 6906; ns:ShowHub("instances")
check("Nains perdus : « Horde seulement » dans le bandeau", clean(v.banner.sub._text):find("Horde seulement", 1, true) ~= nil, clean(v.banner.sub._text))
SIDE = "Alliance"; ns:ShowHub("instances")
check("… en rouge pour l'Alliance", v.banner.sub._text:find("|cffff6060", 1, true) ~= nil)
for _, r in ipairs(v.bossRows) do if r._shown and r.npc == 6906 then row = r.sub._text end end
check("… et dans la liste", row and row:find("|cffff6060Horde seulement", 1, true) ~= nil, row)

-- Fenêtre du donjon et fin de course : l'autre camp n'a pas à les vaincre
local all = ns._DungeonBuild and ns._DungeonBuild(1337)
if all then
  local seen = false
  for _, b in ipairs(all) do if b.npc == 6906 then seen = true end end
  check("fenêtre du donjon (Alliance) : pas les Nains perdus", not seen)
  SIDE = "Horde"
  all = ns._DungeonBuild(1337); seen = false
  for _, b in ipairs(all) do if b.npc == 6906 then seen = true end end
  check("fenêtre du donjon (Horde) : les Nains perdus", seen)
else check("fenêtre du donjon : construction lisible", false) end

-- Appris en jeu : un boss sans niveau dans nos données
SIDE = "Horde"
local unknown
for npc in pairs(ns:InstanceIndex()[1337].bosses) do
  local raw = ns.BOSS_INFO[npc]
  if npc ~= 0 and not raw then unknown = npc; break end
end
if not unknown then -- (tous connus : un boss d'un autre donjon)
  for _, z in pairs(ns:InstanceIndex()) do for npc in pairs(z.bosses) do if npc ~= 0 and not ns.BOSS_INFO[npc] and not unknown then unknown = npc end end end
end
check("un boss sans niveau dans nos données", unknown ~= nil)
UnitExists = function() return true end
UnitIsDead = function() return false end
UnitLevel = function(u) return u == "target" and 33 or 60 end
UnitCreatureType = function() return "Mort-vivant" end
ns:LearnBossInfo("target", unknown)
local i = ns.BossInfo(unknown)
check("niveau et type appris en le ciblant", i and i.level == "33" and i.type == "Mort-vivant", i and (tostring(i.level) .. " " .. tostring(i.type)))
UnitLevel = function() return -1 end
ns:LearnBossInfo("target", 7273)
check("un boss déjà connu n'est pas réécrit", not (ns.db.bossInfo and ns.db.bossInfo[7273]))
print(fails == 0 and "TOUT EST BON" or (fails .. " échec(s)"))
