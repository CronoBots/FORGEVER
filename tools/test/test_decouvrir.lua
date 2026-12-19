-- Découvrir ce que l'addon sait faire (19/12/2026 : « les options sont trop cachées ») : le sujet « À découvrir » en
-- tête des Réglages, la recherche par mots courants, et les suggestions au bon moment (une fois par aide, rien
-- d'allumé sans clic, jamais en combat, une toutes les dix minutes au plus)
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
NEW_PLAYER = true
NOW = 1000
function GetTime() return NOW end
function InCombatLockdown() return COMBAT == true end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, info) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and info ~= nil) and (" · " .. tostring(info)) or "")); if not ok then fails = fails + 1 end end

-- Sujet en tête, par moments de jeu
check("« À découvrir » en tête des sujets", ns.CONFORT_CATS[1].key == "decouvrir")
local rows = ns._ConfortRows("decouvrir", "")
local heads, keys = {}, {}
for _, r in ipairs(rows) do if r.header then heads[#heads + 1] = r.header elseif r.key then keys[r.key] = true end end
check("groupes par moment de jeu", table.concat(heads, ","):find("Sacs, butin et marchands", 1, true) ~= nil and table.concat(heads, ","):find("Champs de bataille", 1, true) ~= nil, table.concat(heads, ","))
check("les vraies options (même interrupteur) et les réglages guidés", keys.sellJunk and keys.bgHelper and keys.dungeonWindow and keys["discover:guide"])
local bad = {}
for _, grp in ipairs(ns.DISCOVER) do for _, k in ipairs(grp.keys) do if not ns.ConfortRow(k) then bad[#bad + 1] = k end end end
check("chaque aide de la page existe", #bad == 0, table.concat(bad, " "))
-- Recherche par mots courants
local function found(q, key) for _, r in ipairs(ns._ConfortRows("general", q)) do if r.key == key then return true end end end
check("recherche « bg » : l'aide des champs de bataille", found("bg", "bgHelper"))
check("recherche « sac » : la vue des sacs", found("sac", "bagView"))

-- Suggestions au bon moment
check("suggestions allumées au départ (rien d'autre)", ns:Confort("discoverTips") == true)
check("marchand : l'aide proposée", ns._Suggest("merchant") == true)
local c = ns._SuggestCard()
check("carte : nom de l'aide et sa phrase", c:IsShown() and c.title:GetText() == "À découvrir · " .. ns.ConfortRow("sellJunk").label and c.text:GetText():find("gris", 1, true) ~= nil, c.title:GetText())
check("pas allumée sans clic", ns:Confort("sellJunk") ~= true)
c.yes._scripts.OnClick(c.yes)
check("« Activer » : allumée, carte fermée", ns:Confort("sellJunk") == true and not c:IsShown())
check("une seule fois par aide", ns._Suggest("merchant") == false)
check("au plus une toutes les dix minutes", ns._Suggest("loot") == false)
NOW = NOW + 601
COMBAT = true
check("jamais en combat", ns._Suggest("loot") == false)
COMBAT = false
check("dix minutes après : la suivante", ns._Suggest("loot") == true)
c.no._scripts.OnClick(c.no)
check("« Non merci » : rien d'allumé, plus proposée", ns:Confort("quickLoot") ~= true and ns.db.suggested.quickLoot == true)
NOW = NOW + 601
ns:SetConfort("discoverTips", false)
check("interrupteur coupé : plus rien", ns._Suggest("pvp") == false)
if fails > 0 then error(fails .. " échec(s)") end
