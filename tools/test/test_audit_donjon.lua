-- Donjon : ailes suivies sans la fenêtre, cibles sans calcul inutile, course au cadavre, infobulles des boutons.
-- Et : Guide ouvert (pas refait pour rien), mana illisible, rappel du familier, monnaies JcJ repliées, panneau d'options
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local SECRET = setmetatable({}, { __tostring = function() return "secret" end })
function issecretvalue(v) return v == SECRET end
local fight, clock = false, 1000
function InCombatLockdown() return fight end
function GetTime() return clock end
WFO_DB = { pets = { x = { stable = {} } }, manaLog = { x = { 1, 1, 1, 1, 1 } } }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER")
ns.opts.dungeonWindow = false -- réglage coupé dès le départ : la fenêtre n'est jamais créée
FireEvent("PLAYER_LOGIN"); for _ = 1, 8 do RunTimers() end
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local clean = function(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
check("sauvegarde : écurie, dressage et ancien relevé de mana effacés", ns.db.pets == nil and ns.db.manaLog == nil)

---------------------------------------------------------------------------
-- 1) Donjon à ailes, fenêtre jamais ouverte : alerte et boss vaincus suivis
---------------------------------------------------------------------------
local INSIDE, ZONE, INAME = false, "Dehors", ""
local npc, copy, dead, ghost = {}, "7", {}, false
IsInInstance = function() return INSIDE, INSIDE and "party" or "none" end
GetRealZoneText = function() return ZONE end
GetInstanceInfo = function() return INAME, "party", 1 end
GetSubZoneText = function() return "" end
UnitGUID = function(u) return npc[u] and ("Creature-0-1-329-" .. copy .. "-" .. npc[u] .. "-0000") or nil end
UnitExists = function(u) return u == "player" or npc[u] ~= nil end
UnitIsDead = function(u) return dead[u] == true end
UnitIsGhost = function() return ghost end
local st = ns._DungeonState
local function leave() INSIDE, ZONE, INAME = false, "Dehors", ""; ns:UpdateDungeonWindow() end
local function enter(zone, iname) INSIDE, ZONE, INAME = true, zone, iname or zone; ns:UpdateDungeonWindow() end
local W = ns.INSTANCE_WINGS[2017]
enter("Stratholme", "Stratholme - Entrée de service")
check("fenêtre jamais créée, aile mort-vivante suivie", not WFODungeonFrame and st.zid == W[2].zid)
local function bossOf(zid, withUp, skip)
  for _, g in ipairs(ns:InstanceContent(zid)) do
    if g.kind == "boss" and g.npc ~= skip and ns.NpcName(g.npc) then
      local n = 0
      for _, x in ipairs(g.items) do if x.wear and x.gain > 0.05 and ns:IsOpen(x.d) then n = n + 1 end end
      if (n > 0) == withUp then return g.npc end
    end
  end
end
local b2 = bossOf(W[2].zid, true)
npc.target = b2; FireEvent("PLAYER_TARGET_CHANGED")
check("sans fenêtre : alerte donnée en ciblant un boss de l'aile", b2 and WFOBossAlert and WFOBossAlert._shown and st.alerted[b2] == true)
FireEvent("BOSS_KILL", 0, ns.NpcName(10440))
check("sans fenêtre : Baron Rivendare marqué vaincu", st.killed[10440] == true)
local other
for _, n in ipairs(W[1].npcs) do if ns:InstanceIndex()[W[1].zid].bosses[n] and ns.NpcName(n) then other = other or n end end
FireEvent("BOSS_KILL", 0, ns.NpcName(other))
check("boss de l'autre aile vaincu : reconnu aussi", st.killed[other] == true and st.wing == 2)
npc.target = other; FireEvent("PLAYER_TARGET_CHANGED")
check("sans fenêtre : l'aile suit la cible", st.wing == 1 and st.zid == W[1].zid and not WFODungeonFrame)

---------------------------------------------------------------------------
-- 2) Course au cadavre
---------------------------------------------------------------------------
npc = {}
leave(); enter("Stratholme", "Stratholme - Entrée de service")
check("sortie vivant : remise à zéro", next(st.killed) == nil and st.wing == 2)
npc.mouseover = 99999; FireEvent("UPDATE_MOUSEOVER_UNIT") -- une créature de l'instance : sa copie est connue
npc.mouseover = nil
st.killed[10440], st.closed = true, true
st.alerted[b2] = true
ghost = true; leave(); ns:UpdateDungeonWindow(); ghost = false
enter("Stratholme", "Stratholme - Entrée de service")
check("retour du cimetière : boss vaincus, alertes et fermeture gardés", st.killed[10440] and st.alerted[b2] and st.closed == true and st.zid == W[2].zid)
npc.mouseover = 99999; FireEvent("UPDATE_MOUSEOVER_UNIT"); npc.mouseover = nil
check("même copie de l'instance : toujours gardés", st.killed[10440] == true)
copy = "8"; npc.mouseover = 99999; FireEvent("UPDATE_MOUSEOVER_UNIT"); npc.mouseover = nil
check("pas de contrôle en dehors d'un retour", st.killed[10440] == true)
ghost = true; leave(); ghost = false; copy = "9"; enter("Stratholme", "Stratholme - Entrée de service")
npc.mouseover = 99999; FireEvent("UPDATE_MOUSEOVER_UNIT"); npc.mouseover = nil
check("instance réinitialisée entre-temps : boss de nouveau en vie", next(st.killed) == nil and next(st.alerted) == nil)
st.killed[10440] = true
ghost = true; leave(); ghost = false; clock = clock + 1900; enter("Stratholme", "Stratholme - Entrée de service")
check("absent plus d'une demi-heure : remise à zéro", next(st.killed) == nil and not st.closed)
ghost = SECRET; st.killed[10440] = true; leave(); ghost = false
enter("Stratholme", "Stratholme - Entrée de service")
check("état de fantôme illisible : pas d'erreur, remise à zéro", next(st.killed) == nil)
leave()

-- Stratholme dit seulement « Stratholme », sans sous-zone au début des deux moitiés (14/12/2026 : « Vivante » à l'entrée
-- de service) : la porte prise, lue sur la carte juste avant l'écran de chargement, dit la moitié
local MAP, POS = 1423, { x = 0.432, y = 0.181 }
C_Map.GetBestMapForUnit = function() return MAP end
C_Map.GetPlayerMapPosition = function() return POS end
local function walkIn() FireEvent("PLAYER_LEAVING_WORLD"); clock = clock + 20; enter("Stratholme", "Stratholme") end
walkIn()
check("entrée de service : côté mort-vivant", st.wing == 2 and st.zid == W[2].zid)
leave(); POS = { x = 0.262, y = 0.115 }; walkIn()
check("porte principale : côté vivant", st.wing == 1 and st.zid == W[1].zid)
leave(); POS = { x = 0.432, y = 0.181 }; FireEvent("PLAYER_LEAVING_WORLD"); clock = clock + 600; enter("Stratholme", "Stratholme")
check("porte lue il y a longtemps : ignorée", st.wing == 1)
leave(); POS = { x = 0.55, y = 0.60 }; walkIn()
check("loin des deux portes : rien de deviné", st.wing == 1)
leave(); MAP, POS = 1422, { x = 0.43, y = 0.18 }; walkIn()
check("autre carte : rien de deviné", st.wing == 1)
leave(); MAP, POS = 1423, { x = 0.432, y = 0.181 }; walkIn(); leave(); enter("Stratholme", "Stratholme")
check("porte servie une fois : une autre entrée ne la reprend pas", st.wing == 1)
-- (21/12/2026) Le jeu ne dit plus la place quand le monde se ferme : la lecture faite chaque seconde sur la carte suffit
local tick, stopped
local oNT = C_Timer.NewTicker
C_Timer.NewTicker = function(d, fn) if d == 1 and not tick then tick = fn; return { Cancel = function() stopped = true end } end return oNT(d, fn) end
for _, lost in ipairs({ "nil", "zero", "inside" }) do
  leave(); MAP, POS = 1423, { x = 0.60, y = 0.42 }; FireEvent("ZONE_CHANGED_NEW_AREA")
  POS = { x = 0.43, y = 0.18 }; if tick then tick() end
  if lost == "nil" then POS = nil elseif lost == "zero" then POS = { x = 0, y = 0 } else INSIDE = true end
  FireEvent("PLAYER_LEAVING_WORLD"); clock = clock + 20; enter("Stratholme", "Stratholme")
  check("entrée de service, place perdue à la fermeture (" .. lost .. ") : côté mort-vivant", st.wing == 2)
  tick()
end
FireEvent("PLAYER_ENTERING_WORLD"); check("dans le donjon : plus de lecture", stopped == true)
C_Timer.NewTicker = oNT
C_Map.GetBestMapForUnit, C_Map.GetPlayerMapPosition = nil, nil
leave()

---------------------------------------------------------------------------
-- 3) Coût d'un changement de cible, fenêtre ouverte (Profondeurs de Rochenoire)
---------------------------------------------------------------------------
ns.opts.dungeonWindow = true
local zoneName = ns.ZoneName
ns.ZoneName = function(id) return id == 1584 and "Profondeurs de Rochenoire" or zoneName(id) end
enter("Profondeurs de Rochenoire")
check("fenêtre ouverte", st.zid == 1584 and WFODungeonFrame and WFODungeonFrame._shown)
local builds, contents = 0, 0
local oGM, oIC = ns.GroupMembersWithAddon, ns._InstanceContent
ns.GroupMembersWithAddon = function(...) builds = builds + 1; return oGM(...) end
ns._InstanceContent = function(...) contents = contents + 1; return oIC(...) end
npc.mouseover = 99999
for _ = 1, 5 do ns:InvalidateCaches("equip"); FireEvent("UPDATE_MOUSEOVER_UNIT") end
check("monstre ordinaire après un combat ou un butin : rien de recalculé", builds == 0 and contents == 0)
local up1 = bossOf(1584, true); local up2 = bossOf(1584, true, up1); local none = bossOf(1584, false)
npc.mouseover = none; for _ = 1, 5 do FireEvent("UPDATE_MOUSEOVER_UNIT") end
check("boss sans amélioration survolé : fenêtre pas refaite", none and builds == 0 and not st.alerted[none])
npc.mouseover = nil
for k = 1, 6 do npc.target = k % 2 == 0 and up1 or up2; FireEvent("PLAYER_TARGET_CHANGED") end
check("6 changements de boss ciblé : 6 fenêtres refaites, pas 12 (" .. builds .. ")", builds == 6 and st.focus == up1)
ns.GroupMembersWithAddon, ns._InstanceContent = oGM, oIC
npc = {}

-- Équipement et spé d'un membre : lus une fois par fenêtre et passés à la comparaison
local mate = { class = "WARRIOR", level = 60, spec = "", gear = string.rep("0.0,", 18) .. "0.0" }
ns.GroupMembersWithAddon = function() return { { name = "Kern-", rec = mate } } end
local nMU, same, first, oMU = 0, true, nil, ns.MemberUpgrade
ns.MemberUpgrade = function(self, rec, id, gear, key)
  nMU = nMU + 1; first = first or gear
  if type(gear) ~= "table" or gear ~= first or key ~= ns.ProfileKeyOf(rec) then same = false end
  return oMU(self, rec, id, gear, key)
end
ns:RefreshDungeonWindow()
check("membre du groupe : équipement lu une fois pour " .. nMU .. " objets", nMU > 20 and same)
check("rien d'ajouté à sa fiche de guilde", mate.key == nil and type(mate.gear) == "string")
-- « Le butin pour le groupe » (montré au départ) : coupé, plus de sections pour les autres, rien cherché pour eux
ns.MemberUpgrade = function() return 12.5, 10 end
local _, _, _, gb, gn, gt = ns._DungeonBuild(1584)
check("butin pour le groupe montré au départ", ns:ConfortOn("dwGroupLoot") and gn == 1 and #gb + #gt > 0, #gb + #gt)
ns:SetConfort("dwGroupLoot", false); RunTimers()
_, _, _, gb, gn, gt = ns._DungeonBuild(1584)
check("butin pour le groupe caché : ni sur les boss, ni sur les monstres", #gb == 0 and #gt == 0, #gb + #gt)
local sect = false
for _, b in ipairs(WFODungeonFrame.lines) do
  local t = b._shown and type(b.text) == "table" and b.text._text or ""
  sect = sect or tostring(t):find("Pour le groupe", 1, true) ~= nil
end
check("caché : pas de section « Pour le groupe » dans la fenêtre", not sect)
ns:SetConfort("dwGroupLoot", true); RunTimers()
for _, b in ipairs(WFODungeonFrame.lines) do
  local t = b._shown and type(b.text) == "table" and b.text._text or ""
  sect = sect or tostring(t):find("Pour le groupe", 1, true) ~= nil
end
check("remis : la section revient", sect)
ns.MemberUpgrade, ns.GroupMembersWithAddon = oMU, oGM

-- Boutons de l'en-tête : le survol va au bout (comme le jeu, couleur en trois nombres exigée)
local okBtn, tips = true, 0
local oSetText = GameTooltip.SetText
GameTooltip.SetText = function() tips = tips + 1 end
for _, b in ipairs(WFODungeonFrame.btns) do
  b.t.SetTextColor = function(_, r, g, bl) assert(type(r) == "number" and type(g) == "number" and type(bl) == "number", "couleur") end
  okBtn = okBtn and pcall(b._scripts.OnEnter, b) and pcall(b._scripts.OnLeave, b)
  b.t.SetTextColor = nil
end
GameTooltip.SetText = oSetText
check("survol des 4 boutons : infobulle affichée, sans erreur", okBtn and tips == 4)

-- Boss vaincu : portrait gris, estompé et coché, rendu à ses couleurs s'il sert ensuite à un autre ; son butin sort de la liste
local heads = WFODungeonFrame.heads
for _, h in ipairs(heads) do h.face.SetAlpha = function(s, a) s._a = a end; h.face.SetDesaturated = function(s, d) s._d = d end end
local h1, h2 = heads[1].npc, heads[2].npc
st.killed[h1], st.killed[h2] = true, true; ns:RefreshDungeonWindow()
local good, loot = true, 0
for _, h in ipairs(heads) do
  if h._shown then
    local dead = h.npc == h1 or h.npc == h2
    good = good and h.face._a == (dead and 0.45 or 1) and h.face._d == dead and h.check._shown == dead
  end
end
for _, b in ipairs(WFODungeonFrame.lines) do if b._shown and (b.npc == h1 or b.npc == h2) then loot = loot + 1 end end
check("boss vaincus : portraits estompés et cochés, butin retiré de la liste", good and loot == 0)
leave()

---------------------------------------------------------------------------
-- 4) Aile qui alterne en combat (Pic Rochenoire) : fenêtre refaite une fois, à la fin
---------------------------------------------------------------------------
enter("Pic Rochenoire")
local redraw, oR = 0, ns.RefreshDungeonWindow
ns.RefreshDungeonWindow = function(...) redraw = redraw + 1; return oR(...) end
fight = true
for k = 1, 20 do npc.nameplate1 = k % 2 == 1 and 10317 or 9267; FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate1") end
npc.nameplate1 = 10317; FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate1")
check("en combat : aile suivie, fenêtre pas refaite", st.wing == 2 and st.zid == ns.INSTANCE_WINGS[1583][2].zid and redraw == 0)
FireEvent("BOSS_KILL", 0, ns.NpcName(10429))
check("boss de la nouvelle aile reconnu avant la fin du combat", st.killed[10429] == true and redraw == 0)
fight = false; FireEvent("PLAYER_REGEN_ENABLED")
check("fin du combat : refaite une fois, bonne partie", redraw == 1 and clean(WFODungeonFrame.title._text):find("supérieur", 1, true) ~= nil)
ns.RefreshDungeonWindow = oR
npc = {}; leave(); RunTimers(); RunTimers()

---------------------------------------------------------------------------
-- 5) Guide ouvert
---------------------------------------------------------------------------
ns:ShowGuide("quest")
local texts, raised, oGT = 0, 0, ns.GuideText
ns.GuideText = function(...) texts = texts + 1; return oGT(...) end
WFOGuideFrame.Raise = function() raised = raised + 1 end
local function after(event, ...) texts = 0; FireEvent(event, ...); RunTimers(); return texts end
check("Guide, noms manquants : un seul passage pour une rafale de réponses", (function()
  texts = 0
  for _ = 1, 10 do ns:RefreshGuide() end
  RunTimers(); return texts == 1
end)())
local GI = C_Item.GetItemInfo
C_Item.GetItemInfo = function(id) return "Objet", "|cffffffff|Hitem:" .. tostring(id) .. "|h[Objet]|h|r" end
ns:ShowGuide("quest")
check("Guide, objet ramassé (onglet Quêtes) : texte gardé", after("BAG_UPDATE_DELAYED") == 0)
check("Guide, tous les noms là : réponses du jeu ignorées", after("GET_ITEM_INFO_RECEIVED", 1, true) == 0)
check("Guide, pièce équipée : texte refait", after("PLAYER_EQUIPMENT_CHANGED", 5) >= 1)
ns:ShowGuide("rep")
check("Guide, objet ramassé (onglet Réputations) : texte refait", after("BAG_UPDATE_DELAYED") == 1)
raised = 0; after("BAG_UPDATE_DELAYED"); after("PLAYER_EQUIPMENT_CHANGED", 5)
check("Guide : ne repasse pas devant les autres fenêtres tout seul", raised == 0)
C_Item.GetItemInfo, ns.GuideText = GI, oGT
WFOGuideFrame:Hide()

---------------------------------------------------------------------------
-- 6) Mana illisible en combat
---------------------------------------------------------------------------
ns:SetOverride("HUNTER_BM"); RunTimers()
local mana, inFight, after5 = SECRET, SECRET, nil
UnitPowerType = function() return 0 end
UnitPower = function() if fight then return inFight end return mana end
UnitPowerMax = function() return 1000 end
local dying = false
UnitIsDeadOrGhost = function() return dying end
local function combat()
  fight = true; FireEvent("PLAYER_REGEN_DISABLED")
  clock = clock + 30; FireEvent("UNIT_POWER_UPDATE", "player", "MANA"); clock = clock + 30
  fight = false; FireEvent("PLAYER_REGEN_ENABLED"); RunTimers()
end
local w0 = ns:GetWeights("HUNTER_BM").INT
for _ = 1, 6 do combat() end
check("mana illisible : aucun combat noté, pleine valeur de l'intelligence", #ns:ManaLog() == 0 and ns:ManaFactor() == 1 and ns:GetWeights("HUNTER_BM").INT == w0)
mana = 50; for _ = 1, 6 do combat() end
check("lisible seulement à la fin, presque à sec : pleine valeur", #ns:ManaLog() == 6 and ns:ManaFactor() == 1)
dying, mana = true, 0; combat(); dying = false
check("mort au combat, mana illisible pendant : pas noté", #ns:ManaLog() == 6)
inFight, mana = 600, 600
for _ = 1, 20 do combat() end
check("jamais à sec sur 20 combats : intelligence à 25 %", #ns:ManaLog() == 20 and math.abs(ns:ManaFactor() - 0.25) < 0.001)
UnitPowerType = function() return SECRET end
check("type de ressource illisible : pas d'erreur", pcall(combat) and #ns:ManaLog() == 20)
UnitPowerType = function() return 0 end

---------------------------------------------------------------------------
-- 7) Repas du familier
---------------------------------------------------------------------------
npc.pet = 1
local happy, foodReads = 3, 0
C_PetInfo = { GetPetHappiness = function() return happy, 100, 0 end,
  GetPetFoodTypes = function() foodReads = foodReads + 1; return { "Viande", "Poisson", 42 } end }
ns.opts.petAlert = true
clock = clock + 1000
local function told() local c = ns._PetFood(); return c and c:IsShown() end -- (la carte elle-même : test_pet_food.lua)
FireEvent("UNIT_HAPPINESS", "pet"); RunTimers()
check("familier content : pas de carte, régime pas lu", not told() and foodReads == 0)
happy = SECRET; FireEvent("UNIT_HAPPINESS", "pet"); RunTimers()
check("bonheur illisible : pas de carte, aucune erreur", not told())
happy = 3
ns.opts.petAlert = true; RunTimers()
check("rien de l'ancienne page Familier ne revient dans la sauvegarde", ns.db.pets == nil)

---------------------------------------------------------------------------
-- 8) Monnaies JcJ : catégorie repliée dans l'onglet Monnaies du jeu
---------------------------------------------------------------------------
local CUR = { [1901] = { name = "Points d'honneur", quantity = 4200, currencyID = 1901 }, [2123] = { name = "Marque d'honneur d'Arathi", quantity = 3, currencyID = 2123 },
  [5] = { name = "Insigne", quantity = 9, currencyID = 5 } }
local open = false
local function list() if open then return { { name = "JcJ", isHeader = true }, CUR[1901], CUR[2123], CUR[5] } end return { { name = "JcJ", isHeader = true } } end
C_CurrencyInfo = { GetCurrencyListSize = function() return #list() end, GetCurrencyListInfo = function(i) return list()[i] end,
  GetCurrencyInfo = function(id) return CUR[id] end, ExpandCurrencyList = function() error("la liste du joueur ne doit pas bouger") end }
check("repliée, jamais vue, numéro inconnu : rien d'inventé", ns:PvPInfo().honor == nil)
Constants = { CurrencyConsts = { CLASSIC_HONOR_CURRENCY_ID = 1901, HONOR_CURRENCY_ID = 1792 } }
check("repliée, jamais vue : honneur lu par le numéro du client", ns:PvPInfo().honor == 4200)
ns.db.pvpCurIds = nil; Constants = nil; open = true
local p = ns:PvPInfo()
check("dépliée : honneur et marque, sans doublon", p.honor == 4200 and #p.currencies == 2)
open = false; p = ns:PvPInfo()
check("repliée ensuite : honneur et marque toujours lus", p.honor == 4200 and #p.currencies == 2)

---------------------------------------------------------------------------
-- 9) Échap > Options, réglages en anglais, modèles du jeu avec leur propre texte
---------------------------------------------------------------------------
EVENT_FRAMES, WFO_DB, TIMERS = {}, { lang = "en", langV2 = true }, {}
local en = LoadAddon("FORGEVER")
local oCF, made = CreateFrame, 0
CreateFrame = function(kind, name, parent, template)
  local f = oCF(kind, name, parent, template)
  if template == "UIPanelButtonTemplate" then made = made + 1 end
  if template == "BasicFrameTemplateWithInset" then f.TitleText = MockFrame.new() end
  return f
end
FireEvent("ADDON_LOADED", "FORGEVER")
made = 0
en:InitOptions()
check("panneau d'options : rien de créé à la connexion", made == 0 and not en.optionsPanel._shown)
en.optionsPanel:Show()
check("ouvert : un bouton vers les réglages", made == 1)
en.optionsPanel:Hide(); en.optionsPanel:Show()
check("rouvert : rien de créé deux fois", made == 1)
-- Tous les réglages des deux côtés, en anglais : aucun texte resté en français
local n, french = 0, 0
for _, side in ipairs({ "perso", "guild" }) do
  en:ShowHub("settings:" .. side)
  en._EachSetting(function(r, c)
    n = n + 1
    local texts = { r.label, r.desc or "", r.tip or "", c.label, c.desc }
    for _, o in ipairs(r.kind == "choice" and r.key ~= "lang" and r.options or {}) do texts[#texts + 1] = o[2] end
    for _, t in ipairs(texts) do
      local e = en.Tr(t)
      if t ~= "" and r.key ~= "help:creator" and (" " .. e:lower() .. " "):find("[\195\197]") or (" " .. e:lower() .. " "):find("[ '](les?|des|une|dans|avec|pour|ton|tes) ") then french = french + 1; print("  ", r.key, e) end
    end
  end)
end
check("tous les réglages (" .. n .. ") en anglais", n >= 100 and french == 0, french)
en:ShowGuide("quest")
check("titre du Guide en anglais : « " .. tostring(WFOGuideFrame.TitleText._text) .. " »", WFOGuideFrame.TitleText._text:find("^Guide des") == nil)
CreateFrame = oCF

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)"); os.exit(1) end
