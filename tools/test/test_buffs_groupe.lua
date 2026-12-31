-- Buffs des autres joueurs (30/12/2026, « en raid ou donjon, si un des buffs utiles pour la classe jouée n'est pas actif,
-- avoir un rappel pour demander au joueur qui peut le faire ») : une carte par buff qui manque quand un joueur du groupe
-- peut le lancer, un clic lui écrit en privé, jamais deux fois de suite ; liste à cocher, bénédiction préférée.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 60, faction = "Alliance", name = "Drakotan" }
NOW = 1000
function GetTime() return NOW end
COMBAT = false
InCombatLockdown = function() return COMBAT end
function MockFrame:SetAttribute(k, v) rawset(self, "_attr", rawget(self, "_attr") or {}); self._attr[k] = v end
local SPELLS = { [1243] = "Mot de pouvoir : Robustesse", [21562] = "Prière de robustesse", [1126] = "Marque du fauve", [21849] = "Don du fauve",
  [1459] = "Intelligence des Arcanes", [23028] = "Illumination des Arcanes", [19740] = "Bénédiction de puissance", [25782] = "Bénédiction de puissance supérieure",
  [19742] = "Bénédiction de sagesse", [25894] = "Bénédiction de sagesse supérieure", [20217] = "Bénédiction des rois", [25898] = "Bénédiction des rois supérieure",
  [14752] = "Esprit divin", [27681] = "Prière d'esprit", [976] = "Protection contre l'ombre", [27683] = "Prière de protection contre l'ombre", [467] = "Epines" }
C_Spell = { GetSpellName = function(id) return SPELLS[id] end, GetSpellSubtext = function() return "Rang 1" end, GetSpellTexture = function() return 1 end }
Enum.SpellBookSpellBank = { Player = 0, Pet = 1 }
C_SpellBook = { GetNumSpellBookSkillLines = function() return 0 end, GetSpellBookSkillLineInfo = function() return nil end, GetSpellBookItemInfo = function() return nil end,
  HasPetSpells = function() return 0 end, IsSpellKnown = function() return false end }
local AURAS = {}
C_UnitAuras = { GetAuraDataByIndex = function(_, i) local n = AURAS[i]; return n and { name = n, expirationTime = NOW + 1500, duration = 1800 } or nil end }
C_Minimap = { GetNumTrackingTypes = function() return 0 end }
UnitIsDeadOrGhost = function() return false end
UnitOnTaxi = function() return false end
C_Map.GetBestMapForUnit = function() return 1411 end
C_Map.GetMapInfo = function() return { parentMapID = 0 } end
local KIND = "party"
IsInInstance = function() return KIND ~= "none", KIND end
-- Le groupe : [unité] = { classe, prénom, nom }
local GROUP, RAID = {}, false
IsInRaid = function() return RAID end
IsInGroup = function() return next(GROUP) ~= nil end
local ME = "WARRIOR"
function UnitClass(u) if u == "player" then return ME, ME end local g = GROUP[u]; if g then return g[1], g[1] end end
function UnitName(u) if u == "player" then return "Drakotan", "Garrett" end local g = GROUP[u]; if g then return g[2], g[3] end end
UnitIsUnit = function(a, b) return a == b end
UnitIsConnected = function(u) return not (GROUP[u] and GROUP[u].off) end
UnitIsVisible = function(u) return not (GROUP[u] and GROUP[u].far) end
local SENT = {}
C_ChatInfo = C_ChatInfo or {}
C_ChatInfo.SendChatMessage = function(text, channel, _, to) SENT[#SENT + 1] = { text, channel, to } end
local function pass(s)
  local stop = NOW + s
  while true do
    local best
    for i, t in ipairs(TIMERS) do if t.t <= stop and (not best or t.t < TIMERS[best].t) then best = i end end
    if not best then break end
    local t = table.remove(TIMERS, best)
    NOW = math.max(NOW, t.t); t.fn()
  end
  NOW = stop
end

ns = LoadAddon("FORGEVER")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); pass(5)
local notices = {}
ns.Notice = function(t) notices[#notices + 1] = t end
ns:SetConfort("buffReminder", true); pass(2)
local cards = ns._BuffCards()
local function showing()
  local out, n = {}, 0
  for _, c in ipairs(cards) do if c:IsShown() and c.e then out[c.e.key] = c; n = n + 1 end end
  return out, n
end
local function look() FireEvent("GROUP_ROSTER_UPDATE"); pass(1) end
local FORT, MARK, INTEL, MIGHT, WISDOM, KINGS = "ask:1243", "ask:1126", "ask:1459", "ask:19740", "ask:19742", "ask:20217"

check("réglage allumé au départ, sous le rappel de buffs", ns.ConfortRow("buffAsk").def == true and ns.ConfortRow("buffAsk").parent == "buffReminder")
local keys = {}
for _, e in ipairs(ns._BuffAskEntries()) do keys[e.key] = e end
check("guerrier : robustesse, marque, puissance et rois cochés ; ni intelligence ni sagesse proposées",
  keys[FORT].on and keys[MARK].on and keys[MIGHT].on and keys[KINGS].on and not keys[INTEL] and not keys[WISDOM])
check("… épines et protection contre l'ombre proposées, pas cochées", keys["ask:467"] and not keys["ask:467"].on and keys["ask:976"] and not keys["ask:976"].on)

-- Seul : rien
look()
check("sans groupe : aucune carte", select(2, showing()) == 0)
-- Un prêtre dans le groupe : la robustesse manque
GROUP = { party1 = { "PRIEST", "Anya", "Maulray" }, party2 = { "ROGUE", "Tom", "Pouce" } }
look()
local s, n = showing()
check("prêtre dans le groupe, robustesse absente : une carte", n == 1 and s[FORT] ~= nil, n)
check("… qui nomme le buff et le joueur à qui demander", s[FORT] and s[FORT].name:GetText() == "Mot de pouvoir : Robustesse" and s[FORT].sub:GetText():find("Anya", 1, true) ~= nil, s[FORT] and s[FORT].sub:GetText())
check("pas de druide ni de paladin : ni marque ni bénédiction demandées", not s[MARK] and not s[KINGS])
local _, secures = ns._BuffCards()
local sec = 0
for _, b in pairs(secures) do if b:IsShown() then sec = sec + 1 end end
check("aucun bouton de sort posé dessus : ce n'est pas ton sort", sec == 0, sec)
-- Clic droit : ignorer, sans message
check("rien n'a été écrit sans clic", #SENT == 0)
-- Clic : un message privé au prêtre, par son nom complet
s[FORT]._scripts.OnClick(s[FORT], "LeftButton"); pass(1)
check("clic : un message privé au prêtre", #SENT == 1 and SENT[1][2] == "WHISPER" and SENT[1][3] == "Anya Maulray" and SENT[1][1]:find("Mot de pouvoir : Robustesse", 1, true) ~= nil, SENT[1] and SENT[1][3])
check("… dit à l'écran, et la carte se range le temps qu'il le lance", #notices >= 1 and notices[#notices]:find("Anya", 1, true) ~= nil and showing()[FORT] == nil, #notices)
pass(50); look()
s = showing()
check("toujours absent après 45 s : la carte revient", s[FORT] ~= nil)
ns._BuffAsk.sent[FORT].t = NOW - 5
local before = #notices
s[FORT]._scripts.OnClick(s[FORT], "LeftButton")
check("demandé il y a un instant au même joueur : pas de deuxième message, c'est dit", #SENT == 1 and #notices == before + 1 and notices[#notices]:find("Anya", 1, true) ~= nil, #SENT)
ns._BuffAsk.sent[FORT] = nil
-- En combat ou jeu restreint : rien n'est envoyé
COMBAT = true
s[FORT]._scripts.OnClick(s[FORT], "LeftButton")
check("en combat : pas de message, c'est dit", #SENT == 1 and #notices == before + 2, #SENT)
COMBAT = false
-- Le buff arrive (version de groupe) : la carte s'en va
AURAS = { "Prière de robustesse" }; FireEvent("UNIT_AURA", "player"); pass(1)
check("prière de robustesse reçue : plus de carte", showing()[FORT] == nil)
-- Joueur déconnecté : personne à qui demander
AURAS = {}; GROUP.party1.off = true; look()
check("le prêtre est déconnecté : pas de carte", showing()[FORT] == nil)
GROUP.party1.off = nil
-- Hors instance : rien (lieux par défaut : donjon et raid)
KIND = "none"; look()
check("dehors : aucune carte", select(2, showing()) == 0)
check("lieux par défaut : en donjon et en raid", ns._BuffFilter.text(FORT):find("donjon", 1, true) ~= nil and ns._BuffFilter.fits(FORT, 2) and ns._BuffFilter.fits(FORT, 4) and not ns._BuffFilter.fits(FORT, 1) and not ns._BuffFilter.fits(FORT, 8))
KIND = "raid"; RAID = true
-- Raid : deux paladins, trois bénédictions cochées possibles → deux attendues, la préférée d'abord
GROUP = { raid1 = { "PALADIN", "Uther", "Clair" }, raid2 = { "PALADIN", "Tirion", false }, raid3 = { "DRUID", "Hamuul", "Rune", far = true }, raid4 = { "DRUID", "Malfu", "Rage" } }
look()
s, n = showing()
check("raid : marque du fauve demandée au druide à portée de vue", s[MARK] ~= nil and s[MARK].e.who.first == "Malfu", s[MARK] and s[MARK].e.who.first)
check("deux paladins : deux bénédictions demandées, pas trois", (s[MIGHT] and 1 or 0) + (s[KINGS] and 1 or 0) == 2 and n == 3, n)
ns.ConfortChar().buffs[MIGHT] = false; look()
s, n = showing()
check("puissance décochée : il ne reste que les rois", s[KINGS] ~= nil and not s[MIGHT] and n == 2, n)
ns.ConfortChar().buffs[MIGHT] = nil
GROUP.raid2 = nil; look()
s, n = showing()
check("un seul paladin : une seule bénédiction demandée", (s[MIGHT] and 1 or 0) + (s[KINGS] and 1 or 0) == 1, n)
check("… la puissance d'abord", s[MIGHT] ~= nil)
ns.ConfortChar().buffAskFirst = KINGS; look()
s = showing()
check("rois choisie comme préférée : c'est elle qui est demandée", s[KINGS] ~= nil and not s[MIGHT])
AURAS = { "Bénédiction de puissance supérieure" }; FireEvent("UNIT_AURA", "player"); pass(1)
s = showing()
check("le paladin a posé la puissance : sa bénédiction est donnée, plus rien à lui demander", not s[KINGS] and not s[MIGHT])
AURAS = {}
-- Un paladin ne se demande pas ses propres buffs ; un mage se voit proposer la sagesse
ME = "PALADIN"
local pk = {}
for _, e in ipairs(ns._BuffAskEntries()) do pk[e.key] = e end
check("paladin : aucune bénédiction à demander, l'intelligence oui", not pk[KINGS] and not pk[MIGHT] and not pk[WISDOM] and pk[INTEL] and pk[INTEL].on)
ME = "WARRIOR"
-- (31/12/2026, seconde vérification) Chaque bénédiction à un paladin différent ; celle qu'on vient de demander occupe le sien
do
  local GUIDS = { player = "Player-0", raid1 = "Player-1", raid2 = "Player-2", raid4 = "Player-4" }
  local oG = UnitGUID
  UnitGUID = function(u) return GUIDS[u] end
  local function fresh() for k in pairs(ns._BuffAsk.sent) do ns._BuffAsk.sent[k] = nil end; SENT = {}; pass(70); look() end
  ns.ConfortChar().buffAskFirst = nil
  GROUP = { raid1 = { "PALADIN", "Uther", "Clair" }, raid2 = { "PALADIN", "Tirion", "Fordring" } }
  fresh()
  local s = showing()
  check("deux paladins : chaque carte nomme le sien", s[MIGHT] and s[KINGS] and s[MIGHT].e.who.full ~= s[KINGS].e.who.full, s[MIGHT] and s[MIGHT].e.who.full)
  s[MIGHT]._scripts.OnClick(s[MIGHT], "LeftButton"); pass(1)
  s = showing()
  check("la première demandée : la seconde reste, pour l'autre paladin", not s[MIGHT] and s[KINGS] and s[KINGS].e.who.full == "Tirion Fordring", s[KINGS] and s[KINGS].e.who.full)
  s[KINGS]._scripts.OnClick(s[KINGS], "LeftButton"); pass(1)
  check("un message à chacun", #SENT == 2 and SENT[1][3] == "Uther Clair" and SENT[2][3] == "Tirion Fordring", SENT[2] and SENT[2][3])
  GROUP.raid2 = nil; fresh()
  s = showing(); s[MIGHT]._scripts.OnClick(s[MIGHT], "LeftButton"); pass(1); look()
  s = showing()
  check("un seul paladin, déjà sollicité : rien d'autre à lui demander", not s[KINGS] and not s[MIGHT] and #SENT == 1, #SENT)
  -- Le jeu dit qui a posé la bénédiction reçue : on demande à l'autre
  GROUP.raid2 = { "PALADIN", "Tirion", "Fordring" }
  local oA = C_UnitAuras.GetAuraDataByIndex
  C_UnitAuras.GetAuraDataByIndex = function(_, i) if i == 1 then return { name = "Bénédiction de puissance", expirationTime = NOW + 1500, duration = 1800, sourceUnit = "raid1" } end end
  fresh(); s = showing()
  check("Uther a déjà posé la sienne : c'est à Tirion qu'on demande", s[KINGS] and s[KINGS].e.who.full == "Tirion Fordring", s[KINGS] and s[KINGS].e.who.full)
  -- … Uther déconnecté depuis : sa bénédiction n'occupe pas Tirion
  local oConn = UnitIsConnected
  UnitIsConnected = function(u) return u ~= "raid1" end
  fresh(); s = showing()
  check("celui qui l'a posée est déconnecté : l'autre paladin est sollicité", s[KINGS] and s[KINGS].e.who.full == "Tirion Fordring" and not s[MIGHT], s[KINGS] and s[KINGS].e.who.full)
  UnitIsConnected = function(u) return u ~= "raid2" end
  fresh(); s = showing()
  check("lui seul reste, il a déjà donné : rien à demander", not s[KINGS] and not s[MIGHT])
  UnitIsConnected = oConn
  C_UnitAuras.GetAuraDataByIndex = oA
  -- Rien ne manque : le groupe n'est même pas lu
  for i = 1, 40 do GROUP["raid" .. i] = GROUP["raid" .. i] or { "ROGUE", "V" .. i, false } end
  AURAS = { "Bénédiction de puissance", "Bénédiction des rois", "Prière de robustesse", "Don du fauve" }
  fresh()
  local calls, oC = 0, UnitClass
  UnitClass = function(u) if u ~= "player" then calls = calls + 1 end return oC(u) end
  ns._CheckBuffs()
  check("tout est là : aucun des 40 joueurs n'est lu", calls == 0, calls)
  AURAS = {}; calls = 0; ns._CheckBuffs()
  check("il manque des buffs : le groupe est lu une seule fois", calls == 40, calls)
  UnitClass = oC
  -- Réponses cachées par le jeu (instance) : jamais testées, aucune erreur
  local SECRET = setmetatable({}, { __eq = function() error("valeur secrète") end })
  local oS, oV, oN, oD = issecretvalue, UnitIsVisible, UnitIsConnected, UnitIsDeadOrGhost
  issecretvalue = function(v) return v == nil and false or rawequal(v, SECRET) end
  UnitIsVisible = function() return SECRET end; UnitIsConnected = function() return SECRET end
  UnitIsDeadOrGhost = function(u) if u == "player" then return false end return SECRET end
  fresh(); s = showing()
  check("réponses cachées : le joueur reste joignable, les cartes sont là", s[MIGHT] ~= nil and s[KINGS] ~= nil)
  local g1 = ns._BuffAsk.giver("PALADIN")
  check("… et une réponse cachée ne le dit ni mort ni hors de vue", g1 and g1.score == 3, g1 and g1.score)
  issecretvalue, UnitIsVisible, UnitIsConnected, UnitIsDeadOrGhost = oS, oV, oN, oD
  -- Une panne de cette aide ne fige pas le reste
  local oR, logged = IsInRaid, 0
  local oL = ns.LogError; ns.LogError = function() logged = logged + 1 end
  IsInRaid = function() error("panne") end
  local okC = pcall(ns._CheckBuffs)
  check("une panne ici : notée, et tes propres rappels continuent", okC and logged == 1, logged)
  IsInRaid, ns.LogError = oR, oL
  -- Noms cachés en plein combat, le jeu ne répond pas sort par sort : dès que tes buffs changent, on ne prétend plus rien
  GROUP = { raid1 = { "PRIEST", "Anya", "Maulray" } }; AURAS = {}; fresh()
  check("avant le combat : robustesse absente", showing()[FORT] ~= nil)
  C_UnitAuras.GetAuraDataByIndex = function(_, i) error("caché") end
  C_UnitAuras.GetPlayerAuraBySpellID = function() return nil end
  FireEvent("PLAYER_REGEN_DISABLED"); COMBAT = true; pass(0.1)
  check("le combat commence : la carte reste", showing()[FORT] ~= nil)
  FireEvent("UNIT_AURA", "player"); pass(1.5)
  check("tes buffs ont changé : la carte se range, on ne sait plus", showing()[FORT] == nil)
  COMBAT = false; C_UnitAuras.GetAuraDataByIndex = oA; C_UnitAuras.GetPlayerAuraBySpellID = nil; FireEvent("PLAYER_REGEN_ENABLED"); pass(1.5)
  check("fin du combat, toujours absente : la carte revient", showing()[FORT] ~= nil)
  UnitGUID = oG
  GROUP = { raid1 = { "PALADIN", "Uther", "Clair" }, raid4 = { "DRUID", "Malfu", "Rage" } }; fresh()
end
-- Réglage coupé : plus rien
ns._BuffAskEntries(); ns:SetConfort("buffAsk", false); pass(2); look()
check("réglage coupé : aucune carte à demander", select(2, showing()) == 0)
ns:SetConfort("buffAsk", true); pass(2); look()
check("rallumé : de retour", select(2, showing()) >= 1)
-- Fenêtre de choix : les buffs à demander y sont, avec leur classe
ns:ShowBuffChoice()
check("fenêtre de choix : ouverte sans erreur avec les buffs à demander", FORGEVERBuffChoice ~= nil and FORGEVERBuffChoice:IsShown())
print(fails == 0 and "BUFFS DU GROUPE OK" or (fails .. " échec(s)"))
if fails > 0 then os.exit(1) end
