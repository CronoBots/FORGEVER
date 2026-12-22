-- Page Équipement en deux moitiés (21/12/2026, « je veux pouvoir faire pareil avec mon addon ») : onglets, filtres, étoile,
-- et l'essai d'un objet sur le personnage sans rien équiper
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, got) print((ok and "OK     " or "ÉCHEC  ") .. label .. (ok and "" or "  (" .. tostring(got) .. ")")); if not ok then fails = fails + 1 end end
UnitStat = function(_, i) return 100 + i, 100 + i, 0, 0 end
local tried = {}
ns:ShowHub("gear"); RunTimers()
local hub = WFOHubFrame
local a, P, v = hub.armory, ns._PlanView, ns._PlanFrame
rawset(a.model, "TryOn", function(_, l) tried[#tried + 1] = l end)
local function click(b, k) b:GetScript("OnClick")(b, k or "LeftButton"); RunTimers() end
local function items() local t = {}; for _, d in ipairs(hub.list or {}) do if not d.header then t[#t + 1] = d end end return t end
check("la page s'ouvre sur « Suggéré », sans le panneau de détail", v.tabs[1].active and not hub.detail:IsShown() and hub.scroll:IsShown())
local L = items()
check("des améliorations, la plus grosse d'abord", #L > 5 and L[1]._p >= L[2]._p and L[2]._p >= L[#L]._p, #L)
-- Une pièce choisie : seulement son emplacement
click(a.slots[1])
L = items()
local okSlot = #L > 0
for _, d in ipairs(L) do if ns.DBItem(d.id).loc ~= "INVTYPE_HEAD" then okSlot = false end end
check("clic sur la tête : seulement des casques", okSlot, #L)
-- Essai
local d = L[1]
local worn = GetInventoryItemLink("player", 1)
d.onClick(); RunTimers()
check("clic sur un objet : le personnage l'essaie", tried[#tried] == "item:" .. d.id, tried[#tried])
check("il prend la place de la pièce, qui reste portée", ns._PlanOf(1) == d.id and GetInventoryItemLink("player", 1) == worn)
local new, old = ns:GetItemStatTable("wfo:" .. d.id), ns:GetItemStatTable(worn) or {}
check("les caractéristiques comptent l'écart", (ns._PlanDelta().AGI or 0) == (new.AGI or 0) - (old.AGI or 0), ns._PlanDelta().AGI)
check("« Annuler l'essai » proposé", a.undo:IsShown())
click(a.slots[1], "RightButton")
check("clic droit sur la place : essai retiré", ns._PlanOf(1) == nil and not a.undo:IsShown())
items()[1].onClick(); items()[1].onClick()
check("deuxième clic sur l'objet : essai retiré", ns._PlanOf(1) == nil)
items()[1].onClick(); click(a.undo)
check("« Annuler l'essai » : tout est remis", ns._PlanOf(1) == nil and next(ns._PlanDelta()) == nil)
-- Arme à deux mains : la main gauche se vide
click(a.slots[16])
local two
for id in pairs(ns.ITEMS_DB) do local x = ns.DBItem(id); if x and x.loc == "INVTYPE_2HWEAPON" and ns:CanWear(x) then two = id break end end
ns._PlanTry(two)
check("arme à deux mains essayée", ns._PlanOf(16) == two and ns._PlanOf(17) == nil)
ns._PlanReset()
-- Filtres
click(v.all)
P.src = "quest"; ns._PlanList()
L = items(); local okSrc = #L > 0
for _, x in ipairs(L) do if ns.ParseSource(ns.DBItem(x.id).src) ~= "q" then okSrc = false end end
check("source « Quête » : seulement des quêtes", okSrc, #L)
P.src, P.lo, P.hi = "", 50, 55; ns._PlanList()
L = items(); local okLvl = #L > 0
for _, x in ipairs(L) do local r = ns.LevelToGet(ns.DBItem(x.id)); if r < 50 or r > 55 then okLvl = false end end
check("niveaux 50 à 55 respectés", okLvl, #L)
P.lo, P.hi, P.q = false, false, "stratholme"; ns._PlanList()
L = items(); local okQ = #L > 0
for _, x in ipairs(L) do if not (ns.Fold(ns:SourceText(ns.DBItem(x.id))) .. (ns.ITEMS_NAME[x.id] or "")):lower():find("stratholme", 1, true) then okQ = false; print(x.id, ns.ITEMS_NAME[x.id], x.sub) end end
check("recherche d'un donjon", okQ, #L)
P.q = ""; ns._PlanList()
-- Étoile
local id = items()[1].id
local r
for _, x in ipairs(hub.rows) do if x:IsShown() and x.data and x.data.id == id then r = x end end
click(r.planF.wish)
check("étoile : ajouté aux souhaits", ns:Wishlist()[id] == true)
click(v.tabs[2])
L = items(); check("onglet Souhaits : il y est", #L >= 1 and (function() for _, x in ipairs(L) do if x.id == id then return true end end end)(), #L)
click(v.tabs[4])
check("onglet Liste BiS : rangs et titres", hub.list[1] and hub.list[1].header ~= nil and tostring(items()[1].right):find("BiS", 1, true) ~= nil)
click(v.tabs[5])
check("onglet Détail : le panneau, sans la liste ni ses filtres", hub.detail:IsShown() and not v.bar:IsShown() and not hub.scroll:IsShown())
-- Une autre page : plus rien de cette moitié
ns:ShowHub("chars"); RunTimers()
local left = 0
for _, x in ipairs(hub.rows) do local b = rawget(x, "planF"); if x:IsShown() and b and b:IsShown() then left = left + 1 end end
check("autre page : ni onglets ni étoiles", not v:IsShown() and left == 0, left)
-- Avant le niveau 60 : préparer la suite
PLAYER.level = 40; ns:ShowHub("gear"); hub.planTab = false; ns:ShowHub("gear"); RunTimers()
check("niveau 40 : « Mon niveau » et « Tout »", v.mine:IsShown() and v.full:IsShown() and v.mine.active)
click(v.full)
local high = false
for _, x in ipairs(items()) do if (ns.DBItem(x.id).req or 1) > 40 then high = true end end
check("« Tout » : les objets des niveaux suivants aussi", high)
-- Ensembles : leurs origines dans la liste de gauche
ns:ShowHub("sets"); RunTimers()
local b = hub.navButtons["sets:raid"]
check("Ensembles : une ligne par origine à gauche", b and b:IsShown())
if b then click(b); check("clic : seulement cette origine", ns._SetsView.group == "raid" and hub.navButtons["sets:raid"].active) end
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) end
print("ESSAI OK")
