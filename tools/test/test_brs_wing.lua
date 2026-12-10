-- Pic Rochenoire : la fenêtre du donjon montre la bonne partie (demandé le 10/12/2026 : « je suis dans la partie
-- supérieure » alors qu'elle montrait l'inférieure, faute de boss croisé). Le jeu n'a qu'une carte pour les deux
-- parties : la partie se reconnaît à ses occupants (monstres propres à chaque partie, dès leur barre de vie) et, en
-- groupe de plus de 5, d'emblée à la taille du groupe. Les boss de chaque partie restent séparés.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local clean = function(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
INSIDE, ZONE, INAME, GROUP = false, "Steppes ardentes", "", 0
IsInInstance = function() return INSIDE, INSIDE and "party" or "none" end
GetRealZoneText = function() return ZONE end
GetInstanceInfo = function() return INAME, "party", 1 end
GetSubZoneText = function() return "" end
GetNumGroupMembers = function() return GROUP end
local UNITS = {}
UnitGUID = function(u) return UNITS[u] and ("Creature-0-0-0-0-" .. UNITS[u] .. "-0000") or nil end
local st = ns._DungeonState
local function title() return clean(WFODungeonFrame.title._text) end
local function plate(npc) UNITS.nameplate3 = npc; FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate3") end
local function enter(group)
  INSIDE, ZONE, INAME, GROUP = false, "Steppes ardentes", "", group
  ns:UpdateDungeonWindow()
  INSIDE, ZONE, INAME = true, "Pic Rochenoire", "Pic Rochenoire"
  ns:UpdateDungeonWindow()
end

-- Les boss de chaque partie : séparés (Matriarche Couveuse et Mor Sabot-Gris en bas, Valthalak en haut)
local W = ns.INSTANCE_WINGS[1583]
local function has(w, npc) for _, n in ipairs(w.npcs) do if n == npc then return true end end return false end
check("Matriarche Couveuse, Mor Sabot-Gris, Wyrmthalak : partie inférieure", has(W[1], 10596) and has(W[1], 16080) and has(W[1], 9568)
  and not has(W[2], 10596))
check("Pyrogarde, Rend, Drakkisath, Valthalak : partie supérieure", has(W[2], 9816) and has(W[2], 10429) and has(W[2], 10363)
  and has(W[2], 16042) and not has(W[1], 9816))
local seen, both = {}, 0
for _, w in ipairs(W) do for _, n in ipairs(w.trash) do if seen[n] then both = both + 1 end seen[n] = true end end
check("aucun monstre rangé dans les deux parties", both == 0)

-- Seul ou à 5 : partie inférieure par défaut
enter(5)
check("à 5 en entrant : partie inférieure", st.parent == 1583 and st.wing == 1 and title():find("inférieur", 1, true) ~= nil)
-- Un Main-Noire apparaît (barre de vie) : partie supérieure
plate(10317) -- Élite Main-Noire
check("barre de vie d'un Élite Main-Noire : partie supérieure", st.wing == 2 and title():find("supérieur", 1, true) ~= nil)
-- La fenêtre ne montre plus les boss du bas
local txt = {}
for _, b in ipairs(WFODungeonFrame.lines) do if b._shown then txt[#txt + 1] = clean(b.text._text) end end
local all = table.concat(txt, " | ")
print("  lignes :", all)
check("partie supérieure : pas de Matriarche Couveuse ni de Wyrmthalak", not all:find("Matriarche", 1, true) and not all:find("Wyrmthalak", 1, true))
-- Un Bouclier-balafré (entrée commune) ne change rien ; un Ronceardente ramène en bas
plate(9258)
check("monstre de l'entrée commune : partie inchangée", st.wing == 2)
plate(9267) -- Lanceur de haches Ronceardente
check("Ronceardente : partie inférieure", st.wing == 1)
-- Survol aussi
UNITS.mouseover = 10372; FireEvent("UPDATE_MOUSEOVER_UNIT")
check("survol d'une Langue de feu Serres-de-rage : partie supérieure", st.wing == 2)
-- Choix à la main : les monstres ne le changent plus
st.manual, st.wing = true, 1
plate(10317)
check("partie choisie à la main : gardée", st.wing == 1)

-- En groupe de 10 : partie supérieure d'emblée
enter(10)
check("à 10 en entrant : partie supérieure d'emblée", st.wing == 2 and not st.manual and title():find("supérieur", 1, true) ~= nil)
-- Ailleurs que le Pic Rochenoire : rien ne change (Stratholme, raid de 10 : aile du nom d'instance)
INSIDE, ZONE, INAME, GROUP = true, "Stratholme", "Stratholme - Entrée de service", 10
ns:UpdateDungeonWindow()
check("Stratholme : aile d'après le nom de l'entrée, pas la taille du groupe", st.parent == 2017 and st.wing == 2)
WFODungeonFrame:Hide()

if fails > 0 then print("ÉCHEC " .. fails .. " vérification(s)") os.exit(1) else print("OK parties du Pic Rochenoire") end
