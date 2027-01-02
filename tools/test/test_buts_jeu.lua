-- Objectifs à l'écran, dans les conditions du jeu (31/12/2026, après la vérification de qualité) : la vraie connexion,
-- les vrais évènements, la place réellement donnée au bloc, la liste de souhaits par tous ses chemins, la flèche qui ne
-- se rallume pas seule, le combat, l'anglais. Rien n'est appelé « à la main » là où le jeu doit le faire.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
MockFrame.GetStringHeight = function() return 12 end
local SHIFT = false
IsShiftKeyDown = function() return SHIFT end
IsInInstance = function() return false end
local OWN, QUEST_ON, INSIDE = {}, {}, nil
GetItemCount = function(id) return OWN[id] or 0 end
C_Item = C_Item or {}
C_Item.GetItemCount = function(id) return OWN[id] or 0 end
local WAY
UiMapPoint = { CreateFromCoordinates = function(m, x, y) return { uiMapID = m, position = { x = x, y = y } } end }
C_Map.SetUserWaypoint = function(p) WAY = p end
C_Map.GetUserWaypoint = function() return WAY end
C_Map.ClearUserWaypoint = function() WAY = nil end
C_SuperTrack = C_SuperTrack or {}
C_SuperTrack.SetSuperTrackedUserWaypoint = function() end
local SOUNDS = 0
PlaySound = function() SOUNDS = SOUNDS + 1 end
-- La liste de quêtes du jeu : son haut à 700, une partie « Quêtes » qui descend jusqu'à 520
local T = CreateFrame("Frame", "ObjectiveTrackerFrame")
local TB = { left = 1500, top = 700, width = 260, bottom = 520, shown = true }
T.GetLeft = function() return TB.left end; T.GetTop = function() return TB.top end; T.GetWidth = function() return TB.width end
T.GetHeight = function() return 600 end; T.GetEffectiveScale = function() return 1 end; T.IsVisible = function() return TB.shown end
T.IsShown = function() return TB.shown end; T.GetFrameStrata = function() return "LOW" end
local part = CreateFrame("Frame")
part.IsVisible = function() return true end; part.IsShown = function() return true end; part.GetBottom = function() return TB.bottom end
local headT = CreateFrame("Frame")
headT.IsVisible = function() return true end; headT.IsShown = function() return true end; headT.GetBottom = function() return 676 end
T.Header, T.modules = headT, { part }
UIParent.GetEffectiveScale = function() return 1 end; UIParent.GetWidth = function() return 1920 end; UIParent.GetHeight = function() return 1080 end

-- (la place réellement donnée aux cadres : gardée pour être lue)
MockFrame.SetPoint = function(self, ...) rawset(self, "_pt", { ... }) end
MockFrame.SetScale = function(self, v) rawset(self, "_scale", v) end
MockFrame.SetHeight = function(self, v) rawset(self, "_h", v) end
local COMBAT = false
InCombatLockdown = function() return COMBAT end

local ns = LoadAddon("FORGEVER")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN")
-- Avant que les aides démarrent : une pièce atteinte d'une autre session, et une encore à obtenir
local G, S = ns.Goals, ns._GoalsScreen
OWN[744] = 1
ns.db.goals = { [ns.charKey] = { { kind = "item", id = 744, t = 1, done = 5 }, { kind = "item", id = 647, t = 2 } } }
ns.db.goalsSeeded = { [ns.charKey] = true }
ns:Wishlist()[647] = true; ns:Wishlist()[744] = true
FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()
local NOTES = {}
ns.Notice = function(m) NOTES[#NOTES + 1] = tostring(m) end
local function lastNote() return NOTES[#NOTES] or "" end
ns.InstanceByMap = function() return nil end
C_QuestLog.IsOnQuest = function() return false end
local function goal(id) for _, g in ipairs(G.list()) do if g.id == id then return g end end end
local REFRESH = 0
do local r = G.refresh; G.refresh = function(...) REFRESH = REFRESH + 1; return r(...) end end
local DRAWS = 0
G.onChange(function() DRAWS = DRAWS + 1 end)

---------------------------------------------------------------------------
-- 1) La connexion, sans rien appeler à la main
---------------------------------------------------------------------------
check("à la connexion : l'objectif atteint d'une autre session est rangé", goal(744) == nil and goal(647) ~= nil, #G.list())
check("… et le bloc est affiché tout de suite, sans changer de zone", S.shown() == 1 and S.win() and S.win():IsShown())

---------------------------------------------------------------------------
-- 2) La place réellement donnée au bloc
---------------------------------------------------------------------------
local win = S.win()
local pt = rawget(win, "_pt") or {}
check("ancré en haut à gauche, sous la liste du jeu", pt[1] == "TOPLEFT" and pt[2] == UIParent and pt[3] == "BOTTOMLEFT" and pt[4] == 1500 and pt[5] == 510, tostring(pt[1]) .. " " .. tostring(pt[4]) .. " " .. tostring(pt[5]))
check("à l'échelle de la liste du jeu, avec une vraie hauteur", rawget(win, "_scale") == 1 and (rawget(win, "_h") or 0) > 40, tostring(rawget(win, "_scale")) .. " " .. tostring(rawget(win, "_h")))
local b1 = S.blocks[1]
local bp = rawget(b1.btn, "_pt") or {}
check("le premier objectif est posé sous l'en-tête", bp[1] == "TOPLEFT" and bp[2] == win and (bp[5] or 0) <= -26, tostring(bp[5]))
TB.bottom = 300
win:GetScript("OnUpdate")(win, 0.6)
pt = rawget(win, "_pt")
check("la liste du jeu grandit : le bloc est replacé tout seul dans la demi-seconde", pt[5] == 290, pt[5])
TB.bottom = 520
win:GetScript("OnUpdate")(win, 0.6)
check("… et remonte quand elle rétrécit", rawget(win, "_pt")[5] == 510)

---------------------------------------------------------------------------
-- 3) Les évènements du jeu
---------------------------------------------------------------------------
ns:SetConfort("goalsTidy", false) -- (retrait automatique : test_buts_lieu.lua)
SOUNDS = 0
OWN[647] = 1
FireEvent("BAG_UPDATE_DELAYED"); RunTimers()
check("la pièce arrive dans les sacs : objectif atteint, son de quête", goal(647).done ~= nil and SOUNDS == 1, SOUNDS)
OWN[647] = nil
FireEvent("BAG_UPDATE_DELAYED"); RunTimers()
check("pièce revendue : l'objectif reprend", goal(647).done == nil)
REFRESH, DRAWS = 0, 0
FireEvent("GET_ITEM_INFO_RECEIVED", 999001, true); RunTimers()
FireEvent("GET_ITEM_INFO_RECEIVED", 999002, false); RunTimers()
check("le jeu charge d'autres objets : aucune relecture", REFRESH == 0, REFRESH)
FireEvent("BAG_UPDATE_DELAYED"); RunTimers()
FireEvent("BAG_UPDATE_DELAYED"); RunTimers()
check("les sacs bougent sans toucher un objectif : relu, jamais redessiné", REFRESH == 2 and DRAWS == 0, REFRESH .. " " .. DRAWS)
-- Un nom que le jeu n'a pas encore : demandé une seule fois, relu à son arrivée seulement
local realInfo, ASKED = C_Item.GetItemInfo, 0
C_Item.GetItemInfo = function(id) if id == 720 then return nil end return realInfo(id) end
C_Item.RequestLoadItemDataByID = function(id) if id == 720 then ASKED = ASKED + 1 end end
G.add("item", 720)
G.steps(goal(720)); G.changed(); G.steps(goal(720))
check("nom manquant : demandé une seule fois au jeu", ASKED == 1, ASKED)
REFRESH = 0
FireEvent("GET_ITEM_INFO_RECEIVED", 720, false); RunTimers()
check("le jeu répond qu'il ne l'a pas : pas de relecture en boucle", REFRESH == 0 and ASKED == 1, REFRESH)
G.changed(); G.steps(goal(720))
C_Item.GetItemInfo = realInfo
G.remove("item", 720)
-- Chaque évènement de la liste, seul : il relit les objectifs
for _, e in ipairs({ { "PLAYER_EQUIPMENT_CHANGED", 5 }, { "QUEST_ACCEPTED", 12 }, { "QUEST_TURNED_IN", 12 }, { "QUEST_REMOVED", 12 }, { "UPDATE_FACTION" }, { "ZONE_CHANGED_NEW_AREA" },
  { "PLAYER_ENTERING_WORLD" }, { "USER_WAYPOINT_UPDATED" } }) do
  RunTimers(); REFRESH = 0; DRAWS = 0
  FireEvent(e[1], e[2]); RunTimers()
  check("évènement seul : " .. e[1], REFRESH >= 1 or DRAWS >= 1, REFRESH)
end
do
  local info = C_Item.GetItemInfo
  C_Item.GetItemInfo = function(id) if id == 721 then return nil end return info(id) end
  G.add("item", 721); RunTimers(); G.steps(goal(721))
  C_Item.GetItemInfo = info
  REFRESH = 0
  FireEvent("GET_ITEM_INFO_RECEIVED", 721, true); RunTimers()
  check("nom attendu enfin reçu : relu", REFRESH >= 1, REFRESH)
  G.remove("item", 721)
end
-- L'annonce nous a échappé (02/01/2027, « Objet en chargement… » resté à l'écran après un /reload) : le nom est relu seul
do
  local info, kept, reads = C_Item.GetItemInfo, ns.KeptItemName, 0
  ns.KeptItemName = function(id) if id ~= 722 and id ~= 723 then return kept(id) end end
  local away = { [722] = true, [723] = true }
  C_Item.GetItemInfo = function(id) if away[id] then reads = reads + 1; return nil end if id == 722 then return "Nom enfin là" end return info(id) end
  RunTimers(); G.add("item", 722); G.steps(goal(722))
  check("nom pas encore là : en chargement", G.steps(goal(722)).title:find("chargement") ~= nil, G.steps(goal(722)).title)
  away[722] = nil; REFRESH, DRAWS = 0, 0
  for _ = 1, 4 do RunTimers() end
  check("sans aucune annonce du jeu : relu et redessiné", REFRESH >= 1 and DRAWS >= 1 and G.steps(goal(722)).title:find("Nom enfin là") ~= nil, REFRESH .. " " .. DRAWS)
  G.remove("item", 722)
  G.add("item", 723); G.steps(goal(723)); for _ = 1, 30 do RunTimers() end
  reads = 0; for _ = 1, 30 do RunTimers() end
  check("nom qui ne vient jamais : on cesse de le relire", reads == 0, reads)
  C_Item.GetItemInfo, ns.KeptItemName = info, kept
  G.remove("item", 723)
end
-- Le combat commence entre l'évènement et la relecture
REFRESH = 0
FireEvent("BAG_UPDATE_DELAYED")
COMBAT = true
RunTimers()
check("combat commencé entre-temps : rien n'est relu", REFRESH == 0, REFRESH)
COMBAT = false
FireEvent("PLAYER_REGEN_ENABLED"); RunTimers()
check("fin du combat : relu une fois", REFRESH == 1, REFRESH)

---------------------------------------------------------------------------
-- 4) La flèche : allumée au clic seulement ; l'anneau doré suit le repère
---------------------------------------------------------------------------
local g = goal(647)
check("clic : la flèche part", G.go(g, true) == true and WAY ~= nil and G.guided() == g)
ns:SetConfort("arrow", false)
local was = WAY
local realEntrance = ns.InstanceEntrance
ns.InstanceEntrance = function() return 1415, 12, 34 end -- (le lieu de l'étape change)
FireEvent("ZONE_CHANGED_NEW_AREA"); RunTimers()
check("flèche coupée par le joueur : elle ne se rallume pas, le repère ne bouge pas", not ns:ConfortOn("arrow") and WAY == was)
ns.InstanceEntrance = realEntrance
ns:SetConfort("arrow", true)
G.changed()
check("clic de nouveau", G.go(g, true) == true and G.guided() == g)
S.redraw()
DRAWS = 0
WAY = nil
FireEvent("USER_WAYPOINT_UPDATED"); RunTimers()
check("repère retiré : le bloc est redessiné, l'objectif n'est plus doré", DRAWS >= 1 and G.guided() == nil, DRAWS)

---------------------------------------------------------------------------
-- 5) La liste de souhaits, par tous ses chemins
---------------------------------------------------------------------------
for i = #G.list(), 1, -1 do table.remove(G.list(), i) end
for id in pairs(ns:Wishlist()) do ns:Wishlist()[id] = nil end
G.changed()
ns:ToggleWish(647)
check("l'étoile : la pièce est suivie", G.has("item", 647))
ns.UpgradeGain = function() return 0 end
ns:CleanWishlist(false)
check("« ne garder que ce qui m'améliore » : l'objectif part avec le souhait", not ns:Wishlist()[647] and not G.has("item", 647))
ns:ToggleWish(647); ns:ToggleWish(19308)
ns.Ask = function(o) o.onAccept() end
ns:CleanWishlist(true)
check("« tout vider » : plus aucun objectif de pièce", next(ns:Wishlist()) == nil and #G.list() == 0, #G.list())
check("ajout groupé (ensemble conseillé) : suivi aussi", ns._WishGoals ~= nil and (function() ns:Wishlist()[647] = true; return ns._WishGoals({ 647 }) == 0 and G.has("item", 647) end)())
-- Liste pleine : c'est dit, après le clic
local ids = { 19308, 19083, 2870, 20041, 272452, 720, 4988, 776, 870, 280450, 744 }
OWN[744] = nil
for _, id in ipairs(ids) do G.add("item", id) end
check("douze objectifs", #G.list() == 12 and G.room() == 0, #G.list())
NOTES = {}
ns:ToggleWish(12940)
check("treizième souhait : gardé en souhait, pas suivi, et le joueur le sait", ns:Wishlist()[12940] and not G.has("item", 12940) and lastNote():find("Tu suis déjà 12 objectifs", 1, true) ~= nil, lastNote())
OWN[647] = 1
FireEvent("BAG_UPDATE_DELAYED"); RunTimers()
check("un objectif atteint garde sa place : toujours plein", goal(647).done ~= nil and select(2, G.add("item", 12940)) == "full")
OWN[647] = nil
FireEvent("BAG_UPDATE_DELAYED"); RunTimers()
check("… et la pièce revendue ne fait jamais dépasser douze", #G.list() == 12)

---------------------------------------------------------------------------
-- 6) Accords, et personnage supprimé
---------------------------------------------------------------------------
for i = #G.list(), 1, -1 do table.remove(G.list(), i) end
G.changed()
ns.RecipeKnown = function() return false end
ns.RecipeBySpell = function() return { spell = 1 } end
ns.CraftListMakers = function() return { "Alia", "Bob" } end
G.add("item", 2870)
local o = G.steps(goal(2870))
check("deux artisans : « ou 1 autre », au singulier", o.steps[#o.steps].text:find("ou 1 autre$") ~= nil or o.steps[#o.steps].text:find("ou 1 autre[^s]") ~= nil, o.steps[#o.steps].text)
ns.CraftListMakers = function() return { "Alia", "Bob", "Cy" } end
G.changed(); o = G.steps(goal(2870))
check("trois artisans : « ou 2 autres »", o.steps[#o.steps].text:find("ou 2 autres", 1, true) ~= nil, o.steps[#o.steps].text)
ns.db.goals["Autre Perso-"] = { { kind = "item", id = 647, t = 1 } }
ns.db.goalsSeeded["Autre Perso-"] = true
ns.db.chars = ns.db.chars or {}; ns.db.chars["Autre Perso-"] = { level = 1 }
ns:ForgetChar("Autre Perso-")
check("personnage supprimé : ses objectifs partent avec lui", ns.db.goals["Autre Perso-"] == nil and ns.db.goalsSeeded["Autre Perso-"] == nil)

---------------------------------------------------------------------------
-- 7) Réglage coupé : plus rien ne tourne
---------------------------------------------------------------------------
ns:SetConfort("goals", false)
REFRESH = 0
OWN[2870] = 1
FireEvent("BAG_UPDATE_DELAYED"); RunTimers()
check("réglage coupé : bloc caché, aucun évènement écouté", S.shown() == 0 and REFRESH == 0 and goal(2870).done == nil, REFRESH)
OWN[2870] = nil
ns:SetConfort("goals", true)
check("réglage remis : le bloc revient", S.shown() == 1)

if fails > 0 then error(fails .. " échec(s)") end
print("OBJECTIFS EN JEU : OK")
