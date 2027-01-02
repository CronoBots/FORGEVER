-- Nouveautés : à la première connexion après une mise à jour, une fenêtre courte montre ce qui a changé depuis la
-- version que le joueur avait, dans la langue de l'interface (notes tirées des journaux : UpdateNotes.lua, généré par
-- tools/notes/notes.py). En haut, ce qu'il faut faire (« Important ») ; puis les points forts en cartes (une icône, un
-- titre, une phrase) ; le reste tient sur deux lignes qui se déplient (« autres changements », « corrections »), un
-- titre par ligne et le détail au survol. Une seule fois par version ; /wfo notes ou un clic sur le numéro de version
-- en bas du menu la rouvrent. Nouvelle installation : rien (la fenêtre de bienvenue s'ouvre déjà).
-- « Autres versions » relit les notes d'une version plus ancienne (les dix dernières sont gardées) ; une carte dont la
-- note donne une page (« o ») a son bouton « Ouvrir » vers la fonction.
local ADDON, ns = ...

local function installed()
  local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  if not get then return nil end
  local ok, v = pcall(get, ADDON, "Version")
  return ok and ns.isStr(v) and v ~= "" and v or nil
end
local function parts(v) local t = {}; for d in tostring(v or ""):gmatch("%d+") do t[#t + 1] = tonumber(d) end; return t end
-- a plus récente que b (« 3.9.10 » après « 3.9.9 »)
local function newer(a, b)
  local x, y = parts(a), parts(b)
  for i = 1, math.max(#x, #y) do
    local p, q = x[i] or 0, y[i] or 0
    if p ~= q then return p > q end
  end
  return false
end
ns._NotesNewer = newer

-- Notes à montrer, la plus récente d'abord : celles d'après « since » jusqu'à la version installée ; sans « since »,
-- celles de la version installée (ou, s'il n'y en a pas, les dernières parues avant elle)
local function pick(cur, since)
  local out = {}
  for _, n in ipairs(ns.UPDATE_NOTES or {}) do
    if not newer(n.v, cur) then
      if since then
        if newer(n.v, since) then out[#out + 1] = n end
      elseif #out == 0 then
        out[1] = n
      end
    end
  end
  return out
end
ns._PickNotes = pick

-- Notes rangées pour la fenêtre (plusieurs versions d'un coup : la plus récente d'abord). Puce : { g = groupe,
-- t = titre, d = détail, c/s/i = carte (titre court, une phrase, icône) } ; g : 1 Important, 2 Nouveautés,
-- 3 Améliorations, 4 Corrections, 0 sans groupe (avant 3.9.5).
local MAX_CARDS = 6
local function gather(list)
  local lang = ns.LANG == "en" and "en" or "fr"
  local out = { important = {}, cards = {}, more = {}, fixes = {} }
  for vi, note in ipairs(list or {}) do
    local items = note[lang] or note.fr or {}
    for _, it in ipairs(items) do
      if type(it) == "table" and ns.isStr(it.t) then
        if it.g == 1 then
          -- « Important » de la version la plus récente seulement (d'une version à l'autre, c'est le même conseil)
          if vi == 1 or #out.important == 0 then out.important[#out.important + 1] = it end
        elseif ns.isStr(it.s) and #out.cards < MAX_CARDS then out.cards[#out.cards + 1] = it
        elseif it.g == 4 then out.fixes[#out.fixes + 1] = it
        else out.more[#out.more + 1] = it end
      end
    end
  end
  return out
end
ns._GatherNotes = gather

---------------------------------------------------------------------------
-- Présentation : thème de la fenêtre principale (couleurs, police Inter, coins arrondis, ombre)
---------------------------------------------------------------------------
local W, PAD, TOP, FOOT, GAP = 640, 26, 92, 66, 10
local MIN_H = 320
local BODY_W = W - 2 * PAD - 8 -- (la barre de défilement fine, à droite)
local CARD_W = math.floor((BODY_W - GAP) / 2)
local frame

local function S()
  local T = ns.Theme
  return T and T.skin() or { bg = { 0.102, 0.11, 0.122 }, panel = { 0.125, 0.133, 0.148 }, hover = { 0.155, 0.166, 0.184 },
    border = { 0.195, 0.207, 0.226 }, text = { 0.965, 0.972, 0.982 }, muted = { 0.62, 0.645, 0.685 }, header = { 0.118, 0.126, 0.14 } }
end
local function ACC() local T = ns.Theme; return T and T.accent() or { 0.36, 0.69, 1 } end
local function num(v, d) return type(v) == "number" and v or (d or 0) end
local function media(name) return "Interface\\AddOns\\" .. ADDON .. "\\Media\\" .. name end

-- Texte : police du thème ; « tr » = libellé de l'addon traduit (les notes sont déjà dans la bonne langue)
local function newFS(f, parent, kind, size, wrap, tr)
  local x = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  if tr then ns.TrFS(x) end
  if ns.Theme then ns.Theme.font(x, kind, size) end
  x:SetJustifyH("LEFT"); x:SetJustifyV("TOP"); x:SetWordWrap(wrap and true or false)
  if wrap and x.SetSpacing then x:SetSpacing(2) end
  f.texts[#f.texts + 1] = { fs = x, owner = parent, kind = kind, size = size }
  return x
end
local function color(x, c, a) x:SetTextColor(c[1], c[2], c[3], a or 1) end
local function box(owner, r)
  local T = ns.Theme
  if T then return T.box(owner, "BACKGROUND", r) end
  local t = owner:CreateTexture(nil, "BACKGROUND"); t:SetAllPoints(); t:SetTexture("Interface\\Buttons\\WHITE8x8")
  return { SetColors = function(_, fill, _, fa) t:SetVertexColor(fill[1], fill[2], fill[3], fa or 1) end,
    SetShown = function(_, v) if v then t:Show() else t:Hide() end end }
end
local function height(x, d) local h = x:GetStringHeight(); return math.max(num(h, d or 14), 1) end

-- Détail d'une puce au survol (infobulle assez large pour un paragraphe)
local function tipEnter(self)
  local it = self.item
  if not it then return end
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  if GameTooltip.SetMinimumWidth then GameTooltip:SetMinimumWidth(340) end
  GameTooltip:SetText(it.t, 1, 0.82, 0, 1, true)
  if ns.isStr(it.d) and it.d ~= "" then GameTooltip:AddLine(it.d, 0.9, 0.91, 0.94, true) end
  GameTooltip:Show()
end
local function tipLeave()
  if GameTooltip.SetMinimumWidth then GameTooltip:SetMinimumWidth(0) end
  GameTooltip:Hide()
end

local layout

-- Page d'une carte : « ah », « g:map », « settings:perso », « set:<réglage> ». Rend de quoi l'ouvrir, ou nil si
-- cette partie de l'addon ne tourne pas (choix d'utilisation) ou si le réglage ne concerne pas ce personnage.
local function opener(o)
  if not ns.isStr(o) or o == "" then return nil end
  if o == "features" then return ns.ShowWelcome and function() ns:ShowWelcome() end end -- (« Tes fonctions », Fonctions.lua)
  local key = o:match("^set:(.+)$")
  if key then
    local r = ns.ConfortRow and ns.ConfortRow(key)
    if not r or not ns.ShowSettings then return nil end
    if r.hide then local ok, hidden = pcall(r.hide); if not ok or hidden then return nil end end
    return function() ns:ShowSettings(key) end
  end
  local P = ns.HubEnv and ns.HubEnv.PAGE_FUNCS
  local page = o:match("^g:") and "guild" or o:match("^([%w_]+)")
  if not (P and page and P[page] and ns.ShowHub) then return nil end
  -- Vue de la guilde : là seulement si son module l'a ajoutée (classement JcJ, hauts faits…)
  local g = o:match("^g:(.+)$")
  if g then
    local alias = ns._GUILD_VIEWS and ns._GUILD_VIEWS[g]
    local tabs = ns._GuildTabs or {}
    if not (tabs[g] or (alias and tabs[alias[1]])) then return nil end
  end
  return function() ns:ShowHub(o) end
end
ns._NotesOpener = opener -- (tests)

-- Réglage d'une nouveauté (25/12/2026) : allumé ou éteint sur place, sans passer par les Réglages. Seulement un
-- vrai interrupteur de l'addon (ni bouton d'action, ni liste de choix, ni réglage du jeu) qui concerne ce personnage.
local function switchOf(it)
  local key = it and (ns.isStr(it.k) and it.k or (ns.isStr(it.o) and it.o:match("^set:(.+)$")))
  local r = key and ns.ConfortRow and ns.ConfortRow(key)
  -- (r.kind : bouton, liste de choix, texte, simple information ; un interrupteur n'en a pas)
  if not r or r.kind ~= nil or r.cvar or key:find(":", 1, true) then return nil end
  if r.hide then local ok, hidden = pcall(r.hide); if not ok or hidden then return nil end end
  return key, r
end
-- Allumer : ses réglages parents aussi, sinon il resterait sans effet. Éteindre : lui seul.
local function flip(key)
  if ns:ConfortOn(key) then ns:SetConfort(key, false) return end
  local chain, k, guard = {}, key, 0
  while k and guard < 6 do
    chain[#chain + 1] = k
    local r = ns.ConfortRow(k)
    k, guard = r and r.parent, guard + 1
  end
  for i = #chain, 1, -1 do
    local r = ns.ConfortRow(chain[i])
    -- (un module ou une page éteints se rallument dans les Réglages : rechargement à la clé)
    if r and not chain[i]:find(":", 1, true) and not ns:Confort(chain[i]) then ns:SetConfort(chain[i], true) end
  end
  if not ns:ConfortOn(key) then
    ns.Notice(ns.FrEn("Ce réglage dépend d'une partie de l'addon qui est éteinte : ouvre les Réglages.", "This option depends on a part of the addon that is off: open Settings."))
  end
end
ns._NotesSwitchOf, ns._NotesFlip = switchOf, flip -- (tests)

-- Aides conseillées, éteintes chez ce joueur : proposées en bas de la fenêtre, jamais allumées à sa place.
-- (Rien qui écrive dans la discussion ou agisse tout seul : seulement de l'affichage.)
ns.NOTES_ADVISED = { "rareDots", "sellWhere", "bagPurpose", "roomShop", "questAreas", "tipItemLevel", "inspectGear", "bagSlots", "fishPools" }
-- skip : réglages déjà montrés plus haut dans la fenêtre (une carte ou une ligne de la version), pas deux fois
local function advised(skip)
  local out, seen = {}, { updateNotes = true } -- (cette fenêtre elle-même : pas un conseil à s'y faire)
  for k in pairs(skip or {}) do seen[k] = true end
  local function add(key)
    if seen[key] then return end
    seen[key] = true
    local k, r = switchOf({ k = key })
    if k and not ns:ConfortOn(k) and ns.isStr(r.label) then
      out[#out + 1] = { t = ns.Tr(r.label), d = ns.isStr(r.desc) and ns.Tr(r.desc) or "", k = k }
    end
  end
  for _, key in ipairs(ns.START_ON or {}) do add(key) end
  for _, key in ipairs(ns.NOTES_ADVISED) do add(key) end
  return out
end
ns._NotesAdvised = advised

-- Choix d'une version déjà parue : ses notes seules
local function versionMenu(btn)
  local cur, shown, list = installed(), frame and frame.shownV, {}
  for _, n in ipairs(ns.UPDATE_NOTES or {}) do
    if not newer(n.v, cur or "999") then
      list[#list + 1] = { n.v, "FORGEVER " .. n.v .. (n.v == cur and ns.FrEn(" (la tienne)", " (yours)") or "") }
    end
  end
  local function pickV(v)
    for _, n in ipairs(ns.UPDATE_NOTES or {}) do if n.v == v then ns:ShowUpdateNotes({ n }) return end end
  end
  if ns._OpenChoiceMenu then ns._OpenChoiceMenu(btn, list, pickV, shown) return end
  -- (sans la liste déroulante : la version d'avant, puis on revient à la plus récente)
  for i, e in ipairs(list) do if e[1] == shown then pickV((list[i + 1] or list[1])[1]) return end end
  if list[1] then pickV(list[1][1]) end
end
ns._NotesVersionMenu = function() if frame then versionMenu(frame.versions) end end -- (tests)

local function build()
  local T = ns.Theme
  local f = CreateFrame("Frame", "WFOUpdateNotesFrame", UIParent)
  f:SetSize(W, 480); f:SetPoint("CENTER", 0, 40); f:SetFrameStrata("DIALOG"); f:SetToplevel(true)
  f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton"); f:SetClampedToScreen(true)
  f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  tinsert(UISpecialFrames, "WFOUpdateNotesFrame")
  f.texts, f.cards, f.rows, f.toggles, f.open, f.switches = {}, {}, {}, {}, {}, {}
  -- Un réglage changé ailleurs (les Réglages restent utilisables derrière la fenêtre) : les interrupteurs suivent,
  -- deux fois par seconde, et seuls ceux dont la valeur a bougé sont repeints
  local tick = 0
  f:SetScript("OnUpdate", function(self, dt)
    tick = tick + (dt or 0)
    if tick < 0.5 then return end
    tick = 0
    for _, o in ipairs(self.switches) do
      if o.key and o:IsShown() and (ns:ConfortOn(o.key) and true or false) ~= o.on then o:Paint() end
    end
  end)
  f.banner, f.labels, f.contentH = false, {}, 0
  if T then T.shadow(f) end
  f.frame = box(f, 12)
  -- En-tête : logo, « Quoi de neuf », version
  f.logo = f:CreateTexture(nil, "ARTWORK"); f.logo:SetSize(50, 50); f.logo:SetPoint("TOPLEFT", PAD - 4, -18)
  f.logo:SetTexture(media("logo_big"))
  f.title = newFS(f, f, "bold", 20, false, true); f.title:SetPoint("TOPLEFT", f.logo, "TOPRIGHT", 14, -6)
  f.sub = newFS(f, f, "regular", 12, false, true); f.sub:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -6)
  local close = CreateFrame("Button", nil, f); close:SetSize(26, 26); close:SetPoint("TOPRIGHT", -12, -12)
  close.t = newFS(f, close, "medium", 18); close.t:SetPoint("CENTER", 0, 1); close.t:SetText("×")
  close:SetScript("OnClick", function() f:Hide() end)
  close:SetScript("OnEnter", function(self) color(self.t, S().text) end)
  close:SetScript("OnLeave", function(self) color(self.t, S().muted) end)
  f.close = close
  -- « Autres versions » : relire les notes d'une version plus ancienne
  local vb = CreateFrame("Button", nil, f); vb:SetSize(130, 24); vb:SetPoint("RIGHT", close, "LEFT", -8, 0)
  vb.box = box(vb, 6)
  vb.t = newFS(f, vb, "medium", 12, false, true); vb.t:SetPoint("CENTER", 0, 0); vb.t:SetJustifyH("CENTER"); vb.t:SetText("Autres versions ▼")
  vb:SetScript("OnClick", function(self) versionMenu(self) end)
  vb:SetScript("OnEnter", function(self) local s = S(); self.box:SetColors(s.hover, s.border) end)
  vb:SetScript("OnLeave", function(self) local s = S(); self.box:SetColors(s.panel, s.border) end)
  f.versions = vb
  f.headRule = f:CreateTexture(nil, "ARTWORK"); f.headRule:SetHeight(1)
  f.headRule:SetPoint("TOPLEFT", 1, -(TOP - 10)); f.headRule:SetPoint("TOPRIGHT", -1, -(TOP - 10))
  -- Corps : défilement à la molette, barre fine à droite (seulement si tout ne tient pas)
  local sf = CreateFrame("ScrollFrame", nil, f)
  sf:SetPoint("TOPLEFT", PAD, -TOP); sf:SetPoint("BOTTOMRIGHT", -PAD + 6, FOOT)
  local content = CreateFrame("Frame", nil, sf); content:SetSize(BODY_W, 10); sf:SetScrollChild(content)
  f.scroll, f.content = sf, content
  f.track = f:CreateTexture(nil, "ARTWORK"); f.track:SetWidth(3)
  f.track:SetPoint("TOPRIGHT", -PAD + 8, -TOP); f.track:SetPoint("BOTTOMRIGHT", -PAD + 8, FOOT)
  f.thumb = f:CreateTexture(nil, "OVERLAY"); f.thumb:SetWidth(3)
  local function thumb()
    local view = num(sf:GetHeight(), 1)
    local total = num(f.contentH, 0)
    if total <= view + 1 then f.track:Hide(); f.thumb:Hide(); return end
    local pos = num(sf:GetVerticalScroll(), 0)
    local th = math.max(24, view * view / total)
    f.thumb:SetHeight(th); f.thumb:ClearAllPoints()
    f.thumb:SetPoint("TOP", f.track, "TOP", 0, -(view - th) * pos / (total - view))
    f.track:Show(); f.thumb:Show()
  end
  f.updateThumb = thumb
  sf:EnableMouseWheel(true)
  sf:SetScript("OnMouseWheel", function(self, delta)
    local max = math.max(0, num(f.contentH, 0) - num(self:GetHeight(), 0))
    self:SetVerticalScroll(math.min(max, math.max(0, num(self:GetVerticalScroll(), 0) - delta * 48)))
    thumb()
  end)
  -- Pied : rappel, bouton « Compris »
  f.footRule = f:CreateTexture(nil, "ARTWORK"); f.footRule:SetHeight(1)
  f.footRule:SetPoint("BOTTOMLEFT", 1, FOOT - 6); f.footRule:SetPoint("BOTTOMRIGHT", -1, FOOT - 6)
  f.hint = newFS(f, f, "regular", 11, false, true); f.hint:SetPoint("BOTTOMLEFT", PAD, 26)
  f.hint:SetText("Survole une ligne pour le détail · /wfo notes pour relire")
  local ok = CreateFrame("Button", nil, f); ok:SetSize(132, 32); ok:SetPoint("BOTTOMRIGHT", -PAD, 16)
  ok.box = box(ok, 8)
  ok.t = newFS(f, ok, "bold", 13, false, true); ok.t:SetPoint("CENTER", 0, 0); ok.t:SetJustifyH("CENTER"); ok.t:SetText("Compris")
  ok:SetScript("OnClick", function() f:Hide() end)
  ok:SetScript("OnEnter", function(self) local a = ACC(); self.box:SetColors({ math.min(1, a[1] + 0.1), math.min(1, a[2] + 0.1), math.min(1, a[3] + 0.1) }) end)
  ok:SetScript("OnLeave", function(self) self.box:SetColors(ACC()) end)
  f.okButton = ok
  return f
end

-- Couleurs du thème choisi (repeintes à chaque ouverture : le joueur a pu changer de thème)
local function paint(f)
  local s, a = S(), ACC()
  f.frame:SetColors(s.bg, s.border)
  f.headRule:SetColorTexture(s.border[1], s.border[2], s.border[3], 1)
  f.footRule:SetColorTexture(s.border[1], s.border[2], s.border[3], 1)
  f.track:SetColorTexture(1, 1, 1, 0.06); f.thumb:SetColorTexture(a[1], a[2], a[3], 0.7)
  color(f.title, s.text); color(f.sub, s.muted); color(f.hint, s.muted); color(f.close.t, s.muted)
  f.versions.box:SetColors(s.panel, s.border); color(f.versions.t, s.text)
  f.okButton.box:SetColors(a); f.okButton.t:SetTextColor(0.06, 0.07, 0.1)
end

-- Morceaux réutilisés d'une ouverture à l'autre ---------------------------------------------------------------
-- Interrupteur : une glissière, son bouton à droite quand c'est allumé, et le mot à côté
local SW_W, SW_H = 30, 16
local function switch(f, parent)
  local b = CreateFrame("Button", nil, parent); b:SetSize(SW_W + 62, 22)
  b.track = CreateFrame("Frame", nil, b); b.track:SetSize(SW_W, SW_H); b.track:SetPoint("LEFT", 0, 0)
  b.box = box(b.track, SW_H / 2)
  b.knob = b.track:CreateTexture(nil, "OVERLAY"); b.knob:SetSize(SW_H - 4, SW_H - 4); b.knob:SetTexture(media("circle"))
  b.t = newFS(f, b, "medium", 11); b.t:SetPoint("LEFT", b.track, "RIGHT", 7, 0); b.t:SetJustifyV("MIDDLE")
  function b:Paint()
    local s, a = S(), ACC()
    local on = self.key and ns:ConfortOn(self.key) or false
    self.on = on
    self.box:SetColors(on and a or s.panel, on and a or s.border)
    self.knob:ClearAllPoints(); self.knob:SetPoint(on and "RIGHT" or "LEFT", self.track, on and "RIGHT" or "LEFT", on and -2 or 2, 0)
    self.knob:SetVertexColor(on and 0.06 or s.muted[1], on and 0.07 or s.muted[2], on and 0.1 or s.muted[3], 1)
    self.t:SetText(on and ns.FrEn("Allumé", "On") or ns.FrEn("Éteint", "Off"))
    if on then color(self.t, a) else color(self.t, s.muted) end
  end
  b:SetScript("OnClick", function(self)
    if not self.key then return end
    flip(self.key)
    if PlaySound and SOUNDKIT then pcall(PlaySound, self.on and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
    -- (un réglage allume parfois son parent, affiché sur une autre ligne : tous les interrupteurs sont repeints)
    for _, o in ipairs(f.switches) do if o:IsShown() then o:Paint() end end
    -- (les Réglages ouverts derrière : leur page se redessine avec la nouvelle valeur)
    if ns.RefreshHubSoon then ns:RefreshHubSoon("settings") end
  end)
  b:SetScript("OnEnter", function(self)
    local r = self.key and ns.ConfortRow(self.key)
    if not r then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(ns.Tr(r.label), 1, 0.82, 0, 1, true)
    if ns.isStr(r.desc) and r.desc ~= "" then GameTooltip:AddLine(ns.Tr(r.desc), 0.9, 0.91, 0.94, true) end
    GameTooltip:AddLine(ns.FrEn("Clic : allumer ou éteindre. Tu le retrouves dans les Réglages.", "Click: turn on or off. You will find it again in Settings."), 0.5, 0.5, 0.5, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", tipLeave)
  f.switches[#f.switches + 1] = b
  return b
end

local function card(f, i)
  local c = f.cards[i]
  if c then return c end
  c = CreateFrame("Button", nil, f.content)
  c.box = box(c, 10)
  c.icon = c:CreateTexture(nil, "ARTWORK"); c.icon:SetSize(36, 36); c.icon:SetPoint("TOPLEFT", 14, -14)
  c.title = newFS(f, c, "bold", 13); c.title:SetPoint("TOPLEFT", c.icon, "TOPRIGHT", 12, 0); c.title:SetWidth(CARD_W - 76)
  c.short = newFS(f, c, "regular", 12, true); c.short:SetPoint("TOPLEFT", c.title, "BOTTOMLEFT", 0, -5); c.short:SetWidth(CARD_W - 76)
  c:SetScript("OnEnter", function(self) local s = S(); self.box:SetColors(s.hover, s.border); tipEnter(self) end)
  c:SetScript("OnLeave", function(self) local s = S(); self.box:SetColors(s.panel, s.border); tipLeave() end)
  -- « Ouvrir » : la page ou le réglage de cette nouveauté (la fenêtre se ferme pour la laisser voir)
  local b = CreateFrame("Button", nil, c); b:SetSize(76, 22); b:SetPoint("BOTTOMRIGHT", -12, 10)
  b.box = box(b, 6)
  b.t = newFS(f, b, "medium", 11, false, true); b.t:SetPoint("CENTER", 0, 0); b.t:SetJustifyH("CENTER"); b.t:SetText("Ouvrir")
  b:SetScript("OnClick", function(self) if self.go then f:Hide(); self.go() end end)
  b:SetScript("OnEnter", function(self) local a = ACC(); self.box:SetColors({ math.min(1, a[1] + 0.1), math.min(1, a[2] + 0.1), math.min(1, a[3] + 0.1) }) end)
  b:SetScript("OnLeave", function(self) self.box:SetColors(ACC()) end)
  c.openBtn = b
  c.sw = switch(f, c); c.sw:SetPoint("BOTTOMLEFT", 14, 10)
  f.cards[i] = c
  return c
end

local function row(f, i)
  local r = f.rows[i]
  if r then return r end
  r = CreateFrame("Button", nil, f.content)
  r.dot = r:CreateTexture(nil, "ARTWORK"); r.dot:SetSize(6, 6); r.dot:SetPoint("TOPLEFT", 14, -8)
  r.dot:SetTexture(media("circle"))
  r.text = newFS(f, r, "regular", 12, true); r.text:SetPoint("TOPLEFT", 30, -3); r.text:SetWidth(BODY_W - 44)
  r.hl = r:CreateTexture(nil, "HIGHLIGHT"); r.hl:SetAllPoints(); r.hl:SetColorTexture(1, 1, 1, 0.04)
  r:SetScript("OnEnter", tipEnter); r:SetScript("OnLeave", tipLeave)
  r.sw = switch(f, r); r.sw:SetPoint("TOPRIGHT", -6, 0)
  f.rows[i] = r
  return r
end

local function toggle(f, key)
  local t = f.toggles[key]
  if t then return t end
  t = CreateFrame("Button", nil, f.content); t:SetSize(BODY_W, 34)
  t.box = box(t, 8)
  t.sign = newFS(f, t, "bold", 14); t.sign:SetPoint("LEFT", 14, 0); t.sign:SetWidth(14); t.sign:SetJustifyH("CENTER")
  t.text = newFS(f, t, "medium", 12, false, true); t.text:SetPoint("LEFT", 36, 0); t.text:SetJustifyV("MIDDLE")
  -- (01/01/2027 : combien de ces lignes s'allument ou s'éteignent ici ; replié, rien ne le disait)
  t.count = newFS(f, t, "regular", 11); t.count:SetPoint("RIGHT", -14, 0); t.count:SetJustifyH("RIGHT"); t.count:SetJustifyV("MIDDLE")
  t:SetScript("OnClick", function() f.open[key] = not f.open[key]; layout(f) end)
  t:SetScript("OnEnter", function(self) local s = S(); self.box:SetColors(s.hover, s.border) end)
  t:SetScript("OnLeave", function(self) local s = S(); self.box:SetColors(s.panel, s.border) end)
  f.toggles[key] = t
  return t
end

-- Mise en page (et à chaque ligne dépliée ou repliée) --------------------------------------------------------
function layout(f)
  local d, s, a = f.data, S(), ACC()
  local y, nc, nr = 0, 0, 0
  local content = f.content
  -- Bandeau « Important » : ce qu'il faut faire
  local imp = d.important[1]
  if imp then
    if not f.banner then
      local b = CreateFrame("Frame", nil, content)
      b.box = box(b, 10)
      b.bar = b:CreateTexture(nil, "ARTWORK"); b.bar:SetWidth(3); b.bar:SetPoint("TOPLEFT", 10, -12); b.bar:SetPoint("BOTTOMLEFT", 10, 12)
      b.title = newFS(f, b, "bold", 13, true); b.title:SetPoint("TOPLEFT", 24, -12); b.title:SetWidth(BODY_W - 40)
      b.text = newFS(f, b, "regular", 12, true); b.text:SetPoint("TOPLEFT", b.title, "BOTTOMLEFT", 0, -4); b.text:SetWidth(BODY_W - 40)
      f.banner = b
    end
    local b = f.banner
    b.box:SetColors({ 0.32, 0.22, 0.07 }, { 0.55, 0.38, 0.12 }, 0.55)
    b.bar:SetColorTexture(1, 0.72, 0.25, 1)
    b.title:SetText(imp.t); b.title:SetTextColor(1, 0.82, 0.45)
    b.text:SetText(imp.d or ""); color(b.text, s.text, 0.85)
    local h = 12 + height(b.title, 16) + (ns.isStr(imp.d) and imp.d ~= "" and (4 + height(b.text, 14)) or 0) + 12
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", 0, -y); b:SetSize(BODY_W, h); b:Show()
    y = y + h + 18
  elseif f.banner then
    f.banner:Hide()
  end
  -- Points forts : cartes sur deux colonnes
  local function label(key, txt)
    local l = f.labels[key]
    if not l then l = newFS(f, content, "bold", 12, false, true); f.labels[key] = l end
    l:ClearAllPoints(); l:SetPoint("TOPLEFT", 2, -y); l:SetText(txt); color(l, a); l:Show()
    y = y + 22
  end
  for _, l in pairs(f.labels) do l:Hide() end
  if #d.cards > 0 then
    label("cards", "Les points forts")
    for i = 1, #d.cards, 2 do
      -- Deux cartes par rangée, de même hauteur (la plus haute des deux)
      local pair, rowH = {}, 64
      for k = 0, 1 do
        local it = d.cards[i + k]
        if it then
          nc = nc + 1
          local c = card(f, nc)
          c.item = it
          if it.i == "logo" then c.icon:SetTexture(media("logo")); c.icon:SetTexCoord(0, 1, 0, 1)
          else c.icon:SetTexture("Interface\\Icons\\" .. (it.i or "INV_Misc_Note_01")); c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
          c.title:SetText(it.c or it.t); color(c.title, s.text)
          c.short:SetText(it.s); color(c.short, s.muted)
          local go = opener(it.o)
          c.openBtn.go = go or false; c.openBtn:SetShown(go ~= nil)
          if go then c.openBtn.box:SetColors(a); c.openBtn.t:SetTextColor(0.06, 0.07, 0.1) end
          local key = switchOf(it)
          c.sw.key = key; c.sw:SetShown(key ~= nil)
          if key then c.sw:Paint() end
          rowH = math.max(rowH, 14 + height(c.title, 16) + 5 + height(c.short, 30) + 14 + ((go or key) and 28 or 0))
          pair[#pair + 1] = c
        end
      end
      for k, c in ipairs(pair) do
        c.box:SetColors(s.panel, s.border)
        c:ClearAllPoints(); c:SetPoint("TOPLEFT", (k - 1) * (CARD_W + GAP), -y); c:SetSize(CARD_W, rowH); c:Show()
      end
      y = y + rowH + GAP
    end
    y = y + 8
  end
  -- Le reste, replié : « N autres changements », « N corrections » ; dépliés, un titre par ligne
  local any = (#d.more + #d.fixes) > 0
  if any and #d.cards > 0 then label("rest", "Et aussi") end
  for _, key in ipairs({ "more", "fixes", "advice" }) do
    local list = d[key] or {}
    local t = f.toggles[key]
    if #list > 0 then
      t = toggle(f, key)
      t.box:SetColors(s.panel, s.border)
      t.sign:SetText(f.open[key] and "–" or "+"); color(t.sign, a)
      if key == "more" then t.text:SetText(#list .. (#list > 1 and " autres changements" or " autre changement"))
      elseif key == "advice" then
        t.text:SetText(string.format(#list > 1 and ns.FrEn("%d aides conseillées, éteintes chez toi", "%d recommended helpers, off for you")
          or ns.FrEn("%d aide conseillée, éteinte chez toi", "%d recommended helper, off for you"), #list))
      else t.text:SetText(#list .. (#list > 1 and " corrections" or " correction")) end
      color(t.text, s.text)
      local sw = 0
      for _, it in ipairs(list) do if switchOf(it) then sw = sw + 1 end end
      t.count:SetText(sw == 0 and "" or string.format(ns.FrEn("%d à allumer ou éteindre", "%d to turn on or off"), sw))
      color(t.count, a)
      t:ClearAllPoints(); t:SetPoint("TOPLEFT", 0, -y); t:Show()
      y = y + 34 + 6
      if f.open[key] then
        y = y + 2
        for _, it in ipairs(list) do
          nr = nr + 1
          local r = row(f, nr)
          r.item = it
          local sk = switchOf(it)
          r.sw.key = sk; r.sw:SetShown(sk ~= nil)
          if sk then r.sw:Paint() end
          r.text:SetWidth(BODY_W - 44 - (sk and (SW_W + 74) or 0))
          r.text:SetText(it.t); color(r.text, s.text)
          r.dot:SetVertexColor(a[1], a[2], a[3], 0.9)
          local h = math.max(height(r.text, 15) + 8, sk and 24 or 0)
          r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y); r:SetSize(BODY_W, h); r:Show()
          y = y + h
        end
        y = y + 8
      end
    elseif t then
      t:Hide()
    end
  end
  for i = nc + 1, #f.cards do f.cards[i]:Hide() end
  for i = nr + 1, #f.rows do f.rows[i]:Hide() end
  -- Hauteur : la fenêtre suit son contenu, puis défile
  f.contentH = y
  content:SetHeight(math.max(10, y))
  -- (au plus la hauteur de l'écran, moins une marge)
  local maxH = math.max(MIN_H, math.min(720, num(UIParent and UIParent:GetHeight(), 800) - 80))
  local h = math.max(MIN_H, math.min(maxH, TOP + y + FOOT + 6))
  f:SetHeight(h)
  if f.scroll.SetVerticalScroll then
    local max = math.max(0, y - (h - TOP - FOOT))
    f.scroll:SetVerticalScroll(math.min(num(f.scroll:GetVerticalScroll(), 0), max))
  end
  f.updateThumb()
end

-- Police Inter en cours de chargement (première fenêtre de l'addon ouverte après la connexion) : un texte posé à ce
-- moment reste invisible tant qu'il ne change pas, même plusieurs minutes après (vu en jeu le 09/12/2026 : cartes et
-- bandeau vides). Comme la fenêtre principale (refreshFonts de Hub.lua), police et texte sont reposés un instant
-- après l'affichage, puis la mise en page est refaite (hauteur réelle des textes).
local function refreshTexts(f)
  if not f:IsShown() then return end
  for _, e in ipairs(f.texts) do
    local fs = e.fs
    if fs:IsVisible() then
      if ns.Theme then ns.Theme.font(fs, e.kind, e.size) end
      local t = fs:GetText()
      if t and t ~= "" then ns.SetShownText(fs, " "); ns.SetShownText(fs, t) end
    end
  end
  layout(f)
end
ns._RefreshNotesTexts = refreshTexts

-- list : notes à montrer ; since : version que le joueur avait. Sans list (/wfo notes) : les notes de la version
-- installée ; s'il y en a de plus récentes (addon de développement, avant la publication), celles-ci, comme les
-- verra un joueur qui met à jour depuis la version installée.
function ns:ShowUpdateNotes(list, since)
  if InCombatLockdown and InCombatLockdown() then C_Timer.After(5, function() ns:ShowUpdateNotes(list, since) end) return end
  local cur = installed()
  if not list then
    local ahead = cur and pick("999", cur) or {}
    if #ahead > 0 then list, since = ahead, cur else list = pick(cur or "999", nil) end
  end
  if not list or #list == 0 then ns.Notice("Pas de notes de mise à jour pour cette version.") return end
  frame = frame or build()
  frame.title:SetText("Quoi de neuf")
  local sub = "|cff5cb0ffFORGEVER|r " .. (list[1].v or cur or "")
  if since and since ~= list[1].v then sub = sub .. "  ·  " .. ns.Tr("Depuis ta version") .. " " .. since end
  frame.sub:SetText(sub)
  frame.data = gather(list)
  -- (liste figée à l'ouverture : une aide qu'on vient d'allumer reste à sa place, pour pouvoir l'éteindre)
  local shown = {}
  for _, part in pairs(frame.data) do
    for _, it in ipairs(part) do local k = switchOf(it); if k then shown[k] = true end end
  end
  frame.data.advice = advised(shown)
  frame.shownV = list[1].v
  local older = 0
  for _, n in ipairs(ns.UPDATE_NOTES or {}) do if not newer(n.v, cur or "999") then older = older + 1 end end
  frame.versions:SetShown(older > 1)
  -- Rien en points forts (anciennes notes, version de correctifs) : changements et corrections ouverts d'eux-mêmes
  local none = #frame.data.cards == 0
  frame.open = { more = none, fixes = none }
  paint(frame)
  layout(frame)
  if frame.scroll.SetVerticalScroll then frame.scroll:SetVerticalScroll(0) end
  frame.updateThumb()
  frame:Show()
  if C_Timer then
    for _, delay in ipairs({ 0.2, 1, 3 }) do C_Timer.After(delay, function() pcall(refreshTexts, frame) end) end
  end
end
function ns:HideUpdateNotes() if frame then frame:Hide() end end

-- À la connexion : décidé tout de suite (la fenêtre de bienvenue d'une nouvelle installation compte), montré un peu
-- après le chargement. La version vue est notée même si la fenêtre est coupée dans les réglages.
local restartAsked = false
function ns:CheckUpdateNotes()
  local db = self.db
  local cur = installed()
  if not db or not cur then return end
  -- Mise à jour posée pendant que le jeu tournait : un /reload relit nos fichiers, mais le jeu garde la liste des fichiers
  -- et le numéro de version lus à son lancement (.toc) ; les fichiers ajoutés ne sont pas chargés. Les notes, elles, sont
  -- déjà les nouvelles : on le voit, et on le dit (19/12/2026, joueur : « après un reload, la mise à jour ne charge pas »)
  local files = ns.UPDATE_NOTES and ns.UPDATE_NOTES[1] and ns.UPDATE_NOTES[1].v
  if files and newer(files, cur) and not ns._NoRestartCheck then -- (tests des anciennes versions : coupé)
    if not restartAsked and ns.Ask then
      restartAsked = true
      C_Timer.After(3, function()
        ns.Ask({ text = string.format(ns.Tr("FORGEVER %s est installé, mais le jeu charge encore la version %s."), files, cur)
          .. "\n\n" .. ns.Tr("Quitte et relance complètement le jeu : un /reload ne suffit pas."),
          accept = ns.Tr("Compris"), cancel = ns.Tr("Plus tard") })
      end)
    end
    return -- (les nouveautés attendent le vrai lancement)
  end
  local seen = db.notesSeen
  if seen == cur then return end
  db.notesSeen = cur
  if seen and not newer(cur, seen) then return end -- retour à une version plus ancienne
  if not seen and not db.usageMode then return end -- nouvelle installation : la bienvenue suffit
  if self.opts and self.opts.updateNotes == false then return end
  local list = pick(cur, seen)
  if #list == 0 then return end
  C_Timer.After(8, function() pcall(ns.ShowUpdateNotes, ns, list, seen) end)
end
