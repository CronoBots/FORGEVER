-- Rendre un buff : détection, choix du sort, bouton préparé (en vue ou par le nom), combat, raid, une seule fois par personne
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
local F = MockFrame
F.SetAttribute = function(s, k, v) assert(not COMBAT, "attribut changé en combat : " .. k); rawset(s, "_a", rawget(s, "_a") or {}); s._a[k] = v end
F.GetAttribute = function(s, k) return (rawget(s, "_a") or {})[k] end
local T = 1000; GetTime = function() return T end
InCombatLockdown = function() return COMBAT and true or false end
local CLASS = "PRIEST"
UnitClass = function() return CLASS, CLASS, CLASS == "PRIEST" and 5 or 1 end
local NAMES = { [1243] = "Mot de pouvoir : Robustesse", [10938] = "Mot de pouvoir : Robustesse", [14752] = "Esprit divin", [976] = "Protection contre l'Ombre", [21562] = "Prière de robustesse", [1126] = "Marque du fauve" }
C_Spell = C_Spell or {}
C_Spell.GetSpellName = function(id) return NAMES[id] end
C_Spell.GetSpellSubtext = function(id) return id == 10938 and "Rang 6" or "Rang 1" end
local BOOK = { 1243, 10938, 14752 }
C_SpellBook = C_SpellBook or {}
C_SpellBook.GetNumSpellBookSkillLines = function() return 1 end
C_SpellBook.GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = #BOOK } end
C_SpellBook.GetSpellBookItemInfo = function(i) return { spellID = BOOK[i], name = NAMES[BOOK[i]] } end
local WHO = { ["Player-1-A"] = { "Thalya", "Vertefeuille", "DRUID" }, ["Player-1-B"] = { "Kern", "Duroc", "WARRIOR" } }
UnitNameFromGUID = function(g) if WHO[g] then return WHO[g][1], WHO[g][2] end end
GetPlayerInfoByGUID = function(g) if WHO[g] then return WHO[g][3], WHO[g][3], "", "", 0, WHO[g][1] end end
local TOKEN, HAS = {}, {}
UnitTokenFromGUID = function(g) return TOKEN[g] end
C_UnitAuras = C_UnitAuras or {}
C_UnitAuras.GetAuraDataBySpellName = function(u, n) return HAS[u .. n] and { name = n } or nil end
local CASTER
C_UnitAuras.GetAuraCasterGUID = function() return CASTER end
local RAID = false
IsInRaid = function() return RAID end
FireEvent("PLAYER_LOGIN"); for _ = 1, 20 do RunTimers() end
for _, k in ipairs({ "returnBuff" }) do ns:SetConfort(k, true) end; RunTimers() -- (nouveautés, coupées au départ)
FireEvent("SPELLS_CHANGED")
T = T + 60
local function buff(guid, name, dur)
  CASTER = guid
  FireEvent("UNIT_AURA", "player", { addedAuras = { { auraInstanceID = 7, name = name or "Marque du fauve", duration = dur or 1800, expirationTime = T + (dur or 1800), isHelpful = true, icon = 136078 } } })
end
local function B() return _G.FORGEVERRendre end
local function win() return _G.WFOLieux_rendre end
local function text(fs) return ((fs:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

check("aucune fenêtre avant un buff", not win())
buff("Player-1-A", "Soin rapide", 12)
check("un buff court ne compte pas", not win())
buff("Player-1-A")
check("la fenêtre s'ouvre", win() and win():IsShown() and B() and B():IsShown())
check("son nom entier", text(win().who) == "Thalya Vertefeuille", text(win().who))
check("ce qu'on t'a donné", text(win().got):find("Marque du fauve", 1, true))
check("hors de vue : le jeu la cible le temps du sort", B():GetAttribute("type1") == "macro" and B():GetAttribute("macrotext") == "/cleartarget\n/targetexact Thalya Vertefeuille\n/cast [@target,help,nodead] Mot de pouvoir : Robustesse\n/targetlasttarget", B():GetAttribute("macrotext"))
TOKEN["Player-1-A"] = "nameplate3"
B():GetScript("PreClick")(B())
check("en vue : droit sur elle", B():GetAttribute("type1") == "spell" and B():GetAttribute("unit") == "nameplate3" and B():GetAttribute("spell") == "Mot de pouvoir : Robustesse" and B():GetAttribute("macrotext") == nil)
HAS["nameplate3Prière de robustesse"] = true
B():GetScript("PreClick")(B())
check("elle a déjà la version de groupe : le suivant", B():GetAttribute("spell") == "Esprit divin", B():GetAttribute("spell"))
HAS["nameplate3Esprit divin"] = true
ns._ReturnUpdate()
check("elle a tout : plus rien à proposer", not win():IsShown() and not B():IsShown() and B():GetAttribute("type1") == nil)

-- Guerrier : l'Esprit ne lui sert pas
HAS = {}
buff("Player-1-B", "Cri")
HAS = {}; TOKEN["Player-1-B"] = "target"
check("un guerrier : Robustesse", win():IsShown() and (function() B():GetScript("PreClick")(B()); return B():GetAttribute("spell") == "Mot de pouvoir : Robustesse" end)())
HAS["targetMot de pouvoir : Robustesse"] = true
ns._ReturnUpdate()
check("jamais l'Esprit pour un guerrier", not win():IsShown())
HAS = {}

-- Deux personnes, puis le sort part
buff("Player-1-A"); buff("Player-1-B")
check("deux personnes : +1", text(win().right):find("+1", 1, true), text(win().right))
FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-0", 10938)
check("le même sort lancé sans ce bouton ne compte pas", win():IsShown() and text(win().who) == "Thalya Vertefeuille", text(win().who))
B():GetScript("PreClick")(B())
FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 10938)
check("rendu : à la suivante", win():IsShown() and text(win().who) == "Kern Duroc", text(win().who))
FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", 99999)
check("un autre sort ne compte pas", win():IsShown())
B():GetScript("PreClick")(B())
FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3", 10938)
check("rendu : la fenêtre se ferme", not win():IsShown() and not B():IsShown())
buff("Player-1-A")
check("une seule fois toutes les cinq minutes", not win():IsShown())
T = T + 301; buff("Player-1-A")
check("cinq minutes après : de nouveau", win():IsShown())
T = T + 26; ns._ReturnUpdate()
check("sans réponse, elle s'en va", not win():IsShown())

-- Combat et raid
T = T + 400; buff("Player-1-B")
check("rouverte", win():IsShown())
FireEvent("PLAYER_REGEN_DISABLED"); COMBAT = true
check("combat : cachée et désarmée", not win():IsShown() and not B():IsShown() and B():GetAttribute("type1") == nil)
buff("Player-1-A")
check("rien pendant le combat", not win():IsShown())
COMBAT = false; FireEvent("PLAYER_REGEN_ENABLED")
RAID = true; T = T + 400; buff("Player-1-A")
check("rien en raid", not win():IsShown())
RAID = false
ns:SetConfort("returnBuff", false); T = T + 400; buff("Player-1-A")
check("réglage coupé : rien", not win():IsShown())
ns:SetConfort("returnBuff", true); CLASS = "WARRIOR"; buff("Player-1-A")
check("une classe sans buff à donner : rien", not win():IsShown())
print(fails == 0 and "TOUT EST BON" or (fails .. " échec(s)"))
os.exit(fails == 0 and 0 or 1)
