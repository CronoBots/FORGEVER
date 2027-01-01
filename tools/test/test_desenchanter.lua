-- Désenchanter à la chaîne : ce qui est proposé, jamais le reste, un clic par objet, objet revérifié au clic, combat, refus du jeu
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
local COMBAT, KNOWN = false, true
local F = MockFrame
F.SetAttribute = function(s, k, v) assert(not COMBAT, "attribut changé en combat"); if not rawget(s, "_attr") then s._attr = {} end s._attr[k] = v end
F.GetAttribute = function(s, k) return rawget(s, "_attr") and s._attr[k] or nil end
FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
InCombatLockdown = function() return COMBAT end
C_SpellBook = C_SpellBook or {}; C_SpellBook.IsSpellKnown = function(id) return id == 13262 and KNOWN end
-- Objets de test : { nom, qualité, niveau d'objet, prix marchand, prix HV, améliore }
local IT = { [900001] = { "Bottes vertes", 2, 30, 500, nil }, [900002] = { "Épée verte", 2, 30, 900000, nil }, [900003] = { "Anneau bleu", 3, 30, 1000, nil },
  [900004] = { "Casque épique", 4, 60, 1000, nil }, [900005] = { "Cape gardée", 2, 30, 100, nil }, [900006] = { "Heaume meilleur", 3, 60, 100, nil, true }, [900007] = { "Chemise grise", 0, 5, 1, nil },
  [900008] = { "Ceinture verte", 2, 45, 100, nil } }
local function link(id) return "|cff1eff00|Hitem:" .. id .. "::::::::60:::::|h[" .. IT[id][1] .. "]|h|r" end
local oldInfo = C_Item.GetItemInfo or GetItemInfo
C_Item.GetItemInfo = function(l) local id = tonumber(l) or tonumber(tostring(l):match("item:(%d+)")); local x = IT[id]
  if x then return x[1], link(id), x[2], x[3], 1, "Armure", "Mailles", 1, x[1]:find("Épée") and "INVTYPE_WEAPON" or "INVTYPE_FEET", 132535, x[4], x[1]:find("Épée") and 2 or 4, 3 end return oldInfo(l) end
GetItemInfo = C_Item.GetItemInfo
local BAG = { { 900001 }, { 900002 }, { 900003 }, { 900004 }, { 900005 }, { 900006 }, { 900007 }, { 900008 } }
C_Container = C_Container or {}
C_Container.GetContainerNumSlots = function(b) return b == 0 and #BAG or 0 end
C_Container.GetContainerItemInfo = function(b, s) local x = b == 0 and BAG[s]; return x and x[1] and { itemID = x[1], hyperlink = link(x[1]), quality = IT[x[1]][2], stackCount = 1, isLocked = x.lock or false, isBound = true, iconFileID = 1 } or nil end
local P = { [11083] = 1000, [11082] = 4000, [11084] = 9000, [11174] = 5000, [11137] = 800, [11177] = 7000, [20725] = 90000 }
function ns:AHPrice(id) return P[id] end
function ns:AHValue() return nil end
ns.UpgradeGain = function(_, l) local id = tonumber(l:match("item:(%d+)")); return IT[id] and IT[id][6] and 5 or -5 end
ns.ClassProfileKeys = function() return { "HUNTER_MM" } end
ns.ConfortMark(900005, "keep")
local function ids(l) local t = {}; for i, x in ipairs(l) do t[i] = x.id - 900000 end return table.concat(t, ",") end

check("enchanteur", ns:CanDisenchant())
local l, better = ns:DisenchantList()
check("ni gardé, ni amélioration, ni épique, ni gris", ids(l) == "3,8,1", ids(l))
check("ce qui se vend mieux est laissé de côté", ids(better) == "2", ids(better))
ns:SetConfort("disEpic", true); ns:SetConfort("disBetter", true)
l = ns:DisenchantList()
check("réglages : l'épique et le reste aussi", #l == 5, ids(l))
ns:SetConfort("disEpic", false); ns:SetConfort("disBetter", false)

ns:DisenchantToggle(); RunTimers()
local b, w = FORGEVERDesenchanter, WFOLieux_desenchanter
check("fenêtre ouverte, bouton prêt", w:IsShown() and b:IsShown() and b:GetAttribute("type1") == "spell" and b:GetAttribute("spell") == 13262)
check("le bouton vise la case du premier objet", b:GetAttribute("target-bag") == 0 and b:GetAttribute("target-slot") == 3, b:GetAttribute("target-slot"))
check("le premier, puis les suivants", w.first.x.id == 900003 and w.rows[1].x.id == 900008 and w.rows[2].x.id == 900001 and not w.rows[3]:IsShown())
check("mot sur ce qui se vend mieux", (w.foot:GetText() or ""):find("1 objet laissé de côté", 1, true), w.foot:GetText())

-- Les sacs ont bougé entre l'affichage et le clic : rien ne part
local keepBag = BAG[3]; BAG[3] = { 900006 }
b:GetScript("PreClick")(b)
check("autre objet dans la case : clic sans effet", b:GetAttribute("type1") == nil, b:GetAttribute("type1"))
RunTimers()
check("la liste est refaite", w.first.x.id == 900008 and b:GetAttribute("target-slot") == 8, w.first.x.id)
BAG[3] = keepBag; FireEvent("BAG_UPDATE_DELAYED"); RunTimers()

-- Un clic, un objet
b:GetScript("PreClick")(b)
check("bonne case : le clic passe", b:GetAttribute("type1") == "spell")
FireEvent("UNIT_SPELLCAST_START", "player", "guid", 13262); RunTimers()
check("pendant le sort : bouton éteint", b:GetAttribute("type1") == nil and w.first.x.id == 900008, w.first.x.id)
FireEvent("CHAT_MSG_LOOT", "Vous recevez le butin : |cffffffff|Hitem:11084::::::::60:::::|h[Gros éclat]|h|r."); RunTimers()
BAG[3] = {}; FireEvent("BAG_UPDATE_DELAYED"); RunTimers()
check("objet parti : le suivant est prêt", b:GetAttribute("type1") == "spell" and b:GetAttribute("target-slot") == 8, b:GetAttribute("target-slot"))
check("total des composants obtenus", (w.right:GetText() or ""):find("90", 1, true), w.right:GetText())
-- (24/12/2026) total depuis toujours, par personnage
local T = ns._DisenchantTotal()
check("depuis toujours : un objet compté, avec sa valeur", T.n == 1 and T.value > 0 and (w.foot:GetText() or ""):find("Depuis toujours : 1 objet · +", 1, true), tostring(T.n) .. " / " .. tostring(w.foot:GetText()))
FireEvent("UNIT_SPELLCAST_START", "player", "guid", 13262); RunTimers()
FireEvent("UNIT_SPELLCAST_INTERRUPTED", "player", "guid", 13262); RunTimers()
check("sort interrompu : le même objet revient", w.first.x.id == 900008 and b:GetAttribute("type1") == "spell")
check("sort interrompu : rien de compté", ns._DisenchantTotal().n == 1)
-- (24/12/2026) « plus tard » : clic droit, cet exemplaire attend la prochaine ouverture
w.first:GetScript("OnMouseUp")(w.first, "LeftButton"); RunTimers()
check("clic gauche sur la ligne : rien", w.first.x.id == 900008)
w.first:GetScript("OnMouseUp")(w.first, "RightButton"); RunTimers()
check("clic droit : passé, le suivant est prêt", w.first.x.id == 900001 and b:GetAttribute("target-slot") == 1 and (w.foot:GetText() or ""):find("1 objet remis à plus tard", 1, true), tostring(w.first.x and w.first.x.id) .. " / " .. tostring(w.foot:GetText()))
ns:DisenchantToggle(false); ns:DisenchantToggle(); RunTimers()
check("fenêtre rouverte : il est de nouveau proposé, le total est gardé", w.first.x.id == 900008 and ns._DisenchantTotal().n == 1 and not (w.foot:GetText() or ""):find("plus tard", 1, true), w.first.x.id)
do -- (01/01/2027 : fenêtre ouverte, la liste change dès le clic sur le réglage)
  local function rows() local n = 0; for _, r in ipairs(w.rows) do if r:IsShown() then n = n + 1 end end return n end
  local n = rows(); ns:SetConfort("disBetter", true); check("réglage changé, fenêtre ouverte : la liste suit", rows() > n, rows())
  ns:SetConfort("disBetter", false); check("… et revient", rows() == n, rows())
end
check("touche : nommée dans les raccourcis du jeu", type(_G["BINDING_NAME_CLICK FORGEVERDesenchanter:LeftButton"]) == "string")

-- Le jeu refuse l'objet
SPELL_FAILED_CANT_BE_DISENCHANTED_SKILL = "Votre compétence d'enchantement est trop basse."
FireEvent("UI_ERROR_MESSAGE", 50, "Vous ne pouvez pas faire ça en vous déplaçant"); RunTimers()
check("autre message : il reste", w.first.x.id == 900008)
FireEvent("UI_ERROR_MESSAGE", 50, SPELL_FAILED_CANT_BE_DISENCHANTED_SKILL); RunTimers()
check("refusé par le jeu : mis de côté", w.first.x.id == 900001, w.first.x and w.first.x.id)

-- Le garder
w.first.keep:GetScript("OnClick")(w.first.keep); RunTimers()
check("cadenas : plus proposé", ns.ConfortIsKept(900001) and not w.first:IsShown() and not b:IsShown())
check("plus rien : un mot le dit", (w.say:GetText() or ""):find("le reste se vend mieux", 1, true), w.say:GetText())

-- Combat
ns.ConfortMark(900001); FireEvent("BAG_UPDATE_DELAYED"); RunTimers()
FireEvent("PLAYER_REGEN_DISABLED"); COMBAT = true
check("combat : tout se cache, bouton désarmé", not w:IsShown() and not b:IsShown() and b:GetAttribute("type1") == nil)
FireEvent("BAG_UPDATE_DELAYED"); RunTimers()
check("rien pendant le combat", not w:IsShown())
COMBAT = false; FireEvent("PLAYER_REGEN_ENABLED"); RunTimers()
check("après le combat : la fenêtre revient", w:IsShown() and b:IsShown() and b:GetAttribute("target-slot") == 1)
ns:DisenchantToggle(false)
check("fermée", not w:IsShown() and not b:IsShown() and b:GetAttribute("type1") == nil)
KNOWN = false; ns.MyProfessions = function() return {} end
local said; ns.Notice = function(s) said = s end
ns:DisenchantToggle()
check("pas enchanteur : un mot, pas de fenêtre", said and not w:IsShown(), said)
print(fails == 0 and "TOUT EST BON" or (fails .. " échec(s)"))
os.exit(fails == 0 and 0 or 1)
