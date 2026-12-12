-- Lot B2 : sorts de rang dépassé. Vérification à la connexion (deux lectures, 8 puis 12 secondes : seuls les sorts vus
-- aux deux sont proposés), en gagnant un niveau, cases de la manette, clics sur les cadres (remplacés sur ton clic, hors
-- combat), où est chaque sort (barre 1 à 8, posture, manette) et la liste de /wfo rangs (réponse à ta commande).
dofile("tools/test/wowmock.lua")
PLAYER = { class = "MAGE", level = 40, faction = "Horde", name = "Drakotan" }
NOW = 1000
function GetTime() return NOW end
COMBAT = false
InCombatLockdown = function() return COMBAT end
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local SPELLS = { [133] = { "Boule de feu", "Rang 1" }, [145] = { "Boule de feu", "Rang 3" }, [1459] = { "Intelligence des Arcanes", "Rang 1" },
  [1461] = { "Intelligence des Arcanes", "Rang 3" }, [2136] = { "Trait de feu", "Rang 1" }, [8412] = { "Trait de feu", "Rang 4" } }
C_Spell = { GetSpellName = function(id) return SPELLS[id] and SPELLS[id][1] end, GetSpellSubtext = function(id) return SPELLS[id] and SPELLS[id][2] end,
  GetSpellTexture = function() return 1 end, PickupSpell = function(id) CURSOR = { "spell", id } end }
Enum.SpellBookSpellBank = { Player = 0, Pet = 1 }
Enum.TooltipDataType = Enum.TooltipDataType or {}
Enum.TooltipDataType.Spell = 1
Enum.ClickBindingType = { Spell = 1, Macro = 2, Interaction = 3 }
BOOK = { 145, 1461, 8412 }
C_SpellBook = { GetNumSpellBookSkillLines = function() return 1 end, GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = #BOOK } end,
  GetSpellBookItemInfo = function(i) local id = BOOK[i]; return id and { name = SPELLS[id][1], subName = SPELLS[id][2], spellID = id } or nil end,
  HasPetSpells = function() return 0 end, IsSpellKnown = function() return false end }
GetCursorInfo = function() if CURSOR then return CURSOR[1], CURSOR[2] end end
ClearCursor = function() CURSOR = nil end
BARS = {}
GetActionInfo = function(s) if BARS[s] then return "spell", 133 end end
C_TooltipInfo = C_TooltipInfo or {}
C_TooltipInfo.GetAction = function(s) return { type = 1, id = BARS[s] } end
PlaceAction = function(s) assert(not COMBAT, "case changée en combat"); local old = BARS[s]; BARS[s] = CURSOR[2]; CURSOR = { "spell", old } end
CVARS = { GamePadEnable = "0" }
C_CVar = { GetCVar = function(n) return CVARS[n] end, GetCVarBool = function(n) return CVARS[n] == "1" end, SetCVar = function() return true end }
GetCVar = function(n) return CVARS[n] end
BINDS = {}
C_ClickBindings = { GetProfileInfo = function() local t = {} for i, b in ipairs(BINDS) do t[i] = { type = b.type, actionID = b.actionID, button = b.button, modifiers = b.modifiers } end return t end,
  SetProfileByInfo = function(list) assert(not COMBAT, "profil changé en combat"); BINDS = list end }
function MockFrame:SetAttribute() end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()
local notices, printed = {}, {}
ns.Notice = function(t) notices[#notices + 1] = tostring(t) end
ns.Print = function(t) printed[#printed + 1] = tostring(t) end
local function rows(w) local out = {}; for _, r in ipairs(w.rows) do if r:IsShown() then out[#out + 1] = r end end return out end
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

-- Où est une case
local P = ns._LowRankPlace
check("cases : barre 1, page 2, barres 2 à 5", P(3) == "barre 1" and P(15) == "barre 1, page 2" and P(62) == "barre 2" and P(50) == "barre 3" and P(26) == "barre 4" and P(40) == "barre 5",
  P(3) .. "|" .. P(15) .. "|" .. P(62) .. "|" .. P(50) .. "|" .. P(26) .. "|" .. P(40))
check("cases : posture, barres 6 à 8, manette", P(75) == "barre de posture 1" and P(97) == "barre de posture 3" and P(146) == "barre 6" and P(170) == "barre 8" and P(200) == "manette, case 200")

-- Connexion : rien tant que l'option est coupée
BARS = { [3] = 133, [62] = 133 }
pass(20)
check("option coupée : rien à la connexion", FORGEVERLowRanks == nil)
-- Allumée : première lecture après 8 s, confirmée après 12 s
ns:SetConfort("lowRank", true)
pass(9)
check("8 s : pas encore de fenêtre", FORGEVERLowRanks == nil)
BARS[7] = 1459 -- (case arrivée entre les deux lectures : pas proposée cette fois)
pass(4)
local w = FORGEVERLowRanks
check("12 s : la fenêtre propose le sort vu deux fois", w and w:IsShown() and #rows(w) == 1 and rows(w)[1].x.id == 133, w and #rows(w))
check("où il est : barre 1 et barre 2", w and rows(w)[1].x and rows(w)[1].tip == "Dans : barre 1, barre 2", w and rows(w)[1].tip)
w:Hide()

-- /wfo rangs : la liste, en réponse
printed = {}
SlashCmdList.WFOPTIMIZER("rangs")
check("/wfo rangs : chaque sort et où il est", #printed == 2 and printed[1]:find("Boule de feu", 1, true) and printed[1]:find("barre 2", 1, true), table.concat(printed, " / "))
check("/wfo rangs : en réponse, pas à l'écran", #notices == 0)

-- Manette : ses cases jusqu'à 240
BARS = { [200] = 2136 }
check("manette coupée : case 200 ignorée", #ns._LowRanks() == 0)
CVARS.GamePadEnable = "1"
local l = ns._LowRanks()
check("manette allumée : case 200 lue", #l == 1 and l[1].to == 8412, #l)
CVARS.GamePadEnable = "0"

-- Clics sur les cadres : signalés et remplacés sur ton clic, hors combat
BARS = {}
BINDS = { { type = 1, actionID = 2136, button = "LeftButton", modifiers = 1 }, { type = 2, actionID = 2136, button = "RightButton" } }
l = ns._LowRanks()
check("clic sur les cadres : le sort de rang 1 est vu", #l == 1 and #l[1].binds == 1 and #l[1].slots == 0, #l)
ns:CheckLowRanks(true)
w = FORGEVERLowRanks
check("fenêtre : clic sur les cadres", w:IsShown() and rows(w)[1].tip == "Dans : clic sur les cadres", rows(w)[1].tip)
COMBAT = true; rows(w)[1].btn._scripts.OnClick(rows(w)[1].btn)
check("en combat : profil inchangé", BINDS[1].actionID == 2136); COMBAT = false
rows(w)[1].btn._scripts.OnClick(rows(w)[1].btn)
check("remplacé : nouveau rang dans le profil", BINDS[1].actionID == 8412 and BINDS[1].button == "LeftButton")
check("une macro du même numéro : laissée", BINDS[2].actionID == 2136 and BINDS[2].type == 2)

-- Niveau gagné : une vérification
BARS = { [5] = 1459 }
FireEvent("PLAYER_LEVEL_UP", 41); pass(2)
check("niveau gagné : le sort est proposé", w:IsShown() and rows(w)[1].x.id == 1459)
w:Hide()
ns:SetConfort("lowRank", false)
BARS = { [6] = 133 }; FireEvent("PLAYER_LEVEL_UP", 42); pass(20)
check("option coupée : plus rien", not w:IsShown())

print(fails == 0 and "RANGS B2 OK" or (fails .. " échec(s)"))
if fails > 0 then os.exit(1) end
