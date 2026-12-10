local ADDON, ns = ...

-- Confort : fenêtres du jeu déplacées à la souris et agrandies, avec leur place et leur taille retenues.
-- Comportement et leçons étudiés dans OneForAll (GPL-3), écrits ici pour FORGEVER. Règles suivies :
--  * une fenêtre protégée n'est jamais touchée en combat (tout est refait à la fin du combat) ;
--  * rien n'est écrit dans les fenêtres ni les tables de Blizzard : notre suivi est à part (WIN), et seuls HookScript et
--    hooksecurefunc servent à passer après le jeu ;
--  * option coupée : les accroches ne font plus rien, et les fenêtres retrouvent leur place et leur taille.

local applyAll, resetPos, resetScale
-- BlizzMove déplace déjà ces fenêtres : deux addons se disputeraient leur place
local function other()
  local ok, v = pcall(C_AddOns.IsAddOnLoaded, "BlizzMove")
  return ok and v and true or false
end
local function moveOn() return ns:ConfortOn("moveWindows") and not other() end

ns.ConfortDefine("cadres", "Fenêtres du jeu", {
  { key = "moveWindows", label = "Déplacer les fenêtres du jeu", desc = "Personnage, marchand, carte, sacs… : fais-les glisser, elles se rouvrent au même endroit.", def = true, ofa = "moveWindows",
    tip = "Attrape-les par la barre du haut ou par le fond. En combat, certaines fenêtres restent en place.",
    note = function() return other() and "|cffffd100Déjà fait par BlizzMove|r" or nil end,
    more = { { key = "moveWindowsReset", kind = "action", button = "Remettre", run = function() resetPos() end } } },
  { key = "resizeWindows", label = "Agrandir ou réduire les fenêtres du jeu", desc = "Ctrl + clic droit maintenu sur une fenêtre : vers la droite elle grandit, vers la gauche elle rétrécit.", def = false, ofa = "resizeWindows",
    tip = "De 50 à 150 %. Chaque fenêtre garde sa taille.",
    more = { { key = "resizeWindowsReset", kind = "action", button = "Remettre", run = function() resetScale() end } } },
})

local KEYS = { "moveWindows", "resizeWindows" }
-- Fenêtres qui existent sur Forever (interface du client). Absentes exprès : le butin (le Mode Édition le place), les jets
-- de butin (leurs boutons Besoin et Cupidité ne répondaient plus chez certains joueurs) et la boutique.
local NAMES = {
  "CharacterFrame", "PlayerSpellsFrame", "ProfessionsFrame", "ProfessionsBookFrame", "WorldMapFrame", "QuestLogPopupDetailFrame",
  "GossipFrame", "QuestFrame", "MerchantFrame", "BankFrame", "GuildBankFrame", "ContainerFrameCombinedBags", "MailFrame", "OpenMailFrame",
  "TradeFrame", "AuctionHouseFrame", "ClassTrainerFrame", "TaxiFrame", "PetStableFrame", "InspectFrame", "DressUpFrame", "ItemTextFrame",
  "ItemSocketingFrame", "TabardFrame", "GuildRegistrarFrame", "PetitionFrame", "FriendsFrame", "SocialUIFrame", "CommunitiesFrame",
  "PVEFrame", "LFGParentFrame", "EncounterJournal", "AchievementFrame", "CollectionsJournal", "CalendarFrame", "LegacySystemFrame",
  "MacroFrame", "ClickBindingFrame", "CooldownViewerSettings", "AddonList", "SettingsPanel", "HelpFrame", "GameMenuFrame",
}
-- Pages qui couvrent toute leur fenêtre et prennent la souris : elles servent aussi à l'attraper
local GRIPS = { LFGParentFrame = { "LFGWhoListFrame", "LFGListingFrame", "LFGBrowseFrame" } }
local BAGS, MAP = "ContainerFrameCombinedBags", "WorldMapFrame"
local MIN, MAX, STEP = 0.5, 1.5, 0.05

-- Suivi de chaque fenêtre : { f, name, x, y (place posée par nous), home (points du jeu), base (taille du jeu), size (la nôtre) }
local WIN = {}

---------------------------------------------------------------------------
-- Outils
---------------------------------------------------------------------------
local function num(v) return ns.isNum(v) and v or nil end
local function near(a, b, d) return a and b and math.abs(a - b) < (d or 0.01) end
-- Retenu pour tous les personnages : pos = { [fenêtre] = { x, y } } (coin haut gauche), scale = { [fenêtre] = 1.2 }
local function store()
  local db = ns.db
  if not db then return { pos = {}, scale = {} } end
  db.confortWin = db.confortWin or {}
  local d = db.confortWin
  d.pos, d.scale = d.pos or {}, d.scale or {}
  return d
end
-- Le jeu refuse d'y toucher maintenant ?
local function locked(f)
  if not (InCombatLockdown and InCombatLockdown()) then return false end
  local ok, p = pcall(f.IsProtected, f)
  return not ok or (p and true or false)
end
-- Échelle de la fenêtre par rapport à l'écran : les places sont retenues en unités de l'écran, elles restent justes quand
-- la taille de la fenêtre ou de l'interface change
local function ratio(f)
  local a, b = num(f:GetEffectiveScale()), num(UIParent:GetEffectiveScale())
  return a and b and a > 0 and b > 0 and a / b or 1
end
local function corner(f)
  local l, t = num(f:GetLeft()), num(f:GetTop())
  if not (l and t) then return nil end
  local k = ratio(f)
  return l * k, t * k
end
-- Manette branchée : son curseur sautait d'une case à l'autre quand le sac unique était déplacé ou agrandi
local function padBag(name)
  if name ~= BAGS or ns.ConfortGetCVar("GamePadEnable") ~= "1" then return false end
  local ok, ids = pcall(function() return C_GamePad and C_GamePad.GetAllDeviceIDs and C_GamePad.GetAllDeviceIDs() end)
  return ok and type(ids) == "table" and #ids > 0
end
-- Un autre addon cache la fenêtre du jeu (transparente, minuscule ou hors de l'écran) pour montrer la sienne : on la laisse
local function hiddenByAddon(f)
  local a, s = num(f:GetAlpha()), num(f:GetScale())
  if (a and a < 0.05) or (s and s < 0.1) then return true end
  local l, t, r, b = num(f:GetLeft()), num(f:GetTop()), num(f:GetRight()), num(f:GetBottom())
  local W, H = num(UIParent:GetWidth()) or 0, num(UIParent:GetHeight()) or 0
  if not (l and t and r and b) or W <= 0 or H <= 0 then return false end
  local k = ratio(f)
  return l * k >= W or t * k <= 0 or r * k <= 0 or b * k >= H
end
-- Place ramenée dans l'écran (résolution changée, fenêtre agrandie) : entière si elle tient, sinon son coin haut gauche
local function onScreen(f, x, y)
  local W, H = num(UIParent:GetWidth()) or 0, num(UIParent:GetHeight()) or 0
  if W <= 0 or H <= 0 then return x, y end
  local k = ratio(f)
  local w, h = (num(f:GetWidth()) or 0) * k, (num(f:GetHeight()) or 0) * k
  x = math.max(0, math.min(x, W - math.min(w, W)))
  y = math.min(H, math.max(y, math.min(h, H)))
  return x, y
end
-- La fenêtre est-elle encore là où nous l'avons posée ?
local function atOurs(w)
  if not w.x then return false end
  local pt, rel, rp, x, y = w.f:GetPoint(1)
  return pt == "TOPLEFT" and rel == UIParent and rp == "BOTTOMLEFT" and near(num(x), w.x, 1) and near(num(y), w.y, 1)
end
local function readHome(w)
  local pts = {}
  for i = 1, num(w.f:GetNumPoints()) or 0 do pts[i] = { w.f:GetPoint(i) } end
  if #pts > 0 then w.home = pts end
end
-- x, y : coin haut gauche, en unités de l'écran. La place donnée par le jeu est gardée (sauf dragged : elle l'a été au
-- début du déplacement) : « Remettre » la rend tout de suite, même aux fenêtres que le jeu ne replace pas lui-même.
local function put(w, x, y, dragged)
  if not dragged and not atOurs(w) then readHome(w) end
  local k = ratio(w.f)
  w.x, w.y = x / k, y / k
  w.f:ClearAllPoints()
  w.f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", w.x, w.y)
end
local function goHome(w)
  if not (w.home and atOurs(w)) then w.x, w.y = nil, nil return end
  w.x, w.y = nil, nil
  w.f:ClearAllPoints()
  for _, p in ipairs(w.home) do pcall(w.f.SetPoint, w.f, unpack(p, 1, 5)) end
end
-- Taille donnée par le jeu : relue tant qu'elle n'est pas la nôtre (les sacs changent d'échelle selon la place à l'écran)
local function readBase(w)
  local s = num(w.f:GetScale())
  if s and s > 0 and not near(s, w.size, 0.001) then w.base = s; w.size = nil end
  return w.base or 1
end
local function maximized(f)
  if not f.IsMaximized then return false end
  local ok, v = pcall(f.IsMaximized, f)
  return ok and v == true
end

---------------------------------------------------------------------------
-- Place et taille retenues, remises chaque fois que le jeu a fini de ranger ses fenêtres
---------------------------------------------------------------------------
local drag, sizer -- fenêtre en cours de déplacement ; de changement de taille
local function apply(w)
  local f, d = w.f, store()
  if not f:IsShown() or (drag and drag.w == w) or (sizer and sizer.w == w) or padBag(w.name) then return end
  if locked(f) then ns.ConfortCalm("fenetres", function() applyAll() end) return end
  if not atOurs(w) and hiddenByAddon(f) then return end
  local s = d.scale[w.name]
  if s and ns:ConfortOn("resizeWindows") then
    local want = readBase(w) * s
    if not near(num(f:GetScale()), want, 0.001) then f:SetScale(want) end
    w.size = want
  end
  local p = d.pos[w.name]
  -- Carte en plein écran : elle a sa propre place
  if p and moveOn() and not maximized(f) then
    local x, y = onScreen(f, p[1], p[2])
    local k = ratio(f)
    if not (atOurs(w) and near(w.x, x / k, 0.5) and near(w.y, y / k, 0.5)) then put(w, x, y) end
  end
end
applyAll = function() for _, w in pairs(WIN) do apply(w) end end

-- Déplacement
local function stopDrag()
  local d = drag
  if not d then return end
  drag = nil
  local f = d.w.f
  f:StopMovingOrSizing()
  f:SetClampedToScreen(d.clamp); f:SetMovable(d.movable)
  if f.SetUserPlaced then pcall(f.SetUserPlaced, f, false) end -- sinon le client retient lui aussi une place, à la déconnexion
  local x, y = corner(f)
  if not x then return end
  store().pos[d.w.name] = { math.floor(x + 0.5), math.floor(y + 0.5) }
  put(d.w, x, y, true)
end
local function startDrag(w)
  local f = w.f
  if drag or sizer or not moveOn() or locked(f) or maximized(f) or padBag(w.name) then return end
  if not atOurs(w) then readHome(w) end
  -- Retenue dans l'écran seulement pendant le déplacement : d'autres addons rangent une fenêtre du jeu hors de l'écran
  drag = { w = w, clamp = f:IsClampedToScreen() and true or false, movable = f:IsMovable() and true or false }
  f:SetMovable(true); f:SetClampedToScreen(true)
  f:StartMoving()
end

-- Taille : Ctrl + bouton droit maintenu. Le suivi de la souris ne tourne que pendant ce temps.
local sizeFrame
local function stopSize()
  local z = sizer
  if not z then return end
  sizer = nil
  sizeFrame:SetScript("OnUpdate", nil)
  if GameTooltip:GetOwner() == z.w.f then GameTooltip:Hide() end
  if not z.pct then return end
  local d = store()
  d.scale[z.w.name] = z.pct ~= 100 and z.pct / 100 or nil
  if moveOn() then
    local x, y = corner(z.w.f)
    if x then d.pos[z.w.name] = { math.floor(x + 0.5), math.floor(y + 0.5) } end
  end
end
local function sizing()
  local z = sizer
  if not z then return end
  -- Fenêtre refermée, bouton relâché ailleurs ou combat commencé : on s'arrête
  if not z.w.f:IsShown() or not IsMouseButtonDown("RightButton") or locked(z.w.f) then stopSize() return end
  local mx, my = GetCursorPosition()
  local ui = num(UIParent:GetEffectiveScale()) or 1
  local s = z.start + ((mx - z.mx) - (my - z.my)) / ui / 400
  s = math.floor(math.max(MIN, math.min(MAX, s)) / STEP + 0.5) * STEP
  local pct = math.floor(s * 100 + 0.5)
  if pct == (z.pct or z.from) then return end
  z.pct = pct
  local w, x, y = z.w, corner(z.w.f)
  w.size = w.base * pct / 100
  w.f:SetScale(w.size)
  if x then put(w, x, y) end -- le coin haut gauche ne bouge pas
  GameTooltip:SetOwner(w.f, "ANCHOR_CURSOR"); GameTooltip:SetText(pct .. " %", 1, 0.82, 0); GameTooltip:Show()
end
local function startSize(w)
  if drag or sizer or not ns:ConfortOn("resizeWindows") or locked(w.f) or maximized(w.f) or padBag(w.name) then return end
  local mx, my = GetCursorPosition()
  local s = (num(w.f:GetScale()) or 1) / readBase(w)
  sizer = { w = w, mx = mx, my = my, start = s, from = math.floor(s * 100 + 0.5) }
  sizeFrame = sizeFrame or CreateFrame("Frame")
  sizeFrame:SetScript("OnUpdate", sizing)
end

---------------------------------------------------------------------------
-- Accroche d'une fenêtre (une seule fois, hors combat si elle est protégée)
---------------------------------------------------------------------------
-- Souris prise par les barres de titre : rendue quand les deux options sont coupées
local function mouse(w, on)
  for _, g in ipairs(w.grips) do
    if on and not g.taken and not g.f:IsMouseEnabled() then g.taken = true; g.f:EnableMouse(true)
    elseif not on and g.taken then g.taken = nil; g.f:EnableMouse(false) end
  end
end
local function hook(name)
  local f = _G[name]
  if WIN[name] or type(f) ~= "table" or not f.HookScript then return end
  -- Fenêtre fermée aux addons : y toucher serait une erreur
  if f.IsForbidden and f:IsForbidden() == true then return end
  if locked(f) then ns.ConfortCalm("fenetresAccroche", function() ns._ConfortWindows() end) return end
  local w = { f = f, name = name, grips = {} }
  WIN[name] = w
  -- Par où l'attraper : la fenêtre et sa barre de titre. Jamais BorderFrame lui-même : il couvre toute la carte et
  -- avalerait chaque clic.
  local border = type(f.BorderFrame) == "table" and f.BorderFrame or {}
  local list = { f, f.TitleContainer or false, border.TitleContainer or false }
  for _, g in ipairs(GRIPS[name] or {}) do list[#list + 1] = _G[g] or false end
  local top = 0
  for _, g in ipairs(list) do
    if type(g) == "table" and g.HookScript and g.IsMouseEnabled then
      w.grips[#w.grips + 1] = { f = g }
      g:RegisterForDrag("LeftButton")
      g:HookScript("OnDragStart", function() startDrag(w) end)
      g:HookScript("OnDragStop", function() if drag and drag.w == w then stopDrag() end end)
      g:HookScript("OnMouseDown", function(_, button)
        if button == "RightButton" and IsControlKeyDown() then startSize(w) end
      end)
      g:HookScript("OnMouseUp", function(_, button) if button == "RightButton" then stopSize() end end)
      if g ~= f then top = math.max(top, num(g:GetFrameLevel()) or 0) end
    end
  end
  -- Carte seulement : le survol continue vers ce que d'autres addons posent sous la barre de titre (lien à copier)
  local bar = name == MAP and border.TitleContainer
  if bar and bar.SetPropagateMouseMotion and not InCombatLockdown() then pcall(bar.SetPropagateMouseMotion, bar, true) end
  -- La barre de titre prend maintenant la souris : la croix repasse au-dessus
  local close = f.CloseButton or f.ClosePanelButton or _G[name .. "CloseButton"]
  if type(close) == "table" and close.SetFrameLevel and top > 0 and (num(close:GetFrameLevel()) or 0) <= top and not locked(close) then
    close:SetFrameLevel(top + 2)
  end
  f:HookScript("OnShow", function()
    apply(w)
    C_Timer.After(0, function() apply(w) end) -- le jeu replace parfois sa fenêtre juste après l'avoir ouverte
  end)
  f:HookScript("OnHide", function()
    if drag and drag.w == w then stopDrag() end
    if sizer and sizer.w == w then stopSize() end
  end)
  if name == MAP and f.Maximize and f.Minimize then
    -- Passage en plein écran : la carte se centre au lieu de rester accrochée à la place de la petite
    hooksecurefunc(f, "Maximize", function()
      if atOurs(w) and not locked(f) then
        w.x, w.y = nil, nil
        f:ClearAllPoints(); f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
      end
    end)
    hooksecurefunc(f, "Minimize", function() apply(w) end)
  end
  mouse(w, true)
  apply(w)
end

local hooked = {}
local function setup()
  if not (moveOn() or ns:ConfortOn("resizeWindows")) then return end
  for _, n in ipairs(NAMES) do hook(n) end
  -- Le jeu réaligne ses fenêtres dès que l'une s'ouvre ou se ferme, et les sacs dès que l'un change : nos places juste après
  if not hooked.panels and UpdateUIPanelPositions then
    hooked.panels = true
    hooksecurefunc("UpdateUIPanelPositions", function() if moveOn() then applyAll() end end)
  end
  if not hooked.bags and UpdateContainerFrameAnchors then
    hooked.bags = true
    hooksecurefunc("UpdateContainerFrameAnchors", function() if WIN[BAGS] then apply(WIN[BAGS]) end end)
  end
end
ns._ConfortWindows = setup

-- Fenêtres chargées à la demande (métiers, carte…) : l'instant d'après, jamais pendant l'action qui les a chargées
local soon
ns.ConfortEvent(KEYS, "ADDON_LOADED", function()
  if soon then return end
  soon = true
  C_Timer.After(0, function() soon = nil; setup() end)
end)
-- Le combat commence : on lâche avant que le jeu ne verrouille ses fenêtres
ns.ConfortEvent(KEYS, "PLAYER_REGEN_DISABLED", function()
  if drag then stopDrag() end
  if sizer then stopSize() end
end)

-- Place du jeu rendue aux fenêtres déplacées ; taille du jeu rendue aux fenêtres agrandies
local function allHome()
  ns.ConfortCalm("fenetresPlace", function() for _, w in pairs(WIN) do goHome(w) end end)
end
local function allBase()
  ns.ConfortCalm("fenetresTaille", function()
    for _, w in pairs(WIN) do
      if w.size then
        local x, y = corner(w.f)
        if near(num(w.f:GetScale()), w.size, 0.001) then w.f:SetScale(w.base or 1) end
        w.size = nil
        if atOurs(w) and x and moveOn() then put(w, x, y) else goHome(w) end
      end
    end
  end)
end
ns.ConfortWhen("moveWindows", function(on)
  if on then setup(); applyAll() else allHome() end
end)
ns.ConfortWhen("resizeWindows", function(on)
  if on then setup(); applyAll() else allBase() end
end)
ns.ConfortWhen(KEYS, function(on)
  ns.ConfortCalm("fenetresSouris", function() for _, w in pairs(WIN) do mouse(w, on) end end)
end)

resetPos = function()
  store().pos = {}
  allHome()
  ns.Print("Les fenêtres du jeu retrouvent leur place.")
end
resetScale = function()
  store().scale = {}
  allBase()
  ns.Print("Les fenêtres du jeu retrouvent leur taille.")
end
ns._ConfortWin = { list = WIN, names = NAMES, apply = applyAll } -- (tests)
