-- « À quoi sert cet objet ? » : quêtes (prise, à prendre, plus tard, déjà rendue), métiers, autres personnages, caisses et commissions
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
local T = 1000; GetTime = function() return T end
local LOG, DONE, OWN = {}, {}, {}
C_QuestLog = C_QuestLog or {}
C_QuestLog.GetNumQuestLogEntries = function() return #LOG end
C_QuestLog.GetInfo = function(i) return LOG[i] and { questID = LOG[i], title = "Quête " .. LOG[i], isHeader = false } end
C_QuestLog.IsComplete = function() return false end; C_QuestLog.ReadyForTurnIn = function() return false end
C_QuestLog.GetAllCompletedQuestIDs = function() return DONE end
C_QuestLog.IsQuestFlaggedCompleted = function() return false end
FireEvent("PLAYER_LOGIN"); for _ = 1, 20 do RunTimers() end
for _, k in ipairs({ "useQuest", "useProf", "useAlt", "crateTip" }) do ns:SetConfort(k, true) end; RunTimers() -- (nouveautés, coupées au départ)
function ns:OwnedCount(id) return OWN[id] or 0 end
local level = 60; UnitLevel = function() return level end
ns.MyProfessions = function() return { { name = "Couture", rank = 200, max = 225, skillLine = 197 } } end
local function tip(id, bound)
  local t = {}
  local X = { AddLine = function(_, s) t[#t + 1] = s end, AddDoubleLine = function(_, a, b) t[#t + 1] = a .. " > " .. b end }
  for _, fn in ipairs(ns.TOOLTIP_EXTRA) do pcall(fn, X, id, "item:" .. id, function() end, bound) end
  T = T + 10
  return (table.concat(t, "\n"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

-- Métiers
local l = ns.ItemProfessions(2592) -- étoffe de laine
check("étoffe de laine : couture d'abord, c'est ton métier", l[1] and l[1].line == 197 and l[1].you and l[1].n >= 1, l[1] and l[1].line)
check("plusieurs métiers s'en servent", #l >= 2, #l)
local t = tip(2592)
check("ligne des métiers", t:find("Sert en > Couture", 1, true), t)
-- Tous les métiers tant que la ligne reste courte (31/12/2026 : « Couture +3 » en cachait trois) ; « +N » au-delà
do
  local was = ns.ItemProfessions
  local six = {}
  for i, line in ipairs({ 197, 165, 164, 202, 171, 333 }) do six[i] = { line = line, you = i == 1, who = {}, n = 1 } end
  ns.ItemProfessions = function() return six end
  T = T + 10
  local function use() return (tip(2592) .. "\n"):match("(Sert en > [^\n]*)\n") or "" end
  local all = use()
  local names = 0
  for _, line in ipairs({ 197, 165, 164, 202, 171, 333 }) do if all:find(ns.RecipeLineLabel(line), 1, true) then names = names + 1 end end
  check("six métiers aux noms courts : tous écrits, sans « +N »", names == 6 and not all:find(" %+%d"), all)
  for i = 2, 6 do six[i].who = { "Unpersonnageaunomtrèslong" } end
  T = T + 10
  local long = use()
  check("ligne trop longue : « +N » pour le reste, jamais avant le troisième", long:find(" %+%d") ~= nil and long:find(ns.RecipeLineLabel(164), 1, true) ~= nil, long)
  ns.ItemProfessions = was
  T = T + 10
end
-- Un seul vert dans l'infobulle (31/12/2026) : celui du meilleur prix, aussi pour ton métier
do
  local raw = {}
  local X = { AddLine = function(_, x) raw[#raw + 1] = x end, AddDoubleLine = function(_, x, y) raw[#raw + 1] = x .. y end }
  T = T + 10
  for _, fn in ipairs(ns.TOOLTIP_EXTRA) do pcall(fn, X, 2592, "item:2592", function() end) end
  local all = table.concat(raw, "\n")
  check("ton métier : le vert du meilleur prix, plus l'autre vert", all:find("|cff40ff40Couture", 1, true) ~= nil and not all:find("59ff73", 1, true), all)
  T = T + 10
end
ns:SetConfort("useProfFull", true); RunTimers()
local full = tip(2592)
check("une ligne par métier : Couture sur sa ligne, avec son icône et ses recettes", full:find("|T.-|t Couture > %d+ recettes?") ~= nil and not full:find("Sert en", 1, true), full)
check("une ligne par métier : autant de lignes que de métiers (4 au plus)", select(2, full:gsub("recettes?", "")) == math.min(#l, 4), full)
ns:SetConfort("useProfFull", false); RunTimers()
check("éteint : de nouveau une seule ligne", tip(2592):find("Sert en > Couture", 1, true) ~= nil)
check("un objet sans usage connu : aucune ligne", tip(999999) == "", (tip(999999)))
-- Un autre personnage a le métier
ns:MyChars()["Thalya Hurlesang"] = { class = "PRIEST", level = 60, spec = "Sacré", profs = { { n = "Alchimie", r = 300, m = 300 } } }
l = ns.ItemProfessions(765) -- feuillargent
check("alchimie : ton autre personnage", l[1].line == 171 and not l[1].you and l[1].who[1] and l[1].who[1]:find("Thalya", 1, true), l[1].who[1])
check("son nom est dit", tip(765):find("Alchimie (Thalya", 1, true), tip(765))

-- Quêtes : 1203 demande l'objet 3853 (« Jarl a besoin d'une lame »), 3375 se refait
local function state(id) local q = ns.ItemQuests(id); T = T + 10; return q[1] and q[1].state, q[1] and q[1].id, #q end
local lib = ns._QuestLib
local one, other
for id, raw in pairs(ns.ITEM_QUESTS) do
  local q = raw:match("^(%d+)$")
  local info = q and lib.questInfo(tonumber(q))
  if info and not info.one and not info.all and info.side ~= "A" and not info.race and info.class == 0 and not info.excl and info.req > 10 and info.max == 0 and not info.to and (not one or id < one[1]) then one = { id, tonumber(q), info } end
  if info and info.side == "A" and (not other or id < other[1]) then other = { id, tonumber(q) } end
end
UnitFactionGroup = function() return "Horde", "Horde" end
check("une quête de test existe", one and other, one and one[1])
T = T + 10
check("à ton niveau : à prendre", state(one[1]) == "open", state(one[1]))
level = 5
check("trop bas : plus tard", state(one[1]) == "later", state(one[1]))
level = 60
check("autre camp : rien", state(other[1]) == nil, state(other[1]))
LOG = { one[2] }
check("dans le journal : pour ta quête", state(one[1]) == "on")
check("sa ligne", tip(one[1]):find("Pour ta quête > Quête " .. one[2], 1, true), tip(one[1]))
-- Plusieurs quêtes pour un objet : « +1 » d'ordinaire, une par ligne avec Maj
do
  local two
  for id, raw in pairs(ns.ITEM_QUESTS) do
    local q = raw:match("^(%d+)$")
    local info = q and tonumber(q) ~= one[2] and lib.questInfo(tonumber(q))
    if info and not info.one and not info.all and info.side ~= "A" and not info.race and info.class == 0 and not info.excl and info.req > 10 and info.req < 60 and info.max == 0 and not info.to and (not two or id < two[1]) then two = { id, tonumber(q) } end
  end
  local old, oldShift = ns.ITEM_QUESTS[one[1]], IsShiftKeyDown
  ns.ITEM_QUESTS[one[1]] = one[2] .. "," .. two[2]
  T = T + 10
  local s = tip(one[1])
  check("deux quêtes : la première et « +1 »", s:find("Quête " .. one[2], 1, true) ~= nil and s:find("+1", 1, true) ~= nil and s:find("° " .. two[2], 1, true) == nil, s)
  IsShiftKeyDown = function() return true end
  s = tip(one[1])
  check("avec Maj : une quête par ligne, sans « +1 »", s:find("Quête " .. one[2], 1, true) ~= nil and s:find("° " .. two[2], 1, true) ~= nil and s:find("+1", 1, true) == nil and s:find("à prendre", 1, true) ~= nil, s)
  IsShiftKeyDown = oldShift
  local inSheet = 0
  for _, l in ipairs(ns.ItemSheetLines(one[1])) do if l[1]:find("° " .. two[2], 1, true) or (l[2] or ""):find("Quête " .. one[2], 1, true) then inSheet = inSheet + 1 end end
  check("dans la fiche : toutes, sans touche", inSheet == 2, inSheet)
  ns.ITEM_QUESTS[one[1]] = old
  T = T + 10
end
-- Niveau de la quête devant son nom, à la couleur de sa difficulté
do
  local realInfo = lib.questInfo
  lib.questInfo = function(q) if q == 990001 then return { lvl = 30 } elseif q == 990002 then return { lvl = -1 } end return realInfo(q) end
  local keep = level
  level = 30; check("quête de ton niveau : jaune", ns.QuestLevelTag(990001) == "|cffffff00[30]|r ", ns.QuestLevelTag(990001))
  level = 24; check("six niveaux au-dessus : rouge", ns.QuestLevelTag(990001):find("ff3333", 1, true) ~= nil)
  level = 27; check("trois au-dessus : orange", ns.QuestLevelTag(990001):find("ff8040", 1, true) ~= nil)
  level = 35; check("un peu en dessous : verte", ns.QuestLevelTag(990001):find("40c040", 1, true) ~= nil)
  level = 60; check("bien en dessous : grise", ns.QuestLevelTag(990001):find("808080", 1, true) ~= nil)
  check("quête qui suit ton niveau, ou inconnue : rien", ns.QuestLevelTag(990002) == "" and ns.QuestLevelTag(990003) == "")
  level = keep
  lib.questInfo = realInfo
end
-- Recette à lire : tes personnages qui peuvent l'apprendre, et ceux à qui il manque de la compétence
do
  local oldI, oldCode, oldKnown, oldAlts, oldLine, oldGuild = C_Item.GetItemInfoInstant, ns.RecipeByCode, ns.RecipeKnown, ns.RecipeAlts, ns.RecipeLineOf, IsInGuild
  local book
  for _, rows in pairs(ns.RECIPES) do for _, raw in ipairs(rows) do local sp, b = raw:match("^(%d+)|%d*|%d*|(%d+)|"); if b then book = { tonumber(b), tonumber(sp) } break end end if book then break end end
  C_Item.GetItemInfoInstant = function(id) if id == book[1] then return id, "", "", "", 1, 9, 0 end return oldI(id) end
  ns.RecipeByCode = function(_, code) if code == "s" .. book[2] then return { line = 171, skill = 250, spell = book[2] } end return oldCode(ns, code) end
  ns.RecipeKnown = function() return false end
  ns.RecipeAlts = function() return {} end
  IsInGuild = function() return false end
  ns:MyChars()["Thalya Hurlesang"] = { class = "PRIEST", level = 60, profs = { { n = "Alchimie", r = 300, m = 300 } } }
  ns:MyChars()["Borak Hurlesang"] = { class = "WARRIOR", level = 40, profs = { { n = "Alchimie", r = 210, m = 225 } } }
  ns:SetConfort("recipeTip", true); RunTimers()
  local s = tip(book[1])
  check("recette : celui qui peut l'apprendre", s:find("Peut l'apprendre > Thalya", 1, true) ~= nil, s)
  check("recette : celui à qui il manque de la compétence, avec les chiffres", s:find("Compétence trop basse > " .. ns.ShortName("Borak Hurlesang") .. " 210 / 250", 1, true) ~= nil, s)
  ns.RecipeAlts = function() return { ns.ShortName("Thalya Hurlesang") } end
  s = tip(book[1])
  check("recette déjà connue de lui : il n'est plus dans « peut l'apprendre »", s:find("Recette connue par > Thalya", 1, true) ~= nil and s:find("Peut l'apprendre", 1, true) == nil, s)
  ns:MyChars()["Borak Hurlesang"] = nil
  C_Item.GetItemInfoInstant, ns.RecipeByCode, ns.RecipeKnown, ns.RecipeAlts, ns.RecipeLineOf, IsInGuild = oldI, oldCode, oldKnown, oldAlts, oldLine, oldGuild
end
LOG, DONE = {}, { one[2] }
check("déjà rendue : plus de ligne", state(one[1]) == nil)
check("déjà rendue, mais à refaire : reste", (function() for _, q in ipairs(ns.ItemQuests(3857)) do if q.id == 3375 then return q.rep end end return lib.questInfo(3375) == nil or lib.questInfo(3375).side == "A" end)())
check("objet de quête : sa ligne vient d'ailleurs", (function() ns.ITEM_QUESTS[182] = tostring(one[2]); DONE = {}; T = T + 10; local s = tip(182); ns.ITEM_QUESTS[182] = nil; return not s:find("à prendre", 1, true) end)())

-- Autres personnages
ns.MemberUpgrade = function(_, rec, id) if id == 12640 and rec.class == "PRIEST" then return 5.2, 10 end end
check("améliore un autre personnage", tip(12640):find("Améliore aussi > Thalya[^\n]*%+5%.2"), tip(12640))
check("objet lié : rien pour les autres", not tip(12640, true):find("Améliore aussi", 1, true))
-- (encore trop bas pour le porter : le niveau où il pourra, et sa fiche n'est pas changée ; ceux qui peuvent déjà passent devant)
do
  local real, realDB = ns.MemberUpgrade, ns.DBItem
  local levels = {}
  for name, rec in pairs(ns:MyChars()) do levels[name] = rec.level end
  ns.DBItem = function(id) if id == 12640 then return { req = 58, loc = "INVTYPE_HEAD" } end return realDB(id) end
  ns.MemberUpgrade = function(_, rec, id)
    if id ~= 12640 then return nil end
    if rec.class == "PRIEST" then return (rec.level or 0) >= 58 and 7.5 or nil, 10 end
    if rec.class == "SHAMAN" then return 3.1, 5 end
  end
  local priest
  for name, rec in pairs(ns:MyChars()) do if rec.class == "PRIEST" then priest = rec; rec.level = 40 end end
  local alts = ns.ItemAlts(12640)
  local low
  for _, x in ipairs(alts) do if x.class == "PRIEST" then low = x end end
  check("trop bas : compté au niveau demandé", low and low.from == 58 and low.gain == 7.5, low and low.from)
  check("… sa fiche garde son niveau", priest and priest.level == 40)
  check("… ceux qui peuvent déjà le porter passent devant", #alts < 2 or alts[1].from == nil or alts[#alts].from ~= nil and alts[1].class == "PRIEST" and #alts == 1, #alts)
  T = T + 10
  check("… l'infobulle dit le niveau", tip(12640):find("%(au niveau 58%)") ~= nil, tip(12640))
  if priest then priest.level = 60 end
  check("au bon niveau : plus de mention", (function() T = T + 10; return not tip(12640):find("au niveau", 1, true) end)())
  for name, rec in pairs(ns:MyChars()) do rec.level = levels[name] end
  ns.MemberUpgrade, ns.DBItem = real, realDB
end

-- Caisse et commission dans les sacs
check("sans caisse : rien", not tip(765):find("Remplit", 1, true))
OWN[248682] = 1
check("ta caisse l'attend", tip(765):find("Remplit ta caisse > 20 × Plantes d'apprenti", 1, true), tip(765))
OWN[264068] = 1
check("ta commission l'attend", tip(7922):find("Pour ta commission d'artisan > 1 · +225", 1, true), tip(7922))
ns:SetConfort("useProf", false); ns:SetConfort("useQuest", false); ns:SetConfort("crateTip", false)
check("réglages coupés : plus rien", tip(765) == "", (tip(765)))

-- Ce qui fait encore monter ton métier (24/12/2026) : étoffe de laine, Couture à 200 puis à 60
do
  ns:SetConfort("useProf", true); ns:SetConfort("useSkill", true); RunTimers()
  local oldKnown = ns.RecipeKnown
  ns.RecipeKnown = function() return false end
  local s = ns.ItemSkillUse(2592, 197, 60)
  check("laine, couture à 60 : rien de connu, des recettes à apprendre", s and s.up == 0 and s.learn >= 1, s and s.learn)
  check("phrase : « N recettes à apprendre »", tostring(ns._SkillText(s)):find("apprendre", 1, true) ~= nil, ns._SkillText(s))
  local s0 = ns.ItemSkillUse(2592, 197, 1)
  check("couture à 1 : dit à partir de quelle compétence", s0 and s0.later and s0.later > 1 and tostring(ns._SkillText(s0)):find("dès " .. s0.later, 1, true) ~= nil, s0 and s0.later)
  -- Une recette connue : orange à 60, grise à 300
  ns.RecipeKnown = function() return true end
  local k = ns.ItemSkillUse(2592, 197, 60)
  check("recettes connues à 60 : elles donnent des points, la meilleure couleur d'abord", k and k.up >= 1 and k.best ~= nil and k.learn == 0, k and k.up)
  check("phrase : « N donnent des points »", tostring(ns._SkillText(k)):find("donne", 1, true) ~= nil, ns._SkillText(k))
  local g = ns.ItemSkillUse(2592, 197, 300)
  check("à 300 : connues, plus de point", g and g.up == 0 and g.grey >= 1 and tostring(ns._SkillText(g)):find("plus de point", 1, true) ~= nil, g and g.up)
  local t2 = tip(2592)
  check("infobulle : la phrase suit ton métier", t2:find("Couture (", 1, true) ~= nil, t2)
  ns:SetConfort("useProfFull", true); RunTimers()
  check("une ligne par métier : la phrase à droite pour ton métier", tip(2592):find("|t Couture > .-point") ~= nil or tip(2592):find("|t Couture > .-donne") ~= nil, tip(2592))
  ns:SetConfort("useProfFull", false); ns:SetConfort("useSkill", false); RunTimers()
  check("option éteinte : plus de phrase", tip(2592):find("Couture (", 1, true) == nil, tip(2592))
  ns.RecipeKnown = oldKnown
  check("métier que tu n'as pas : rien", ns.ItemSkillUse(2592, 164) == nil)
end

-- « Aucun usage trouvé pour toi » : seulement quand on peut l'affirmer
do
  local old = C_Item.GetItemInfoInstant
  local CLASS = { [4865] = 15, [2592] = 7, [777001] = 15, [4866] = 2 }
  C_Item.GetItemInfoInstant = function(id) return id, "", "", "", 1, CLASS[id] or 15, 0 end
  C_Item.GetItemSpell = function(id) return id == 4867 and "Ouvrir" or nil end
  local ok, why = ns.ItemNoUse(4865)
  check("objet divers sans quête ni métier : aucun usage", ok == true, why)
  check("matériau d'un métier : pas de verdict", ns.ItemNoUse(2592) == false and (select(2, ns.ItemNoUse(2592)) == "usage" or select(2, ns.ItemNoUse(2592)) == "quête"), select(2, ns.ItemNoUse(2592)))
  check("équipement : pas de verdict", select(2, ns.ItemNoUse(4866)) == "classe")
  check("objet qui s'utilise : pas de verdict", select(2, ns.ItemNoUse(4867)) == "s'utilise")
  check("objet propre à Forever : pas de verdict", select(2, ns.ItemNoUse(777001)) == "inconnu")
  check("objet demandé par une quête : pas de verdict", select(2, ns.ItemNoUse(3853)) == "quête", select(2, ns.ItemNoUse(3853)))
  check("option éteinte : rien dans l'infobulle", tip(4865):find("Aucun usage", 1, true) == nil)
  ns:SetConfort("useNone", true); RunTimers()
  check("option allumée : la ligne est écrite", tip(4865):find("Aucun usage trouvé pour toi", 1, true) ~= nil, tip(4865))
  check("jamais sous un matériau utile", tip(2592):find("Aucun usage", 1, true) == nil)
  ns:SetConfort("useNone", false)
  C_Item.GetItemInfoInstant = old
end
-- Outils de métier, campement, repas, états de quête (24/12/2026)
do
  local tp = ns.ToolProfessions(5956) -- marteau de forgeron
  check("marteau de forgeron : outil de la Forge, avec le nombre de recettes", tp[1] and tp[1].n > 50 and ns.RecipeLineLabel(tp[1].line) == "Forge", tp[1] and tp[1].n)
  check("option éteinte : pas de ligne", tip(5956):find("Outil de", 1, true) == nil)
  ns:SetConfort("useTool", true); RunTimers()
  check("ligne « Outil de > Forge (N) »", tip(5956):find("Outil de > Forge %(%d+%)") ~= nil, tip(5956))
  local c = ns.CampItem(279956)
  check("objet de campement : son métier et son effet", c and c.line == 171 and tip(279956):find("Campement > Alchimie", 1, true) ~= nil and tip(279956):find("mana", 1, true) ~= nil, tip(279956))
  check("un outil n'est jamais « sans usage »", (function() for _, r in ipairs(ns.ItemReasons(5956)) do if r[1]:find("Outil", 1, true) then return false end end return true end)())
  ns.MyProfessions = function() return { { name = "Forge", rank = 200, max = 225, skillLine = 164 } } end
  check("ton métier : l'outil est une raison forte de le garder", (ns.ItemStrongReason(5956) or ""):find("Outil de ton métier", 1, true) ~= nil, ns.ItemStrongReason(5956))
  ns.MyProfessions = function() return { { name = "Couture", rank = 200, max = 225, skillLine = 197 } } end
  ns:SetConfort("useTool", false)
  -- Repas
  local oldFood = ns.FoodOf
  local FOOD = { [4599] = { hp = 1200, mp = 0 }, [1645] = { hp = 0, mp = 900 } }
  ns.FoodOf = function(id) return FOOD[id] or false end
  UnitHealthMax = function() return 4000 end; UnitPowerMax = function() return 3000 end
  local POWER = 0
  UnitPowerType = function() return POWER end
  ns:SetConfort("useFood", true); RunTimers()
  check("repas : la part de ta vie", tip(4599):find("Te rend > 30 %% de ta vie") ~= nil, tip(4599))
  check("boisson : la part de ton mana", tip(1645):find("Te rend > 30 %% de ton mana") ~= nil, tip(1645))
  POWER = 1; UnitPowerMax = function() return 0 end
  check("sans mana : la boisson le dit", tip(1645):find("dont tu ne te sers pas", 1, true) ~= nil, tip(1645))
  -- Potions, bandages, parchemins, élixirs (ConsoData.lua, tables du jeu ; valeurs vérifiées sur les infobulles du jeu)
  POWER = 0; UnitPowerMax = function() return 3000 end
  local k, a1, b1 = ns.ItemConso(118)
  check("données : potion de soins mineure 100 de vie, bandage en lin 84 en 6 s", k == "P" and a1 == 100 and b1 == 0 and select(2, ns.ItemConso(1251)) == 84 and select(3, ns.ItemConso(1251)) == 6)
  check("objet qui n'est pas un consommable : rien", ns.ItemConso(2592) == nil)
  check("potion de soins : la part de ta vie", tip(13446):find("Te rend > 44 %% de ta vie") ~= nil, tip(13446))
  check("potion de mana : la part de ton mana", tip(2455):find("Te rend > 5 %% de ton mana") ~= nil, tip(2455))
  check("bandage : la part de ta vie et en combien de temps", tip(14530):find("Te rend > 63 %% de ta vie en 8 s") ~= nil, tip(14530))
  UnitStat = function(_, i) return 100, i == 2 and 250 or 100 end
  UnitArmor = function() return 1000, 3000 end
  check("élixir : ce qu'il ajoute, en part de ta caractéristique, et sa durée", tip(13452):find("T'apporte > +25 Agilité (10 %) · 1 h", 1, true) ~= nil, tip(13452))
  check("parchemin d'armure", tip(13445):find("+450 armure (15 %) · 1 h", 1, true) ~= nil, tip(13445))
  check("flacon : vie en plus, deux heures", tip(13510):find("+1200 vie (30 %) · 2 h", 1, true) ~= nil, tip(13510))
  check("parchemin trop faible : moins de 1 %", (function() UnitStat = function() return 100, 2000 end; return tip(3012):find("+5 Agilité (< 1 %) · 30 min", 1, true) ~= nil end)(), tip(3012))
  ns:SetConfort("useFood", false)
  check("option éteinte : rien", tip(4599) == "", tip(4599))
  ns.FoodOf = oldFood
  -- Sorts d'un autre personnage
  ns:MyChars()["Zorg Hurlesang"] = { class = "SHAMAN", level = 40 }
  local alt = false
  for _, r in ipairs(ns.ItemReasons(17030)) do if r[1]:find("Zorg", 1, true) then alt = true end end
  check("ankh : sert aux sorts de ton chaman", alt)
end
-- Coffrets, montures, compagnons, objets qui lancent une quête (ObjetsSpeciauxData.lua, tables du jeu)
do
  local c, n = ns.ItemSpecial(5758)
  check("coffret en mithril : crochetage 225", c == "L" and n == 225, tostring(c) .. tostring(n))
  check("bride de cheval : une monture ; panier à chat : un compagnon ; sac suintant : s'ouvre", ns.ItemSpecial(5656) == "M" and ns.ItemSpecial(8485) == "C" and ns.ItemSpecial(20768) == "O")
  check("étoffe de laine : rien de particulier", ns.ItemSpecial(2592) == nil)
  check("option éteinte : pas de ligne", tip(5758):find("Coffret", 1, true) == nil)
  ns:SetConfort("useSpecial", true); RunTimers()
  local RANK
  ns.LockpickSkill = function() return RANK, 300 end
  check("pas voleur : « un voleur, Crochetage 225 »", tip(5758):find("Coffret verrouillé > un voleur, Crochetage 225", 1, true) ~= nil, tip(5758))
  RANK = 150; check("voleur trop bas : ce qu'il faut et ce que tu as", tip(5758):find("Crochetage 225 (tu as 150)", 1, true) ~= nil, tip(5758))
  RANK = 240; check("voleur assez haut : tu peux l'ouvrir", tip(5758):find("tu peux l'ouvrir", 1, true) ~= nil, tip(5758))
  local KNOWN = false
  IsPlayerSpell = function(sp) return KNOWN and sp == 458 end
  check("monture pas encore apprise", tip(5656):find("Monture > pas encore appris", 1, true) ~= nil, tip(5656))
  check("raison forte de la garder", (ns.ItemStrongReason(5656) or ""):find("monture", 1, true) ~= nil, ns.ItemStrongReason(5656))
  KNOWN = true
  check("monture déjà apprise : dit, et plus une raison de la garder", tip(5656):find("Monture > déjà appris", 1, true) ~= nil and ns.ItemStrongReason(5656) == nil, tip(5656))
  check("ce qui s'ouvre n'est jamais « sans usage » et reste à garder", (ns.ItemStrongReason(20768) or ""):find("ouvre", 1, true) ~= nil and ns.ItemNoUse(20768) == false)
  ns:SetConfort("useSpecial", false)
end
-- Le signe d'usage sur les cases du sac (24/12/2026)
do
  local old = C_Item.GetItemInfoInstant
  local CLASS = { [4866] = 2 }
  C_Item.GetItemInfoInstant = function(id) return id, "", "", "", 1, CLASS[id] or 15, 0 end
  T = T + 100
  local k, l = ns.ItemPurpose(2592)
  check("étoffe de laine, tu es couturier : ton métier", k == "prof" and l == 197, tostring(k) .. " " .. tostring(l))
  check("coffret : à ouvrir", ns.ItemPurpose(5758) == "open")
  check("objet sans aucun usage : « none »", ns.ItemPurpose(4865) == "none", ns.ItemPurpose(4865))
  check("arme : pas de signe", ns.ItemPurpose(4866) == nil)
  check("objet de Forever inconnu : pas de signe", ns.ItemPurpose(777001) == nil)
  -- (dessiné sur la case)
  local cf = MockFrame.new("ContainerFrame1"); cf._id = 0; cf.size = 2; cf._shown = true
  for j = 1, 2 do local b2 = MockFrame.new("ContainerFrame1Item" .. j); b2._id = j end
  local oldInfo = C_Container.GetContainerItemInfo
  C_Container.GetContainerItemInfo = function(_, s2) return { itemID = s2 == 1 and 2592 or 4866, stackCount = 1, hyperlink = "|Hitem:" .. (s2 == 1 and 2592 or 4866) .. "|h[x]|h" } end
  ns:UpdateBagArrows()
  local marks = ns._BagPurposeMarks
  check("option éteinte : aucun signe", not (marks[ContainerFrame1Item1] and marks[ContainerFrame1Item1]._shown))
  ns:SetConfort("bagPurpose", true); RunTimers(); ns:UpdateBagArrows()
  check("option allumée : le signe du métier sur l'étoffe, rien sur l'arme", marks[ContainerFrame1Item1] and marks[ContainerFrame1Item1]._shown and marks[ContainerFrame1Item1].kind == "prof"
    and not (marks[ContainerFrame1Item2] and marks[ContainerFrame1Item2]._shown))
  ns:SetConfort("bagPurpose", false); RunTimers(); ns:UpdateBagArrows()
  check("éteinte de nouveau : le signe s'en va", not marks[ContainerFrame1Item1]._shown)
  C_Container.GetContainerItemInfo = oldInfo
  C_Item.GetItemInfoInstant = old
end
-- Ce qui s'assemble et les monnaies de marchands (ObjetsSpeciauxData.lua, tables du jeu)
do
  local oldInst = C_Item.GetItemInfoInstant
  C_Item.GetItemInfoInstant = function(id) return id, "", "", "", 1, (id == 3859 or id == 3466 or id == 7068 or id == 3486 or id == 10998) and 7 or 15, 0 end
  ns._CombineReset()
  local set = ns.ItemCombine(19227)
  C_Item.GetItemInfoInstant = oldInst
  check("as de Fauves : une des huit pièces de la suite", set and set.result == 19228 and #set.parts == 8 and ns.ItemCombine(19236) == set)
  check("barre d'acier d'une lame à reforger : pas une pièce ; la lame brisée oui", ns.ItemCombine(3859) == nil and ns.ItemCombine(9719) ~= nil)
  check("étoffe de laine : ni pièce ni monnaie ; pièce de monnaie des anciens : monnaie", ns.ItemCombine(2592) == nil and not ns.ItemIsCurrency(2592) and ns.ItemIsCurrency(21100))
  local HAVE = { [19227] = 1, [19230] = 1, [19231] = 1, [19232] = 1, [19233] = 1, [19234] = 1 }
  local oldCount, oldInfo = C_Item.GetItemCount, C_Item.GetItemInfo
  C_Item.GetItemCount = function(id) return HAVE[id] or 0 end
  local NAMES = { [19228] = "Suite de Fauves", [19235] = "Sept de Fauves", [19236] = "Huit de Fauves", [11082] = "Essence astrale supérieure" }
  C_Item.GetItemInfo = function(x) local id = tonumber(x) or tonumber(tostring(x):match("item:(%d+)")); if NAMES[id] then return NAMES[id] end return oldInfo(x) end
  check("option éteinte : rien", tip(19227):find("assemble", 1, true) == nil)
  ns:SetConfort("useSpecial", true); RunTimers()
  check("six cartes sur huit : le résultat, le compte et ce qui manque", tip(19227):find("S'assemble > Suite de Fauves · 6 sur 8 · manque : Sept de Fauves, Huit de Fauves", 1, true) ~= nil, tip(19227))
  HAVE[19235], HAVE[19236] = 1, 1
  check("les huit : tu as tout", tip(19227):find("tu as tout", 1, true) ~= nil, tip(19227))
  HAVE[10998] = 1
  check("essence inférieure : combien il en faut, combien tu en as", tip(10998):find("il en faut 3, tu en as 1", 1, true) ~= nil, tip(10998))
  check("monnaie de marchand : dite", tip(21100):find("Paiement > un marchand peut en demander", 1, true) ~= nil, tip(21100))
  check("une carte : à garder, jamais « sans usage » ; une monnaie non plus", (ns.ItemStrongReason(19227) or ""):find("assembler", 1, true) ~= nil and ns.ItemNoUse(19227) == false and ns.ItemNoUse(21100) == false)
  check("essence : pas retenue pour autant (une simple conversion)", ns.ItemStrongReason(10998) == nil or not ns.ItemStrongReason(10998):find("assembler", 1, true))
  ns:SetConfort("useSpecial", false)
  C_Item.GetItemCount, C_Item.GetItemInfo = oldCount, oldInfo
end

-- Infobulle, suite (24/12/2026) : autres personnages du même camp seulement, nom des recettes avec Maj, trois lignes
-- au plus, repas et potions dépassés, « bien nourri », usage inconnu
do
  for _, k in ipairs({ "useQuest", "useProf", "useAlt", "crateTip", "useProfFull", "useSkill", "useFood", "useNone", "useCap", "useTool", "useSpecial", "useClass" }) do ns:SetConfort(k, false) end
  ns:SetConfort("useProf", true); RunTimers()
  -- Camp
  ns:Inventories()["Thalya Hurlesang"] = { bags = {}, bank = {}, faction = "Alliance" }
  local l = ns.ItemProfessions(765)
  check("autre personnage du camp opposé : il ne peut pas recevoir l'objet, son métier n'est pas compté", l[1] and #l[1].who == 0 and ns._SameSide("Thalya Hurlesang") == false, l[1] and l[1].who[1])
  ns:Inventories()["Thalya Hurlesang"].faction = "Horde"
  check("même camp : compté", ns.ItemProfessions(765)[1].who[1] ~= nil)
  ns:Inventories()["Thalya Hurlesang"] = nil
  check("camp inconnu : compté", ns.ItemProfessions(765)[1].who[1] ~= nil and ns._SameSide("Inconnu") == true)
  -- Nom des recettes avec Maj
  local SHIFT = false
  local oldShift, oldKnown = IsShiftKeyDown, ns.RecipeKnown
  IsShiftKeyDown = function() return SHIFT end
  ns.RecipeKnown = function() return false end
  local rs = ns.ItemRecipes(2592, 197, 60)
  check("recettes de couture qui prennent de la laine : nommées, avec leur état", #rs >= 1 and ns.isStr(rs[1].name) and (rs[1].state == "learn" or rs[1].state == "later"), #rs)
  local okOrder = true
  for i = 2, #rs do if rs[i - 1].state == "later" and rs[i].state == "learn" then okOrder = false end end
  check("celles à apprendre maintenant avant celles pour plus tard", okOrder)
  check("métier que tu n'as pas : aucune recette", #ns.ItemRecipes(2592, 164) == 0)
  local plain = tip(2592)
  SHIFT = true
  local with = tip(2592)
  check("sans Maj : pas de nom de recette ; avec Maj : les recettes de ton métier, cinq au plus", not plain:find(rs[1].name, 1, true) and with:find(rs[1].name, 1, true) ~= nil
    and select(2, with:gsub("\n   ", "")) <= 6, with)
  check("au-delà de cinq : « et N autres recettes »", #rs <= 5 or with:find("autres recettes", 1, true) ~= nil, with)
  SHIFT = false
  -- Trois lignes au plus
  ns:SetConfort("useProfFull", true); RunTimers()
  -- (un objet dont se servent au moins quatre métiers : barre de cuivre, étoffe de lin, fiole, cuir léger…)
  local CAPPED = 2592
  for _, c in ipairs({ 2840, 2589, 3371, 2318, 2592 }) do if #ns.ItemProfessions(c) >= 4 then CAPPED = c; break end end
  local all = tip(CAPPED)
  local n = select(2, all:gsub("\n", "")) + 1
  ns:SetConfort("useCap", true); RunTimers()
  local cut = tip(CAPPED)
  check("« trois lignes au plus » : trois lignes d'usage, puis « Maj : N de plus »", n > 3 and select(2, cut:gsub("\n", "")) + 1 == 4 and cut:find("Maj : " .. (n - 3) .. " de plus", 1, true) ~= nil, cut)
  SHIFT = true
  check("Maj enfoncée : tout est montré, sans la ligne « Maj »", tip(CAPPED):find("Maj : ", 1, true) == nil and select(2, tip(CAPPED):gsub("\n", "")) + 1 >= n)
  SHIFT = false
  ns:SetConfort("useCap", false); ns:SetConfort("useProfFull", false); ns:SetConfort("useProf", false); RunTimers()
  check("trois lignes ou moins : rien n'est ajouté", tip(2592):find("Maj : ", 1, true) == nil)
  IsShiftKeyDown, ns.RecipeKnown = oldShift, oldKnown
  -- Repas « bien nourri » (ConsoData.lua, tables du jeu ; vérifié sur les infobulles : steak de coyote 3 Agilité 15 min)
  local kind, st, min = ns.ItemConso(2684)
  check("données : steak de coyote, bien nourri, 3 Agilité, 15 minutes", kind == "W" and st[1][1] == "a" and st[1][2] == 3 and min == 15, kind)
  check("données : soupe de sombrenageoire, 22 aux dégâts des sorts", select(2, ns.ItemConso(13931))[1][1] == "d" and select(2, ns.ItemConso(13931))[1][2] == 22)
  local oldFood = ns.FoodOf
  local FOOD = { [2684] = { hp = 295, mp = 0 }, [4599] = { hp = 1200, mp = 0 }, [117] = { hp = 61, mp = 0 }, [1645] = { hp = 0, mp = 900 } }
  ns.FoodOf = function(id) return FOOD[id] or false end
  UnitHealthMax = function() return 4000 end; UnitPowerMax = function() return 3000 end
  local POWER = 0
  UnitPowerType = function() return POWER end
  UnitStat = function() return 100, 150 end
  ns:SetConfort("useFood", true); RunTimers()
  local wf = tip(2684)
  check("infobulle : ce que le repas rend, puis « Bien nourri » avec la part de ta caractéristique et la durée", wf:find("Te rend > 7 %% de ta vie") ~= nil and wf:find("Bien nourri > +3 Agilité (2 %) · 15 min", 1, true) ~= nil, wf)
  check("soupe : « +22 aux dégâts des sorts », sans part", tip(13931):find("Bien nourri > +22 aux dégâts des sorts · 15 min", 1, true) ~= nil, tip(13931))
  -- Dépassés
  check("repas qui rend moins du quart de ta vie : dépassé", ns.ItemOutgrown(117) == true and tip(117):find("dépassé pour toi", 1, true) ~= nil, tip(117))
  check("repas qui en rend 30 % : non", ns.ItemOutgrown(4599) == false and tip(4599):find("dépassé", 1, true) == nil)
  check("repas « bien nourri », même faible : jamais dépassé", ns.ItemOutgrown(2684) == false and wf:find("dépassé", 1, true) == nil)
  check("potion qui rend moins du dixième de ta vie : dépassée ; une forte, non", ns.ItemOutgrown(118) == true and ns.ItemOutgrown(13446) == false)
  check("bandage, parchemin : jamais", ns.ItemOutgrown(1251) == false and ns.ItemOutgrown(3012) == false)
  POWER = 1; UnitPowerMax = function() return 0 end
  check("boisson quand tu n'as pas de mana : dépassée", ns.ItemOutgrown(1645) == true)
  POWER = 0; UnitPowerMax = function() return 3000 end
  check("boisson qui rend 30 % de ton mana : non", ns.ItemOutgrown(1645) == false)
  check("objet qui n'est ni un repas ni une potion : non", ns.ItemOutgrown(2592) == false)
  ns:SetConfort("useFood", false); ns.FoodOf = oldFood
  -- Usage inconnu
  local old = C_Item.GetItemInfoInstant
  C_Item.GetItemInfoInstant = function(id) return id, "", "", "", 1, 15, 0 end
  ns:SetConfort("useNone", true); RunTimers()
  check("objet propre à Forever sans usage connu : « Usage inconnu : mieux vaut le garder »", tip(777001):find("Usage inconnu : mieux vaut le garder", 1, true) ~= nil and tip(777001):find("Aucun usage", 1, true) == nil, tip(777001))
  check("objet de Classic sans usage : toujours « Aucun usage trouvé pour toi »", tip(4865):find("Aucun usage trouvé pour toi", 1, true) ~= nil)
  check("objet propre à Forever qui a un usage (campement) : pas de ligne « inconnu »", select(2, ns.ItemNoUse(279956)) == "usage" and tip(279956):find("Usage inconnu", 1, true) == nil, select(2, ns.ItemNoUse(279956)))
  ns:SetConfort("useNone", false); RunTimers()
  C_Item.GetItemInfoInstant = old
end
print(fails == 0 and "TOUT EST BON" or (fails .. " échec(s)"))
os.exit(fails == 0 and 0 or 1)
