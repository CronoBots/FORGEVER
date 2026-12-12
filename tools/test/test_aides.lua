-- Petites aides (ConfortAides.lua) : invocation, résurrection, champ de bataille, guilde, respiration, bouton de l'objet
-- de quête. Coupées au départ pour ce qui répond à la place du joueur ; Maj maintenu laisse toujours la main.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARLOCK", level = 60, faction = "Horde", name = "Drakotan" }
NOW = 1000
local TICK = {}
C_Timer.NewTicker = function(_, fn) local t = { fn = fn }; function t:Cancel() self.off = true end TICK[#TICK + 1] = t; return t end
local function RunTickers(n) for _ = 1, n do NOW = NOW + 1; for _, t in ipairs({ unpack(TICK) }) do if not t.off then t.fn(t) end end end end
function GetTime() return NOW end
local COMBAT, SHIFT, BUSY, KIND, DEAD, GHOST, FALL = false, false, {}, "none", false, false, false
InCombatLockdown = function() return COMBAT end
UnitAffectingCombat = function(u) if u == "player" then return COMBAT end return BUSY[u] or false end
IsShiftKeyDown = function() return SHIFT end
IsInInstance = function() return KIND ~= "none", KIND end
UnitIsDead = function() return DEAD end
UnitIsGhost = function() return GHOST end
IsFalling = function() return FALL end
local DID, HID = {}, {}
local function did(n) local c = DID[n] or 0; DID[n] = 0; return c end
local function act(n) return function() DID[n] = (DID[n] or 0) + 1 end end
-- Les fenêtres du jeu ne sont jamais fermées par l'addon (le jeu s'en charge) : toute fermeture est notée
StaticPopup_Hide = function(w) HID[w] = true end
AcceptResurrect, RepopMe, DeclineGuild = act("res"), act("repop"), act("guild")
GetCorpseRecoveryDelay = function() return DELAY or 0 end
local LEFT, TELEPORT = 120, true
PlayerCanTeleport = function() return TELEPORT end
C_SummonInfo = { ConfirmSummon = function() DID.summon = (DID.summon or 0) + 1; LEFT = 0 end, GetSummonConfirmTimeLeft = function() return LEFT end,
  GetSummonConfirmSummoner = function() return "Tirel" end, GetSummonConfirmAreaName = function() return "Cœur du Magma" end }
local SELF = {}
C_DeathInfo = { GetSelfResurrectOptions = function() return SELF end }
GuildInviteFrame = MockFrame.new("GuildInviteFrame"); StaticPopupSpecial_Hide = function(f) HID.special = true; f:Hide() end
local AIR
GetMirrorTimerProgress = function(t) return t == "BREATH" and AIR or 0 end
local SOUNDS = 0
PlaySound = function() SOUNDS = SOUNDS + 1 end
-- Objets de quête : journal
local LOG, DIST, TRACKED = {}, {}, nil
BLOB = nil
C_Minimap = C_Minimap or {}; C_Minimap.IsInsideQuestBlob = function(q) return q == BLOB end
C_QuestLog.GetTitleForQuestID = function(q) return "Quête " .. q end
C_QuestLog.GetNumQuestLogEntries = function() return #LOG end
C_QuestLog.GetQuestIDForLogIndex = function(i) return LOG[i] and LOG[i].quest end
C_QuestLog.GetLogIndexForQuestID = function(q) for i, e in ipairs(LOG) do if e.quest == q then return i end end end
C_QuestLog.IsComplete = function(q) for _, e in ipairs(LOG) do if e.quest == q then return e.done or false end end end
C_QuestLog.GetDistanceSqToQuest = function(q) return DIST[q], DIST[q] ~= nil end
GetQuestLogSpecialItemInfo = function(i) local e = LOG[i]; if e and e.item then return "|cffffffff|Hitem:" .. e.item .. "::::|h[Objet]|h|r", 134400 + e.item, e.n or 0, e.late or false end end
GetQuestLogSpecialItemCooldown = function() return 990, 30, 1 end
C_SuperTrack = { GetSuperTrackedQuestID = function() return TRACKED end }
local F = MockFrame
F.SetAttribute = function(s, k, v) assert(not COMBAT, "attribut changé en combat"); local t = rawget(s, "_attr") or {}; s._attr = t; t[k] = v end
F.SetAlpha = function(s, v) s._alpha = v end
F.SetCooldown = function(s, a, b) s._cd = { a, b } end

ns = LoadAddon("FORGEVER")
local SAID = {}
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
ns.Notice = function(m) SAID[#SAID + 1] = m end
local function said() local s = table.concat(SAID, " / "); SAID = {}; return s end
local n = 0
local function check(m, c, got) if not c then error("ÉCHEC : " .. m .. " (" .. tostring(got) .. ")", 2) end n = n + 1 end

-- Coupées au départ : rien ne se fait tout seul
FireEvent("RESURRECT_REQUEST", "Aline"); FireEvent("CONFIRM_SUMMON", 0, false); FireEvent("GUILD_INVITE_REQUEST", "Bob", "Les Vendeurs"); KIND = "pvp"; DEAD = true; FireEvent("PLAYER_DEAD"); RunTimers()
check("coupées au départ", did("res") + did("summon") + did("guild") + did("repop") == 0 and said() == "")
KIND, DEAD = "none", false
for _, k in ipairs({ "autoSummon", "autoRes", "autoRelease", "guildDecline" }) do ns:SetConfort(k, true) end

-- Invocation
FireEvent("CONFIRM_SUMMON", 0, false); RunTimers()
check("invocation acceptée", did("summon") == 1 and not HID.CONFIRM_SUMMON); local s = said(); check("message", s == "Invocation de Tirel acceptée : Cœur du Magma", s)
LEFT, COMBAT = 120, true; FireEvent("CONFIRM_SUMMON", 0, false); RunTimers(); check("en combat : elle attend", did("summon") == 0)
COMBAT = false; RunTickers(1); check("fin du combat : acceptée", did("summon") == 1)
LEFT, SHIFT = 120, true; FireEvent("CONFIRM_SUMMON", 0, false); RunTimers(); RunTickers(1); check("Maj : à toi", did("summon") == 0); SHIFT = false
FireEvent("CONFIRM_SUMMON", 0, true); RunTimers(); check("quitter la zone de départ : à toi", did("summon") == 0); said()

-- Résurrection
FireEvent("RESURRECT_REQUEST", "Aline"); s = said(); check("résurrection acceptée", did("res") == 1 and not HID.RESURRECT_NO_TIMER and s == "Résurrection de Aline acceptée", s)
BUSY.Aline = true; FireEvent("RESURRECT_REQUEST", "Aline"); check("en plein combat : à toi", did("res") == 0); BUSY.Aline = nil
DELAY = 30; FireEvent("RESURRECT_REQUEST", "Aline"); check("délai du jeu respecté", did("res") == 0); DELAY = 0
SHIFT = true; FireEvent("RESURRECT_REQUEST", "Aline"); check("Maj : à toi", did("res") == 0); SHIFT = false

-- Champ de bataille
DEAD = true; FireEvent("PLAYER_DEAD"); RunTimers(); check("dehors : rien", did("repop") == 0)
KIND = "party"; FireEvent("PLAYER_DEAD"); RunTimers(); check("donjon : rien", did("repop") == 0)
KIND = "arena"; FireEvent("PLAYER_DEAD"); RunTimers(); check("arène : rien", did("repop") == 0)
KIND = "pvp"; FireEvent("PLAYER_DEAD"); RunTimers(); check("champ de bataille : libéré", did("repop") == 1)
SELF = { { optionType = 1 } }; FireEvent("PLAYER_DEAD"); RunTimers(); check("pierre d'âme : à toi", did("repop") == 0); SELF = {}
KIND, DEAD = "none", false

-- Guilde
GuildInviteFrame:Show(); FireEvent("GUILD_INVITE_REQUEST", "Bob", "Les Vendeurs"); RunTimers(); s = said()
check("invitation de guilde refusée (sa fenêtre laissée au jeu)", did("guild") == 1 and not HID.special and s == "Invitation de guilde refusée : Bob (Les Vendeurs)", s)

-- Respiration (allumée au départ)
AIR = 60000; FireEvent("MIRROR_TIMER_START", "BREATH", 60000, 60000, -1, 0, "Respiration"); RunTickers(1)
check("assez d'air : rien", not ns._Aides.red() and SOUNDS == 0)
AIR = 19500; RunTickers(1); s = said(); check("20 secondes", ns._Aides.red():IsShown() and SOUNDS == 1 and s == "Plus que 20 secondes d'air", s)
AIR = 15000; RunTickers(2); check("une seule fois", SOUNDS == 1 and said() == "")
AIR = 9800; RunTickers(1); s = said(); check("10 secondes", SOUNDS == 2 and s == "Plus que 10 secondes d'air", s)
FireEvent("MIRROR_TIMER_START", "BREATH", 9800, 60000, 10, 0, "Respiration"); check("à la surface : fini", not ns._Aides.red():IsShown())
AIR = 8000; FireEvent("MIRROR_TIMER_START", "BREATH", 8000, 60000, -1, 0, "Respiration"); check("replongée", ns._Aides.red():IsShown() and SOUNDS == 3)
FireEvent("MIRROR_TIMER_STOP", "BREATH"); check("arrêt", not ns._Aides.red():IsShown()); said()
FireEvent("MIRROR_TIMER_START", "FATIGUE", 5000, 60000, -1, 0, "Fatigue"); check("autre jauge : rien", not ns._Aides.red():IsShown())
ns:SetConfort("breathAlert", false); FireEvent("MIRROR_TIMER_START", "BREATH", 8000, 60000, -1, 0, "Respiration"); check("coupée", not ns._Aides.red():IsShown())

-- Objet de quête
local function go() FireEvent("QUEST_LOG_UPDATE"); RunTimers() return ns._Aides.button() end
local b = go(); check("aucun objet : pas de bouton", not b or not b:IsShown())
LOG = { { quest = 10 }, { quest = 11, item = 501, n = 3 }, { quest = 12, item = 502 } }; DIST = { [11] = 4e6, [12] = 250000 }
b = go(); check("loin de tout : pas de bouton (signalé le 11/12/2026)", not b or not b:IsShown())
TRACKED = 11; b = go(); check("… même pour la quête suivie", not b or not b:IsShown()); TRACKED = nil
DIST = { [11] = 900, [12] = 400 }
b = go(); check("le plus proche", b:IsShown() and b._attr.item == "item:502" and b._attr.type1 == "item" and b._attr.useOnKeyDown == false, b._attr.item)
check("recharge", b.cd._cd[2] == 30)
TRACKED = 11; b = go(); check("la quête suivie d'abord", b._attr.item == "item:501" and b.count._text == "3", b._attr.item)
COMBAT = true; TRACKED = nil; go(); check("en combat : le bouton ne change pas", b._attr.item == "item:501")
COMBAT = false; FireEvent("PLAYER_REGEN_ENABLED"); RunTimers(); check("après le combat", b._attr.item == "item:502", b._attr.item)
LOG[3].done = true; b = go(); check("quête finie : l'autre objet", b._attr.item == "item:501")
LOG[3].late = true; b = go(); check("objet encore utile une fois finie", b._attr.item == "item:502"); LOG[3].late, LOG[3].done = nil, nil
check("nom de la quête dessous", b.name._text == "Quête 12", b.name._text)
DIST[12] = 200 ^ 2; DIST[11] = nil; b = go(); check("il reste tant que tu n'es pas vraiment reparti", b:IsShown() and b._attr.item == "item:502")
DIST[12] = 230 ^ 2; b = go(); check("reparti : il disparaît", not b:IsShown())
BLOB = 12; RunTickers(1); RunTimers(); check("dans la zone de la quête : il revient tout seul", b:IsShown()); BLOB = nil
DIST = { [11] = 900, [12] = 400 }; b = go()
check("touche du jeu", (_G["BINDING_NAME_CLICK FORGEVERObjetQuete:LeftButton"] or "") ~= "")
-- Fenêtre du donjon affichée au même endroit : le bouton se pose à côté, sans perdre la place que tu as choisie
do
  local saved, pts = ns.db.confortPos and ns.db.confortPos.objetQuete, nil
  local old, oCenter, oPoint = WFODungeonFrame, b.GetCenter, b.SetPoint
  WFODungeonFrame = CreateFrame("Frame"); WFODungeonFrame:Show()
  WFODungeonFrame.GetLeft = function() return 800 end; WFODungeonFrame.GetRight = function() return 1130 end
  WFODungeonFrame.GetTop = function() return 600 end; WFODungeonFrame.GetBottom = function() return 150 end
  local cx, cy = 942, 190
  b.GetCenter = function() return cx, cy end
  b.SetPoint = function(_, p, _, rp, x, y) pts = { p, rp, x, y }; if rp == "BOTTOMLEFT" then cx, cy = x, y end end
  go(); check("sur la fenêtre du donjon : posé à côté", b:IsShown() and pts and pts[2] == "BOTTOMLEFT" and pts[3] == 705 and pts[4] == 190)
  pts = nil; go(); check("à côté : il ne bouge plus", pts == nil)
  check("ta place reste gardée", (ns.db.confortPos and ns.db.confortPos.objetQuete) == saved)
  WFODungeonFrame, b.GetCenter, b.SetPoint = old, oCenter, oPoint
end
ns:SetConfort("questItem", false); RunTimers(); check("coupé", not b:IsShown())
print("OK : petites aides (" .. n .. " points)")
