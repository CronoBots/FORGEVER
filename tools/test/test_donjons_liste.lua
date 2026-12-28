-- Liste des donjons (lot A2, 12/12/2026, ce que faisait OneForAll) : tri par zone et par quêtes à faire, vue en liste,
-- tranches repliées gardées, tranches masquées par le joueur, raids rangés par taille, territoire de l'entrée,
-- étiquette « Nouveau » des instances ajoutées par Forever
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
UnitFactionGroup = function() return "Horde", "Horde" end
C_Map.GetMapInfo = function(m) return { name = "Carte" .. m } end

-- Données
check("territoire : Gouffre de Ragefeu en terre de la Horde, Mortemines en terre de l'Alliance, Uldaman contesté",
  ns.InstanceTerritory(2437) == "Horde" and ns.InstanceTerritory(1581) == "Alliance" and ns.InstanceTerritory(1337) == nil)
check("territoire : les ailes du Monastère suivent leur instance", ns.InstanceTerritory(ns.INSTANCE_WINGS[796][2].zid) == "Horde")
local nNew = 0
for zid in pairs(ns.FOREVER_NEW) do nNew = nNew + 1; check("nouveau : " .. zid .. " connu", ns.INSTANCE_INFO[zid] ~= nil) end
check("11 instances ajoutées par Forever (9 donjons, 2 raids)", nNew == 11 and ns.IsForeverNew(16919) and not ns.IsForeverNew(1581), nNew)
-- Raids par taille
local sizes = {}
for _, x in ipairs(ns:InstanceList()) do if x.raid then sizes[(ns._InstBandOf(x))] = true end end
check("raids rangés par taille : 10, 20, 40 joueurs", sizes.r10 and sizes.r20 and sizes.r40 and not sizes.r)
local _, label = ns._InstBandOf({ raid = true, size = 20 })
check("titre : « Raids de 20 joueurs »", label == "Raids de 20 joueurs", label)

ns:ShowHub("home")
local hub = WFOHubFrame
hub.instSel = false; hub.query = nil; hub.instFilter = "all"; hub.instSort = false; hub.instOff = 0
ns.db.instFold, ns.db.instHidden, ns.db.instLayout = nil, nil, nil
ns:ShowHub("instances")
local v = hub.instView
-- Toutes les cartes (page après page) et toutes les bandes vues
local function sweep()
  local seen, heads, order = {}, {}, {}
  for off = 0, 60 do
    hub.instOff = off; ns:ShowHub("instances")
    for _, h in ipairs(v.bandHeads) do if h._shown then heads[h.key] = clean(h.label._text) .. " | " .. clean(h.count._text) end end
    for _, c in ipairs(hub.instView[ns.db.instLayout == "list" and "lines" or "cards"]) do
      -- (les cadres resservent d'une page à l'autre : ce qu'ils montrent est relevé tout de suite)
      if c._shown and not seen[c.zid] then
        seen[c.zid] = { zid = c.zid, c = c, name = clean(c.name._text), new = clean(c.new._text), lvl = clean(c.lvl._text) }
        order[#order + 1] = c.zid
      end
    end
  end
  hub.instOff = 0
  return seen, heads, order
end
local seen, heads = sweep()
check("bandes : Raids de 10, 20 et 40 joueurs", heads.r10 and heads.r20 and heads.r40 and heads.r10:find("Raids de 10 joueurs", 1, true) ~= nil, heads.r10)
-- Carte : « Nouveau » et territoire
local thanes, rfc = seen[16919], seen[2437]
check("carte de la salle des Thanes : « Nouveau » sous son nom", thanes and thanes.new:find("^Nouveau") ~= nil, thanes and thanes.new)
check("carte du Gouffre de Ragefeu : pas « Nouveau », terre de la Horde", rfc and rfc.new == "Terre de la Horde", rfc and rfc.new)
check("carte de la salle des Thanes : terre de l'Alliance", thanes and thanes.new == "Nouveau  ·  Terre de l'Alliance", thanes and thanes.new)
check("carte d'un donjon de terre contestée : rien sous son nom", seen[1337] and seen[1337].new == "", seen[1337] and seen[1337].new)

-- Bande repliée : gardée dans la sauvegarde (d'une session à l'autre)
hub.instOff = 0; ns:ShowHub("instances")
local h1 = v.bandHeads[1]
check("première bande : niveaux 10 à 19", h1.key == "b10", h1.key)
h1:GetScript("OnClick")(h1, "LeftButton")
check("clic : repliée, gardée dans la sauvegarde", ns.db.instFold.b10 == true)
h1:GetScript("OnClick")(h1, "LeftButton")
check("re-clic : dépliée", ns.db.instFold.b10 == nil)
-- Bande masquée (clic droit) : ses donjons disparaissent, une ligne en bas pour les réafficher
h1:GetScript("OnClick")(h1, "RightButton")
check("clic droit : tranche masquée, gardée dans la sauvegarde", ns.db.instHidden.b10 == true)
local seen2, heads2 = sweep()
check("tranche masquée : ni son titre ni ses donjons", heads2.b10 == nil and seen2[2437] == nil and seen2[209] ~= nil)
check("ligne « 1 tranche ou donjon masqué »", heads2.hidden and heads2.hidden:find("1 tranche ou donjon masqué", 1, true) ~= nil, heads2.hidden)
-- … sauf pendant une recherche
hub.query = ns.InstanceName(2437); ns:ShowHub("instances")
local found = false
for _, c in ipairs(v.cards) do if c._shown and c.zid == 2437 then found = true end end
check("recherche : la tranche masquée répond quand même", found)
hub.query = nil
-- Réafficher
for off = 0, 60 do
  hub.instOff = off; ns:ShowHub("instances")
  for _, h in ipairs(v.bandHeads) do if h._shown and h.key == "hidden" then h:GetScript("OnClick")(h, "LeftButton") break end end
  if not next(ns.db.instHidden) then break end
end
check("clic sur la ligne : tout est réaffiché", next(ns.db.instHidden) == nil)

-- Tri par zone de l'entrée
hub.instSort = "zone"; hub.instOff = 0; ns:ShowHub("instances")
local zones, sorted = {}, true
for i, zid in ipairs(hub.instOrder) do
  local map = ns.InstanceEntrance(zid)
  zones[i] = map and ns.Fold(ns._MapName(map) or "") or "\255"
  if i > 1 and zones[i] < zones[i - 1] then sorted = false end
end
check("par zone : dans l'ordre des zones", sorted and #hub.instOrder > 30, #hub.instOrder)
local noHead = true
for _, h in ipairs(v.bandHeads) do if h._shown then noHead = false end end
check("par zone : sans bandes de niveau", noHead)
-- Tri par quêtes encore à faire pour ton camp
local realCount = ns.InstanceQuestCount
ns.InstanceQuestCount = function(_, zid)
  if zid == 1337 then return 9, 1 end  -- 8 à faire
  if zid == 2437 then return 5, 0 end  -- 5
  if zid == 209 then return 6, 6 end   -- 0
  return 0, 0                          -- aucune quête
end
hub.instSort = "quests"; ns:ShowHub("instances")
local o = hub.instOrder
local pos = {}
for i, z in ipairs(o) do pos[z] = i end
check("quêtes à faire d'abord : Uldaman (8), Ragefeu (5), puis Ombrecroc (0), puis sans quête", o[1] == 1337 and o[2] == 2437 and o[3] == 209 and pos[1581] > 3, table.concat({ o[1], o[2], o[3] }, ","))
ns.InstanceQuestCount = realCount
-- Choix du tri : les deux nouveaux sont proposés
local labels = {}
for _, b in ipairs(hub.toolButtons) do if b._shown then labels[#labels + 1] = clean(b.text._text) end end
check("barre : Afficher, Trier, Vue", table.concat(labels, " | "):find("Trier : quêtes à faire d'abord", 1, true) ~= nil and table.concat(labels, " | "):find("Vue : cartes", 1, true) ~= nil, table.concat(labels, " | "))

-- Vue en liste : une ligne par instance, gardée d'une session à l'autre
hub.instSort = false
ns.db.instLayout = "list"; hub.instOff = 0; ns:ShowHub("instances")
local lines, cards = 0, 0
for _, c in ipairs(v.lines) do if c._shown then lines = lines + 1 end end
for _, c in ipairs(v.cards) do if c._shown then cards = cards + 1 end end
-- (28/12/2026 : lignes de 64 px, image de 170 px de large)
check("vue en liste : des lignes, plus de cartes", lines >= 5 and cards == 0, lines .. " lignes, " .. cards .. " cartes")
local seenL = sweep()
check("vue en liste : toutes les instances", (function() local n = 0; for _ in pairs(seenL) do n = n + 1 end return n end)() == #ns:InstanceList())
local l1 = seenL[16919]
check("ligne de la salle des Thanes : nom, « Nouveau », niveau, territoire", l1 and l1.name ~= "" and l1.new == "Nouveau"
  and l1.lvl:find("niv. 13-18", 1, true) ~= nil and l1.lvl:find("Terre de l'Alliance", 1, true) ~= nil, l1 and l1.lvl)
-- Clic sur une ligne : sa fiche
hub.instOff = 0; ns:ShowHub("instances")
local any
for _, c in ipairs(v.lines) do if c._shown then any = c break end end
any:GetScript("OnClick")(any, "LeftButton")
check("clic sur une ligne : sa fiche", hub.instSel == any.zid)
-- Fiche : territoire et « Nouveau dans Forever » dans la phrase d'en-tête
hub.instSel = 2437; hub.instTab = "boss"; ns:ShowHub("instances")
check("fiche du Gouffre de Ragefeu : terre de la Horde", clean(hub.pageSub._text):find("Terre de la Horde", 1, true) ~= nil, clean(hub.pageSub._text))
hub.instSel = 16919; ns:ShowHub("instances")
check("fiche de la salle des Thanes : nouveau dans Forever", clean(hub.pageSub._text):find("Nouveau dans Forever", 1, true) ~= nil, clean(hub.pageSub._text))
hub.instSel = false; ns.db.instLayout = nil

print(fails == 0 and "LISTE DES DONJONS OK" or ("ÉCHEC  " .. fails))
