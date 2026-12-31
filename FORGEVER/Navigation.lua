-- FORGEVER — Se repérer dans la fenêtre (22/12/2026) : Précédent et Suivant, pages épinglées sur l'accueil, taille du
-- texte et signes en plus des couleurs (Réglages › Général › Apparence), et la petite visite du premier lancement.
local _, ns = ...
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end

local MEDIA = ns.Theme.MEDIA
local MAX_PINS, MAX_HIST = 5, 30
local GOLD = { 1, 0.82, 0.25 }

---------------------------------------------------------------------------
-- Précédent, Suivant : les pages ouvertes dans cette session (une fiche de donjon compte à part de la liste)
---------------------------------------------------------------------------
local hist, at, moving = {}, 0, false
-- Pages à plusieurs vues : page → { lire, remettre } ; Précédent revient aussi à la vue d'avant (23/12/2026)
HX.pageView = {}
-- Menu de l'accueil : tes dernières pages (gardées d'une connexion à l'autre), puis d'autres à voir, cinq de chaque au plus
local MAX_SEEN = 5
local ALSO = { "upgrades", "talents", "bags", "reps", "achievements", "wish", "attune", "transmog", "cquests", "recipes",
  "g:members", "g:events", "g:crafts", "g:bank", "g:artisans", "g:me" }
function HX.sawPage(key)
  if type(ns.db.hubRecent) ~= "table" then ns.db.hubRecent = {} end
  local l, s = ns.db.hubRecent, HX.subjectOf(key)
  if not key or not s or s[1] == "home" or l[1] == key then return end
  for i = #l, 1, -1 do if l[i] == key then table.remove(l, i) end end
  table.insert(l, 1, key)
  for i = #l, 11, -1 do l[i] = nil end -- (quelques-unes de plus : une page éteinte ne laisse pas de trou)
end
function HX.homeLines(f)
  local out, used, names = {}, {}, {} -- (deux pages du même nom, « Hauts faits » et ceux de la guilde : une seule des deux)
  if not ns:ConfortOn("hubRecent") then return out end
  local function group(title, keys)
    local g = { title = title }
    for _, k in ipairs(keys) do
      local b = f.navButtons[k]
      local name = b and b.label and b.label.GetText and b.label:GetText()
      if #g < MAX_SEEN and not used[k] and b and not (ns.isStr(name) and names[name]) then
        used[k] = true; g[#g + 1] = k
        if ns.isStr(name) then names[name] = true end
      end
    end
    if #g > 0 then out[#out + 1] = g end
  end
  group("Dernières pages", type(ns.db.hubRecent) == "table" and ns.db.hubRecent or {})
  group("À voir aussi", ALSO)
  return out
end
local function record()
  if not hub or not hub.page then return end
  local key = hub.page == "settings" and "settings" or HX.curKey()
  if key ~= "settings" then HX.sawPage(HX.leftKey(key)) end
  if moving then return end
  local pv = HX.pageView[hub.page]
  local inst = hub.page == "instances" and hub.instSel or pv and pv[1]() or false
  local cur = hist[at]
  if cur and cur.key == key and cur.inst == inst then return end
  for i = #hist, at + 1, -1 do hist[i] = nil end
  hist[#hist + 1] = { key = key, inst = inst }
  if #hist > MAX_HIST then table.remove(hist, 1) end
  at = #hist
end
local function go(step)
  local e = hist[at + step]
  if not e then return false end
  at, moving = at + step, true
  if e.key == "instances" then hub.instSel = e.inst end
  if HX.pageView[e.key] then HX.pageView[e.key][2](e.inst) end
  local ok, err = pcall(ns.ShowHub, ns, e.key)
  moving = false
  if not ok and ns.LogError then ns:LogError(err) end
  if HX.nav then HX.nav.Update() end
  return true
end
ns._HubGo = go -- (tests)
ns._HubHistory = function() return hist, at end -- (tests)

-- Boutons latéraux de la souris (30/12/2026) : souris sur la fenêtre, le bouton « arrière » revient à la page d'avant,
-- le bouton « avant » repart. Le jeu donne ces boutons à un raccourci : il est prêté à la fenêtre seulement tant que la
-- souris est dessus, hors combat, et rendu dès qu'elle en sort, que la fenêtre se ferme ou qu'un combat commence.
local binder, bound, clickers = CreateFrame("Frame"), false, nil
local function mouseNavOn() return ns:ConfortOn("hubHistory") and ns:ConfortOn("hubMouseNav") end
local function lend(want)
  want = want and true or false
  if want == bound then return end
  if InCombatLockdown and InCombatLockdown() then return end
  if not (SetOverrideBindingClick and ClearOverrideBindings) then return end
  if want then
    if not clickers then
      clickers = {}
      for _, c in ipairs({ { "FORGEVERNavPrev", -1 }, { "FORGEVERNavNext", 1 } }) do
        local b = CreateFrame("Button", c[1], UIParent); b:SetSize(1, 1); b:SetAlpha(0)
        b:SetScript("OnClick", function() if hub and hub:IsShown() and mouseNavOn() then go(c[2]) end end)
        clickers[#clickers + 1] = b
      end
    end
    pcall(SetOverrideBindingClick, binder, true, "BUTTON4", "FORGEVERNavPrev")
    pcall(SetOverrideBindingClick, binder, true, "BUTTON5", "FORGEVERNavNext")
  else pcall(ClearOverrideBindings, binder) end
  bound = want
end
binder:SetScript("OnEvent", function() if bound then pcall(ClearOverrideBindings, binder); bound = false end end) -- (le combat commence)
pcall(binder.RegisterEvent, binder, "PLAYER_REGEN_DISABLED")
local function watchMouse()
  if rawget(hub, "mouseNav") then return end
  local w = CreateFrame("Frame", nil, hub); hub.mouseNav = w
  local t = 0
  w:SetScript("OnUpdate", function(_, dt)
    t = t + (ns.isNum(dt) and dt or 0)
    if t < 0.1 then return end
    t = 0
    lend(mouseNavOn() and hub:IsMouseOver())
  end)
  w:SetScript("OnHide", function() lend(false) end)
end
ns._HubMouseNav = function() return bound, lend end -- (tests)
local function nameOf(e)
  if not e then return nil end
  if e.key == "settings" then return ns.Tr("Réglages") end
  local p = HX.leftEntry(e.key) or HX.leftEntry(HX.leftKey(e.key))
  return p and ns.Tr(p[5] or p[2]) or nil
end
local function arrow(glyph, tip, step)
  local b = makeButton(hub.header, glyph, 26, 30, function() go(step) end, "tab")
  setFont(b.text, "bold", 20)
  b.tip = function(tt)
    ns.TrAdd(tt, tip, 1, 0.82, 0)
    local n = nameOf(hist[at + step])
    if n then ns.TrAdd(tt, n, 1, 1, 1) end
  end
  hub.headerButtons[#hub.headerButtons + 1] = b
  return b
end

---------------------------------------------------------------------------
-- Pages épinglées : une étoile à côté du titre, ou clic droit sur la ligne du menu ; en tête des cartes de l'accueil
---------------------------------------------------------------------------
local function pinList()
  if type(ns.db.hubPins) ~= "table" then ns.db.hubPins = {} end
  -- (31/12/2026 : « Mes 3 meilleures » est devenue la page Améliorations elle-même ; une épingle posée avant suit)
  -- (la page BiS, réunie à Équipement, de même : sans cela elle comptait dans les cinq sans se voir ni pouvoir partir)
  local l, has = ns.db.hubPins, {}
  for _, k in ipairs(l) do if not ns._OLD_PAGES[k] then has[k] = true end end
  local i = 1
  while l[i] ~= nil do
    local now = ns._OLD_PAGES[l[i]]
    if now and has[now] then table.remove(l, i)
    else if now then l[i] = now; has[now] = true end; i = i + 1 end
  end
  return ns.db.hubPins
end
local function entry(key) return HX.leftEntry(key) or HX.leftEntry(HX.leftKey(key)) end
local function canPin(key) return key and key ~= "home" and key ~= "settings" and entry(key) and true or false end
local function pinned(key)
  for i, k in ipairs(pinList()) do if k == key then return i end end
end
-- Celles qui s'ouvrent pour ce personnage (page éteinte, familiers d'un non-chasseur : gardées, pas montrées)
function HX.pins()
  local out = {}
  if not ns:ConfortOn("hubPins") then return out end
  for _, k in ipairs(pinList()) do
    local e = ns.isStr(k) and ns.PageOn(k) and HX.forMe(k) and entry(k)
    if e then
      local s = HX.subjectOf(k)
      out[#out + 1] = { key = k, name = e[5] or e[2], where = s and s[2] or "", icon = e[3] }
    end
  end
  return out
end
function HX.togglePin(key)
  if not (canPin(key) and ns:ConfortOn("hubPins")) then return end
  local list, i = pinList(), pinned(key)
  if i then table.remove(list, i)
  elseif #list >= MAX_PINS then ns.Notice(ns.FrEn("Cinq pages épinglées au plus : retire d'abord une étoile.", "Five pinned pages at most: remove a star first.")) return
  else list[#list + 1] = key end
  ns.Notice(i and "Page retirée de l'accueil." or "Page épinglée : elle est en tête de l'accueil.")
  if hub and hub.page == "home" then ns:ShowHub("home") elseif HX.nav then HX.nav.Update() end
end

---------------------------------------------------------------------------
-- Les boutons, créés à la première ouverture
---------------------------------------------------------------------------
local function build()
  local n = {}
  HX.nav = n
  n.next = arrow("›", "Page suivante", 1); n.next:SetPoint("RIGHT", hub.gearButton, "LEFT", -6, 0)
  n.prev = arrow("‹", "Page d'avant", -1); n.prev:SetPoint("RIGHT", n.next, "LEFT", 0, 0)
  local s = CreateFrame("Button", nil, hub.body); n.star = s
  s:SetSize(24, 24)
  s.t = s:CreateTexture(nil, "ARTWORK"); s.t:SetTexture(MEDIA .. "mark_star"); s.t:SetSize(16, 16); s.t:SetPoint("CENTER")
  function s.Look()
    local c = pinned(s.key) and GOLD or s.hover and skin().text or skin().muted
    s.t:SetVertexColor(c[1], c[2], c[3], (pinned(s.key) or s.hover) and 1 or 0.55)
  end
  s.hover, s.key = false, false
  s:SetScript("OnEnter", function(self)
    self.hover = true; self.Look()
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    ns.TrAdd(GameTooltip, pinned(self.key) and "Retirer de l'accueil" or "Épingler sur l'accueil", 1, 0.82, 0); GameTooltip:Show()
  end)
  s:SetScript("OnLeave", function(self) self.hover = false; self.Look(); GameTooltip:Hide() end)
  s:SetScript("OnClick", function(self) GameTooltip:Hide(); HX.togglePin(self.key) end)
  function n.Update()
    local on = ns:ConfortOn("hubHistory")
    n.prev:SetShown(on); n.next:SetShown(on)
    n.prev:SetUsable(hist[at - 1] ~= nil); n.next:SetUsable(hist[at + 1] ~= nil)
    -- L'étoile, au bout du titre (pas de titre : pas d'étoile, le clic droit dans le menu reste)
    local key = hub.page ~= "settings" and HX.curKey()
    local show = HX.starOn and canPin(key) and not hub.toolFirst and hub.pageTitle:IsShown()
    s.key = key or false
    s:SetShown(show and true or false)
    if show then
      local w = hub.pageTitle.GetUnboundedStringWidth and hub.pageTitle:GetUnboundedStringWidth() or hub.pageTitle:GetStringWidth()
      local max = hub.pageTitle:GetWidth()
      w = ns.isNum(w) and w or 160
      if ns.isNum(max) and max > 0 then w = math.min(w, max) end
      s:ClearAllPoints(); s:SetPoint("LEFT", hub.pageTitle, "LEFT", math.ceil(w) + 8, 0)
      s.Look()
    end
  end
end

-- Réglages d'apparence lus à l'ouverture, et à chaque changement (redraw)
function ns._HubLook(redraw)
  HX.signs = ns:ConfortOn("colorSigns")
  HX.starOn = ns:ConfortOn("hubPins")
  HX.setTextUp(tonumber(ns:Confort("hubText")) or 0)
  if not hub then return end
  if not HX.nav then build() end
  watchMouse()
  hub.strip:SetPoint("BOTTOMRIGHT", hub.header, "BOTTOMRIGHT", ns:ConfortOn("hubHistory") and -144 or -86, 0)
  HX.fitTabRow(hub)
  if redraw and hub:IsShown() then ns:RebuildHub() end
  HX.nav.Update()
end

local ready = false
local show = ns.ShowHub
function ns:ShowHub(...)
  if not ready then pcall(ns._HubLook) end -- (la taille du texte avant de construire la fenêtre)
  show(self, ...)
  if not hub then return end
  if not ready then ready = true; pcall(ns._HubLook) end
  record()
  HX.nav.Update()
  if ns.db.startNew and not ns.db.tourDone and hub:IsShown() then pcall(ns._TourMaybe) end
end

---------------------------------------------------------------------------
-- Petite visite : quatre bulles, une fois chez un nouveau joueur ; à revoir dans Réglages › Aide
---------------------------------------------------------------------------
local bub, step
local STEPS = {
  { at = function() return hub.strip end, side = "below", title = "Les sujets", text = "Tout est rangé par sujet : équipement, donjons, métiers… Clique sur celui qui t'intéresse." },
  { at = function() return hub.topNav end, side = "right", page = "gear", title = "Les pages", text = "À gauche, les pages du sujet ouvert. Clic droit sur l'une d'elles, ou l'étoile à côté du titre : elle passe sur l'accueil." },
  { at = function() return hub.searchBox end, side = "below", page = "home", title = "La recherche", text = "Un objet, un donjon, un réglage : tape quelques lettres, elle t'y emmène." },
  { at = function() return hub.gearButton end, side = "below", title = "Les réglages", text = "La roue ouvre les réglages de la page où tu es. Chaque aide s'allume ou se coupe à part." },
}
local function stop()
  if bub then bub:Hide() end
end
local function draw()
  local s = STEPS[step]
  if s.page and ns.PageOn(s.page) and hub.page ~= s.page then ns:ShowHub(s.page) end
  local t = s.at()
  local a = accent()
  bub.box:SetColors(skin().panel, a)
  bub.title:SetText(s.title); bub.title:SetTextColor(rgb(GOLD))
  bub.text:SetText(s.text); bub.text:SetTextColor(rgb(skin().text))
  bub.count:SetText(step .. " / " .. #STEPS); bub.count:SetTextColor(rgb(skin().muted))
  bub.next:SetLabel(step == #STEPS and "Terminer" or "Suivant"); bub.next:Restyle(); bub.skip:Restyle()
  bub.skip:SetShown(step < #STEPS)
  local h = bub.text:GetStringHeight()
  bub:SetHeight(86 + (ns.isNum(h) and h > 0 and h or 34))
  bub:ClearAllPoints()
  if s.side == "right" then bub:SetPoint("TOPLEFT", t, "TOPRIGHT", 12, -40)
  elseif t == hub.gearButton then bub:SetPoint("TOPRIGHT", t, "BOTTOMRIGHT", 0, -14)
  else bub:SetPoint("TOP", t, "BOTTOM", 0, -10) end
  -- Un cadre autour de ce dont on parle
  for i, p in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
    local e = bub.edge[i]
    e:ClearAllPoints(); e:SetPoint(p[1], t, p[1]); e:SetPoint(p[2], t, p[2])
    e:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.9)
  end
end
local function make()
  bub = CreateFrame("Frame", "FORGEVERTour", hub)
  bub:SetSize(330, 120); bub:SetFrameStrata("FULLSCREEN_DIALOG"); bub:SetClampedToScreen(true); bub:EnableMouse(true)
  shadow(bub); bub.box = box(bub, "BACKGROUND", 10)
  bub.title = text(bub, "GameFontNormal", 15, "bold"); bub.title:SetPoint("TOPLEFT", 16, -14)
  bub.count = text(bub, "GameFontHighlightSmall", 12); bub.count:SetPoint("TOPRIGHT", -16, -16)
  bub.text = text(bub, "GameFontHighlight", 13); bub.text:SetPoint("TOPLEFT", 16, -38); bub.text:SetWidth(298); bub.text:SetWordWrap(true)
  bub.next = makeButton(bub, "Suivant", 100, 26, function() if step >= #STEPS then stop() else step = step + 1; draw() end end, "primary")
  bub.next:SetPoint("BOTTOMRIGHT", -12, 10)
  bub.skip = makeButton(bub, "Passer", 80, 26, stop, "ghost"); bub.skip:SetPoint("RIGHT", bub.next, "LEFT", -6, 0)
  bub.edge = {}
  for i = 1, 4 do
    local e = bub:CreateTexture(nil, "OVERLAY"); e:SetTexture(ns.Theme.WHITE)
    if i <= 2 then e:SetHeight(2) else e:SetWidth(2) end
    bub.edge[i] = e
  end
  -- (fenêtre fermée en route : la visite ne revient pas toute seule)
  hub:HookScript("OnHide", stop)
end
function ns:ShowTour()
  ns.db.tourDone = true
  ns:ShowHub(ns.PageOn("home") and "home" or nil)
  if not hub then return end
  if not bub then make() end
  step = 1; bub:Show(); draw()
end
-- Première ouverture d'un nouveau joueur ; les réglages guidés passent d'abord
function ns._TourMaybe()
  local guide = ns._SetupGuideWindow and ns._SetupGuideWindow()
  if ns.db.setupGuideDue or (guide and guide:IsShown()) or (InCombatLockdown and InCombatLockdown()) then return end
  ns:ShowTour()
end
ns._Tour = function() return bub, step end -- (tests)
