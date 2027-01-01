local ADDON, ns = ...

-- Nom d'une faction : le jeu (deux API selon le client), puis les noms des recettes (« What's Training? »)
function ns.FactionName(id)
  if not id or id == 0 then return nil end
  if C_Reputation and C_Reputation.GetFactionDataByID then
    local ok, d = pcall(C_Reputation.GetFactionDataByID, id)
    if ok and type(d) == "table" and ns.isStr(d.name) then return d.name end
  end
  if GetFactionInfoByID then
    local ok, n = pcall(GetFactionInfoByID, id)
    if ok and ns.isStr(n) then return n end
  end
  return ns.RECIPE_FACTIONS and ns.RECIPE_FACTIONS[id] or nil
end

-- Base d'objets intégrée (ItemsData.lua) : lecture, droit de porter, sources, meilleur objet en jeu par emplacement.

local tonumber, pairs, ipairs, pcall, floor = tonumber, pairs, ipairs, pcall, math.floor
local LOCS = {
  "INVTYPE_HEAD", "INVTYPE_NECK", "INVTYPE_SHOULDER", "INVTYPE_CLOAK", "INVTYPE_CHEST", "INVTYPE_WRIST",
  "INVTYPE_HAND", "INVTYPE_WAIST", "INVTYPE_LEGS", "INVTYPE_FEET", "INVTYPE_FINGER", "INVTYPE_TRINKET",
  "INVTYPE_WEAPON", "INVTYPE_WEAPONMAINHAND", "INVTYPE_WEAPONOFFHAND", "INVTYPE_2HWEAPON", "INVTYPE_SHIELD",
  "INVTYPE_HOLDABLE", "INVTYPE_RANGED", "INVTYPE_RANGEDRIGHT", "INVTYPE_THROWN", "INVTYPE_RELIC",
}
local QUALITY_COLOR = { [2] = "1eff00", [3] = "0070dd", [4] = "a335ee", [5] = "ff8000" }

local parsed = {}
-- Valeurs les plus courantes d'une fiche (armure, sans classe imposée, sans camp…), communes à toutes
local PLAIN = { __index = { cls = 4, sub = 0, req = 1, ilvl = 0, q = 2, mask = 0, fac = 0, dps = 0, speed = 0, set = 0, unique = false, src = "" } }
local ROW = "^" .. string.rep("([^|]*)|", 14) .. "([^|]*)" -- les 15 champs d'une ligne de la base, lus d'un coup

-- Fiche d'un objet de la base (nil s'il n'y est pas)
-- Pièces JcJ sans faction dans la base : déduite du grade dans le nom (« Warlord's… » Horde, « Field Marshal's… » Alliance).
-- « Sergeant's » existe des deux côtés : reste sans faction.
local PVP_TITLE_FAC = {
  ["Private"] = 1, ["Corporal"] = 1, ["Knight"] = 1, ["Knight-Lieutenant"] = 1, ["Knight-Captain"] = 1, ["Knight-Champion"] = 1,
  ["Lieutenant Commander"] = 1, ["Commander"] = 1, ["Marshal"] = 1, ["Field Marshal"] = 1, ["Sergeant Major"] = 1,
  ["Scout"] = 2, ["Grunt"] = 2, ["Senior Sergeant"] = 2, ["First Sergeant"] = 2, ["Stone Guard"] = 2, ["Blood Guard"] = 2,
  ["Legionnaire"] = 2, ["Centurion"] = 2, ["Champion"] = 2, ["Lieutenant General"] = 2, ["General"] = 2, ["Warlord"] = 2,
}
local function pvpFaction(id)
  local n = ns.ITEMS_NAME and ns.ITEMS_NAME[id]
  if type(n) ~= "string" then return 0 end
  if n:find("Insignia of the Alliance", 1, true) then return 1 end
  if n:find("Insignia of the Horde", 1, true) then return 2 end
  local t = n:gsub("^Premier ", ""):gsub("^Grand ", ""):gsub("^High ", ""):match("^([%a%- ]-)'s ")
  return t and PVP_TITLE_FAC[t] or 0
end
ns._PvPFaction = pvpFaction
-- Quêtes d'une zone ajoutée par Forever dont la base WoWSims donne un camp démenti en jeu : la Terrasse du
-- Façonneur (zone 16985, rangées dans l'instance 16667 par WoWSims depuis le 18/12/2026). « Mapping the Way Forward » (95925) y est marquée Alliance, mais sa récompense, le
-- Trident du tueur de bêtes, est portée par des chasseurs de la Horde ; les cinq quêtes de la zone y sont marquées
-- tantôt Alliance, tantôt Horde. Leurs récompenses valent pour les deux camps.
local NEUTRAL_QUEST_ZONES = { [16985] = true, [16667] = true }
-- Objets sans source simple : ce que dit l'infobulle à la place. Bâton légendaire de soins : fin d'une suite de quêtes
-- qui commence avec le rameau lâché par Nythus le Ligerêve (guide « Taldramir » et fiches d'objets de Wowhead Forever,
-- 20/12/2026 ; la dernière étape n'est pas encore connue).
ns.SOURCE_NOTE = {
  [266153] = "Suite de quêtes légendaire : commence avec le Rameau de l'Arbre-Monde tordu (Nythus le Ligerêve, Sommet d'Hyjal)",
}
-- Récompenses de quête que la base donne sans source : arc et bâton du chasseur (Gangrebois, quêtes 7635 et 7636)
local SRC_FIX = { [18713] = "q:361:7635", [18715] = "q:361:7636" }
-- Fiche à relire (ancienne pièce de rang qu'un vendeur vient de montrer)
function ns.DBForget(id) parsed[id] = nil end
function ns.DBItem(id)
  local d = parsed[id]
  if d ~= nil then return d or nil end
  local raw = ns.ITEMS_DB and ns.ITEMS_DB[id]
  if not raw then return nil end -- (pas noté : le chercher de nouveau coûte autant)
  local f1, f2, f3, f4, f5, f6, f7, f8, f9, f10, f11, f12, f13, f14, f15 = raw:match(ROW)
  local stats = {}
  -- Clés de stats : majuscules, chiffres permis après la première lettre (« MP5 », régénération de mana)
  for k, v in (f9 or ""):gmatch("(%u[%u%d]*)=([%d%.%-]+)") do stats[k] = tonumber(v) end
  local dps = tonumber(f10) or 0
  if dps > 0 then stats.DPS = dps end
  -- Effets chiffrés (ItemEffectsData.lua) : PROC, les dégâts par seconde de l'effet ; HASTE, la hâte moyenne
  local fx = ns.ITEM_EFFECTS and ns.ITEM_EFFECTS[id]
  if fx then for k, v in fx:gmatch("(%u+)=([%d%.]+)") do stats[k] = (stats[k] or 0) + tonumber(v) end end
  -- (seulement ce qui diffère de PLAIN : deux fois moins de mémoire pour les milliers de fiches gardées)
  -- (8 champs au plus pour la plupart : au neuvième, le jeu double la place de la fiche)
  local req, q = tonumber(f4), tonumber(f6)
  d = setmetatable({ id = id, loc = LOCS[tonumber(f1) or 0], ilvl = tonumber(f5), stats = stats, src = f15 }, PLAIN)
  if req and req ~= 1 then d.req = req end
  if q and q ~= 2 then d.q = q end
  local cls, sub, mask, fac, speed, set = tonumber(f2), tonumber(f3), tonumber(f7), tonumber(f8), tonumber(f11), tonumber(f12)
  if cls and cls ~= 4 then d.cls = cls end
  if sub and sub ~= 0 then d.sub = sub end
  if mask then d.mask = mask end
  if fac then d.fac = fac end
  if dps > 0 then d.dps = dps end
  if speed then d.speed = speed end
  if set then d.set = set end
  if f13 == "1" then d.unique = true end
  if f14 ~= "" then d.date = f14 end
  -- Objet vert à enchantement aléatoire marqué JcJ par la base WoWSims (« Champion's Armor of the Bear »,
  -- « Warlord's Axe ») : butin dans le monde, sans camp (LooksData.lua, tools/gen_looks.py)
  if d.src == "p" and ns.NOT_PVP and ns.NOT_PVP[id] then d.src = "" end
  -- Ancienne pièce de rang que rien ne dit en vente sur Forever : pas une récompense tant qu'aucun vendeur JcJ ouvert
  -- par un de tes personnages ne l'a montrée (elles restaient pour toujours sous « Prix pas encore relevé », devant
  -- les vraies pièces, 24/12/2026)
  if d.src == "p" and ns.PVP_LEGACY and ns.PVP_LEGACY[id] then
    local seen = ns.db and type(ns.db.pvpCosts) == "table" and ns.db.pvpCosts[id]
    if not seen then d.src = ""; d.pvpOld = true end
  end
  if d.src == "" and SRC_FIX[id] then d.src = SRC_FIX[id] end
  -- Une fiche ne garde qu'une source : si c'est la quête ou le marchand de l'autre camp, celle du tien (Camps.lua)
  local one, unsure
  if ns.CampSource then d.src, one, unsure = ns.CampSource(id, d.src) end
  if one and d.fac == 0 then d.fac = one end
  if d.fac == 0 and d.src:sub(1, 1) == "p" then d.fac = pvpFaction(id) end
  -- Sets JcJ « Premier » de Forever : un set par camp, pièces bleues sans grade dans leur nom (« Premier Chain
  -- Breastplate ») ; camp lu dans le nom du set du jeu (361 « Champion's Pursuit » : Horde)
  if d.fac == 0 and d.set > 0 and ns.SET_FACTION and ns.SET_FACTION[d.set] then d.fac = ns.SET_FACTION[d.set] end
  if d.fac ~= 0 and NEUTRAL_QUEST_ZONES[tonumber(d.src:match("^q:(%d+):")) or 0] then d.fac = 0 end
  if not unsure then parsed[id] = d end
  return d
end

-- Pièce que la base ne connaît pas (objet lié quand équipé vu à l'hôtel des ventes : environ 750 pièces de bas niveau
-- butin du monde, relevé du 20/12/2026) : fiche lue sur le jeu, même forme que celle de la base (sans classes imposées
-- ni stats : le score passe par le lien « item:ID », lu sur le client). nil tant que le jeu ne l'a pas chargée ;
-- false gardé pour ce qui ne se porte pas.
local gameRec = {}
local INSTANT = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
local INFO = C_Item and C_Item.GetItemInfo or GetItemInfo
local LOC_INDEX = {}
for i, l in ipairs(LOCS) do LOC_INDEX[l] = i end
LOC_INDEX.INVTYPE_ROBE = 5
function ns.GameItemRecord(id)
  if not ns.isNum(id) then return nil end
  local d = gameRec[id]
  if d ~= nil then return d or nil end
  if not (INSTANT and INFO) then return nil end
  local ok, _, _, _, loc, _, cls, sub = pcall(INSTANT, id)
  if not ok or (cls ~= 2 and cls ~= 4) or not LOC_INDEX[loc or ""] then gameRec[id] = false; return nil end
  local ok2, name, _, q, ilvl, req = pcall(INFO, id)
  if not (ok2 and ns.isStr(name)) then
    if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    return nil
  end
  d = setmetatable({ id = id, loc = LOCS[LOC_INDEX[loc]] or loc, req = tonumber(req) or 1, ilvl = tonumber(ilvl) or 0, q = tonumber(q) or 2,
    stats = {}, src = "", game = true }, PLAIN)
  if cls ~= 4 then d.cls = cls end
  if sub and sub ~= 0 then d.sub = sub end
  gameRec[id] = d
  return d
end

---------------------------------------------------------------------------
-- Droit de porter (règles de Classic : armure et armes par classe, mailles/plaques au niveau 40)
---------------------------------------------------------------------------
local CLASS_BIT = { WARRIOR = 1, PALADIN = 2, HUNTER = 4, ROGUE = 8, PRIEST = 16, SHAMAN = 32, MAGE = 64, WARLOCK = 128, DRUID = 256 }
local function set(t) local r = {} for _, v in ipairs(t) do r[v] = true end return r end
local ARMOR_OK = {
  WARRIOR = set{ 0, 1, 2, 3, 4, 6 }, PALADIN = set{ 0, 1, 2, 3, 4, 6, 7 }, HUNTER = set{ 0, 1, 2, 3 }, ROGUE = set{ 0, 1, 2 },
  PRIEST = set{ 0, 1 }, SHAMAN = set{ 0, 1, 2, 3, 6, 9 }, MAGE = set{ 0, 1 }, WARLOCK = set{ 0, 1 }, DRUID = set{ 0, 1, 2, 8 },
}
-- (21/12/2026 : sur Forever, les maîtres d'armes enseignent les haches à une main au voleur et les armes d'hast au druide,
-- ServicesData.lua WEAPON_SKILLS 196 et 200 ; jamais les armes d'hast au chaman)
-- Armes utiles par classe (sous-classes d'arme ; le chasseur n'a pas les armes de jet, 16 : elles ne servent pas à ses tirs)
local WEAPON_OK = {
  WARRIOR = set{ 0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 18 }, PALADIN = set{ 0, 1, 4, 5, 6, 7, 8 },
  HUNTER = set{ 0, 1, 2, 3, 6, 7, 8, 10, 13, 15, 18 }, ROGUE = set{ 0, 2, 3, 4, 7, 13, 15, 16, 18 },
  PRIEST = set{ 4, 10, 15, 19 }, SHAMAN = set{ 0, 1, 4, 5, 10, 13, 15 }, MAGE = set{ 7, 10, 15, 19 },
  WARLOCK = set{ 7, 10, 15, 19 }, DRUID = set{ 4, 5, 6, 10, 13, 15 },
}
ns.ARMOR_OK, ns.WEAPON_OK = ARMOR_OK, WEAPON_OK -- exposées pour les tests de cohérence
-- Armure lourde apprise au niveau 40
local LATE_ARMOR = { HUNTER = 3, SHAMAN = 3, WARRIOR = 4, PALADIN = 4 }
ns.LATE_ARMOR = LATE_ARMOR
-- L'objet est-il permis à cette classe ? (masque de classes de la base, 0 : toutes les classes)
function ns.ClassAllowed(d, class)
  local b = CLASS_BIT[class]
  if not (d and b) or (d.mask or 0) == 0 then return true end
  return (d.mask % (b * 2)) >= b
end
-- Ambidextrie (sort 674) chez le maître de classe de Forever : voleur niveau 10, guerrier et chasseur niveau 20.
-- Pas de chaman (aucune ambidextrie dans ses sorts ni ses talents sur Forever). Sert de repli si le jeu ne répond pas.
ns.DUAL_WIELD = { WARRIOR = 20, ROGUE = 10, HUNTER = 20 }

function ns:PlayerInfo()
  local p = self._player
  if p then return p end
  local _, class = UnitClass("player")
  local fg = UnitFactionGroup and UnitFactionGroup("player")
  p = { class = class, level = UnitLevel("player") or 60, faction = fg == "Alliance" and 1 or (fg == "Horde" and 2 or 0) }
  self._player = p
  return p
end

-- Maniement de deux armes : appris chez l'entraîneur (voleur niveau 10, guerrier et chasseur niveau 20).
-- Le jeu le dit quand il le peut ; la table par classe ne sert qu'en dernier recours.
function ns:CanDW()
  if CanDualWield then
    local ok, v = pcall(CanDualWield)
    if ok then return v and true or false end
  end
  if IsPlayerSpell then
    local ok, v = pcall(IsPlayerSpell, 674) -- Ambidextrie (Dual Wield)
    if ok and v ~= nil then return v and true or false end
  end
  return ns.DUAL_WIELD[self:PlayerInfo().class] and true or false
end

-- Le joueur peut-il porter cet objet de la base ? (maxLevel : pour viser les niveaux à venir)
-- Métier exigé pour porter un objet (MetierPorterData.lua, 25/12/2026) : des lunettes d'ingénieur étaient conseillées à
-- tous. Seul le métier compte ici ; les points qui manquent se gagnent, et le jeu les dit en rouge dans l'infobulle.
-- Lu une fois, puis à chaque changement de compétence. « wearSig » : tes métiers utiles, pour refaire les listes.
local wearLines, wearSig
local function readWearLines()
  local lines, ok, a, b, c, d, e, f = {}, pcall(GetProfessions or error)
  for _, p in ipairs(ok and { a or false, b or false, c or false, d or false, e or false, f or false } or {}) do
    local okI, line = pcall(function() return (select(7, GetProfessionInfo(p))) end)
    if p and okI and ns.isNum(line) then lines[line] = true end
  end
  local sig = {}
  for _, line in ipairs({ 164, 171, 202, 356 }) do if lines[line] then sig[#sig + 1] = line end end
  -- (sans la fonction du jeu, on ne sait pas : rien n'est refusé)
  wearLines, wearSig = ok and lines or false, table.concat(sig, ",")
end
do
  local w = CreateFrame("Frame")
  for _, ev in ipairs({ "PLAYER_LOGIN", "SKILL_LINES_CHANGED" }) do pcall(w.RegisterEvent, w, ev) end
  w:SetScript("OnEvent", function() wearSig = nil end)
end
local function wearProfs() if not wearSig then readWearLines() end return wearSig end
ns._WearSig = wearProfs
function ns.WearSkillOk(id)
  local need = ns.WEAR_SKILL and ns.WEAR_SKILL[id]
  if not need then return true end
  wearProfs()
  return not wearLines or wearLines[need[1]] == true
end
function ns:CanWear(d, maxLevel)
  local p = self:PlayerInfo()
  if d.req > (maxLevel or p.level) then return false end
  if d.mask ~= 0 and (d.mask % (CLASS_BIT[p.class] * 2)) < CLASS_BIT[p.class] then return false end
  if d.fac ~= 0 and p.faction ~= 0 and d.fac ~= p.faction then return false end
  if d.id and not ns.WearSkillOk(d.id) then return false end
  if d.cls == 4 then
    if not (ARMOR_OK[p.class] or {})[d.sub] then return false end
    local late = LATE_ARMOR[p.class]
    if late and d.sub == late and (maxLevel or p.level) < 40 then return false end
  elseif d.cls == 2 then
    if not (WEAPON_OK[p.class] or {})[d.sub] then return false end
    -- Arme de main gauche seule : il faut savoir manier deux armes (niveau visé : la classe l'aura appris d'ici là)
    if d.loc == "INVTYPE_WEAPONOFFHAND" and (maxLevel or 0) < (ns.DUAL_WIELD[p.class] or 999) and not self:CanDW() then return false end
  end
  return true
end

-- Armure d'un type plus léger que le meilleur de ta classe à ton niveau (tissu 1, cuir 2, mailles 3, plaques 4) ?
-- Jamais pour une cape, un bijou, un bouclier ou une arme
local TYPED = { INVTYPE_HEAD = true, INVTYPE_SHOULDER = true, INVTYPE_CHEST = true, INVTYPE_ROBE = true, INVTYPE_WRIST = true,
  INVTYPE_HAND = true, INVTYPE_WAIST = true, INVTYPE_LEGS = true, INVTYPE_FEET = true }
function ns:LighterArmor(link)
  local i = ns.ItemInfo(link)
  local sub = i and TYPED[i.loc] and i.sub
  if not sub or sub < 1 or sub > 4 then return false end
  local p = self:PlayerInfo()
  local best = 1
  for s = 2, 4 do
    if (ARMOR_OK[p.class] or {})[s] and not (LATE_ARMOR[p.class] == s and p.level < 40) then best = s end
  end
  return sub < best
end

-- Vert du monde sans autre bonus que son armure, et dont on ne connaît pas les variantes : rien à classer ni à aller
-- chercher (même règle dans le tri rapide ci-dessous). Celui dont les variantes sont connues (VariantesData.lua) est classé
-- avec sa meilleure variante.
local function bareDrop(d)
  if d.src ~= "w" or d.cls ~= 4 or (d.dps or 0) > 0 then return false end
  if ns.VARIANT_ITEMS and ns.VARIANT_ITEMS[d.id] then return false end
  local st = d.stats
  return st ~= nil and st.ARMOR ~= nil and next(st) == "ARMOR" and next(st, "ARMOR") == nil
end

-- Tri rapide sur la ligne brute de la base, sans la lire : écarte une pièce que la classe ne portera jamais à ce
-- niveau (sans source, emplacement inconnu, niveau requis, classes, type d'armure ou d'arme). Les pièces retenues
-- passent ensuite les contrôles complets (CanWear…) : mêmes listes qu'avant, sans garder en mémoire les ~4 500
-- fiches lues pour rien à chaque connexion. any : sans regarder d'où vient la pièce (en vente, elle existe bien).
local function rawMayWear(raw, class, maxLevel, id, any)
  if type(raw) ~= "string" then return true end
  if not any and raw:sub(-1) == "|" then return false end -- 15e champ (source) vide
  -- vert du monde sans autre bonus que son armure, aux variantes inconnues
  if not any and not (id and ns.VARIANT_ITEMS and ns.VARIANT_ITEMS[id]) and raw:find("^[^|]*|4|.*|ARMOR=%d+||||||w$") then return false end
  local loc, cls, sub, req, mask = raw:match("^([^|]*)|([^|]*)|([^|]*)|([^|]*)|[^|]*|[^|]*|([^|]*)|")
  local bit = CLASS_BIT[class]
  if not loc or not bit then return true end -- format ou classe inattendus : lecture complète
  if not LOCS[tonumber(loc) or 0] then return false end
  if (tonumber(req) or 1) > maxLevel then return false end
  mask = tonumber(mask) or 0
  if mask ~= 0 and (mask % (bit * 2)) < bit then return false end
  cls, sub = tonumber(cls) or 4, tonumber(sub) or 0
  if cls == 4 then return (ARMOR_OK[class] or {})[sub] and true or false end
  if cls == 2 then return (WEAPON_OK[class] or {})[sub] and true or false end
  return true
end
ns._RawMayWear = rawMayWear
-- Lu sur la ligne brute, sans garder la fiche : type d'armure (1 tissu à 4 plaques, rien pour une cape ou une arme), et
-- vrai si l'objet est réservé à d'autres classes
function ns.RawArmor(id, class)
  local raw, mask = ns.ITEMS_DB and ns.ITEMS_DB[id], nil
  local loc, cls, sub
  if raw then loc, cls, sub, mask = raw:match("^([^|]*)|([^|]*)|([^|]*)|[^|]*|[^|]*|[^|]*|([^|]*)|")
  else
    raw = ns.LOOK_ITEMS and ns.LOOK_ITEMS[id]
    if not raw then return nil, false end
    loc, sub = raw:match("^(%d+)|(%d+)|")
  end
  local bit = CLASS_BIT[class]
  mask, sub = tonumber(mask) or 0, tonumber(sub) or 0
  local armor = (tonumber(cls) or 4) == 4 and sub >= 1 and sub <= 4 and LOCS[tonumber(loc) or 0] ~= "INVTYPE_CLOAK" and sub or nil
  return armor, bit ~= nil and mask ~= 0 and (mask % (bit * 2)) < bit
end

-- Niveau de réputation actuel (1 haï … 8 exalté), nil si inconnu
function ns:FactionStanding(id)
  if id <= 0 then return nil end
  if C_Reputation and C_Reputation.GetFactionDataByID then
    local ok, f = pcall(C_Reputation.GetFactionDataByID, id)
    if ok and type(f) == "table" and ns.isNum(f.reaction) then return f.reaction end
  end
  if GetFactionInfoByID then
    local ok, _, _, st = pcall(GetFactionInfoByID, id)
    if ok and ns.isNum(st) then return st end
  end
  return nil
end
-- Points de rang de Forever : une faction « à renommée » (n° 2800), lue comme le fait le panneau JcJ du jeu
-- (interface de Forever, Camelot/PVPRankFrame.lua : C_MajorFactions.GetMajorFactionProgressionInfo(2800) ;
-- renownLevel = rang, 0 = sans rang ; renownReputationEarned / renownLevelThreshold = points du rang en cours ;
-- currentWeekProgressiveMaxLevel = rang maximum de la semaine ; maxLevel = rang maximum de la saison).
ns.PVP_RANK_FACTION = 2800
function ns:PvPProgression()
  local MF = C_MajorFactions
  if not (MF and MF.GetMajorFactionProgressionInfo) then return nil end
  local ok, info = pcall(MF.GetMajorFactionProgressionInfo, ns.PVP_RANK_FACTION)
  if ok and type(info) == "table" and ns.isNum(info.renownLevel) then return info end
  return nil
end
-- Rang JcJ du personnage (0 à 14). Forever : le rang débloque l'achat (annonce Blizzard « PvP » de WoW Forever).
-- (UnitHonor, UnitHonorMax et UnitHonorLevel du client sont le niveau d'honneur de la version moderne du jeu :
-- 5 500 points par niveau, sans rapport avec les rangs de Forever ; ils ne servent plus.)
function ns:PvPRank()
  local info = self:PvPProgression()
  if info then
    -- (relevé pour trancher une fois ce que rend UnitPVPRank sur Forever, rang ou rang + 4 : WFO_DB.checked.rank)
    if UnitPVPRank and ns.db then
      local ok, v = pcall(UnitPVPRank, "player")
      if ok and ns.isNum(v) then
        ns.db.checked = ns.db.checked or {}
        ns.db.checked.rank = { game = v, rank = math.floor(info.renownLevel) }
      end
    end
    return math.max(0, math.min(14, math.floor(info.renownLevel)))
  end
  -- Client sans cette faction : rang du jeu, sinon meilleur rang de la saison
  local r = 0
  if UnitPVPRank then
    local ok, v = pcall(UnitPVPRank, "player")
    if ok and ns.isNum(v) and v > 0 then r = v > 14 and v - 4 or v end -- (Classic : rang + 4)
  end
  -- Repli : meilleur rang de la saison (Forever : numéro direct)
  if r == 0 and GetPVPLifetimeStats then
    local ok, _, hi = pcall(GetPVPLifetimeStats)
    if ok and ns.isNum(hi) and hi > 0 then r = hi end
  end
  return math.min(14, r)
end
-- Rang JcJ requis pour acheter un objet JcJ (bleus « Premier » : aucun rang ; épiques : selon l'emplacement)
local PVP_EPIC_RANK = { INVTYPE_WRIST = 8, INVTYPE_WAIST = 8, INVTYPE_FEET = 9, INVTYPE_HAND = 10,
  INVTYPE_LEGS = 12, INVTYPE_SHOULDER = 12, INVTYPE_CHEST = 13, INVTYPE_ROBE = 13, INVTYPE_HEAD = 13 }
function ns:PvPRankRequired(d)
  if not (d and ns.isStr(d.src) and d.src:sub(1, 1) == "p") then return 0 end
  -- (ancienne pièce de rang : le rang écrit sur l'objet dans les fichiers du jeu)
  local own = d.id and ns.ITEM_PVP_RANK and ns.ITEM_PVP_RANK[d.id]
  if own then return own end
  if d.loc == "INVTYPE_CLOAK" then return 3 end
  if d.loc == "INVTYPE_NECK" then return 4 end
  if d.loc == "INVTYPE_TRINKET" then return 2 end
  if (d.q or 0) >= 4 then
    if d.cls == 2 or d.loc == "INVTYPE_RANGED" or d.loc == "INVTYPE_RANGEDRIGHT" or d.loc == "INVTYPE_SHIELD"
      or d.loc == "INVTYPE_HOLDABLE" or d.loc == "INVTYPE_RELIC" then return 14 end
    return PVP_EPIC_RANK[d.loc] or 14
  end
  return 0
end
function ns:PvPOk(d) local need = self:PvPRankRequired(d); return need == 0 or need <= self:PvPRank() end

-- Ouvertures annoncées à une heure précise, le même instant dans toutes les régions : date des données
-- (calendrier américain de WoWSims) → instant exact. Raids de Forever : 10 décembre 2026 à 0 h 01, heure de Paris,
-- soit le 9 décembre à 23 h 01 UTC (news.blizzard.com/fr-fr/article/24320506 ; en anglais « December 9 »).
ns.OPEN_AT = { ["2026-12-09"] = { at = 1796857260, before = "2026-12-08" } }
-- Date du jour pour le contenu du jeu : celle de l'ordinateur, sauf autour d'une ouverture à heure précise
-- (avant l'heure : pas encore ouvert même si la date est atteinte ; après : ouvert quel que soit le fuseau)
function ns.ContentToday()
  local today, now = date("%Y-%m-%d"), time()
  for d, o in pairs(ns.OPEN_AT) do
    if now < o.at and today >= d then today = o.before
    elseif now >= o.at and today < d then today = d end
  end
  return today
end

-- Contenu ouvert à la date du jour (relue à chaque fois : la session peut passer minuit)
function ns:IsOpen(d, today)
  return not d.date or d.date <= (today or ns.ContentToday())
end

---------------------------------------------------------------------------
-- Sources (noms de zones, factions et quêtes dans la langue du jeu quand le client les fournit)
---------------------------------------------------------------------------
local PROF = { [1] = "Alchimie", [2] = "Forge", [3] = "Enchantement", [4] = "Ingénierie", [6] = "Calligraphie",
  [8] = "Travail du cuir", [11] = "Couture", [9] = "Minage" }
local REP = { [4] = "neutre", [5] = "amical", [6] = "honoré", [7] = "révéré", [8] = "exalté" }

local function zoneName(id)
  id = tonumber(id) or 0
  if id <= 0 then return nil end
  if C_Map and C_Map.GetAreaInfo then
    local ok, n = pcall(C_Map.GetAreaInfo, id)
    if ok and ns.isStr(n) and n ~= "" then return n end
  end
  return nil
end
-- Nom à comparer avec celui que dit le jeu (GetRealZoneText) ; ns.ZoneName : celui à montrer, sans la parenthèse que
-- Forever ajoute à certaines zones (« Maleterres de l'est (Eastern Plaguelands) »)
ns.RawZoneName = zoneName
local function noParen(n) return n and (n:gsub("(%S)%s*%b()%s*$", "%1")) end
ns.NoParen = noParen
local rawZone = zoneName
zoneName = function(id)
  local n, i = noParen(rawZone(id)), ns.INSTANCE_INFO and ns.INSTANCE_INFO[tonumber(id) or 0]
  -- (nouveaux raids : pas de nom de zone dans le client ; le nôtre, en anglais dans l'interface anglaise)
  return n or (i and i.map and (ns.Tr and ns.Tr(i[4]) or i[4])) or nil
end

-- Deux objets différents d'une même famille « Unique - Équipé » (ItemLimitsData.lua) : le jeu refuse de les porter
-- ensemble (familles à un seul objet permis ; il n'y en a pas d'autre sur Forever)
function ns.ItemClash(a, b)
  local L = ns.ITEM_LIMIT
  if not (L and a and b) or a == b then return false end
  local c = L[a]
  return c ~= nil and c == L[b] and ((ns.ITEM_LIMIT_MAX or {})[c] or 1) <= 1
end
-- « d:zone:pnj:difficulté », « q:zone:quête », « v:zone:pnj », « c:métier », « r:faction:niveau », « p »
function ns.ParseSource(src)
  return (src or ""):match("^([^:]*):?([^:]*):?([^:]*):?([^:]*)")
end
ns.ZoneName = zoneName
-- Nom d'un PNJ : appris en jeu (langue du client) sinon celui des fichiers du jeu (anglais)
function ns.NpcName(id)
  id = tonumber(id) or 0
  -- Interface en anglais : le nom anglais officiel (fichiers du jeu) d'abord
  if ns.LANG == "en" and ns.ITEMS_NPC and ns.ITEMS_NPC[id] then return ns.ITEMS_NPC[id] end
  local learned = ns.db and ns.db.npcNames and ns.db.npcNames[id]
  local known = learned or (ns.ITEMS_NPC_FR and ns.ITEMS_NPC_FR[id])
  -- (vendeurs de recettes : « nom français|nom anglais|… », avant de retomber sur l'anglais)
  if not known and ns.LANG ~= "en" then
    local r = ns.RECIPE_NPCS and ns.RECIPE_NPCS[id]
    local fr = type(r) == "string" and r:match("^([^|]+)|")
    if fr and fr ~= "?" then known = fr end
  end
  known = known or (ns.ITEMS_NPC and ns.ITEMS_NPC[id])
  if known then return known end
  -- Vendeurs des objets gris et blancs (LooksData.lua) : « nom français|nom anglais »
  local l = ns.LOOK_NPC and ns.LOOK_NPC[id]
  return l and l:match(ns.LANG == "en" and "|(.*)$" or "^([^|]*)") or nil
end

-- Nom d'un PNJ dans la langue du jeu (pas celle de l'interface) : celui que /targetexact reconnaît. nil si inconnu
function ns.NpcClientName(id)
  id = tonumber(id) or 0
  local loc = (GetLocale and GetLocale() or "enUS"):sub(1, 2)
  -- (jamais sur un client anglais : les noms appris viennent toujours d'un client dans une autre langue)
  local learned = loc ~= "en" and ns.db and ns.db.npcNames and ns.db.npcNames[id]
  if learned then return learned end
  if loc == "fr" then return ns.ITEMS_NPC_FR and ns.ITEMS_NPC_FR[id] or nil end
  if loc == "en" then return ns.ITEMS_NPC and ns.ITEMS_NPC[id] or nil end
  return nil
end

-- Objet d'un ensemble d'apparence : celui de la base, sinon un objet gris, blanc ou vert de LooksData.lua, que la base
-- n'a pas (elle ne garde que l'équipement utile). Mêmes champs qu'un objet de la base, sans statistiques.
local lookItems, NO_STATS = {}, {} -- (aucune de ces pièces n'a de caractéristiques : la même liste vide pour toutes)
function ns.LookItem(id)
  local d = ns.DBItem(id)
  if d then return d end
  d = lookItems[id]
  if d ~= nil then return d or nil end
  local raw = ns.LOOK_ITEMS and ns.LOOK_ITEMS[id]
  if not raw then return nil end
  local loc, sub, req, ilvl, q, fac, a, h = raw:match("^(%d+)|(%d+)|(%d+)|(%d+)|(%d+)|(%d+)|([^|]*)|([^|]*)$")
  local horde = UnitFactionGroup and UnitFactionGroup("player") == "Horde"
  d = setmetatable({ id = id, loc = LOCS[tonumber(loc) or 0], sub = tonumber(sub), req = tonumber(req), ilvl = tonumber(ilvl), q = tonumber(q),
    stats = NO_STATS, src = horde and h ~= "" and h or a }, PLAIN)
  if fac ~= "0" then d.fac = tonumber(fac) end
  lookItems[id] = d
  return d
end

-- Un autre personnage (membre de la guilde) peut-il porter cet objet ? Même règles que pour toi, avec sa classe.
function ns.ClassCanWear(d, class, level)
  if not (d and class and CLASS_BIT[class]) then return false end
  if (d.req or 0) > (level or 60) then return false end
  if d.mask ~= 0 and (d.mask % (CLASS_BIT[class] * 2)) < CLASS_BIT[class] then return false end
  if d.cls == 4 then
    if not (ARMOR_OK[class] or {})[d.sub] then return false end
    local late = LATE_ARMOR[class]
    if late and d.sub == late and (level or 60) < 40 then return false end
  elseif d.cls == 2 then
    if not (WEAPON_OK[class] or {})[d.sub] then return false end
    if d.loc == "INVTYPE_WEAPONOFFHAND" and not ns.DUAL_WIELD[class] then return false end
  end
  local ex = ns.CLASS_EXCLUDED_LOCS and ns.CLASS_EXCLUDED_LOCS[class]
  if ex and ex[d.loc or ""] then return false end
  return true
end
-- Profil (spé) d'un membre d'après sa fiche : le nom de spé partagé, sinon la spé par défaut de sa classe
function ns.ProfileKeyOf(rec)
  if not (rec and rec.class) then return nil end
  for k, p in pairs(ns.PROFILES or {}) do
    if p.class == rec.class and p.name == rec.spec then return k end
  end
  local c = ns.CLASSES and ns.CLASSES[rec.class]
  return c and c.default or nil
end
local function scoreOf(id, key)
  if not id or id == 0 then return 0 end
  local ref = (ns.ITEMS_DB and ns.ITEMS_DB[id]) and ("wfo:" .. id) or ("item:" .. id)
  local ok, v = pcall(ns.ScoreItem, ns, ref, { profileKey = key, intrinsic = true })
  return ok and ns.isNum(v) and v or 0
end
-- Équipement lu et spé d'une fiche, gardés tant qu'elle ne change pas (la fenêtre du donjon les demande pour chaque objet).
-- Table à part, à clés faibles : les fiches sont dans la sauvegarde et partent à la guilde, rien n'y est ajouté.
local memberParsed = setmetatable({}, { __mode = "k" })
local function memberGear(rec)
  local c = memberParsed[rec]
  if not c or c.src ~= rec.gear or c.spec ~= rec.spec or c.class ~= rec.class then
    c = { src = rec.gear, spec = rec.spec, class = rec.class, gear = ns.ParseGear(rec.gear), key = ns.ProfileKeyOf(rec) }
    memberParsed[rec] = c
  end
  return c.gear, c.key
end
-- Gain de cet objet pour un membre (d'après l'équipement qu'il partage) : gain, % ; nil s'il ne lui sert pas.
-- Valeurs intrinsèques (sans le plafond de toucher, qu'on ne connaît pas pour les autres) : indicatives.
function ns:MemberUpgrade(rec, id)
  local d = ns.DBItem and ns.DBItem(id)
  if not (d and d.loc and rec and rec.gear) then return nil end
  if not ns.ClassCanWear(d, rec.class, rec.level) then return nil end
  local gear, key = memberGear(rec)
  if not (gear and key) then return nil end
  -- (emplacement vide : partagé « 0.0 »)
  local function worn(sl) local w = gear[sl] and gear[sl].id; return w ~= 0 and w or nil end
  local function locOf(x) local w = x and ns.DBItem(x); return w and w.loc end
  local two = ns.TWOH_LOCS[locOf(worn(16)) or ""] -- arme à deux mains : sa main gauche n'est pas libre
  local new = scoreOf(id, key)
  if new <= 0 then return nil end
  local old
  local slots = ns.LOC_SLOTS[d.loc]
  if slots then
    for _, sl in ipairs(slots) do
      if worn(sl) == id then return nil end
      local v = scoreOf(worn(sl), key)
      if not old or v < old then old = v end
    end
  elseif ns.TWOH_LOCS[d.loc] then
    if worn(16) == id then return nil end
    old = scoreOf(worn(16), key) + scoreOf(worn(17), key)
  elseif ns.MH_LOCS[d.loc] then
    if worn(16) == id or worn(17) == id then return nil end
    old = scoreOf(worn(16), key)
    local left = locOf(worn(17))
    if d.loc == "INVTYPE_WEAPON" and ns.DUAL_WIELD[rec.class] and not two
      and (not worn(17) or left == "INVTYPE_WEAPON" or left == "INVTYPE_WEAPONOFFHAND") then old = math.min(old, scoreOf(worn(17), key)) end
  elseif ns.OH_LOCS[d.loc] then
    if worn(17) == id then return nil end
    old = scoreOf(two and worn(16) or worn(17), key)
  else return nil end
  local gain = new - (old or 0)
  if gain <= 0.05 then return nil end
  if (old or 0) > 0 then return gain, gain / old * 100 end
  -- (rien de compté à cet emplacement : en % d'une de ses pièces ordinaires, comme ns:GainPct)
  local s, n = 0, 0
  for sl in pairs(gear) do local v = scoreOf(worn(sl), key); if v > 0 then s, n = s + v, n + 1 end end
  return gain, n > 0 and gain / (s / n) * 100 or 100
end
-- Membres du groupe (ou du raid) qui ont l'addon, toi exclu : { name, rec }
function ns:GroupMembersWithAddon()
  local out = {}
  if not (IsInGroup and IsInGroup()) then return out end
  local members = self:GuildMembers() or {}
  local raid = IsInRaid and IsInRaid()
  local n = raid and (GetNumGroupMembers and GetNumGroupMembers() or 0) or 4
  local meName = ns.GuildMe and ns.GuildMe()
  for i = 1, n do
    local u = (raid and "raid" or "party") .. i
    if UnitExists and UnitExists(u) and not ns.IsMe(u) then
      local nm, sur = UnitName(u)
      if ns.isStr(nm) then
        -- Forever : UnitName rend aussi le nom de famille (warcraft.wiki.gg, API UnitName)
        local full = ns.GuildFullName and ns.GuildFullName((ns.isStr(sur) and sur ~= "") and (nm .. " " .. sur) or nm)
        local rec = full and members[full]
        if not rec and not (ns.isStr(sur) and sur ~= "") then
          -- Nom de famille pas rendu : la guilde a « Prénom Nom ». Seulement si un seul membre de cette classe a ce
          -- prénom (deux joueurs de la guilde peuvent avoir le même)
          local _, cls = UnitClass(u)
          local found, n = nil, 0
          for k, r in pairs(members) do
            local short = k:gsub("%-.*$", "")
            if (short == nm or short:sub(1, #nm + 1) == nm .. " ") and (not cls or not r.class or r.class == cls) then found, n = k, n + 1 end
          end
          if n == 1 then full, rec = found, members[found] end
        end
        if rec and full ~= meName then out[#out + 1] = { name = full, rec = rec, unit = u } end
      end
    end
  end
  return out
end

-- Noms des PNJ dans la langue du jeu demandés au client (bulle d'info d'un lien « unit: »), pour les PNJ sans nom
-- français connu (PNJ propres à WoW Forever, absents de QuestieDB). Le client peut répondre après coup : on réessaie.
local function clientNpcName(npc)
  local link = string.format("unit:Creature-0-0-0-0-%d-0000000000", npc)
  local name
  if C_TooltipInfo and C_TooltipInfo.GetHyperlink then
    local ok, data = pcall(C_TooltipInfo.GetHyperlink, link)
    local line = ok and type(data) == "table" and type(data.lines) == "table" and data.lines[1]
    if type(line) == "table" then
      if line.leftText == nil and TooltipUtil and TooltipUtil.SurfaceArgs then pcall(TooltipUtil.SurfaceArgs, line) end
      name = line.leftText
    end
  end
  if issecretvalue and name ~= nil and issecretvalue(name) then return nil end
  if not ns.isStr(name) or name == "" or name == UNKNOWNOBJECT or name == UNKNOWN or name == RETRIEVING_DATA then return nil end
  return name
end
ns._ClientNpcName = clientNpcName
local resolveTried = {}
function ns:ResolveNpcNames(ids, retries)
  if not (GetLocale and GetLocale() ~= "enUS" and GetLocale() ~= "enGB") then return end
  if not (self.db and C_TooltipInfo and C_TooltipInfo.GetHyperlink) then return end
  self.db.npcNames = self.db.npcNames or {}
  local missing = {}
  for _, id in ipairs(ids or {}) do
    id = tonumber(id)
    if id and id > 0 and not self.db.npcNames[id] and not (ns.ITEMS_NPC_FR and ns.ITEMS_NPC_FR[id])
      and (retries or not resolveTried[id]) then
      resolveTried[id] = true
      local n = clientNpcName(id)
      if n then self.db.npcNames[id] = n else missing[#missing + 1] = id end
    end
  end
  retries = retries or 2
  if #missing > 0 and retries > 0 and C_Timer then
    -- Le client a demandé les noms au serveur : nouvel essai un peu plus tard
    C_Timer.After(3, function()
      local before = 0; for _ in pairs(ns.db.npcNames) do before = before + 1 end
      ns:ResolveNpcNames(missing, retries - 1)
      local after = 0; for _ in pairs(ns.db.npcNames) do after = after + 1 end
      if after > before then
        if ns.RefreshDungeonWindow and WFODungeonFrame and WFODungeonFrame:IsShown() then pcall(ns.RefreshDungeonWindow, ns) end
        if ns.RefreshHubSoon then pcall(ns.RefreshHubSoon, ns) end
      end
    end)
  end
end

-- Noms des PNJ dans la langue du jeu, appris en les croisant (barres de nom, survol, cible) : seulement ceux qui
-- font tomber des objets de l'addon (les fichiers du jeu ne donnent que l'anglais). Lecture de noms, aucune action.
local function npcIdOf(unit)
  local guid = ns.SafeGUID and ns.SafeGUID(unit)
  if not ns.isStr(guid) then return nil end
  local kind, _, _, _, _, id = strsplit("-", guid)
  if kind == "Creature" or kind == "Vehicle" then return tonumber(id) end
  return nil
end
function ns:LearnNpcName(unit)
  if not (self.db and ns.ITEMS_NPC and unit and UnitExists and UnitExists(unit)) then return end
  -- Client anglais : ces noms sont déjà ceux de la base ; gardés, ils resteraient en anglais au retour dans une autre langue
  local loc = GetLocale and GetLocale()
  if loc == "enUS" or loc == "enGB" then return end
  local npc = npcIdOf(unit)
  if not (npc and ns.ITEMS_NPC[npc]) then return end
  local name = UnitName(unit)
  if issecretvalue and name ~= nil and issecretvalue(name) then return end
  if ns.isStr(name) and name ~= "" and name ~= UNKNOWNOBJECT then
    self.db.npcNames = self.db.npcNames or {}
    self.db.npcNames[npc] = name
  end
end
function ns:InitNpcNames()
  -- Noms appris dans une autre langue que celle du client d'aujourd'hui : oubliés, ils seront réappris. Un client anglais
  -- n'en apprend pas : il laisse ceux d'avant en place
  local loc = GetLocale and GetLocale()
  if ns.isStr(loc) and loc ~= "enUS" and loc ~= "enGB" then
    if self.db.npcLoc and self.db.npcLoc ~= loc then self.db.npcNames = nil end
    self.db.npcLoc = loc
  end
  local f = CreateFrame("Frame")
  for _, ev in ipairs({ "NAME_PLATE_UNIT_ADDED", "UPDATE_MOUSEOVER_UNIT", "PLAYER_TARGET_CHANGED" }) do pcall(f.RegisterEvent, f, ev) end
  f:SetScript("OnEvent", function(_, event, unit)
    local u = (event == "UPDATE_MOUSEOVER_UNIT" and "mouseover") or (event == "PLAYER_TARGET_CHANGED" and "target") or unit
    pcall(ns.LearnNpcName, ns, u)
    -- Niveau et type d'un boss que nos données ne donnent pas (BossInfo.lua)
    if ns.LearnBossInfo and u then pcall(ns.LearnBossInfo, ns, u, npcIdOf) end
  end)
end

-- Réputation requise chez l'intendant (RepReqsData.lua) : faction, niveau requis, niveau actuel, atteint ?
-- Factions propres à un camp (champs de bataille) : un objet vendu des deux côtés a une entrée par camp
local SIDE_FACTION = { [729] = "Horde", [889] = "Horde", [510] = "Horde", [730] = "Alliance", [890] = "Alliance", [509] = "Alliance" }
function ns:RepRequirement(id)
  local r = ns.REP_REQS and id and ns.REP_REQS[id]
  if not r then return nil end
  local okF, side = pcall(function() return UnitFactionGroup and UnitFactionGroup("player") end)
  if not okF or not ns.isStr(side) then side = nil end
  -- Factions de l'objet pour le camp du joueur ; la première déjà atteinte, sinon la première
  local fid, need, cur
  for f, n in r:gmatch("(%d+):(%d+)") do
    f, n = tonumber(f), tonumber(n)
    if not (side and SIDE_FACTION[f] and SIDE_FACTION[f] ~= side) then
      local c = self:FactionStanding(f)
      if not fid then fid, need, cur = f, n, c end
      if c and c >= n then fid, need, cur = f, n, c; break end
    end
  end
  if not fid then return nil end
  return { id = fid, need = need, cur = cur, ok = cur and cur >= need or false,
    name = (ns.FactionName and ns.FactionName(fid)) or ("faction " .. fid), needText = REP[need] or "?", curText = cur and (REP[cur] or (cur <= 3 and "inamical" or "?")) or nil }
end

---------------------------------------------------------------------------
-- Chance de butin d'un objet sur un boss : relevé de Wowhead Forever (DropRatesData.lua, ns.DROP_RATES :
-- [pnj] = "victoires|objet:fois,objet:fois…"), lu à la demande, boss par boss. Rend le pourcentage et le nombre
-- de victoires relevées, ou nil sans relevé fiable (monstres ordinaires, trop peu de victoires).
---------------------------------------------------------------------------
local DROP_MIN_KILLS = 20
local dropCache = {}
-- Sans relevé : la chance de secours (DropFallbackData.lua, chance de Classic ou mesurée sur Forever) quand ce boss
-- (ou les monstres de l'instance, pnj 0 ou -1) est bien celui de l'objet dans la base ; rend alors p, nil, "classic"
-- ou "forever"
local function dropFallback(npc, item)
  local f = ns.DROP_FALLBACK and ns.DROP_FALLBACK[item]
  local row = f and ns.ITEMS_DB and ns.ITEMS_DB[item]
  local src = type(row) == "string" and tonumber(row:match("|d:%d+:(%-?%d+)"))
  if not src or not (src == npc or (src <= 0 and npc <= 0)) then return nil end
  local p, fv = f:match("^([%d.]+)(f?)$")
  if not p then return nil end
  return tonumber(p), nil, fv == "f" and "forever" or "classic"
end
function ns.DropChance(npc, item)
  npc, item = tonumber(npc), tonumber(item)
  local raw = npc and item and ns.DROP_RATES and ns.DROP_RATES[npc]
  if type(raw) ~= "string" then
    if npc and item then return dropFallback(npc, item) end -- (pas « a and f() » : il ne garde que la 1re valeur)
    return nil
  end
  local t = dropCache[npc]
  if not t then
    local n, list = raw:match("^(%d+)|(.*)$")
    t = { n = tonumber(n) or 0, c = {} }
    for id, c in (list or ""):gmatch("(%d+):(%d+)") do t.c[tonumber(id)] = tonumber(c) end
    dropCache[npc] = t
  end
  local c = t.c[item]
  if not c or t.n < DROP_MIN_KILLS then return dropFallback(npc, item) end
  return math.min(100, 100 * c / t.n), t.n
end
-- « 23 % », « 4,5 % », « < 0,1 % » (point en anglais)
function ns.ChanceText(p)
  if p >= 9.95 then return string.format("%.0f %%", p) end
  local t = p >= 0.05 and string.format("%.1f %%", p) or "< 0.1 %"
  return ns.LANG == "en" and t or (t:gsub("%.", ","))
end
-- Chance qu'un boss fasse tomber au moins un des objets de la liste ({ d = { id } }…), en supposant les tirages
-- indépendants ; nil si aucun n'a de taux relevé
function ns.UpgradeChance(npc, list)
  local miss, any = 1, false
  for _, x in ipairs(list or {}) do
    local p = x.d and ns.DropChance(npc, x.d.id)
    if p then miss, any = miss * (1 - p / 100), true end
  end
  return any and (100 * (1 - miss)) or nil
end
-- Grand nombre, dans la langue de l'interface : « 10 271 » en français, « 10,271 » en anglais
function ns.BigNum(n)
  local s = tostring(math.floor(tonumber(n) or 0))
  return (s:reverse():gsub("(%d%d%d)", ns.LANG == "en" and "%1," or "%1 "):reverse():gsub("^[ ,]", ""))
end

-- noChance : sans la chance de butin (infobulle d'un set d'apparence : les pièces d'un même boss sont regroupées sous lui)
function ns:SourceText(d, noChance)
  local t, a, b, c = ns.ParseSource(d.src)
  if t == "d" then
    if b == "-1" and ns.LearnedBoss then b = ns.LearnedBoss(d.id) or b end -- (boss appris en jeu : Verification.lua)
    local npc = ns.NpcName(b)
    local wz = ns.WingOf and ns.WingOf(a, "d", b)
    local z = noParen(wz and ns.InstanceName(wz)) or zoneName(a) -- (sans « (LBRS) » : déjà entre parenthèses)
    local kind = c == "2" and "Raid" or (c == "1" and "Donjon" or "Butin")
    local token = ns.TOKEN_ITEMS and ns.TOKEN_ITEMS[d.id] -- (pièce de palier : c'est son jeton qui tombe)
    local p, _, est = nil, nil, nil
    if d.id and not noChance then p, _, est = ns.DropChance(b, token or d.id) end
    local chance = p and (" · " .. ns.ChanceText(p) .. (est == "classic" and " de chance (Classic)" or " de chance")) or ""
    if token then chance = " · contre un jeton" .. chance end
    if not npc and b == "-1" then npc = "boss pas encore connu" end -- (butin d'un boss récent, pas encore relié à lui)
    if npc and z then return kind .. " : " .. npc .. " (" .. z .. ")" .. chance end
    return kind .. " : " .. (npc or z or "monstres") .. chance
  elseif t == "q" then
    local title = ns.QuestTitle and ns.QuestTitle(tonumber(b) or 0, nil)
    if title and title:find("^Quête n° ") then title = nil end
    local wz = ns.WingOf and ns.WingOf(a, "q", b)
    local z = noParen(wz and ns.InstanceName(wz)) or zoneName(a)
    -- (nom demandé au jeu, pas encore reçu : pas de numéro, qui ne dit rien au joueur)
    return "Quête" .. (title and (" : " .. title) or "") .. (z and (" (" .. z .. ")") or "")
  elseif t == "v" then
    local npc = ns.NpcName(b)
    local z = zoneName(a)
    local token = d.id and ns.TOKEN_ITEMS and ns.TOKEN_ITEMS[d.id] -- (pièce de palier dont le boss n'est pas encore connu)
    local base = (token and "Jeton de raid à échanger : " or "Vendeur : ") .. (npc or "?") .. (z and (" (" .. z .. ")") or "")
    local rq = d.id and ns:RepRequirement(d.id)
    if rq then
      base = base .. " · " .. rq.name .. " " .. rq.needText .. (rq.ok and " |cff40ff40✓|r" or (rq.curText and (" (tu es " .. rq.curText .. ")") or ""))
    end
    return base
  elseif t == "w" then return "Butin dans le monde" -- (objets gris, blancs et verts sans source plus précise : LooksData.lua)
  elseif t == "c" then
    return "Artisanat : " .. (PROF[tonumber(a) or 0] or "métier")
  elseif t == "r" then
    local name = ns.FactionName(tonumber(a) or 0)
    local cur = ns:FactionStanding(tonumber(a) or 0)
    local need = tonumber(b) or 0
    local mine = cur and (cur >= need and " · |cff40ff40atteint|r" or (" · tu es " .. (REP[cur] or (cur <= 3 and "inamical" or "?")))) or ""
    return "Réputation : " .. (name or ("faction " .. a)) .. " (" .. (REP[need] or "?") .. ")" .. mine
  elseif t == "p" then
    local need = ns:PvPRankRequired(d)
    -- Armure épique : pièce bleue « Premier » améliorée avec le sceau de l'emplacement (annonce Blizzard)
    if need > 0 and (d.q or 0) >= 4 and d.cls == 4 and d.loc ~= "INVTYPE_CLOAK" and d.loc ~= "INVTYPE_NECK" then
      return string.format("PvP : pièce bleue + sceau (rang %d requis, tu es rang %d)", need, ns:PvPRank())
    end
    if need > 0 then return string.format("PvP : honneur, rang %d requis (tu es rang %d)", need, ns:PvPRank()) end
    return "PvP : honneur (aucun rang requis)"
  end
  return "Source inconnue"
end

-- Résumé d'une source : catégorie et lieu (instance, zone, métier, faction), pour regrouper les pièces d'un set.
-- Un vendeur qui exige une réputation compte comme « Réputation ».
function ns:SourceBrief(d)
  local t, a, b, c = ns.ParseSource(d and d.src)
  if t == "d" then
    local wz = ns.WingOf and ns.WingOf(a, "d", b)
    return c == "2" and "Raid" or (c == "1" and "Donjon" or "Butin"), (wz and ns.InstanceName(wz)) or zoneName(a)
  elseif t == "q" then
    local wz = ns.WingOf and ns.WingOf(a, "q", b)
    return "Quête", (wz and ns.InstanceName(wz)) or zoneName(a)
  elseif t == "v" then
    if d.id and ns.TOKEN_ITEMS and ns.TOKEN_ITEMS[d.id] then return "Raid", nil end
    local rq = d.id and self:RepRequirement(d.id)
    if rq then return "Réputation", rq.name end
    return "Vendeur", zoneName(a)
  elseif t == "c" then return "Artisanat", PROF[tonumber(a) or 0]
  elseif t == "r" then return "Réputation", ns.FactionName(tonumber(a) or 0)
  elseif t == "p" then return "PvP", nil
  elseif t == "w" then return "Butin", nil end
  return nil
end

-- Lien affichable : lien réel si le client connaît l'objet, sinon nom provisoire (et demande de chargement)
local pendingLoad = {}
-- Nom seul d'un lien d'objet (« [Sac] » bleu dans un titre de ligne : le nom suffit)
function ns.PlainItemName(s) return ns.isStr(s) and s:match("|h%[(.-)%]|h") or s end
function ns:ItemLinkOrName(id)
  local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if GetInfo then
    local ok, name, link = pcall(GetInfo, id)
    if ok and ns.isStr(link) then return link end
  end
  -- Nouvelle demande au plus toutes les 30 s (un objet qui n'a pas chargé n'est pas abandonné)
  if not pendingLoad[id] or (GetTime and GetTime() - pendingLoad[id] > 30) then
    pendingLoad[id] = GetTime and GetTime() or 0
    if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
  end
  local d = ns.DBItem(id)
  -- Pas encore chargé par le jeu : nom de la base (anglais) en attendant, l'infobulle se refait à l'arrivée
  local nm = ns.KeptItemName(id)
  ns._unloadedName = true
  return string.format("|cff%s[%s]|r", QUALITY_COLOR[d and d.q or 2] or "ffffff", nm or ("objet " .. id))
end

---------------------------------------------------------------------------
-- Meilleurs objets disponibles en jeu, emplacement par emplacement
---------------------------------------------------------------------------
-- Groupes d'emplacements du joueur et objets candidats
local GROUPS = {
  { key = "head", slots = { 1 }, locs = { INVTYPE_HEAD = true } },
  { key = "neck", slots = { 2 }, locs = { INVTYPE_NECK = true } },
  { key = "shoulder", slots = { 3 }, locs = { INVTYPE_SHOULDER = true } },
  { key = "back", slots = { 15 }, locs = { INVTYPE_CLOAK = true } },
  { key = "chest", slots = { 5 }, locs = { INVTYPE_CHEST = true, INVTYPE_ROBE = true } },
  { key = "wrist", slots = { 9 }, locs = { INVTYPE_WRIST = true } },
  { key = "hands", slots = { 10 }, locs = { INVTYPE_HAND = true } },
  { key = "waist", slots = { 6 }, locs = { INVTYPE_WAIST = true } },
  { key = "legs", slots = { 7 }, locs = { INVTYPE_LEGS = true } },
  { key = "feet", slots = { 8 }, locs = { INVTYPE_FEET = true } },
  { key = "finger", slots = { 11, 12 }, locs = { INVTYPE_FINGER = true } },
  { key = "trinket", slots = { 13, 14 }, locs = { INVTYPE_TRINKET = true } },
  { key = "mh", slots = { 16 }, locs = { INVTYPE_WEAPON = true, INVTYPE_WEAPONMAINHAND = true, INVTYPE_2HWEAPON = true } },
  { key = "oh", slots = { 17 }, locs = { INVTYPE_WEAPONOFFHAND = true, INVTYPE_SHIELD = true, INVTYPE_HOLDABLE = true, INVTYPE_WEAPON = true } },
  { key = "ranged", slots = { 18 }, locs = { INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true, INVTYPE_THROWN = true, INVTYPE_RELIC = true } },
}
ns.ITEM_GROUPS = GROUPS

-- Index des objets que la classe peut porter (reconstruit au changement de niveau, de date ou quand
-- le maniement de deux armes est appris)
-- Niveau à partir duquel une pièce s'obtient : le sien, ou celui que demande sa quête (22/12/2026 : 1 034 récompenses de
-- quête n'ont pas de niveau écrit, elles étaient proposées dès le niveau 1). Quête sans niveau connu : d'après la pièce,
-- dont le niveau d'objet dépasse d'environ 5 celui de la quête.
function ns.LevelToGet(d)
  local need = d.req or 1
  local q = ns.isStr(d.src) and d.src:match("^q:%-?%d*:(%d+)")
  -- (pas une quête, et rien d'écrit : le donjon 2 s'achète sans niveau requis, il passait pour une pièce de niveau 1 ; 23/12/2026)
  if not q then return need <= 1 and math.max(1, math.min(60, (d.ilvl or 0) - 5)) or need end
  local l = (ns.QUEST_ITEM_LEVELS or {})[tonumber(q)]
  if not l and need <= 1 then l = math.min(60, (d.ilvl or 0) - 5) end
  -- (une quête se fait jusqu'à une dizaine de niveaux au-dessus du sien : prise à 30, une quête de niveau 46 attend)
  return math.max(need, l or 1, math.min(60, (d.ilvl or 0) - 15))
end
function ns:WearableIndex()
  local p = self:PlayerInfo()
  local dw, today, pvp = self:CanDW(), ns.ContentToday(), self:PvPRank()
  local idx = self._wearable
  local prof = wearProfs()
  if idx and idx.level == p.level and idx.dw == dw and idx.today == today and idx.pvp == pvp and idx.prof == prof then return idx end
  idx = { prof = prof, level = p.level, dw = dw, today = today, pvp = pvp, byLoc = {} }
  local pre = not ns._noRawFilter
  for id, raw in pairs(ns.ITEMS_DB or {}) do
    local d = (not pre or rawMayWear(raw, p.class, p.level, id)) and ns.DBItem(id)
    -- Sans source dans les fichiers du jeu = rien à aller chercher (objet pas réellement obtenable)
    -- Objet JcJ dont le rang requis n'est pas atteint : pas « disponible maintenant »
    if d and d.loc and d.src ~= "" and not bareDrop(d) and self:CanWear(d) and ns.LevelToGet(d) <= p.level and self:IsOpen(d, today) and self:PvPRankRequired(d) <= pvp then
      local l = idx.byLoc[d.loc]
      if not l then l = {}; idx.byLoc[d.loc] = l end
      l[#l + 1] = d
    end
  end
  self._wearable = idx
  return idx
end

-- Base du classement : tout l'équipement du jeu sorti à ce jour que ta classe peut porter au niveau maximum
-- (sans tenir compte de ton niveau, de ton rang JcJ ni de ce que tu portes) : un classement fixe pour la spé
local function rankAdd(self, idx, id, raw)
  local d = (ns._noRawFilter or rawMayWear(raw, idx.class, idx.maxLvl, id)) and ns.DBItem(id)
  if d and d.loc and d.src ~= "" and not bareDrop(d) and self:CanWear(d, idx.maxLvl) and self:IsOpen(d, idx.today) then
    local l = idx.byLoc[d.loc]
    if not l then l = {}; idx.byLoc[d.loc] = l end
    l[#l + 1] = d
  end
end
local function newRankIndex()
  local _, class = UnitClass("player")
  return { prof = wearProfs(), today = ns.ContentToday(), class = class, maxLvl = (GetMaxPlayerLevel and GetMaxPlayerLevel()) or 60, byLoc = {} }
end
function ns:RankIndex()
  local today = ns.ContentToday()
  local _, class = UnitClass("player")
  local idx = self._rankIdx
  if idx and idx.today == today and idx.class == class and idx.prof == wearProfs() then return idx end
  idx = newRankIndex()
  for id, raw in pairs(ns.ITEMS_DB or {}) do rankAdd(self, idx, id, raw) end
  self._rankIdx = idx
  return idx
end

-- Classement d'un objet parmi tous les objets du jeu de son emplacement que tu peux porter et obtenir,
-- selon le score de ta spé (1 = le meilleur). Classements mis en cache par emplacement.
local RANK_GROUPS = {}
for _, gg in ipairs(GROUPS) do
  if gg.key ~= "mh" and gg.key ~= "oh" then RANK_GROUPS[#RANK_GROUPS + 1] = gg end
end
table.insert(RANK_GROUPS, { key = "2h", slots = { 16 }, locs = { INVTYPE_2HWEAPON = true } })
table.insert(RANK_GROUPS, { key = "mh", slots = { 16 }, locs = { INVTYPE_WEAPON = true, INVTYPE_WEAPONMAINHAND = true } })
table.insert(RANK_GROUPS, { key = "oh", slots = { 17 }, locs = { INVTYPE_WEAPONOFFHAND = true, INVTYPE_SHIELD = true, INVTYPE_HOLDABLE = true } })
local PAIRED = { finger = true, trinket = true }
local SLOT_LABEL = { ["2h"] = "Deux mains", head = "Tête", neck = "Cou", shoulder = "Épaules", back = "Dos", chest = "Torse", wrist = "Poignets",
  hands = "Mains", waist = "Taille", legs = "Jambes", feet = "Pieds", finger = "Anneaux", trinket = "Bijoux",
  mh = "Une main", oh = "Main gauche", ranged = "Distance" }
-- Butin de raid (zone de raid, ou contenu annoncé à une date) : jamais devancé d'office par une pièce d'avant raid
local function isRaidItem(d)
  if not d then return false end
  if ns.isStr(d.date) and d.date ~= "" then return true end
  local z = ns.isStr(d.src) and tonumber(d.src:match("^d:(%-?%d+):"))
  return z and ns.INSTANCES and ns.INSTANCES[z] == 2 or false
end
-- Récompense JcJ (vendeur d'honneur, source « p »)
local function isPvPItem(d) return d and ns.isStr(d.src) and d.src:sub(1, 1) == "p" or false end
ns.IsRaidItem = isRaidItem -- (module BiS)
-- Pièces mises en tête du classement d'une spé, avec la raison.
-- Les 28 spés que traitent les guides (BisConsensus.lua) : dans chaque emplacement, l'objet que le plus des 5 sources
-- de confiance mettent en premier (à égalité : le plus cité par les sources, puis le mieux placé dans leurs listes),
-- parmi ceux que le personnage peut porter et obtenir (camp, date d'ouverture) ; les deux premiers pour les anneaux et
-- les bijoux ; des ex aequo parfaits sont départagés par les poids de stats de la spé.
-- Variantes que les guides ne traitent pas (Fureur deux mains, Survie en mêlée, Givrefeu…) : pièces du set simulé par
-- WoWSims (BisData.lua).
-- Renvoie { [objet] = raison ou true }, et vrai pour un classement des sources.
local function headReason(v, nxt, tied)
  if tied then return "ex aequo entre les sources, départagé par les stats" end
  if not nxt or v[2] > nxt[2] then
    if v[2] >= 2 then return string.format("1er choix de %d sources sur %d", v[2], v[3]) end
    if v[2] == 1 then return string.format("1er choix d'une source sur %d", v[3]) end
  end
  return string.format("cité par %d sources sur %d", v[4], v[3])
end
-- Liste suivie (page Meilleur équipement, propre à chaque jeu de talents) : « pre » avant raid (par défaut, sans le butin
-- de raid), « raid » avec le butin de raid (BisConsensus.lua, BIS_RAID : WoWSims, Icy Veins, Method et Wowhead ; une spé sans liste de raid
-- est classée par ses poids de stats), « pvp » les récompenses JcJ de ta classe et les pièces de la liste JcJ de ForeverDB
-- (BIS_PVP, poids de stats JcJ propres au site, en attendant une vraie source JcJ ; choix du 18/12/2026), rangées par les
-- poids JcJ de ta spé (PVP_WEIGHTS), la tête de liste de ForeverDB en premier
local MODES = { raid = true, pvp = true }
function ns:BisMode()
  local t = self.db and self.db.bisMode
  local m = type(t) == "table" and t[self:TalentGroupKey()]
  return MODES[m] and m or "pre"
end
function ns:SetBisMode(m)
  if not self.db then return end
  if type(self.db.bisMode) ~= "table" then self.db.bisMode = {} end
  self.db.bisMode[self:TalentGroupKey()] = MODES[m] and m or nil
  self:InvalidateCaches("liste") -- (classements gardés par liste : seules les comparaisons sont refaites)
end
-- Classement des sources de la liste suivie pour une spé ; nil : pas de classement des sources
local function sourceRanking(key, mode)
  if mode == "pvp" then return ns.BIS_PVP and ns.BIS_PVP[key] end
  if mode == "raid" then return ns.BIS_RAID and ns.BIS_RAID[key] end
  return ns.BIS_CONSENSUS and ns.BIS_CONSENSUS[key]
end
ns.BisSourceRanking = function(_, key) return sourceRanking(key, ns:BisMode()) end
-- Objet cité pour cette spé ? Les autres (97 %) ne peuvent pas être en tête : inutile de chercher les pièces de tête
local cited = { pre = {}, raid = {}, pvp = {} }
local function mayHead(key, id)
  local mode = ns:BisMode()
  local s = cited[mode][key]
  if not s then
    local c = sourceRanking(key, mode)
    if c then
      s = {}
      for _, list in pairs(c) do for _, v in ipairs(list) do s[v[1]] = true end end
    elseif mode ~= "pre" then s = {}
    else s = ns.BIS_SETS and ns.BIS_SETS[key] or {} end
    cited[mode][key] = s
  end
  return s[id]
end
-- L'objet compte-t-il dans le choix suivi (gains, « du meilleur équipement », étoiles) ? Avant raid : pas le butin de raid.
-- JcJ : tout ce qui est hors raid, les récompenses JcJ et les pièces de la liste JcJ.
function ns:InGearMode(d, key)
  if self:IsBlocked(d.id) then return false end -- (objet écarté par le joueur)
  local mode = self:BisMode()
  return mode == "raid" or not isRaidItem(d) or (mode == "pvp" and (isPvPItem(d) or mayHead(key or self:GetProfileKey(), d.id))) or false
end
-- Mesure commune (fiche de guilde, historique : BestInGame et Progress avec « all ») : les objets écartés y gardent leur
-- place en tête, sinon en écarter un changerait l'avancement partagé. Classements gardés à part, sous « + ».
-- (rien d'écarté : les deux mesures sont les mêmes, rien n'est calculé deux fois)
function ns._CommonMeasure(on, fn, ...)
  if not on or ns._measure ~= "" or not (next(ns:Blocked()) or next(ns:BlockedSources())) then return fn(...) end
  ns._measure = "+"
  local ok, a = pcall(fn, ...)
  ns._measure = ""
  if not ok then error(a, 0) end
  return a
end
local function headSet(self, key)
  local mode = self:BisMode()
  local c = sourceRanking(key, mode)
  if not c then
    if mode ~= "pre" then return nil, false end -- (pas de liste de raid, ou JcJ : les poids de stats seuls)
    return ns.BIS_SETS and ns.BIS_SETS[key], false
  end
  local idx = self:RankIndex()
  local heads = idx.heads
  if not heads then heads = {}; idx.heads = heads end
  local s = heads[mode .. key .. ns._measure]
  if s then return s, true end
  local ids = idx.ids
  if not ids then
    ids = {}
    for _, l in pairs(idx.byLoc) do for _, d in ipairs(l) do ids[d.id] = true end end
    idx.ids = ids
  end
  s = {}
  local hands = {} -- [objet] = « mh » ou « oh » : en tête de cette main seulement ; « both » : des deux
  for g, list in pairs(c) do
    local k = PAIRED[g] and 2 or 1
    local function put(v, why)
      s[v[1]] = why
      if g == "mh" or g == "oh" then hands[v[1]] = hands[v[1]] and hands[v[1]] ~= g and "both" or g end
    end
    -- Objets que le personnage peut porter et obtenir, dans l'ordre des sources ; un objet que tu as écarté laisse sa place
    -- au suivant (25/12/2026)
    local ok = {}
    for _, v in ipairs(list) do if ids[v[1]] and (ns._measure ~= "" or not self:IsBlocked(v[1])) then ok[#ok + 1] = v end end
    local nxt = ok[k + 1]
    local last = ok[k]
    if last and nxt and nxt[5] == last[5] then
      -- Ex aequo à la dernière place en tête : les poids de stats de la spé départagent ces objets
      local r = last[5]
      local tied, keep = {}, {}
      for _, v in ipairs(ok) do
        if v[5] == r then tied[#tied + 1] = v elseif v[5] < r then keep[#keep + 1] = v end
      end
      local sc = {}
      for _, v in ipairs(tied) do
        sc[v] = tonumber((self:ScoreItem("wfo:" .. v[1], { profileKey = key, intrinsic = true }))) or 0
      end
      table.sort(tied, function(a, b) if sc[a] ~= sc[b] then return sc[a] > sc[b] end return a[1] < b[1] end)
      for _, v in ipairs(keep) do put(v, headReason(v, tied[1])) end
      for i = 1, k - #keep do if tied[i] then put(tied[i], headReason(tied[i], nil, true)) end end
    else
      for i = 1, k do if ok[i] then put(ok[i], headReason(ok[i], nxt)) end end
    end
  end
  heads[mode .. key .. ns._measure] = s
  idx.headHands = idx.headHands or {}
  idx.headHands[mode .. key .. ns._measure] = hands
  return s, true
end
-- Pièce en tête à cet emplacement ? Une arme à une main que les guides mettent en main gauche n'est pas leur choix pour la
-- main droite, et l'inverse (25/12/2026 : elle passait devant une meilleure arme de main droite). slot : 17 pour la main
-- gauche, la main droite sinon ; sans effet pour les autres objets. Le classement « Une main » garde les deux en tête :
-- seuls les gains, main par main, en dépendent.
local function headAt(self, key, id, slot)
  local head, sources = headSet(self, key)
  if not (head and head[id]) then return nil end
  local hand
  if sources then
    local h = self:RankIndex().headHands
    hand = h and h[self:BisMode() .. key .. ns._measure]
    hand = hand and hand[id]
  else
    local h = ns.BIS_SET_HANDS and ns.BIS_SET_HANDS[key] -- (set simulé : { main droite, main gauche })
    if h and h[1] ~= h[2] then hand = id == h[2] and "oh" or id == h[1] and "mh" or nil end
  end
  if hand and hand ~= "both" and (hand == "oh") ~= (slot == 17) then
    local d = ns.DBItem(id)
    if d and d.loc == "INVTYPE_WEAPON" then return nil end
  end
  return head[id]
end
-- Classement complet d'un groupe d'emplacements pour une spé (mis en cache)
local function groupList(self, g, key)
  -- Classement fixe : ne change qu'avec la spé, les poids ou le jour (contenu ouvert), pas avec ton équipement.
  -- Un classement gardé par spé : l'infobulle « toutes les spés » ne recalcule plus tout à chaque objet survolé.
  local wv, day = ns.WEIGHTS_SOURCE or "", ns.ContentToday()
  local all = self._slotRanks
  if not all or all.wv ~= wv or all.day ~= day then all = { wv = wv, day = day, byKey = {} }; self._slotRanks = all end
  local mode = self:BisMode()
  local ck = key .. "|" .. mode .. ns._measure
  local cache = all.byKey[ck]
  local w = self:GetWeights(key) -- (même table tant que les poids de la spé n'ont pas changé)
  if not cache or cache.w ~= w then cache = { key = key, wv = wv, day = day, w = w, groups = {} }; all.byKey[ck] = cache end
  local entry = cache.groups[g.key]
  if not entry then
    -- Valeur propre de chaque objet pour la spé : ne dépend pas du reste de l'équipement (toucher déjà porté,
    -- bonus d'ensemble), pour que le classement d'un objet reste le même quoi que tu portes
    local scores = {}
    local bis = headSet(self, key) or {}
    local idx = self:RankIndex()
    local seen = {}
    for l in pairs(g.locs) do
      for _, d in ipairs(idx.byLoc[l] or {}) do
        if not seen[d.id] then
          seen[d.id] = true
          -- (liste d'avant raid : sans le butin de raid)
          local raid = isRaidItem(d)
          local keep = self:InGearMode(d, key)
          local ref = "wfo:" .. d.id
          local before = ns._Passing(ref) -- (sa valeur est gardée dans ce classement : pas une deuxième fois dans les notes)
          local sc = keep and self:ScoreItem(ref, { profileKey = key, intrinsic = true })
          ns._Passing(before)
          if ns.isNum(sc) then
            local x = { id = d.id, s = sc } -- (bis et raid seulement quand c'est vrai : moins de mémoire)
            if bis[d.id] then x.bis = true end
            if raid then x.raid = true end
            scores[#scores + 1] = x
          end
        end
      end
    end
    -- Pièces mises en tête pour cette spé (choix des sources de confiance, ou set simulé par WoWSims pour une
    -- variante que les guides ne traitent pas) : elles valent au moins la meilleure autre pièce de l'emplacement
    -- (liste de raid : butin de raid compris).
    local bestPre = 0
    for _, x in ipairs(scores) do if not x.bis and (mode ~= "pre" or not x.raid) and x.s > bestPre then bestPre = x.s end end
    for _, x in ipairs(scores) do if x.bis and x.s < bestPre + 0.1 then x.s = bestPre + 0.1 end end
    table.sort(scores, function(a, b) if a.s ~= b.s then return a.s > b.s end return a.id < b.id end) -- (à égalité : toujours le même ordre)
    entry = { list = scores, bestPre = bestPre }
    cache.groups[g.key] = entry
  end
  return entry
end
-- Après la connexion : classement préparé en plusieurs images au lieu d'une seule (à-coup de plusieurs dizaines de ms).
-- Une fenêtre ouverte avant la fin calcule aussitôt ce qui lui manque. « done » est appelé à la fin.
local WARM_ITEMS = 500 -- fiches d'objets lues par image, au plus
local WARM_RANK_MS = 8 -- … et jamais plus de 8 ms d'affilée (24/12/2026 : avec les variantes des objets à enchantement
-- aléatoire, 500 fiches frôlaient 30 ms sur une machine occupée)
local rankClock = debugprofilestop or function() return 0 end
-- Travail qui a besoin du classement (fenêtre du donjon à la connexion dans une instance) : attend qu'il soit dressé au
-- fil des images, au lieu de tout lire d'un coup dans une seule image (à-coup de plus de 40 ms). Une tâche par image.
local rankWaiters
function ns:AfterRankIndex(fn)
  if self._rankIdx or not rankWaiters then return fn() end
  rankWaiters[#rankWaiters + 1] = fn
end
local function wakeRankWaiters()
  local w = rankWaiters
  rankWaiters = nil
  for i, fn in ipairs(w or {}) do C_Timer.After(0.05 * i, function() pcall(fn) end) end
end
function ns:WarmRanks(done)
  local db, id, g, idx = ns.ITEMS_DB or {}, nil, 0, newRankIndex()
  rankWaiters = rankWaiters or {}
  local inst, zones = ns._InstanceWarm, {} -- (les donjons et leur butin, dans la même lecture : Instances.lua)
  local function step()
    if g == 0 then
      local t0 = rankClock()
      for n = 1, WARM_ITEMS do
        if n % 25 == 0 and rankClock() - t0 > WARM_RANK_MS then break end
        local raw
        id, raw = next(db, id)
        if id == nil then
          g = 1
          if not self._rankIdx then self._rankIdx = idx end -- (dressé au fil des images)
          if inst then inst.done(zones) end
          wakeRankWaiters()
          break
        end
        pcall(rankAdd, self, idx, id, raw)
        if inst then pcall(inst.add, zones, id, raw) end
      end
    elseif g == 1 then pcall(self.RankIndex, self); g = 2
    elseif g == 2 then pcall(self.WearableIndex, self); g = 2.5
    elseif g == 2.5 then
      -- (la tête de liste de la spé, lue une fois pour tous les groupes : dans sa propre image, sinon elle s'ajoutait
      -- au premier groupe classé, 30 ms d'un coup, 24/12/2026)
      local ok, key = pcall(self.GetProfileKey, self)
      if ok then pcall(headSet, self, key) end
      g = 3
    elseif RANK_GROUPS[g - 2] then
      -- (un groupe d'emplacements par image : deux à la fois faisaient 28 ms avec les variantes, 24/12/2026)
      local ok, key = pcall(self.GetProfileKey, self)
      if ok then pcall(groupList, self, RANK_GROUPS[g - 2], key) end
      g = g + 1
    else return done() end
    C_Timer.After(0, step)
  end
  step()
end
-- Comparaisons à ton équipement préparées quelques-unes par image : la progression du jour et la fiche de guilde, qui
-- regardent tous les objets du jeu, les trouvent déjà faites. « done » est appelé à la fin, quoi qu'il arrive.
local WARM_COMPARE = 200 -- comparaisons par image, au plus
local WARM_MS = 8 -- … et jamais plus de 8 ms d'affilée : l'image reste fluide, que la liste soit courte ou longue
local warmClock = debugprofilestop or function() return 0 end
function ns:WarmCompare(done)
  local key, ids = self:GetProfileKey(), {}
  for loc, l in pairs(self:WearableIndex().byLoc) do
    if loc ~= "INVTYPE_WEAPON" then for _, d in ipairs(l) do ids[#ids + 1] = d.id end end -- (armes à une main : comparées à part, main par main)
  end
  local i, gen = 0, self.valGen
  local function step()
    -- (équipement changé entre-temps, ou combat : inutile de continuer)
    if i >= #ids or self.valGen ~= gen or (InCombatLockdown and InCombatLockdown()) then return done() end
    local started = warmClock()
    for n = 1, WARM_COMPARE do
      i = i + 1
      if not ids[i] then break end
      pcall(self.CompareToEquipped, self, "wfo:" .. ids[i], key)
      if n % 10 == 0 and warmClock() - started > WARM_MS then break end
    end
    C_Timer.After(0, step)
  end
  step()
end
-- Groupe et classement de l'emplacement d'un objet
local function groupEntry(self, link, key)
  local loc = ns.GetEquipLoc(link)
  if not ns.isStr(loc) or loc == "" then return nil end
  if loc == "INVTYPE_ROBE" then loc = "INVTYPE_CHEST" end
  -- Classements séparés pour que les scores soient comparables : armes à deux mains entre elles,
  -- armes à une main (main droite) entre elles, main gauche entre elles
  local g
  for _, gg in ipairs(RANK_GROUPS) do if gg.locs[loc] then g = gg; break end end
  if not g then return nil end
  return g, groupList(self, g, key)
end
-- Valeur de classement d'un objet pour une spé : sa valeur propre, et pour une pièce mise en tête (choix des
-- sources ou set WoWSims), au moins la meilleure autre pièce hors raid de son emplacement
function ns:RankScore(link, key)
  key = key or self:GetProfileKey()
  local sc = self:ScoreItem(link, { profileKey = key, intrinsic = true })
  if not ns.isNum(sc) then return nil end
  local id = ns.GetItemID(link)
  local head = id and mayHead(key, id) and headSet(self, key)
  if head and head[id] then
    local _, e = groupEntry(self, link, key)
    if e and sc < e.bestPre + 0.1 then sc = e.bestPre + 0.1 end
  end
  return sc
end
-- Valeur plancher d'une pièce mise en tête, nil sinon : juste au-dessus de la meilleure autre pièce, comptée dans les
-- mêmes conditions qu'elle (opts : emplacement, toucher déjà au plafond). Avec la valeur brute des autres, son gain était
-- gonflé : +241 % pour les Gantelets diablosaures, la suivante à +104 % (22/12/2026)
function ns:BisFloor(link, key, opts)
  key = key or self:GetProfileKey()
  local id = ns.GetItemID(link)
  if not (id and mayHead(key, id) and headAt(self, key, id, opts and opts.slot)) then return nil end
  local _, e = groupEntry(self, link, key)
  if not e then return nil end
  if not opts then return e.bestPre + 0.1 end
  local best = 0
  for _, x in ipairs(e.list) do
    -- (rangées par valeur brute, que les conditions ne font que baisser : rien de mieux plus loin)
    if not x.bis or x.id ~= id and not headAt(self, key, x.id, opts.slot) then
      if x.s <= best then break end
      local s = self:ScoreItem("wfo:" .. x.id, { slot = opts.slot, replacedHit = opts.replacedHit, replacedExp = opts.replacedExp, profileKey = key })
      if ns.isNum(s) and s > best then best = s end
    end
  end
  return best + 0.1
end

-- Pièce mise en tête du classement de cette spé (choix des sources ou set WoWSims)
function ns:IsRankBis(id, key)
  local head = headSet(self, key or self:GetProfileKey())
  return (id and head and head[id]) and true or false
end
-- Pièce d'un set simulé par WoWSims, pour une variante classée par la simulation (que les guides ne traitent pas)
function ns:IsSimBis(id, key)
  key = key or self:GetProfileKey()
  if self:BisMode() ~= "pre" then return false end
  if ns.BIS_CONSENSUS and ns.BIS_CONSENSUS[key] then return false end
  return (ns.BIS_SETS and ns.BIS_SETS[key] and ns.BIS_SETS[key][id]) and true or false
end
-- Pourquoi une pièce est en tête du classement (« 1er choix de 4 sources sur 5 », « cité par 3 sources sur 5 »,
-- « simulation WoWSims »…), nil sinon
local RAID_WHY = { wowsims = "set de raid simulé par WoWSims", ["icy-veins-raid"] = "liste de raid d'Icy Veins", ["method-raid"] = "liste de raid de Method" }
function ns:BisReason(id, key)
  key = key or self:GetProfileKey()
  local head, sources = headSet(self, key)
  local why = id and head and head[id]
  if not why then return nil end
  -- Liste de raid d'une seule source : son nom plutôt que « 1er choix d'une source sur 1 »
  local rs = self:BisMode() == "raid" and ns.BIS_RAID_SOURCES and ns.BIS_RAID_SOURCES[key]
  if rs and #rs == 1 then return RAID_WHY[rs[1]] or "liste de raid de Wowhead" end
  if self:BisMode() == "pvp" and sources then return "liste PvP de ForeverDB" end
  return sources and why or "simulation WoWSims"
end

-- Pour quelles classes et spés un objet compte parmi les cinq premiers d'avant raid, d'après le classement des sources
-- (BisConsensus.lua, 28 spés) : { { class = "HUNTER", spec = "Précision" (nil : toutes les spés de la classe), rank = 1 }, … },
-- ta classe d'abord puis par rang, ou nil. Rang parmi les objets que ton camp peut obtenir aujourd'hui et dont la source est
-- connue, comme le rang affiché pour ta spé (une trouvaille du monde garde le sien sans décaler les autres) ; les deux premiers
-- anneaux et bijoux forment la meilleure paire, ils sont tous deux BiS ; ex aequo entre les sources : même rang.
-- Ta spé du moment, si les guides ne la traitent pas (Survie en mêlée…) : BiS d'après la simulation WoWSims.
local BIS_DEPTH = 5
-- Par liste (« pre » avant raid, « raid ») : { [objet] = { spé, emplacement, … } , [classe] = nombre de spés classées },
-- fait au premier objet survolé
local bisIdx = {}
local function bisSetup(which, src)
  local bisIndex, bisSpecN = {}, {}
  bisIdx[which] = { bisIndex, bisSpecN }
  for key, groups in pairs(src or {}) do
    local p = ns.PROFILES[key]
    if p then
      bisSpecN[p.class] = (bisSpecN[p.class] or 0) + 1
      for g, list in pairs(groups) do
        for _, v in ipairs(list) do
          local t = bisIndex[v[1]]
          if not t then t = {}; bisIndex[v[1]] = t end
          t[#t + 1] = key; t[#t + 1] = g
        end
      end
    end
  end
end
-- « Précision », « Farouche (ours) » : la précision entre parenthèses seulement quand deux spés classées ont le même nom,
-- ou pour une variante que les guides ne traitent pas
local function bisSpecName(key)
  local p = ns.PROFILES[key]
  local full = p.name:match("–%s*(.+)$") or p.name
  local base, detail = full:match("^(.-)%s*%(([^,)]*)")
  if not base then return full end
  local same = not ns.BIS_CONSENSUS[key]
  for k in pairs(ns.BIS_CONSENSUS) do
    local o = ns.PROFILES[k]
    if k ~= key and o and o.class == p.class and (o.name:match("–%s*(.+)$") or ""):match("^(.-)%s*%(") == base then same = true end
  end
  return same and (base .. " (" .. detail .. ")") or base
end
-- which : « raid » pour les listes qui comptent le butin de raid (palier 1), « pvp » pour la liste JcJ, sinon celles d'avant raid
function ns:BisSpecs(id, which)
  -- (« pvp » : la liste JcJ, 26/12/2026, « ajouter le pvp » dans l'infobulle)
  which = (which == "raid" or which == "pvp") and which or "pre"
  local SRC = which == "raid" and ns.BIS_RAID or which == "pvp" and ns.BIS_PVP or ns.BIS_CONSENSUS
  if not (id and SRC) then return nil end
  if not bisIdx[which] then bisSetup(which, SRC) end
  local bisIndex, bisSpecN = bisIdx[which][1], bisIdx[which][2]
  local active = self:GetProfileKey()
  -- (le set d'avant raid, quelle que soit la liste suivie : en mode raid, du butin de raid était dit « Pré-raid »)
  local variant = which == "pre" and not ns.BIS_CONSENSUS[active] and ns.PROFILES[active]
    and ns.BIS_SETS and ns.BIS_SETS[active] and ns.BIS_SETS[active][id] and not isRaidItem(ns.DBItem(id))
  local at = bisIndex[id]
  if not at and not variant then return nil end
  local fac, today = self:PlayerInfo().faction or 0, ns.ContentToday()
  local sig = fac .. "|" .. tostring(today) .. "|" .. tostring(active) .. "|" .. which
  local all = self._bisSpecs or {}
  self._bisSpecs = all
  local cache = all[which]
  if not cache or cache.sig ~= sig then cache = { sig = sig }; all[which] = cache end
  if cache[id] ~= nil then return cache[id] or nil end
  local function open(item, sourced)
    local d = ns.DBItem(item)
    return d and not (sourced and d.src == "") and (d.fac == 0 or fac == 0 or d.fac == fac) and self:IsOpen(d, today)
  end
  -- (21/12/2026, « une arme d'hast bis pour chaman ») Jamais une classe qui ne peut pas porter l'objet : d'après la base, et
  -- d'après le type d'arme que le jeu donne à cet instant
  local rec, liveSub = ns.DBItem(id), nil
  if rec and rec.cls == 2 and C_Item and C_Item.GetItemInfoInstant then
    local okI, _, _, _, _, _, c, sub = pcall(C_Item.GetItemInfoInstant, id)
    liveSub = okI and c == 2 and ns.isNum(sub) and sub or nil
  end
  local function wearable(key)
    local class = ns.PROFILES[key].class
    return ns.ClassCanWear(rec, class, 60) and (not liveSub or (WEAPON_OK[class] or {})[liveSub]) and true or false
  end
  local ranks = {} -- [spé] = rang
  if at and open(id) then
    for i = 1, #at, 2 do
      local key, g = at[i], at[i + 1]
      local list, mine = SRC[key][g], nil
      for _, v in ipairs(list) do if v[1] == id then mine = v[5] end end
      local r = 1
      for _, v in ipairs(list) do if v[5] < mine and open(v[1], true) then r = r + 1 end end
      if PAIRED[g] and r == 2 then r = 1 end
      if r <= BIS_DEPTH and wearable(key) and (not ranks[key] or r < ranks[key]) then ranks[key] = r end
    end
  end
  -- Une classe dont toutes les spés ont l'objet au même rang : une seule ligne
  local n, same = {}, {}
  for key, r in pairs(ranks) do
    local c = ns.PROFILES[key].class
    n[c] = (n[c] or 0) + 1
    if same[c] == nil then same[c] = r elseif same[c] ~= r then same[c] = false end
  end
  local out, done = {}, {}
  for key, r in pairs(ranks) do
    local c = ns.PROFILES[key].class
    if same[c] and n[c] > 1 and n[c] == bisSpecN[c] then
      if not done[c] then done[c] = true; out[#out + 1] = { class = c, rank = r } end
    else out[#out + 1] = { class = c, spec = bisSpecName(key), rank = r, key = key } end
  end
  if variant then out[#out + 1] = { class = ns.PROFILES[active].class, spec = bisSpecName(active), rank = 1, key = active } end
  local mineC = self:PlayerInfo().class
  table.sort(out, function(a, b)
    if (a.class == mineC) ~= (b.class == mineC) then return a.class == mineC end
    if a.rank ~= b.rank then return a.rank < b.rank end
    if a.class ~= b.class then return a.class < b.class end
    return (a.spec or "") < (b.spec or "")
  end)
  cache[id] = #out > 0 and out or false
  return cache[id] or nil
end
function ns:SlotRank(link, key)
  key = key or self:GetProfileKey()
  local g, entry = groupEntry(self, link, key)
  if not g then return nil end
  -- Avant raid et JcJ : le butin de raid n'y a pas de rang (sauf, en JcJ, les pièces de la liste de ForeverDB)
  local d = ns.DBItem(ns.GetItemID(link))
  if d and not self:InGearMode(d, key) then return nil end
  local scores = entry.list
  if #scores == 0 then return nil end
  local mine = self:RankScore(link, key)
  if not ns.isNum(mine) then return nil end
  local id = ns.GetItemID(link)
  local rank, total, inList = 1, #scores, false
  for _, x in ipairs(scores) do
    if x.id == id then inList = true
    elseif x.s > mine + 0.05 then rank = rank + 1 end
  end
  if not inList then total = total + 1 end
  -- Anneaux et bijoux se portent par deux : les deux meilleurs forment la meilleure paire et sont tous deux 1ers
  -- (la 2e bague d'un set WoWSims n'apparaît plus « 2e »)
  local pair = false
  if PAIRED[g.key] and rank <= 2 then rank, pair = 1, true end
  return rank, total, SLOT_LABEL[g.key] or "", scores[1], pair
end

-- Groupe de classement d'un objet (« finger », « 2h », « mh »…), ou nil
function ns:RankGroupKey(link)
  local g = groupEntry(self, link, self:GetProfileKey())
  return g and g.key or nil
end

-- Meilleurs objets du jeu par emplacement pour une spé (onglet « Top équipement ») :
-- { { key, label, items = { { id, score, rank, bis, raid } … } } … }, dans l'ordre des emplacements
-- n : nombre d'objets par emplacement (nombre, ou table { [groupe] = nombre } avec n.default)
function ns:SlotTop(n, key)
  n = n or 5
  key = key or self:GetProfileKey()
  local out = {}
  for _, g in ipairs(RANK_GROUPS) do
    local e = groupList(self, g, key)
    local items = {}
    local limit = type(n) == "table" and (n[g.key] or n.default or 5) or n
    local useful = 0
    for _, x in ipairs(e.list) do if x.s >= 0.05 then useful = useful + 1 else break end end
    for _, x in ipairs(e.list) do
      if x.s < 0.05 then break end -- sans intérêt pour cette spé
      -- Même rang que l'infobulle (SlotRank) : 1 + objets nettement meilleurs ; paire d'anneaux / bijoux = 1ers
      local r = 1
      for _, y in ipairs(e.list) do if y.s > x.s + 0.05 then r = r + 1 else break end end
      local pair = false
      if PAIRED[g.key] and r <= 2 then r, pair = 1, true end
      items[#items + 1] = { id = x.id, score = x.s, rank = r, bis = x.bis, raid = x.raid, pair = pair }
      if #items >= limit then break end
    end
    if #items > 0 then out[#out + 1] = { key = g.key, label = SLOT_LABEL[g.key] or g.key, total = #e.list, useful = useful, items = items } end
  end
  return out
end

-- Les choix d'un emplacement dans l'ordre de l'onglet BiS (29/12/2026, « pourquoi selon l'onglet les bis ne sont pas les
-- mêmes ? ») : d'abord ce que citent les guides, dans leur ordre (le tableau de l'onglet BiS s'il est chargé, complément
-- compris), puis le reste d'après les stats de la spé. Gardé avec le classement de l'emplacement.
local function choiceOrder(self, g, key)
  local e = groupList(self, g, key)
  local mode = self:BisMode()
  local sig = tostring(ns.valGen) .. (ns.BisBoard and "b" or "")
  if e.order and e.orderSig == sig then return e end
  local at = {}
  for _, x in ipairs(e.list) do at[x.id] = x end
  local lead, guide = {}, {}
  local okB, b = false, nil
  if ns.BisBoard then okB, b = pcall(ns.BisBoard, key, mode) end
  if okB and type(b) == "table" and type(b.rows) == "table" then
    for _, r in ipairs(b.rows) do
      if r.slot == g.key and not r.extra then
        for _, it in ipairs(r.items or {}) do lead[#lead + 1] = it.id; if b.from ~= "stats" and not it.fill then guide[it.id] = true end end
      end
    end
  else
    local c = sourceRanking(key, mode)
    local l = {}
    for _, v in ipairs(c and c[g.key] or {}) do l[#l + 1] = v end
    table.sort(l, function(a, c2) if a[5] ~= c2[5] then return a[5] < c2[5] end return a[1] < c2[1] end)
    for _, v in ipairs(l) do lead[#lead + 1] = v[1]; guide[v[1]] = true end
  end
  local order, pos = {}, {}
  for _, id in ipairs(lead) do
    if at[id] and not pos[id] then order[#order + 1] = at[id]; pos[id] = #order end
  end
  for _, x in ipairs(e.list) do
    if x.s < 0.05 then break end -- sans intérêt pour cette spé
    if not pos[x.id] then order[#order + 1] = x; pos[x.id] = #order end
  end
  e.order, e.pos, e.guide, e.orderSig = order, pos, guide, sig
  return e
end
-- Même forme que SlotTop ; rank : la place dans cet ordre (anneaux et bijoux : les deux premiers forment la paire) ;
-- guide : cité par les guides. Dès que les guides traitent la spé, eux seuls comptent (29/12/2026, « il ne faut garder
-- que celle des guides et non au poids des stats ») : rien d'après les stats, et pas d'emplacement qu'ils ne citent pas.
-- Une spé sans guide garde le classement d'après ses stats. 2e retour : la spé a des guides.
function ns:SlotChoices(n, key)
  n = n or 5
  key = key or self:GetProfileKey()
  local es, guides = {}, false
  for i, g in ipairs(RANK_GROUPS) do
    es[i] = choiceOrder(self, g, key)
    if next(es[i].guide) then guides = true end
  end
  local out = {}
  for gi, g in ipairs(RANK_GROUPS) do
    local e = es[gi]
    local items = {}
    for i, x in ipairs(e.order) do
      if #items >= n then break end
      local gd = e.guide[x.id] or false
      if gd or not guides then
        local pair = PAIRED[g.key] and i <= 2
        items[#items + 1] = { id = x.id, score = x.s, rank = pair and 1 or i, bis = x.bis, raid = x.raid, pair = pair, guide = gd }
      end
    end
    if #items > 0 then out[#out + 1] = { key = g.key, label = SLOT_LABEL[g.key] or g.key, total = #e.list, items = items } end
  end
  return out, guides
end
-- Place d'un objet dans cet ordre (nil : pas classé) ; 2e retour : il forme la paire ; 3e : cité par les guides
function ns:ChoiceRank(link, key)
  key = key or self:GetProfileKey()
  local g = groupEntry(self, link, key)
  if not g then return nil end
  local e, id = choiceOrder(self, g, key), ns.GetItemID(link) or 0
  local p = e.pos[id]
  if not p then return nil end
  local pair = PAIRED[g.key] and p <= 2
  return pair and 1 or p, pair or false, e.guide[id] or false
end

-- Meilleures pièces d'une classe et d'une spé pour une tranche de niveaux sous le maximum (23/12/2026, « Pour un level 30 ? ») :
-- les listes BiS sont faites pour le niveau 60. { { key, label, list = { { d, s }, … } }, … }, du meilleur au moins bon.
function ns:LevelTop(class, key, lo, hi)
  local ck = table.concat({ class, key, lo, hi, tostring(self.valGen), ns.ContentToday() }, "#")
  local c = self._levelTop
  if c and c.ck == ck then return c.out end
  local base = self:GetWeights(key, true) -- (pas encore adaptés à ton niveau : ils le sont à « hi », une seule fois)
  local w = ns._WeightsAt(key, hi, base) or base
  local by, today = {}, ns.ContentToday()
  for id, raw in pairs(ns.ITEMS_DB or {}) do
    local d = (ns._noRawFilter or rawMayWear(raw, class, hi, id)) and ns.DBItem(id)
    if d and d.loc and d.src ~= "" and not bareDrop(d) and ns.ClassCanWear(d, class, hi) and self:IsOpen(d, today) then
      local lvl = ns.LevelToGet(d)
      local fac = self:PlayerInfo().faction
      if lvl >= lo and lvl <= hi and (d.fac == 0 or fac == 0 or d.fac == fac) then
        local vb = ns.VariantBest and ns.VariantBest(self, d.id, key, w)
        local s = self:StatsScore(vb and vb.merged or d.stats, key, w, d)
        if s >= 0.05 then by[d.loc] = by[d.loc] or {}; table.insert(by[d.loc], { d = d, s = s }) end
      end
    end
  end
  local out = {}
  for _, g in ipairs(RANK_GROUPS) do
    local list = {}
    for loc in pairs(g.locs) do for _, x in ipairs(by[loc] or {}) do list[#list + 1] = x end end
    table.sort(list, function(a, b) if a.s ~= b.s then return a.s > b.s end return a.d.id < b.d.id end)
    if #list > 0 then out[#out + 1] = { key = g.key, label = SLOT_LABEL[g.key] or g.key, list = list } end
  end
  self._levelTop = { ck = ck, out = out }
  return out
end

-- Pour chaque emplacement : jusqu'à « n » objets meilleurs que l'équipement porté, du plus grand gain au plus petit
-- (seulement les objets du choix suivi, avant raid, raid ou JcJ ; all : tout ce que tu peux porter, butin de raid compris)
function ns:BestInGame(n, key, all) return ns._CommonMeasure(all, ns._BestInGame, self, n, key, all) end
local BEST_MAX = 200 -- pièces gardées par emplacement : la comparaison est faite une fois, chaque page en prend ce qu'il lui faut
function ns:_BestInGame(n, key, all)
  n = math.min(n or 3, BEST_MAX)
  key = key or self:GetProfileKey()
  -- Cache par spé : l'avancement envoyé à la guilde se calcule pour la spé principale, le guide pour la spé active
  local cache, ck = self._bestInGame, key .. "#" .. n .. (all and "+" or "")
  local idx = self:WearableIndex() -- refait au changement de niveau, de jour, de rang JcJ ou avec l'ambidextrie
  if not (cache and cache.gen == self.valGen and cache.idx == idx) then
    cache = { gen = self.valGen, idx = idx }; self._bestInGame = cache
  end
  if cache[ck] then return cache[ck] end
  if n < BEST_MAX then
    local res = {}
    for i, r in ipairs(self:_BestInGame(BEST_MAX, key, all)) do
      local top = {}
      for k = 1, math.min(n, #r.list) do top[k] = r.list[k] end
      res[i] = { group = r.group, list = top, skipped = r.skipped }
    end
    cache[ck] = res
    return res
  end
  local e = self:Equipped()
  local worn = {}
  for _, l in pairs(e.links) do local id = ns.GetItemID(l); if id then worn[id] = true end end
  local res = {}
  -- Style d'armes de la spé (même règle que le meilleur set des sacs, Optimizer.lua). Laissé de côté tant que les deux
  -- armes ne sont pas apprises, et quand une spé à bouclier ou à deux armes porte une arme à deux mains (plus aucune
  -- arme ne serait proposée)
  local twoHanded = e.links[16] and ns.TWOH_LOCS[ns.GetEquipLoc(e.links[16]) or ""]
  local style = ns.PROFILES[key] and ns.PROFILES[key].weapons
  if (style == "dw" and not self:CanDW()) or (style ~= "2h" and twoHanded) then style = nil end
  local takenUnique -- objet unique proposé en tête pour la main droite : pas proposé aussi pour la main gauche
  for _, g in ipairs(GROUPS) do
    local list = {}
    local allLocked = true
    for _, sl in ipairs(g.slots) do if not self:IsLocked(sl) then allLocked = false end end
    for loc in pairs(g.locs) do
      -- Main gauche : rien à proposer seul quand une arme à deux mains est portée (le groupe « mh » la compare)
      local skip = allLocked or (g.key == "oh" and twoHanded) or (g.key == "oh" and loc == "INVTYPE_WEAPON" and not self:CanDW())
      if style == "2h" then skip = skip or g.key == "oh" or (g.key == "mh" and not ns.TWOH_LOCS[loc])
      elseif style == "shield" then skip = skip or (g.key == "mh" and ns.TWOH_LOCS[loc]) or (g.key == "oh" and loc ~= "INVTYPE_SHIELD")
      elseif style == "dw" then
        skip = skip or (g.key == "mh" and ns.TWOH_LOCS[loc]) or (g.key == "oh" and loc ~= "INVTYPE_WEAPON" and loc ~= "INVTYPE_WEAPONOFFHAND")
      end
      if not skip then
        for _, d in ipairs(idx.byLoc[loc] or {}) do
          -- (« all » : la mesure commune à tous, fiche de guilde et historique : les objets écartés y comptent toujours,
          -- écarter un objet ne doit pas gonfler ton avancement partagé ; InGearMode les retire de tes conseils)
          if not worn[d.id] and (all or self:InGearMode(d, key)) and not (g.key == "oh" and d.unique and d.id == takenUnique) then
            local ref = "wfo:" .. d.id
            local new, old
            if loc == "INVTYPE_WEAPON" then
              -- arme à une main : comparée à l'arme de l'emplacement du groupe (main droite ou main gauche)
              local sl = g.slots[1]
              local cur = e.links[sl]
              new = (self:ScoreItem(ref, { slot = sl, replacedHit = self:HitOf(cur), replacedExp = self:ExpOf(cur), profileKey = key }) or 0) + self:SetDelta(ref, { sl }, key)
              old = cur and (self:ScoreItem(cur, { slot = sl, replacedHit = self:HitOf(cur), replacedExp = self:ExpOf(cur), profileKey = key }) or 0) or 0
            else
              new, old = self:CompareToEquipped(ref, key)
            end
            -- (moins d'un demi pour cent : pareil, pas une amélioration ; la page écrivait « +0% »)
            if new and new - (old or 0) > 0.05 and not (old and old > 0 and (new - old) / old < 0.005) then
              list[#list + 1] = { d = d, s = new, gain = new - (old or 0), pct = self:GainPct(new - (old or 0), old, key) }
            end
          end
        end
      end
    end
    table.sort(list, function(a, b) return a.gain > b.gain end)
    local top = {}
    for _, x in ipairs(list) do
      top[#top + 1] = x
      if #top >= n then break end
    end
    if g.key == "mh" and top[1] and top[1].d.unique then takenUnique = top[1].d.id end
    -- Groupe sans objet à comparer : emplacement(s) verrouillé(s), ou main gauche avec une arme à deux mains (portée, ou
    -- voulue par la spé)
    res[#res + 1] = { group = g, list = top, skipped = allLocked or (g.key == "oh" and (twoHanded or style == "2h")) or nil }
  end
  cache[ck] = res
  return res
end
