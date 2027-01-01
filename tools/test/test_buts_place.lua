-- Objectifs à l'écran : la place du bloc et le guidage (31/12/2026, seconde vérification) — liste du jeu pleine, cachée
-- par un parent, minuscule ou transparente ; minicarte à une autre taille ; repère posé par le joueur ; objectif retiré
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

local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local G, S = ns.Goals, ns._GoalsScreen
local NOTES = {}
local rawNotice = ns.Notice
ns.Notice = function(m) NOTES[#NOTES + 1] = tostring(m) end
local function lastNote() return NOTES[#NOTES] or "" end
ns.InstanceByMap = function() return INSIDE end
C_QuestLog.IsOnQuest = function(q) return QUEST_ON[q] or false end
local function goal(id) for _, g in ipairs(G.list()) do if g.id == id then return g end end end
local function place() S.redraw(); return ns.db.goalProbe end
local many = { 647, 744, 19308, 19083, 2870, 20041 }
-- Jamais vu la liste du jeu : sous la minicarte, à sa taille à elle
ObjectiveTrackerFrame = nil
MinimapCluster = CreateFrame("Frame", "MinimapCluster")
MinimapCluster.GetRight = function() return 1280 end; MinimapCluster.GetBottom = function() return 520 end; MinimapCluster.GetEffectiveScale = function() return 1.5 end
ObjectiveTrackerFrame = T
T.GetLeft = function() return nil end
local l0, t0, _, k0, _, how0 = S.spot()
if how0 == "minicarte" then check("sous la minicarte agrandie : au bon endroit", l0 == 1920 - 240 and t0 == 780 - 10 and k0 == 1, l0 .. " " .. t0)
else check("jamais vue : sous la minicarte", false, how0) end
T.GetLeft = function() return TB.left end
G.add("item", 647)
local p = place()
check("de la place : sous la liste du jeu", p.how == "parties" and p.left == 1500 and p.top == 510, p.how .. " " .. p.top)
-- 1) La liste du jeu descend jusqu'en bas
TB.bottom = 110
p = place()
check("liste pleine : à gauche de la liste, à sa hauteur", p.how == "à gauche" and p.left == 1500 - 260 - 24 and p.top == 700, p.how .. " " .. p.left .. " " .. p.top)
for _, id in ipairs(many) do G.add("item", id) end
place()
check("… et tous les objectifs y tiennent", S.shown() == #many and not S.more():IsShown(), S.shown())
for _ = 1, 3 do local q = place(); check("… sans sauter d'une place à l'autre", q.how == "à gauche") end
-- Les sacs et le menu du jeu, en bas à droite : jamais recouverts
TB.bottom = 520
local bags = CreateFrame("Frame", "BagsBar")
bags.IsVisible = function() return true end; bags.GetEffectiveScale = function() return 1 end
bags.GetLeft = function() return 1600 end; bags.GetRight = function() return 1900 end; bags.GetTop = function() return 200 end
place()
local n, bottom = S.shown(), 510
local h = {}
MockFrame.SetHeight = MockFrame.SetHeight
local realH = S.win().SetHeight
S.win().SetHeight = function(f, v) h[1] = v end
place()
check("au-dessus des sacs : le bloc s'arrête avant, le reste est compté", S.shown() < #many and S.shown() >= 1 and S.more():IsShown() and 510 - h[1] >= 200, S.shown() .. " " .. tostring(h[1]))
bags.GetLeft = function() return 100 end; bags.GetRight = function() return 400 end
place()
check("sacs ailleurs : toute la place sert", S.shown() == #many and 510 - h[1] >= 40, S.shown())
BagsBar = nil
-- 2) Un parent de la liste du jeu est caché : elle se dit « montrée » mais ne se voit pas
T.IsVisible = function() return false end; T.IsShown = function() return true end
p = place()
check("liste cachée par son parent : le bloc prend sa place", p.top == 700 and p.how == "vide", p.how .. " " .. p.top)
T.IsVisible = function() return TB.shown end; T.IsShown = function() return TB.shown end
-- 3) Rangée à une taille minuscule, ou transparente : le dernier coin connu, à la bonne taille
local scale
place()
S.win().SetScale = function(f, v) scale = v end
T.GetEffectiveScale = function() return 0.001 end
p = place()
check("liste du jeu minuscule : le bloc garde sa taille et son coin", p.how == "dernier coin" and scale == 1 and p.left == 1500 and p.top == 700, tostring(p.how) .. " " .. tostring(scale))
T.GetEffectiveScale = function() return 1 end
T.GetEffectiveAlpha = function() return 0 end
p = place()
check("liste du jeu transparente : pareil", p.how == "dernier coin" and p.top == 700, p.how)
T.GetEffectiveAlpha = function() return 1 end
T.GetEffectiveScale = function() return 1.2 end
p = place()
check("liste du jeu agrandie : le bloc suit sa taille", scale == 1.2 and p.how == "parties")
T.GetEffectiveScale = function() return 1 end
-- 4) Le nombre d'objectifs en trop, au singulier et au pluriel ; rien quand tout est montré
UIParent.GetHeight = function() return 1080 end
local function limit(k) bags = CreateFrame("Frame", "BagsBar"); bags.IsVisible = function() return true end; bags.GetEffectiveScale = function() return 1 end
  bags.GetLeft = function() return 1500 end; bags.GetRight = function() return 1900 end; bags.GetTop = function() return k end end
local seenOne, seenMany
for k = 60, 380, 4 do
  limit(k); local p = place()
  local aside = p.how == "à gauche" -- (plus la place d'un seul objectif dessous : à côté, sans ce plafond)
  local left = #many - S.shown()
  if left == 1 then seenOne = S.more():GetText() elseif left > 1 then seenMany = S.more():GetText() .. "/" .. left end
  if S.shown() < 1 or (left > 0) ~= S.more():IsShown() or (not aside and S.shown() > 1 and 510 - h[1] < k + 2) then check("place " .. k, false, S.shown() .. " " .. tostring(h[1])) end
end
check("un seul en trop : au singulier", seenOne == "+ 1 autre objectif", seenOne)
check("plusieurs : leur nombre", seenMany and seenMany:match("^%+ (%d+) autres objectifs/(%d+)$") and seenMany:match("%+ (%d+)") == seenMany:match("/(%d+)$"), seenMany)
BagsBar = nil
place()
local extra = 0
for i = S.shown() + 1, #S.blocks do if S.blocks[i].btn:IsShown() then extra = extra + 1 end end
check("aucun bloc de trop ne reste affiché", extra == 0)

-- 5) Repère posé par le joueur sur la carte : l'objectif n'est plus « suivi », et son repère n'est jamais écrasé
local g = goal(647)
G.go(g)
check("clic : l'objectif est guidé", G.guided() == g)
WAY = UiMapPoint.CreateFromCoordinates(1411, 0.11, 0.22)
check("le joueur pose son repère : plus d'objectif guidé", G.guided() == nil)
G.go(g); WAY = UiMapPoint.CreateFromCoordinates(1411, 0.11, 0.22)
INSIDE = ns.WingOf(2017, "d", "10558") or 2017
G.refresh(); RunTimers(); INSIDE = nil; G.refresh(); RunTimers()
check("une étape change : son repère à lui reste", WAY.uiMapID == 1411 and WAY.position.x == 0.11)
WAY = { }
G.go(g)
C_Map.GetUserWaypoint = function() return {} end
check("repère illisible : on se fie au nom sous la flèche", G.guided() == g)
C_Map.GetUserWaypoint = function() return WAY end
-- 6) Retiré : plus jamais guidé
G.go(g); G.remove("item", 647)
check("objectif retiré : plus guidé", G.guided() == nil)
local b4 = WAY
G.refresh(); RunTimers()
check("… et la relecture ne pose aucun repère pour lui", WAY == b4)
S.win().SetHeight = realH
if fails > 0 then error(fails .. " échec(s)") end
print("OBJECTIFS, PLACE ET GUIDAGE : OK")
