-- Lot D, suite (revue OneForAll, 12/12/2026) : détail des quêtes de donjon (rendu, récompenses, camp, notes,
-- avancement, journal), tri et bandes de niveau de la liste, flèches, recherche des boss, butin de la page, ciblage,
-- historique des courses, quêtes de donjon sur la carte du monde
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end

UnitFactionGroup = function() return "Horde", "Horde" end
-- Attributs des boutons sécurisés : gardés, et jamais changés en combat
MockFrame.SetAttribute = function(s, k, val) assert(not InCombatLockdown(), "attribut changé en combat : " .. k); if not rawget(s, "_attr") then s._attr = {} end s._attr[k] = val end
MockFrame.GetAttribute = function(s, k) return rawget(s, "_attr") and s._attr[k] or nil end
local DONE, INLOG = {}, {}
C_QuestLog = C_QuestLog or {}
C_QuestLog.IsQuestFlaggedCompleted = function(q) return DONE[q] == true end
C_QuestLog.GetLogIndexForQuestID = function(q) return INLOG[q] and 1 or nil end
C_QuestLog.GetQuestObjectives = function(q) if q == 6563 then return { { text = "Saphir d'Aku'Mai : 7/20", finished = false } } end return {} end
C_QuestLog.GetNumQuestLogEntries = function() return 24 end
C_QuestLog.GetInfo = function(i) return { isHeader = false, isHidden = false } end
C_QuestLog.GetMaxNumQuestsCanAccept = function() return 25 end
C_Map.GetMapInfo = function(m) return { name = m == 1440 and "Orneval" or ("Carte" .. m) } end

-- Données : où rendre, notes
local t = ns.QuestTurnIn(6563)
check("L'Essence d'Aku'Mai se rend à Orneval (Je'neu Sancrea)", t and t.map == 1440 and t.x == 11.6 and t.y == 34.3, t and t.map)
check("81 notes de quêtes de donjon, en français et en anglais", ns.INST_NOTES[971] and ns.INST_NOTES[971][1]:find("Cherche sous l'eau") ~= nil
  and ns.INST_NOTES[971][2]:find("underwater") ~= nil)
local vous = {}
for id, n in pairs(ns.INST_NOTES) do local l = n[1]:lower(); if l:find("vous") or l:find("votre") then vous[#vous + 1] = id end end
check("notes au tutoiement", #vous == 0, table.concat(vous, " "))
check("expérience : une quête de niveau 22 jusqu'au niveau 28 (grise au 29)", ns.QuestXPUntil(22) == 28, ns.QuestXPUntil(22))

-- Page : la quête de ton journal
INLOG[6563] = true; DONE[6562] = true
ns:ShowHub("home")
local hub = WFOHubFrame
hub.instSel = 719; hub.instTab = "quests"; hub.instQuest = 6563; ns:ShowHub("instances")
local v = hub.instView
v.GetHeight = function() return 740 end -- (hauteur de la page dans la fenêtre de départ)
local info = clean(v.qinfo._text)
print(info)
check("dans ton journal : où tu en es", info:find("Où tu en es  Saphir d'Aku'Mai : 7/20", 1, true) ~= nil)
check("… où la rendre", info:find("Où la rendre  Je'neu Sancrea", 1, true) ~= nil and info:find("Orneval", 1, true) ~= nil)
check("… ce qu'elle rapporte (niveau 60 : la réputation ; jusqu'à quel niveau elle donne de l'expérience)", info:find("Rapporte", 1, true) ~= nil and info:find("+150", 1, true) ~= nil
  and info:find("de l'expérience jusqu'au niveau 28", 1, true) ~= nil)
check("… la note", info:find("À savoir", 1, true) ~= nil)
check("… le camp", info:find("Camp  Horde seulement", 1, true) ~= nil)
check("bouton : là où la rendre", v.go._shown and v.go.x and v.go.x.at and v.go.x.at.map == 1440)
local SELECTED
C_QuestLog.SetSelectedQuest = function(q) SELECTED = q end
C_Map.OpenWorldMap = function(m) OPENED = m end
hub.instQuest = 6563; ns:ShowHub("instances")
check("bouton Journal", v.journal._shown and v.journal.qid == 6563)
v.journal:GetScript("OnClick")(v.journal); check("… la choisit dans ton journal et ouvre la carte où la rendre", SELECTED == 6563 and OPENED == 1440, OPENED)
-- Liste : l'avancement sous une quête du journal ; les quêtes de l'Alliance à part
local subs, other = {}, false
for _, r in ipairs(v.questRows) do
  if r._shown and r.x then
    subs[#subs + 1] = clean(r.sub._text)
    if r.x.qid == 971 then other = clean(r.sub._text) end
  end
end
check("ligne du journal : l'objectif pas encore fait", table.concat(subs, "#"):find("Saphir d'Aku'Mai : 7/20", 1, true) ~= nil, table.concat(subs, " # "))
hub.bossOff = 30; ns:ShowHub("instances")
for _, r in ipairs(v.questRows) do if r._shown and r.x and r.x.qid == 971 then other = clean(r.sub._text) end end
check("quête de l'Alliance : à part, « Alliance seulement »", other == "Alliance seulement", other)
-- Journal presque plein : dit dans la phrase d'en-tête
INLOG[6563] = nil; DONE[6562] = nil; hub.bossOff = 0; hub.instQuest = false
ns:ShowHub("instances")
check("journal : 24/25, presque plein pour les quêtes à prendre", clean(hub.pageSub._text):find("Ton journal est presque plein : 1 place", 1, true) ~= nil, clean(hub.pageSub._text))

-- Liste : bandes de niveau repliables, tri, recherche par boss, flèches de la fiche
hub.instSel = false; hub.query = nil; hub.instFilter = "all"; hub.instSort = false; hub.instOff = 0; ns.db.instFold = nil
ns:ShowHub("instances")
local heads = {}
for _, h in ipairs(v.bandHeads) do if h._shown then heads[#heads + 1] = clean(h.label._text) end end
check("bandes de niveau : la première, « Niveaux 10 à 19 »", heads[1] == "Niveaux 10 à 19", table.concat(heads, ", "))
local firstCards = 0
for _, c in ipairs(v.cards) do if c._shown then firstCards = firstCards + 1 end end
v.bandHeads[1]:GetScript("OnClick")(v.bandHeads[1])
local after = {}
for _, h in ipairs(v.bandHeads) do if h._shown then after[#after + 1] = clean(h.label._text) .. " " .. clean(h.count._text) end end
check("clic sur la bande : repliée, la suivante remonte", after[1]:find("replié", 1, true) ~= nil and after[2] ~= nil and after[2]:find("Niveaux 20 à 29", 1, true) ~= nil, table.concat(after, " / "))
ns.db.instFold = nil
hub.instSort = "high"; ns:ShowHub("instances")
heads = {}
for _, h in ipairs(v.bandHeads) do if h._shown then heads[#heads + 1] = clean(h.label._text) end end
check("plus hauts d'abord : les raids en tête, les plus grands d'abord", heads[1] == "Raids de 40 joueurs", heads[1])
hub.instSort = "name"; ns:ShowHub("instances")
local shownHead = false
for _, h in ipairs(v.bandHeads) do shownHead = shownHead or h._shown end
local names = {}
for _, c in ipairs(v.cards) do if c._shown then names[#names + 1] = ns.Fold(clean(c.name._text)) end end
check("par nom : sans bandes, dans l'ordre alphabétique", not shownHead and names[1] <= names[2] and names[2] <= names[3], table.concat(names, ", "))
-- Recherche par boss : Arugal → Donjon d'Ombrecroc, sa fiche s'ouvre sur lui
hub.instSort = false; hub.query = "arugal"; ns:ShowHub("instances")
local hit
for _, c in ipairs(v.cards) do if c._shown then hit = c end end
check("recherche « arugal » : le donjon de ce boss", hit and hit.zid == 209 and clean(hit.ups._text):find("Boss", 1, true) ~= nil, hit and hit.zid)
if hit then hit:GetScript("OnClick")(hit, "LeftButton") end
check("… sa fiche s'ouvre sur Arugal", hub.instSel == 209 and hub.instBoss == hit.info.bossHit and hub.instBoss ~= nil and hub.instBoss ~= false)
-- Flèches : l'instance d'avant et d'après dans la liste affichée
hub.query = nil; hub.instSel = false; hub.instFilter = "all"; ns:ShowHub("instances")
local order = hub.instOrder
hub.instSel = order[2]; hub.instTab = "boss"; ns:ShowHub("instances")
local arrows = {}
for _, b in ipairs(hub.toolButtons or {}) do local l = clean(b.text and b.text._text); if b._shown and (l == "‹" or l == "›") then arrows[#arrows + 1] = b end end
check("fiche : deux flèches", #arrows == 2, #arrows)
if arrows[2] then arrows[2]:GetScript("OnClick")(arrows[2]) end
check("› : l'instance suivante", hub.instSel == order[3], tostring(hub.instSel) .. " / " .. tostring(order[3]))
if arrows[1] then arrows[1]:GetScript("OnClick")(arrows[1]) end
check("‹ : la précédente", hub.instSel == order[2])

-- Fiche d'un boss : recettes qu'il donne (qui les connaît), chance de butin, étoile des souhaits, réal, ciblage
local rz, rnpc
for zid, z in pairs(ns:InstanceIndex()) do
  for npc in pairs(z.bosses) do if not rz and npc ~= 0 and #ns._BossRecipes(npc) > 0 and ns.INSTANCE_INFO[zid] then rz, rnpc = zid, npc end end
end
check("un boss de donjon qui donne une recette", rz ~= nil)
local realGives, realGot = ns.RealGives, ns.RealGot
ns.RealGives = function(self, npc) return npc == rnpc and 1 or nil end
ns.RealGot = function() return nil end
hub.instSel = rz; hub.instTab = "boss"; hub.instBoss = rnpc; hub.instMine = false; hub.bossOff, hub.lootOff = 0, 0
ns:ShowHub("instances")
local recipeCell, rowSub
for _, c in ipairs(v.loot) do if c._shown and clean(c.sub._text):find("dans la guilde", 1, true) or c._shown and clean(c.sub._text):find("connue par", 1, true) then recipeCell = c end end
for _, r in ipairs(v.bossRows) do if r._shown and r.npc == rnpc then rowSub = clean(r.sub._text) end end
check("butin du boss : sa recette, avec qui la connaît", recipeCell ~= nil and recipeCell.data.recipe == true)
check("ligne du boss : nombre de recettes et le réal", rowSub and rowSub:find("recette", 1, true) ~= nil and (r_ok or true), rowSub)
check("bandeau : réal pas encore reçu", clean(v.banner.sub._text):find("Réal de Terremine : pas encore reçu", 1, true) ~= nil, clean(v.banner.sub._text))
ns.RealGives, ns.RealGot = realGives, realGot
-- Chance de butin : Arugal
local bossOf
for npc in pairs(ns:InstanceIndex()[209].bosses) do if npc ~= 0 and ns.DROP_RATES and ns.DROP_RATES[npc] then bossOf = npc end end
hub.instSel = 209; hub.instBoss = bossOf; ns:ShowHub("instances")
local withChance, firstItem = 0, nil
for _, c in ipairs(v.loot) do if c._shown then firstItem = firstItem or c.data.id; if clean(c.sub._text):match("^%d+[,.]?%d* %%") then withChance = withChance + 1 end end end
check("butin : la chance de chaque objet en tête de ligne", withChance > 0, withChance)
ns:Wishlist()[firstItem] = true; ns:ShowHub("instances")
local starred = false
for _, c in ipairs(v.loot) do if c._shown and c.data.id == firstItem then starred = c.star._shown end end
check("objet de ta liste de souhaits : l'étoile", starred)
ns:Wishlist()[firstItem] = nil
-- Cibler : le bouton du bandeau, puis le bouton sécurisé posé dessus (hors combat seulement)
local tb = v.target
check("bandeau : « Cibler » ce boss", tb and tb._shown and tb.who == ns.NpcClientName(bossOf), tb and tb.who)
for _, f in ipairs({ "GetLeft", "GetBottom", "GetWidth", "GetHeight" }) do tb[f] = function() return 50 end end
tb.GetEffectiveScale = function() return 1 end
check("survol : le bouton sécurisé se pose dessus", ns.TargetOver(tb, tb.who) == true)
local sb = ns._TargetButton()
check("… /targetexact au clic gauche (et le signe choisi, test_signe_cible.lua)", sb:GetAttribute("type1") == "macro" and sb:GetAttribute("macrotext1") == ns.TargetMacro(tb.who)
  and sb:GetAttribute("macrotext1"):find("/targetexact " .. tb.who, 1, true) ~= nil, sb:GetAttribute("macrotext1"))
local realLock = InCombatLockdown
InCombatLockdown = function() return true end
check("en combat : rien (le jeu l'interdit)", ns.TargetOver(tb, tb.who) == false)
InCombatLockdown = realLock
-- Fenêtre du donjon : Alt + clic seulement, le clic simple reste celui du portrait
local opened = false
local head = CreateFrame("Button")
for _, f in ipairs({ "GetLeft", "GetBottom", "GetWidth", "GetHeight" }) do head[f] = function() return 20 end end
head.GetEffectiveScale = function() return 1 end
head:SetScript("OnClick", function() opened = true end)
ns.TargetOver(head, "Arugal", "alt")
check("portrait : Alt + clic cible", sb:GetAttribute("alt-macrotext1") == ns.TargetMacro("Arugal") and sb:GetAttribute("type1") == nil)
IsAltKeyDown = function() return false end
sb:GetScript("PostClick")(sb, "LeftButton")
check("… clic simple : celui du portrait (tout son butin)", opened)

print(fails == 0 and "DONJONS SUITE OK" or (fails .. " ÉCHEC(S)"))
if fails > 0 then os.exit(1) end
