-- Confort, lot « fenêtres » : fenêtres du jeu déplacées et agrandies (ConfortFenetres.lua), boutons et forme de la
-- minicarte (ConfortMinicarte.lua), jeux entre membres de la guilde (JeuxGuilde.lua). Rien ne bouge en combat sur une
-- fenêtre protégée, couper une option remet le jeu comme avant, et les jeux ne parlent qu'à la guilde.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan", surname = "Dubois" }
NOW = 1000
function GetTime() return NOW end
COMBAT, CTRL, RIGHT, MX, MY = false, false, false, 0, 0
InCombatLockdown = function() return COMBAT end
IsControlKeyDown = function() return CTRL end
IsMouseButtonDown = function(b) return b == "RightButton" and RIGHT end
GetCursorPosition = function() return MX, MY end
IsInInstance = function() return false end
GetNormalizedRealmName = function() return "" end -- Forever : pas de royaume, « Prénom Nom- »
GUILD_ROSTER = {
  { "Drakotan Dubois-", "Officier", 1, 60, "", "Orgrimmar", "", "", true, 0, "HUNTER" },
  { "Thrallia Sombrelune-", "Membre", 3, 60, "", "Durotar", "", "", true, 0, "PRIEST" },
  { "Petit Thrall-", "Reroll", 4, 42, "", "", "", "", false, 0, "WARRIOR" },
  { "Aria Sansaddon-", "Membre", 3, 58, "", "", "", "", true, 0, "MAGE" },
}
hooksecurefunc = function(a, b, c)
  if type(a) == "string" then local old = _G[a]; _G[a] = function(...) local r = old(...); b(...); return r end
  else local old = a[b]; a[b] = function(...) local r = old(...); c(...); return r end end
end

-- Cadres simulés avec une vraie géométrie : points, échelle, parents, protection en combat
local F, SW, SH = MockFrame, 1600, 900
local function guard(self, what) if COMBAT and rawget(self, "_prot") then error("action protégée en combat : " .. what) end end
function F:SetPoint(p, rel, rp, x, y)
  guard(self, "SetPoint")
  if type(rel) == "number" then rel, rp, x, y = nil, p, rel, rp end
  local pts = rawget(self, "_points"); if not pts then pts = {}; rawset(self, "_points", pts) end
  for i, o in ipairs(pts) do if o[1] == p then table.remove(pts, i) break end end -- (même point : remplacé, comme en jeu)
  pts[#pts + 1] = { p, rel, rp or p, x or 0, y or 0 }
end
function F:ClearAllPoints() guard(self, "ClearAllPoints"); rawset(self, "_points", {}) end
function F:GetNumPoints() return #(rawget(self, "_points") or {}) end
function F:GetPoint(i) local p = (rawget(self, "_points") or {})[i or 1]; if p then return p[1], p[2], p[3], p[4], p[5] end end
function F:SetScale(s) guard(self, "SetScale"); rawset(self, "_scale", s) end
function F:GetScale() return rawget(self, "_scale") or 1 end
function F:GetEffectiveScale() return rawget(self, "_scale") or 1 end
function F:SetSize(w, h) rawset(self, "_w", w); rawset(self, "_h", h) end
function F:SetWidth(w) rawset(self, "_w", w) end
function F:GetWidth() return rawget(self, "_w") or 0 end
function F:GetHeight() return rawget(self, "_h") or 0 end
function F:GetLeft() local p = (rawget(self, "_points") or {})[1]; return p and p[4] end
function F:GetTop() local p = (rawget(self, "_points") or {})[1]; return p and (p[3] == "BOTTOMLEFT" and p[5] or SH / self:GetScale() + p[5]) end
function F:GetRight() local l = self:GetLeft(); return l and l + self:GetWidth() end
function F:GetBottom() local t = self:GetTop(); return t and t - self:GetHeight() end
function F:GetCenter() return (self:GetLeft() or 0) + self:GetWidth() / 2, 0 end
function F:GetAlpha() return rawget(self, "_alpha") or 1 end
function F:SetAlpha(a) rawset(self, "_alpha", a) end
function F:IsProtected() return rawget(self, "_prot") or false end
function F:IsForbidden() return rawget(self, "_forbidden") or false end
function F:IsMouseEnabled() return rawget(self, "_mouse") or false end
function F:EnableMouse(v) rawset(self, "_mouse", v) end
function F:IsClampedToScreen() return rawget(self, "_clamp") or false end
function F:SetClampedToScreen(v) rawset(self, "_clamp", v) end
function F:IsMovable() return rawget(self, "_movable") or false end
function F:SetMovable(v) rawset(self, "_movable", v) end
function F:StartMoving() guard(self, "StartMoving"); rawset(self, "_moving", true) end
-- Le client ancre lui-même la fenêtre lâchée, depuis le haut de l'écran
function F:StopMovingOrSizing()
  guard(self, "StopMoving")
  if rawget(self, "_moving") and DROP then rawset(self, "_points", { { "TOPLEFT", UIParent, "TOPLEFT", DROP[1], DROP[2] - SH / self:GetScale() } }) end
  rawset(self, "_moving", false)
end
function F:SetParent(p) rawset(self, "_parent", p) end
function F:GetParent() return rawget(self, "_parent") end
function F:GetName() return rawget(self, "_name") end
function F:GetObjectType() return rawget(self, "_type") or "Frame" end
function F:SetFrameStrata(v) rawset(self, "_strata", v) end
function F:GetFrameStrata() return rawget(self, "_strata") or "MEDIUM" end
function F:SetFrameLevel(v) rawset(self, "_level", v) end
function F:GetFrameLevel() return rawget(self, "_level") or 1 end
function F:RegisterForDrag(b) rawset(self, "_dragBtn", b or false) end
function F:UnregisterEvent(e) self._events[e] = nil end
function F:IsMouseOver() return rawget(self, "_over") or false end
function F:IsVisible() return self._shown end
function F:GetOwner() return rawget(self, "_owner") end
function F:SetOwner(o) rawset(self, "_owner", o) end
function F:SetMaskTexture(m) rawset(self, "_mask", m) end
local ALL = {}
function F:GetChildren()
  local out = {}
  for _, f in ipairs(ALL) do if rawget(f, "_parent") == self then out[#out + 1] = f end end
  return unpack(out)
end
function F:Hide()
  local was = self._shown
  self._shown = false
  if was then
    if self._scripts.OnHide then self._scripts.OnHide(self) end
    for _, h in ipairs(self._hooks.OnHide or {}) do h(self) end
  end
end
function CreateFrame(kind, name, parent) local f = F.new(name); f._type, f._parent = kind, parent or false; ALL[#ALL + 1] = f; return f end
UIParent:SetSize(SW, SH)
local function fire(f, script, ...)
  if f._scripts[script] then f._scripts[script](f, ...) end
  for _, h in ipairs(f._hooks[script] or {}) do h(f, ...) end
end
-- Fait passer le temps : seules les minuteries arrivées à échéance partent
local function run(sec)
  local stop = NOW + (sec or 0)
  for _ = 1, 400 do
    local best
    for i, t in ipairs(TIMERS) do if t.t <= stop and (not best or t.t < TIMERS[best].t or (t.t == TIMERS[best].t and t.s < TIMERS[best].s)) then best = i end end
    if not best then break end
    local t = table.remove(TIMERS, best)
    if t.t > NOW then NOW = t.t end
    t.fn()
  end
  NOW = stop
end

-- Fenêtres du jeu
local function window(name, w, h, prot)
  local f = CreateFrame("Frame", name, UIParent)
  f:SetSize(w, h); f._prot = prot or false
  f.TitleContainer = CreateFrame("Frame", nil, f); f.TitleContainer:SetFrameLevel(510)
  f.CloseButton = CreateFrame("Button", nil, f); f.CloseButton:SetFrameLevel(510)
  f.BorderFrame = false
  f.IsMaximized = false
  return f
end
local function gamePlace(f, x, y) rawset(f, "_points", { { "TOPLEFT", UIParent, "TOPLEFT", x, y } }) end
local perso = window("CharacterFrame", 540, 420, true)
local marchand = window("MerchantFrame", 330, 440)
local carte = window("WorldMapFrame", 700, 500); carte.ScrollContainer = false -- (repères : test_confort_lieux, test_confort_quetes)
local FULL = false
carte.IsMaximized = function() return FULL end
carte.BorderFrame = CreateFrame("Frame", nil, carte); carte.BorderFrame.TitleContainer = CreateFrame("Frame", nil, carte.BorderFrame)
carte.TitleContainer = false
carte.Maximize = function(self) FULL = true end
carte.Minimize = function(self) FULL = false; gamePlace(self, 16, -116) end
local interdit = window("HelpFrame", 300, 300); interdit._forbidden = true
UpdateUIPanelPositions = function() if perso:IsShown() and not COMBAT then gamePlace(perso, 16, -116) end end
local function openWin(f) if not (COMBAT and f._prot) then gamePlace(f, 16, -116) end f:Show(); run(0) end

-- Minicarte
Minimap:SetSize(198, 198)
MinimapBackdrop = CreateFrame("Frame", "MinimapBackdrop", Minimap)
MinimapCluster = CreateFrame("Frame", "MinimapCluster", UIParent)
MinimapCompassTexture, MinimapCompassTextureUnderlay = F.new(), F.new()
MinimapCluster.DielFrame = CreateFrame("Frame", nil, MinimapCluster)
-- Fonctions du jeu : le jeu les appelle lui-même ; l'addon jamais (appelées depuis l'addon, elles écrivent à son nom)
local GAMECALLS = 0
MinimapCluster.UpdateMinimapConfig = function() GAMECALLS = GAMECALLS + 1; Minimap:SetMaskTexture("rond") end
C_Texture = C_Texture or {}
local atlasInfo = C_Texture.GetAtlasInfo
C_Texture.GetAtlasInfo = function(a) if a == "ui-hud-minimap-frame-generic-mask" then return { width = 256, height = 256 } end return atlasInfo and atlasInfo(a) end
MinimapCluster.SetEditModeScale = function(_, s) MinimapCluster.DielFrame:ClearAllPoints(); MinimapCluster.DielFrame:SetPoint("CENTER", 55 * s, 86 * s) end
MinimapCluster:SetEditModeScale(1)
-- Boutons du zoom : sur le bord du rond (version récente du jeu : pendus à la minicarte, sans nom)
Minimap.ZoomIn = CreateFrame("Button", nil, Minimap); Minimap.ZoomIn:SetPoint("CENTER", Minimap, "BOTTOMRIGHT", -20, 42)
Minimap.ZoomOut = CreateFrame("Button", nil, Minimap); Minimap.ZoomOut:SetPoint("CENTER", Minimap, "BOTTOMRIGHT", -36, 22)
-- Œil de la recherche de groupe : au bord de la minicarte ronde, à sa place d'origine (Mode Édition)
QueueStatusButton = CreateFrame("Button", "QueueStatusButton", UIParent)
QueueStatusButton.def = true
QueueStatusButton.IsInDefaultPosition = function(self) return self.def end
QueueStatusButton.UpdateDefaultAnchor = function(self)
  GAMECALLS = GAMECALLS + 1
  if self.def then self:ClearAllPoints(); self:SetPoint("CENTER", Minimap, "CENTER", -68, -68) end
end
QueueStatusButton:UpdateDefaultAnchor()
local function mmButton(name, size, parent)
  local b = CreateFrame("Button", name, parent or Minimap)
  b:SetSize(size or 31, size or 31); b:SetPoint("CENTER", Minimap, "CENTER", 80, 0); b:Show()
  return b
end
local lib = { objects = {}, refreshed = 0 }
function lib:Refresh(n) self.refreshed = self.refreshed + 1; self.objects[n]:SetPoint("CENTER", Minimap, "CENTER", 99, 99) end
-- (une table que l'on appelle, comme la vraie)
LibStub = setmetatable({}, { __call = function(_, n) return n == "LibDBIcon-1.0" and lib or nil end })
lib.objects.Zygor = mmButton("LibDBIcon10_Zygor"); lib.objects.Attune = mmButton("LibDBIcon10_Attune")
lib.objects.Attune._scripts.OnDragStart = function() end
local autre = mmButton("AtlasMinimapButton", 32)
local pin, jeu, grand, prot = mmButton("HandyNotesPin12", 20), mmButton("MiniMapTracking", 30), mmButton("GrosCadre", 120), mmButton("BoutonProtege", 31)
prot._prot = true

ns = LoadAddon("FORGEVER")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
geterrorhandler = function() return function(e) check("aucune erreur Lua", false, e) end end
FireEvent("ADDON_LOADED", "FORGEVER"); ns.opts.minimap, ns.opts.minimapGuild = true, true
FireEvent("PLAYER_LOGIN"); run(30)
local function at(f, x, y) local p, rel, rp, px, py = f:GetPoint(1); return p == "TOPLEFT" and rel == UIParent and rp == "BOTTOMLEFT" and math.abs(px - x) < 1 and math.abs(py - y) < 1 end
local function where(f) local p = f._points and f._points[1]; return p and (tostring(p[1]) .. " " .. tostring(p[3]) .. " " .. tostring(p[4]) .. " " .. tostring(p[5])) end

---------------------------------------------------------------------------
-- Déplacer les fenêtres
---------------------------------------------------------------------------
check("au départ : la fenêtre s'ouvre à la place du jeu", (function() openWin(perso); return perso:GetPoint(1) == "TOPLEFT" and select(3, perso:GetPoint(1)) == "TOPLEFT" end)(), where(perso))
check("barre de titre : attrape la souris, la croix repasse au-dessus", perso.TitleContainer:IsMouseEnabled() and perso.CloseButton:GetFrameLevel() > perso.TitleContainer:GetFrameLevel())
check("fenêtre fermée aux addons : pas touchée", not ns._ConfortWin.list.HelpFrame and not next(interdit._hooks))
check("carte : le cadre entier ne prend pas la souris", not carte.BorderFrame:IsMouseEnabled() and carte.BorderFrame.TitleContainer:IsMouseEnabled())
local function drag(f, x, y) DROP = { x, y }; fire(f.TitleContainer or f, "OnDragStart", "LeftButton"); local m = rawget(f, "_moving"); fire(f.TitleContainer or f, "OnDragStop"); DROP = nil; return m end
check("glissée : elle bouge et sa place est retenue", drag(perso, 500, 800) and at(perso, 500, 800) and ns.db.confortWin.pos.CharacterFrame[1] == 500, where(perso))
local realLoaded = C_AddOns.IsAddOnLoaded
C_AddOns.IsAddOnLoaded = function(n) return n == "BlizzMove" or realLoaded(n) end
check("BlizzMove installé : FORGEVER déplace quand même", drag(perso, 100, 400) and at(perso, 100, 400) and drag(perso, 500, 800) and at(perso, 500, 800), where(perso))
C_AddOns.IsAddOnLoaded = realLoaded
check("retenue dans l'écran seulement pendant le déplacement", not perso:IsClampedToScreen() and not perso:IsMovable())
perso:Hide(); openWin(perso)
check("rouverte : au même endroit", at(perso, 500, 800), where(perso))
UpdateUIPanelPositions(); check("le jeu réaligne ses fenêtres : elle reste à sa place", at(perso, 500, 800), where(perso))
COMBAT = true
check("en combat : une fenêtre protégée ne bouge pas", not drag(perso, 10, 700) and at(perso, 500, 800))
perso:Hide(); rawset(perso, "_points", { { "TOPLEFT", UIParent, "TOPLEFT", 16, -116 } }); openWin(perso)
check("ouverte en combat : place du jeu, sans erreur", select(3, perso:GetPoint(1)) == "TOPLEFT")
openWin(marchand); check("en combat : une fenêtre non protégée se déplace", drag(marchand, 900, 700) and at(marchand, 900, 700))
COMBAT = false; FireEvent("PLAYER_REGEN_ENABLED"); run(0)
check("fin du combat : sa place revient", at(perso, 500, 800), where(perso))
DROP = { 300, 600 }; fire(perso, "OnDragStart"); FireEvent("PLAYER_REGEN_DISABLED"); COMBAT = true; DROP = nil
check("le combat commence pendant un déplacement : lâchée à temps", not rawget(perso, "_moving") and at(perso, 300, 600)); COMBAT = false
ns.db.confortWin.pos.MerchantFrame = { 3000, 50 }; marchand:Hide(); openWin(marchand)
check("place hors de l'écran : ramenée dedans", at(marchand, SW - 330, 440), where(marchand))
marchand:Hide(); gamePlace(marchand, -5000, 0); marchand:Show(); run(0)
check("fenêtre cachée hors écran par un autre addon : laissée là-bas", marchand:GetPoint(1) == "TOPLEFT" and select(4, marchand:GetPoint(1)) == -5000)
openWin(carte); check("carte : déplacée par son fond", drag(carte, 400, 700) and at(carte, 400, 700), where(carte))
carte:Maximize(); check("carte en plein écran : centrée, pas accrochée à la place de la petite", carte:GetPoint(1) == "CENTER", where(carte))
check("carte en plein écran : on ne la glisse pas", not drag(carte, 1, 1))
carte:Minimize(); check("petite carte : sa place revient", at(carte, 400, 700), where(carte))

---------------------------------------------------------------------------
-- Agrandir les fenêtres
---------------------------------------------------------------------------
local function size(f, dx) -- Ctrl + bouton droit maintenu, souris déplacée de dx
  MX, MY, RIGHT = 100, 100, true
  fire(f, "OnMouseDown", "RightButton")
  MX = 100 + dx
  for _, u in ipairs(ALL) do if u._scripts.OnUpdate and u._parent == false then u._scripts.OnUpdate(u) end end
  RIGHT = false; fire(f, "OnMouseUp", "RightButton")
end
CTRL = true; size(perso, 80); check("option coupée : la taille ne change pas", perso:GetScale() == 1)
ns:SetConfort("resizeWindows", true)
CTRL = false; size(perso, 80); check("sans Ctrl : rien", perso:GetScale() == 1)
CTRL = true; size(perso, 80)
check("Ctrl + clic droit vers la droite : 120 %", math.abs(perso:GetScale() - 1.2) < 0.001 and ns.db.confortWin.scale.CharacterFrame == 1.2, perso:GetScale())
check("le coin haut gauche n'a pas bougé", math.abs(perso:GetLeft() * 1.2 - 300) < 1 and math.abs(perso:GetTop() * 1.2 - 600) < 1, where(perso))
size(perso, 5000); check("jamais plus de 150 %", math.abs(perso:GetScale() - 1.5) < 0.001, perso:GetScale())
size(perso, -120); size(perso, 0); check("la taille repart de la précédente", math.abs(perso:GetScale() - 1.2) < 0.001, perso:GetScale())
perso:Hide(); perso:SetScale(1); openWin(perso); check("rouverte : même taille", math.abs(perso:GetScale() - 1.2) < 0.001)
check("rouverte : même place à l'écran", math.abs(perso:GetLeft() * 1.2 - 300) < 1, where(perso))
COMBAT = true; size(perso, -120); check("en combat : taille gardée", math.abs(perso:GetScale() - 1.2) < 0.001); COMBAT = false
ns:SetConfort("resizeWindows", false); check("option coupée : taille du jeu", perso:GetScale() == 1 and ns.db.confortWin.scale.CharacterFrame == 1.2)
ns:SetConfort("resizeWindows", true); check("option remise : la taille revient", math.abs(perso:GetScale() - 1.2) < 0.001)
ns.ConfortRow("resizeWindowsReset").run()
check("« Remettre » : toutes les tailles oubliées", perso:GetScale() == 1 and not next(ns.db.confortWin.scale))

ns:SetConfort("moveWindows", false)
check("déplacement coupé : la fenêtre retourne à la place du jeu", select(3, perso:GetPoint(1)) == "TOPLEFT" and ns.db.confortWin.pos.CharacterFrame ~= nil, where(perso))
check("déplacement coupé : elle ne se glisse plus", not drag(perso, 5, 5))
ns:SetConfort("resizeWindows", false); check("les deux coupées : barres de titre rendues", not perso.TitleContainer:IsMouseEnabled())
ns:SetConfort("moveWindows", true); check("remis : la place revient", math.abs(perso:GetLeft() - 300) < 1, where(perso))
ns.ConfortRow("moveWindowsReset").run()
check("« Remettre » : toutes les places oubliées", select(3, perso:GetPoint(1)) == "TOPLEFT" and not next(ns.db.confortWin.pos), where(perso))
local tard = window("ProfessionsFrame", 600, 500)
FireEvent("ADDON_LOADED", "Blizzard_Professions"); run(0)
check("fenêtre chargée à la demande : déplaçable aussi", ns._ConfortWin.list.ProfessionsFrame ~= nil)

---------------------------------------------------------------------------
-- Barre des boutons de la minicarte
---------------------------------------------------------------------------
local bar = ns._ConfortBar
local Z, A, P, G = lib.objects.Zygor, lib.objects.Attune, WFOMinimapButton, WFOMinimapGuildButton
check("au départ : rien n'est rangé", not next(bar.taken) and not WFOMinimapBarButton and Z:GetParent() == Minimap)
ns:SetConfort("mmCollect", true)
local B = FORGEVERBarreBoutons
check("boutons rangés, barre fermée", Z:GetParent() == B and A:GetParent() == B and autre:GetParent() == B and not B:IsShown() and WFOMinimapBarButton:IsShown())
check("repères, boutons du jeu, grands cadres et cadres protégés : laissés", pin:GetParent() == Minimap and jeu:GetParent() == Minimap and grand:GetParent() == Minimap and prot:GetParent() == Minimap)
check("boutons FORGEVER : sur la minicarte", P:GetParent() == Minimap and G:GetParent() == Minimap)
Z:ClearAllPoints(); Z:SetPoint("CENTER", Minimap, "CENTER", 5, 5); Z:SetParent(Minimap)
check("son addon veut le remettre : il reste dans la barre", Z:GetParent() == B and select(2, Z:GetPoint(1)) == B)
check("rangé, il ne se glisse plus", A._dragBtn == false)
WFOMinimapBarButton._scripts.OnClick(WFOMinimapBarButton, "LeftButton"); check("clic : la barre s'ouvre", B:IsShown())
check("ordre alphabétique : Atlas, Attune, Zygor", select(4, autre:GetPoint(1)) * autre:GetScale() < select(4, A:GetPoint(1)) and select(4, A:GetPoint(1)) < select(4, Z:GetPoint(1)))
A:Hide(); run(0); check("bouton caché par son addon : sa place se libère", B:GetWidth() == 2 * 36 + 12, B:GetWidth()); A:Show(); run(0)
check("bouton montré à nouveau : il reprend sa place", B:GetWidth() == 3 * 36 + 12, B:GetWidth())
ns:SetConfort("mmDir", "bottom"); check("sens d'ouverture choisi : vers le bas, en colonne", B:GetPoint(1) == "TOP" and B:GetWidth() == 48, where(B))
ns:SetConfort("mmDir", "auto")
run(60); check("fermeture automatique coupée : elle reste ouverte", B:IsShown())
ns:SetConfort("mmAutoClose", 5); bar.close(); bar.open()
B._over = true; run(20); check("souris dessus : elle reste ouverte", B:IsShown())
B._over = false; run(4); check("souris partie : encore un instant", B:IsShown()); run(3); check("puis elle se referme seule", not B:IsShown())
local nT = #TIMERS; run(30); check("barre fermée : plus aucune minuterie", #TIMERS <= nT and not B:IsShown())
-- Boutons laissés sur la minicarte
local menu
local oldMenu = ns._OpenChoiceMenu
ns._OpenChoiceMenu = function(_, e, pick) menu = { e = e, pick = pick } end
ns.ConfortRow("mmKeep").run(CreateFrame("Button"))
check("liste des boutons : les trois, par leur nom d'addon", #menu.e == 3 and menu.e[1][2]:find("^Atlas") and menu.e[2][2]:find("^Attune") and menu.e[3][2]:find("^Zygor"), menu.e[1] and menu.e[1][2])
menu.pick("LibDBIcon10_Zygor")
check("Zygor laissé sur la minicarte, à sa place", Z:GetParent() == Minimap and select(4, Z:GetPoint(1)) == 99 and rawget(Z, "SetPoint") == nil and ns.db.confortBar.keep.LibDBIcon10_Zygor, where(Z))
check("la liste reste ouverte et le montre", menu.e[3][2]:find("reste sur la minicarte") ~= nil)
menu.pick("LibDBIcon10_Zygor"); check("second clic : dans la barre", Z:GetParent() == B and not ns.db.confortBar.keep.LibDBIcon10_Zygor)
-- Ordre de la barre choisi par le joueur
local function x(b) return select(4, b:GetPoint(1)) * b:GetScale() end
ns.ConfortRow("mmOrder").run(CreateFrame("Button"))
check("ordre de la barre : « Ordre alphabétique », puis les boutons", menu.e[1][1] == "_abc" and #menu.e == 4 and menu.e[2][2]:find("^Atlas"), menu.e[2] and menu.e[2][2])
menu.pick("LibDBIcon10_Zygor")
check("Zygor mis en premier dans la barre", x(Z) < x(autre) and x(autre) < x(A), x(Z))
check("la liste suit le nouvel ordre", menu.e[2][1] == "LibDBIcon10_Zygor")
menu.pick("_abc")
check("ordre alphabétique de nouveau", x(autre) < x(A) and x(A) < x(Z) and ns.db.mmOrder == nil)
-- Un autre addon reprend un bouton déjà rangé (son propre rangement, caché ; transparent) : la barre le récupère
local ailleursBarre = CreateFrame("Frame", "AutreRangement", UIParent); ailleursBarre:Hide()
for _, m in ipairs({ "SetParent", "SetAlpha", "SetPoint", "ClearAllPoints" }) do rawset(A, m, nil) end
A:SetParent(ailleursBarre); A:SetAlpha(0)
bar.close(); bar.open(); run(1)
check("bouton repris par un autre addon : remis dans la barre, visible", A:GetParent() == B and A:GetAlpha() == 1 and select(2, A:GetPoint(1)) == B, A:GetParent() and A:GetParent():GetName())
check("et de nouveau tenu en place", rawget(A, "SetParent") ~= nil and rawget(A, "SetPoint") ~= nil)
ns._OpenChoiceMenu = oldMenu
ns:SetConfort("mmOurs", true); check("boutons FORGEVER rangés aussi, sur demande", P:GetParent() == B and G:GetParent() == B)
ns:SetConfort("mmOurs", false); check("puis remis au bord", P:GetParent() == Minimap and P:GetPoint(1) == "CENTER" and select(2, P:GetPoint(1)) == Minimap)
local neuf = mmButton("LibDBIcon10_Neuf"); lib.objects.Neuf = neuf
FireEvent("ADDON_LOADED", "Neuf"); run(3); check("addon chargé ensuite : son bouton est rangé", neuf:GetParent() == B)
local ailleurs = mmButton("LibDBIcon10_Ailleurs", 31, CreateFrame("Frame", "AutreBarre", UIParent)); lib.objects.Ailleurs = ailleurs
bar.refresh(); check("bouton déjà rangé par un autre addon : laissé chez lui", ailleurs:GetParent()._name == "AutreBarre")
COMBAT = true; local enCombat = mmButton("LibDBIcon10_Combat"); lib.objects.Combat = enCombat; bar.refresh()
check("en combat : on attend", enCombat:GetParent() == Minimap); COMBAT = false; FireEvent("PLAYER_REGEN_ENABLED"); check("fin du combat : rangé", enCombat:GetParent() == B)
-- Maj + clic droit : la liste de courses ; clic droit seul : les réglages
local craftList, settingsOpen = 0, 0
local oldCraft, oldSettings = ns.OpenCraftList, ns.ShowSettings
ns.OpenCraftList = function() craftList = craftList + 1 end
ns.ShowSettings = function() settingsOpen = settingsOpen + 1 end
IsShiftKeyDown = function() return true end
WFOMinimapBarButton._scripts.OnClick(WFOMinimapBarButton, "RightButton")
IsShiftKeyDown = function() return false end
WFOMinimapBarButton._scripts.OnClick(WFOMinimapBarButton, "RightButton")
check("bouton de la barre : Maj + clic droit, la liste de courses ; clic droit, les réglages", craftList == 1 and settingsOpen == 1, craftList .. "/" .. settingsOpen)
IsShiftKeyDown = function() return true end
WFOMinimapButton._scripts.OnClick(WFOMinimapButton, "RightButton")
IsShiftKeyDown = function() return false end
check("bouton « Mon personnage » : Maj + clic droit, la liste de courses", craftList == 2)
ns.OpenCraftList, ns.ShowSettings = oldCraft, oldSettings
-- Bouton de la barre glissé ailleurs, puis remis à sa place
ns.db.minimapBar.angle = 45; ns.PlaceMinimapButton(WFOMinimapBarButton)
local _, _, _, bx0 = WFOMinimapBarButton:GetPoint(1)
ns.ConfortRow("mmBarReset").run()
local _, _, _, bx, by = WFOMinimapBarButton:GetPoint(1)
check("bouton de la barre remis à gauche de la minicarte", bx0 > 0 and bx < -100 and math.abs(by) < 0.01 and ns.db.minimapBar.angle == 180, bx)
ns:SetConfort("mmCollect", false)
check("option coupée : tout revient sur la minicarte", Z:GetParent() == Minimap and A:GetParent() == Minimap and autre:GetParent() == Minimap and select(4, autre:GetPoint(1)) == 80 and autre:GetScale() == 1 and not WFOMinimapBarButton:IsShown() and not B:IsShown(), where(autre))
check("option coupée : glisser marche à nouveau", A._dragBtn == "LeftButton" and rawget(A, "SetParent") == nil)

---------------------------------------------------------------------------
-- Minicarte carrée, et où la déplacer
---------------------------------------------------------------------------
local function edge(b) local _, _, _, x, y = b:GetPoint(1); return math.max(math.abs(x), math.abs(y)), math.sqrt(x * x + y * y) end
local _, r0 = edge(P); check("ronde : les boutons sur un cercle", math.abs(r0 - 109) < 0.5, r0)
lib.refreshed = 0
ns:SetConfort("mmSquare", true)
check("carrée : masque changé, anneau effacé, lune dans le coin", Minimap._mask:find("ChatFrameBackground") and MinimapCompassTexture:GetAlpha() == 0 and select(3, MinimapCluster.DielFrame:GetPoint(1)) == "TOPRIGHT")
local m1, r1 = edge(P); check("boutons FORGEVER au bord du carré, 5 points dehors comme ceux des autres addons (LibDBIcon)", math.abs(m1 - 104) < 0.5 and r1 > 104.5, m1)
-- (capture du 11/12/2026 : à gauche, les nôtres 5 points plus loin que ceux des autres addons)
local angle0 = ns.db.minimap.angle
ns.db.minimap.angle = 180; ns.PlaceMinimapButton(P)
local _, _, _, px, py = P:GetPoint(1)
check("à gauche : sur la ligne des autres boutons (x = -104)", math.abs(px + 104) < 0.01 and math.abs(py) < 0.01, px)
ns.db.minimap.angle = 225; ns.PlaceMinimapButton(P); _, _, _, px, py = P:GetPoint(1)
check("dans un coin : un peu rentré, comme les autres addons", math.abs(px - py) < 0.01 and px > -104 and px < -96, px)
ns.db.minimap.angle = angle0; ns.PlaceMinimapButton(P)
check("les boutons des autres addons suivent", GetMinimapShape() == "SQUARE" and lib.refreshed > 0)
local function eyeAt() local _, rel, _, x, y = QueueStatusButton:GetPoint(1); return rel, x, y end
local _, ex, ey = eyeAt()
check("œil de la recherche de groupe : au coin du carré, comme les autres boutons (capture du 11/12/2026)",
  math.abs(ex - ey) < 0.01 and ex < -90 and ex > -104, ex)
QueueStatusButton:UpdateDefaultAnchor(); _, ex = eyeAt()
check("… le jeu le replace (taille de la minicarte) : de nouveau au coin", ex < -90, ex)
QueueStatusButton.def = false; QueueStatusButton:ClearAllPoints(); QueueStatusButton:SetPoint("CENTER", Minimap, "CENTER", 10, -40)
ns:SetConfort("mmSquare", false); ns:SetConfort("mmSquare", true); _, ex, ey = eyeAt()
check("… déplacé en Mode Édition : laissé où tu l'as mis", ex == 10 and ey == -40)
QueueStatusButton.def = true; QueueStatusButton:UpdateDefaultAnchor()
local function zoomAt(b) local p, rel, rp, x, y = b:GetPoint(1); return p == "CENTER" and rel == Minimap and rp == "BOTTOMRIGHT" and x, y end
local zx, zy = zoomAt(Minimap.ZoomIn)
local ox, oy = zoomAt(Minimap.ZoomOut)
check("boutons du zoom : au coin du carré, juste dehors", zx == 12 and zy == 34 and ox == 12 and oy == 10, tostring(zx) .. "," .. tostring(zy))
MinimapCluster:UpdateMinimapConfig(); check("le jeu remet le rond : carrée juste après", Minimap._mask ~= "rond")
MinimapCluster:SetEditModeScale(1.5); check("taille changée en Mode Édition : la lune revient au coin", select(3, MinimapCluster.DielFrame:GetPoint(1)) == "TOPRIGHT")
local before = GAMECALLS
ns:SetConfort("mmSquare", false)
check("coupée : ronde comme avant, avec le masque du jeu", Minimap._mask == "ui-hud-minimap-frame-generic-mask" and GetMinimapShape == nil and MinimapCompassTexture:GetAlpha() == 1, Minimap._mask)
check("coupée : aucune fonction du jeu rappelée par l'addon (masque, place de l'œil)", GAMECALLS == before, GAMECALLS - before)
_, ex, ey = eyeAt(); check("coupée : l'œil reprend la place du jeu", ex == -68 and ey == -68, ex)
check("coupée : la lune reprend la place du jeu", select(4, MinimapCluster.DielFrame:GetPoint(1)) == 55 * 1.5, where(MinimapCluster.DielFrame))
zx, zy = zoomAt(Minimap.ZoomIn); ox, oy = zoomAt(Minimap.ZoomOut)
check("coupée : les boutons du zoom reprennent leur place", zx == -20 and zy == 42 and ox == -36 and oy == 22, tostring(zx) .. "," .. tostring(zy))
local _, r2 = edge(P); check("coupée : boutons sur le cercle", math.abs(r2 - 109) < 0.5)
LOADED_ADDONS.ElvUI = true; Minimap._mask = "elvui"; ns:SetConfort("mmSquare", true)
check("ElvUI : minicarte laissée telle quelle, et c'est dit", Minimap._mask == "elvui" and GetMinimapShape == nil and ns.ConfortRow("mmSquare").note():find("ElvUI"))
ns:SetConfort("mmSquare", false); LOADED_ADDONS.ElvUI = nil
GetMinimapShape = function() return "SQUARE" end; ns:SetConfort("mmSquare", true); check("déjà carrée avec un autre addon : rien", Minimap._mask == "elvui"); ns:SetConfort("mmSquare", false); GetMinimapShape = nil
SCREEN = {}; ns.ConfortRow("mmMove").run(); check("déplacer la minicarte : le Mode Édition est expliqué", SCREEN[1] and SCREEN[1]:find("Mode Édition"))
ns:SetConfort("minimapPerso", false); check("bouton « Mon personnage » : même réglage que dans les options", ns.opts.minimap == false and not P:IsShown()); ns:SetConfort("minimapPerso", true)

---------------------------------------------------------------------------
-- Jeux de la guilde : deux joueurs, chacun avec son addon
---------------------------------------------------------------------------
local ME, HER = "Drakotan Dubois", "Thrallia Sombrelune"
local J = ns._Jeux
local function msgs() local out = {}; for _, m in ipairs(SENT) do if m[1] == J.prefix then out[#out + 1] = m end end return out end
-- Son addon : le même fichier, avec son propre espace
local hers = setmetatable({ db = {}, printed = {} }, { __index = ns })
hers.ConfortDefine = function() end
hers.ConfortEvent = function() end
hers.ConfortWhen = function(_, fn) hers.switch = fn end
hers.GuildMe = function() return HER end
hers.Print = function(t) hers.printed[#hers.printed + 1] = t end
assert(loadfile("FORGEVER/JeuxGuilde.lua"))("FORGEVER", hers)
local K = hers._Jeux
SENT = {}
local names, WIRE = { [ME] = J, [HER] = K }, true
local speaker = ME
C_ChatInfo.SendAddonMessage = function(prefix, msg, chan, to)
  assert(#msg <= 255); SENT[#SENT + 1] = { prefix, msg, chan, to }
  if prefix == J.prefix and chan == "GUILD" then return 0 end -- (tables à plusieurs : test_jeux_tables.lua)
  if prefix == J.prefix and WIRE then
    assert(chan == "WHISPER" and names[to], "destinataire inattendu : " .. tostring(to))
    local from = to == ME and HER or ME
    C_Timer.After(0.05, function() names[to].receive(prefix, msg, "WHISPER", from .. "-") end)
  end
  return 0
end
check("option coupée au départ : aucun message, fenêtre fermée", ns:ConfortOn("guildGames") == false and (function() SCREEN = {}; ns:ShowGuildGames(); return FORGEVERJeux == nil and SCREEN[1]:find("Active d'abord") end)())
J.receive(J.prefix, "1~I~77~D", "WHISPER", HER .. "-"); check("option coupée : une invitation ne montre rien", select(2, J.state()) == nil and FORGEVERJeuxInvitation == nil)
ns:SetConfort("guildGames", true); hers.switch(true)
ns:GuildDB().members[HER] = { class = "PRIEST", level = 60, seen = os.time() }
J.receive(J.prefix, "1~E~0", "WHISPER", HER .. "-") -- (elle a répondu au signe : ses jeux sont allumés)
ns:ShowGuildGames(); local win = FORGEVERJeux
check("fenêtre ouverte : les membres en ligne, ceux qui ont FORGEVER d'abord", win:IsShown() and win.rows[1] and win.rows[1].name == HER and win.rows[2].name == "Aria Sansaddon" and not win.rows[3], win.rows[1] and win.rows[1].name)
check("sans FORGEVER connu : c'est dit au survol", not win.rows[1].go.tip and win.rows[2].go.tip:find("pas FORGEVER"))
check("trois jeux au choix", win.tabs[1].text:GetText() == "Death Roll" and win.tabs[2].text:GetText() == "Haut/Bas" and win.tabs[3].text:GetText() == "Morpion")

-- Morpion
win.tabs[3]._scripts.OnClick(win.tabs[3]); win.rows[1].go._scripts.OnClick(win.rows[1].go); run(1)
local _, asked = K.state()
local firstWhisper = (function() for _, m in ipairs(SENT) do if m[3] == "WHISPER" then return m end end end)()
check("invitation reçue chez elle, par message caché", asked and asked.game == "M" and asked.from == ME and firstWhisper and firstWhisper[4] == HER)
check("fenêtre ouverte : les tables ouvertes demandées à la guilde (message caché)", SENT[1][3] == "GUILD" and SENT[1][2] == "1~Q~0", SENT[1][2])
check("elle voit la fenêtre d'invitation", FORGEVERJeuxInvitation:IsShown() and FORGEVERJeuxInvitation.msg._text == "Drakotan Dubois te propose une partie.", FORGEVERJeuxInvitation.msg._text)
K.answer(true); run(1)
local s1, s2 = J.state(), K.state()
check("acceptée : partie commencée des deux côtés, l'invitée commence", s1.state == "play" and s2.state == "play" and s2.first and not s1.first)
check("pas mon tour : mon clic ne fait rien", J.move(true, 5) == false and not next(s1.g.cells))
K.move(true, 5); run(1); check("son coup arrive chez moi", s1.g.cells[5] == "foe" and s2.g.cells[5] == "me" and win.cells[5].text._text == "X", win.cells[5].text._text)
check("case prise : refusée", J.move(true, 5) == false)
win.cells[1]._scripts.OnClick(win.cells[1]); run(1); K.move(true, 2); run(1); J.move(true, 8); run(1); K.move(true, 3); run(1); J.move(true, 7); run(1)
check("case jouée au clic", s2.g.cells[1] == "foe")
K.move(true, 4); run(1); J.move(true, 6); run(1); check("grille en cours", s1.state == "play" and s1.n == 8)
K.move(true, 9); run(1); check("grille pleine sans alignement : égalité", s1.result == "draw" and s2.result == "draw" and s1.wins.me == 0, s1.result)
J.again(); run(1); check("rejouer : j'attends sa réponse", s1.state == "over" and s2.again.foe); K.again(); run(1)
check("revanche : c'est à moi de commencer", s1.state == "play" and s1.round == 2 and s1.first and not s2.first)
J.move(true, 1); run(1); K.move(true, 4); run(1); J.move(true, 2); run(1); K.move(true, 5); run(1); J.move(true, 3); run(1)
check("trois alignés : gagné chez moi, perdu chez elle", s1.result == "win" and s2.result == "lose" and s1.wins.me == 1 and s2.wins.foe == 1)
check("affichage : score et résultat", win.score._text == "Toi 1 · 0 Thrallia" and win.turn._text:find("Gagné") ~= nil, win.score._text)
win.quit._scripts.OnClick(win.quit); run(1); check("quitter : fini des deux côtés", J.state() == nil and K.state() == nil)

-- Dés : le /rand du jeu
local RAND
RANDOM_ROLL_RESULT = "%s obtient un %d (%d-%d)."
RandomRoll = function(lo, hi) RAND = { lo, hi } end
local n1, v1, lo1, hi1 = J.parse("Drakotan obtient un 437 (1-1000).")
check("ligne du jeu lue", n1 == "Drakotan" and v1 == 437 and lo1 == 1 and hi1 == 1000)
run(12); win.tabs[1]._scripts.OnClick(win.tabs[1]); J.invite(HER); run(1); K.answer(true); run(1); s1, s2 = J.state(), K.state()
J.roll(); check("pas mon tour : aucun dé lancé", RAND == nil)
K.move(true, 1000); run(1); K.move(true, 900); check("elle ne peut pas jouer deux fois", s1.n == 1 and s1.g.max == 1000)
win.roll._scripts.OnClick(win.roll); check("mon clic lance le vrai /rand, de 1 au dernier résultat", RAND and RAND[1] == 1 and RAND[2] == 1000)
RAND = nil; J.roll(); check("un seul lancer à la fois", RAND == nil)
FireEvent("CHAT_MSG_SYSTEM", "Thrallia obtient un 3 (1-1000)."); FireEvent("CHAT_MSG_SYSTEM", "Drakotan obtient un 3 (1-100)."); FireEvent("CHAT_MSG_SYSTEM", {})
check("lancer d'un autre, autre dé ou texte illisible : ignorés", s1.n == 1 and select(3, J.state()) ~= nil)
FireEvent("CHAT_MSG_SYSTEM", "Drakotan obtient un 437 (1-1000)."); run(1)
check("mon résultat : joué et envoyé", s1.g.max == 437 and s2.g.max == 437 and s2.n == 2 and select(3, J.state()) == nil)
FireEvent("CHAT_MSG_SYSTEM", "Drakotan obtient un 12 (1-437)."); check("un /rand fait à la main ne compte pas", s1.n == 2)
check("affichage du dé", win.big._text == "437" and win.info._text == "Prochain lancer : de 1 à 437" and win.log._text:find("Toi : 437 (1-1000)", 1, true), win.log._text)
K.move(true, 500); run(1); check("nombre plus grand que le dé : refusé", s1.n == 2 and s2.n == 2)
J.receive(J.prefix, "1~P~" .. s1.id .. "~1~2~999", "WHISPER", HER .. "-"); check("même envoyé par un addon trafiqué", s1.n == 2)
J.receive(J.prefix, "1~P~" .. s1.id .. "~1~2~5", "WHISPER", "Petit Thrall-"); check("coup d'un autre joueur : ignoré", s1.n == 2)
K.move(true, 1); run(1); check("elle tombe sur 1 : j'ai gagné", s1.result == "win" and s2.result == "lose")
J.leave(nil, true); run(1)

-- Haut/Bas
run(12); ns.db.jeu = "H"; J.invite(HER); run(1); K.answer(true); run(1); s1, s2 = J.state(), K.state()
K.move(true, 50); run(1); J.move(true, 50); run(1); check("manche à égalité : à refaire", s1.g.a == 0 and s1.g.b == 0 and s1.n == 2)
K.move(true, 20); run(1); J.move(true, 80); run(1); check("le plus haut gagne la manche", s1.g.a == 1 and s2.g.b == 1)
K.move(true, 10); run(1); J.move(true, 11); run(1); check("deux manches : partie gagnée", s1.result == "win" and s2.result == "lose")
J.leave(nil, true); run(1)

-- Silences, refus et limites
run(12); win:Hide(); SCREEN = {}; hers.printed = {}
J.invite(HER); run(1); K.answer(false); run(1); check("refusée : dit sans insister", J.state() == nil and SCREEN[#SCREEN]:find("ne veut pas jouer"), SCREEN[#SCREEN])
J.invite(HER); run(1); check("réinvitée tout de suite : elle n'est pas dérangée", select(2, K.state()) == nil); run(40)
check("pas de réponse : l'invitation s'éteint", J.state() == nil and SCREEN[#SCREEN]:find("n'a pas répondu"), SCREEN[#SCREEN])
COMBAT = true; J.invite(HER); run(1); check("en combat : refus tout seul, sans fenêtre", select(2, K.state()) == nil and J.state() == nil and SCREEN[#SCREEN]:find("occupé")); COMBAT = false
run(12); J.invite(HER); run(1); check("invitation puis…", select(2, K.state()) ~= nil); J.leave(nil, true); run(1); check("… annulée : sa fenêtre se ferme", select(2, K.state()) == nil and not FORGEVERJeuxInvitation:IsShown())
run(12); J.invite(HER); run(1); K.answer(true); run(1); WIRE = false; run(140)
check("elle ne répond plus : partie arrêtée", J.state() == nil, SCREEN[#SCREEN]); WIRE = true
local before = #msgs(); K.leave(nil, false); run(30)
J.receive(J.prefix, "1~P~4242~1~0~5", "WHISPER", HER .. "-"); run(1); J.receive(J.prefix, "1~P~4242~1~0~5", "WHISPER", HER .. "-"); run(1)
check("coup d'une partie oubliée : l'autre est libéré, une seule fois", #msgs() == before + 1 and SENT[#SENT][2] == "1~C~4242", #msgs() - before)
before = #msgs()
J.receive(J.prefix, "1~I~99~D", "WHISPER", "Inconnu Total-"); J.receive("AUTRE", "1~I~99~D", "WHISPER", HER .. "-"); J.receive(J.prefix, "1~I~99~D", "GUILD", HER .. "-"); J.receive(J.prefix, "n'importe quoi", "WHISPER", HER .. "-"); run(1)
check("inconnu, autre addon, autre canal, texte abîmé : ignorés", select(2, J.state()) == nil and #msgs() == before)
J.receive(J.prefix, "9~I~98~D", "WHISPER", HER .. "-"); run(1); check("autre version : dit au lieu de laisser attendre", SENT[#SENT][2] == "1~R~98~v", SENT[#SENT][2])
run(12); J.receive(J.prefix, "1~I~97~M", "WHISPER", HER .. "-"); check("invitation chez moi", select(2, J.state()) ~= nil and FORGEVERJeuxInvitation:IsShown())
FireEvent("PLAYER_REGEN_DISABLED"); run(1); check("le combat commence : la fenêtre d'invitation s'en va", select(2, J.state()) == nil and SENT[#SENT][2] == "1~R~97~b")
run(12); J.receive(J.prefix, "1~I~96~M", "WHISPER", HER .. "-"); local q = FORGEVERJeuxInvitation.quiet; q._scripts.OnClick(q); run(12)
J.receive(J.prefix, "1~I~95~M", "WHISPER", HER .. "-"); run(1); check("« Pas maintenant » : plus d'invitation pendant 30 minutes", select(2, J.state()) == nil and SENT[#SENT][2] == "1~R~95~q")
-- Débit : jamais plus de 5 messages d'un coup, puis 1 par seconde
WIRE = false; run(60); before = #msgs()
for i = 1, 12 do J.send(HER, "C", tostring(200 + i)) end
run(2); check("rafale : cinq ou six messages d'abord", #msgs() - before >= 5 and #msgs() - before <= 7, #msgs() - before)
run(15); check("puis un par seconde, aucun perdu, dans l'ordre", #msgs() == before + 12 and SENT[#SENT][2] == "1~C~212", #msgs() - before)
local ask = C_ChatInfo.SendAddonMessage; run(20); before = #msgs()
C_ChatInfo.SendAddonMessage = function() return 11 end; J.send(HER, "C", "400"); run(8); C_ChatInfo.SendAddonMessage = ask; run(8)
check("messages suspendus par le jeu : envoyé à la reprise", #msgs() == before + 1 and SENT[#SENT][2] == "1~C~400")
before = #msgs()
run(60); for i = 1, 20 do K.receive(K.prefix, "1~P~" .. (300 + i) .. "~1~0~5", "WHISPER", ME .. "-") end
run(0); check("rafale de faux coups : une seule réponse", #msgs() - before <= 1, #msgs() - before)
-- (à plusieurs : messages cachés au canal de la guilde, jamais une ligne dans la discussion)
check("messages : cachés, chuchotés ou au canal caché de la guilde, jamais dans la discussion", (function() for _, m in ipairs(msgs()) do if m[3] ~= "WHISPER" and not (m[3] == "GUILD" and m[2]:match("^1~[QTXJWGRLKVHBY]~")) then return false end end return true end)())
-- Commande, et option coupée en pleine partie
WIRE = true; run(2000); SCREEN = {}; SlashCmdList.WFOPTIMIZER("jeux"); check("/wfo jeux ouvre la fenêtre", win:IsShown()); SlashCmdList.WFOPTIMIZER("games"); check("/wfo games la referme", not win:IsShown())
J.invite(HER); run(1); K.answer(true); run(1); check("partie en cours", J.state() and J.state().state == "play")
ns:SetConfort("guildGames", false); run(1); check("option coupée : partie arrêtée, l'autre prévenue", J.state() == nil and K.state() == nil)
before = #msgs(); FireEvent("CHAT_MSG_ADDON", J.prefix, "1~I~94~D", "WHISPER", HER .. "-"); run(1); check("option coupée : plus rien n'est écouté", select(2, J.state()) == nil and #msgs() == before)
-- Aucun mot de pari ni d'or dans les textes des jeux
local src = io.open("FORGEVER/JeuxGuilde.lua"):read("a"):lower()
check("aucune mise ni pièce d'or dans les jeux", not (src:find("%f[%a]pari%f[%A]") or src:find("%f[%a]mises?%f[%A]") or src:find("pièces d'or") or src:find("%f[%a]gold%f[%A]")))

print(fails == 0 and "CONFORT FENÊTRES OK" or (fails .. " échec(s)"))
if fails > 0 then os.exit(1) end
