local ADDON, ns = ...

-- Confort, « Outils » : barre d'infos (or, sacs, usure, expérience, lieu, heure…) et petites fenêtres partagées par
-- les outils (ConfortBuffs.lua, ConfortSacs.lua). Comportement étudié dans OneForAll (GPL-3), écrit pour FORGEVER.
--
-- La barre montre ; une info ouvre un menu au clic (ensemble à mettre). Repliée, elle n'écoute plus rien ; ouverte, elle
-- n'écoute que les événements des infos choisies et se relit au plus une fois par seconde.

-- Valeur la plus proche dans une liste de choix : OneForAll a des curseurs, la page Réglages des choix
function ns.ConfortNearest(options)
  return function(v)
    v = tonumber(v)
    if not v then return nil end
    local best
    for _, o in ipairs(options) do if not best or math.abs(o[1] - v) < math.abs(best - v) then best = o[1] end end
    return best
  end
end
ns.CONFORT_SIZES = { { 80, "80 %" }, { 90, "90 %" }, { 100, "100 %" }, { 110, "110 %" }, { 125, "125 %" }, { 150, "150 %" } }
local SIZES, nearest = ns.CONFORT_SIZES, ns.ConfortNearest
local DELAYS = { { 1, "1 seconde" }, { 3, "3 secondes" }, { 5, "5 secondes" }, { 10, "10 secondes" } }
local ALPHAS = { { 0, "Sans fond" }, { 25, "25 %" }, { 50, "50 %" }, { 75, "75 %" }, { 100, "100 %" } }
local COLORS = { { "theme", "Celle du thème" }, { "black", "Noir" }, { "night", "Bleu nuit" }, { "wine", "Bordeaux" }, { "forest", "Vert sombre" }, { "wood", "Bois" } }
local RGB = { black = { 0.02, 0.02, 0.02 }, night = { 0.04, 0.07, 0.16 }, wine = { 0.18, 0.04, 0.06 }, forest = { 0.04, 0.13, 0.07 }, wood = { 0.20, 0.13, 0.07 } }
ns.BAR_RGB = RGB -- (reprise de la couleur choisie dans l'ancien addon : la plus proche, ImportOneForAll.lua)
local place

ns.ConfortDefine("cadres", "Barre d'infos", {
  { key = "infoBar", label = "Barre d'infos en haut de l'écran", desc = "Ton or, tes sacs, ton expérience… d'un coup d'œil. Glisse-la où tu veux.", def = false, ofa = "infoBar",
    more = { { key = "infoBarItems", kind = "action", button = "Choisir…", run = function() ns:ShowInfoBarChoice() end } } },
  { key = "infoBarReset", parent = "infoBar", kind = "action", button = "Remettre", label = "Remettre la barre en haut de l'écran", desc = "Si tu l'as perdue de vue.",
    run = function() if ns.db.toolBar then ns.db.toolBar.pos = nil end; if place then place() end end },
  { key = "infoBarPinned", parent = "infoBar", label = "Toujours visible", desc = "Sinon, elle se replie quand la souris s'en va et revient quand tu passes dessus.", def = true, ofa = "infoBarPinned", ofaDef = false },
  { key = "infoBarBG", parent = "infoBar", label = "Cachée en champ de bataille", desc = "Elle laisse la place au score du jeu, et revient à la sortie.", def = true },
  { key = "infoBarDelay", parent = "infoBar", label = "Se replier après", desc = "Quand elle n'est pas toujours visible.", kind = "choice", options = DELAYS, def = 3, ofa = "infoBarDelay", fromOfa = nearest(DELAYS),
    hide = function() return ns:Confort("infoBarPinned") and true or false end },
  { key = "infoBarScale", parent = "infoBar", label = "Taille de la barre", desc = "Du texte et des icônes.", kind = "choice", options = SIZES, def = 100, ofa = "infoBarScale", fromOfa = nearest(SIZES) },
  { key = "infoBarAlpha", parent = "infoBar", label = "Opacité du fond", desc = "Le texte reste toujours lisible.", kind = "choice", options = ALPHAS, def = 75, ofa = "infoBarAlpha", ofaDef = 100, fromOfa = nearest(ALPHAS) },
  { key = "infoBarColor", parent = "infoBar", label = "Couleur du fond", desc = "Le texte reste blanc.", kind = "choice", options = COLORS, def = "theme" },
  { key = "infoBarClock", parent = "infoBar", label = "Heure de la barre", desc = "Sur 24 heures, ou sur 12 heures avec AM et PM.", kind = "choice", def = "24",
    options = { { "24", "24 h" }, { "12", "12 h (AM / PM)" }, { "game", "Comme l'horloge du jeu" } } },
})

local function str(v) return ns.isStr(v) and v ~= "" and v or nil end
local function num(v) return ns.isNum(v) and v or nil end
local function now() return GetTime and GetTime() or 0 end
-- WFO_DB.toolBar : items (montrées ou non), pos (place), order (ordre choisi) ; recharges non suivies : ns.db.cdOff
local function store()
  ns.db.toolBar = ns.db.toolBar or {}
  ns.db.toolBar.items = ns.db.toolBar.items or {}
  return ns.db.toolBar
end
local function inCombat() return InCombatLockdown and InCombatLockdown() and true or false end

---------------------------------------------------------------------------
-- Petites fenêtres des outils : titre, aide, liste défilante. Couleurs et police du thème choisi (Hub.lua), connus
-- seulement une fois l'addon chargé : rien n'est créé avant la première ouverture.
---------------------------------------------------------------------------
local ROW = 34
local function toolRow(f, i)
  local E = ns.HubEnv
  local r = CreateFrame("Button", nil, f)
  r:SetSize(f.w - 28, ROW - 4); r:SetPoint("TOPLEFT", 14, -(f.top + (i - 1) * ROW))
  r.link, r.tip, r.act, r.x, r.hover = false, false, false, false, false
  r.box = E.box(r, "BACKGROUND", 6)
  r.check = r:CreateTexture(nil, "ARTWORK"); r.check:SetSize(18, 18); r.check:SetPoint("LEFT", 8, 0)
  r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(20, 20); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  r.name = E.text(r, "GameFontHighlight", 12, "medium"); r.name:SetWordWrap(false); r.name:SetPoint("LEFT", r.icon, "RIGHT", 8, 0)
  r.info = E.text(r, "GameFontHighlightSmall", 11); r.info:SetJustifyH("RIGHT")
  r.drop = false
  r.del = E.makeButton(r, "×", 22, 22, function() if r.drop then r.drop(r.x) end end, "ghost"); r.del:SetPoint("RIGHT", -4, 0)
  r.btn = E.makeButton(r, "", 84, 22, function() if r.act then r.act(r.x) end end, "secondary")
  -- Second bouton, à gauche du premier (rappel des buffs : où et pour quelle spé) ; il reçoit son propre cadre
  r.act2 = false
  r.btn2 = E.makeButton(r, "", 84, 22, function(self) if r.act2 then r.act2(r.x, r.btn2) end end, "secondary")
  -- Flèches pour changer l'ordre (infos de la barre) : monter, descendre
  r.upFn, r.downFn = false, false
  r.up = E.makeButton(r, "", 22, 22, function() if r.upFn then r.upFn(r.x) end end, "ghost")
  r.down = E.makeButton(r, "", 22, 22, function() if r.downFn then r.downFn(r.x) end end, "ghost")
  r.up.tip, r.down.tip = "Monter", "Descendre"
  -- (flèches dans la police du jeu : ces caractères ne sont pas dans celle de l'addon, comme le ▾ des listes)
  for _, b in ipairs({ r.up, r.down }) do
    b.glyph = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); b.glyph:SetPoint("CENTER")
  end
  r.up.glyph:SetText("▲"); r.down.glyph:SetText("▼")
  local function paint() r.box:SetColors(r.hover and E.skin().hover or E.skin().row, E.skin().border) end
  r.Paint = paint
  r:SetScript("OnEnter", function(self)
    self.hover = true; paint()
    if not (self.link or self.tip) then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if self.link then pcall(GameTooltip.SetHyperlink, GameTooltip, self.link) end
    if self.tip then ns.TrAdd(GameTooltip, self.tip, 1, 1, 1, true) end
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function(self) self.hover = false; paint(); GameTooltip:Hide() end)
  -- Contenu : check (true, false ou nil : pas de case), icon, name, color, info, button (texte, nil : sans bouton),
  -- act (clic du bouton), button2, act2 et tip2 (second bouton, liste déroulante : act2(x, bouton)), drop et dropTip (croix à droite),
  -- click (clic de la ligne), link, tip
  function r:Fill(x, c)
    self.x, self.link, self.tip, self.act, self.drop = x, c.link or false, c.tip or false, c.act or false, c.drop or false
    self.act2 = c.act2 or false
    self.check:SetShown(c.check ~= nil)
    if c.check ~= nil then
      self.check:SetTexture(c.check and "Interface\\Buttons\\UI-CheckBox-Check" or "Interface\\Buttons\\UI-CheckBox-Up")
    end
    self.icon:ClearAllPoints(); self.icon:SetPoint("LEFT", c.check ~= nil and 34 or 8, 0)
    self.icon:SetTexture(c.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    self.name:SetText(c.name or "")
    local col = c.color or E.skin().text
    self.name:SetTextColor(col[1], col[2], col[3]); self.name:SetAlpha(c.check == false and 0.6 or 1)
    self.del:SetShown(c.drop ~= nil); self.del.tip = c.dropTip or false; self.del:Restyle()
    -- (flèches tout à droite ; nil : pas de flèches, false : flèche montrée mais sans effet, au bout de la liste)
    local arrows = c.up ~= nil or c.down ~= nil
    self.upFn, self.downFn = c.up or false, c.down or false
    self.up:SetShown(arrows); self.down:SetShown(arrows)
    if arrows then
      self.down:ClearAllPoints(); self.down:SetPoint("RIGHT", -4, 0)
      self.up:ClearAllPoints(); self.up:SetPoint("RIGHT", self.down, "LEFT", -2, 0)
      self.up:SetUsable(c.up and true or false); self.down:SetUsable(c.down and true or false)
    end
    local edge = arrows and -52 or (c.drop and -30 or -4)
    self.btn:SetShown(c.button ~= nil)
    self.btn:ClearAllPoints(); self.btn:SetPoint("RIGHT", edge, 0)
    if c.button then self.btn.text:SetText(c.button); self.btn:Restyle() end
    self.btn2:SetShown(c.button2 ~= nil)
    local last = c.button and self.btn or nil -- (ce qui est le plus à gauche à droite de la ligne)
    if c.button2 then
      self.btn2:SetLabel(c.button2 .. " ▾"); self.btn2.tip = c.tip2 or false
      local tw = self.btn2.text:GetStringWidth()
      self.btn2:SetWidth(math.max(70, math.ceil((ns.isNum(tw) and tw or #c.button2 * 6) + (self.btn2.arrowW or 0) + 22)))
      self.btn2:ClearAllPoints()
      if last then self.btn2:SetPoint("RIGHT", last, "LEFT", -6, 0) else self.btn2:SetPoint("RIGHT", edge, 0) end
      self.btn2:Restyle()
      last = self.btn2
    end
    self.info:ClearAllPoints(); self.info:SetPoint("RIGHT", last or self, last and "LEFT" or "RIGHT", last and -8 or (arrows and -56 or (c.drop and -34 or -8)), 0)
    self.info:SetText(c.info or ""); self.info:SetTextColor(E.rgb(E.skin().muted))
    self.name:SetPoint("RIGHT", self.info, "LEFT", -6, 0)
    self:SetScript("OnClick", c.click and function() c.click(x) end or nil)
    paint()
    self:Show()
  end
  f.rows[i] = r
  return r
end

-- w : largeur · top : place du titre et de l'aide · n : lignes montrées à la fois · redraw : refait la fenêtre
function ns.ToolWindow(name, title, w, top, n, redraw)
  local E = ns.HubEnv
  local f = CreateFrame("Frame", name, UIParent)
  f.w, f.top, f.n, f.off, f.rows = w, top, n, 0, {}
  f:SetSize(w, 200); f:SetPoint("CENTER", 0, 40); f:SetFrameStrata("FULLSCREEN_DIALOG"); f:SetClampedToScreen(true)
  f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  if f.SetToplevel then f:SetToplevel(true) end -- (la dernière cliquée passe devant les autres)
  f:SetScript("OnMouseDown", function(self, btn) if btn == "LeftButton" and ns:ConfortOn("dragInstant") then self.moving = true; self:StartMoving() end end)
  f:SetScript("OnMouseUp", function(self) if self.moving then self.moving = false; self:StopMovingOrSizing() end end)
  E.shadow(f); f.box = E.box(f, "BACKGROUND", 10)
  f.title = E.text(f, "GameFontNormal", 14, "bold"); f.title:SetPoint("TOPLEFT", 14, -12); f.title:SetText(title)
  f.hint = E.text(f, "GameFontHighlightSmall", 11); f.hint:SetPoint("TOPLEFT", 14, -34); f.hint:SetWidth(w - 28)
  f.none = E.text(f, "GameFontHighlight", 12); f.none:SetPoint("TOPLEFT", 16, -top - 4); f.none:SetWidth(w - 32)
  f.close = E.makeButton(f, "×", 26, 24, function() f:Hide() end, "ghost"); f.close:SetPoint("TOPRIGHT", -8, -8)
  f:EnableMouseWheel(true)
  f:SetScript("OnMouseWheel", function(self, d) self.off = self.off - d; redraw() end)
  -- items : tout ce qu'il y a à montrer · fill(ligne, objet) · empty : phrase quand il n'y a rien · foot : place en bas
  function f:List(items, fill, empty, foot)
    self.box:SetColors(E.skin().panel, E.skin().border)
    self.title:SetTextColor(E.rgb(E.accent())); self.hint:SetTextColor(E.rgb(E.skin().muted)); self.none:SetTextColor(E.rgb(E.skin().muted))
    self.close:Restyle()
    self.off = math.max(0, math.min(self.off, #items - self.n))
    for i = 1, self.n do
      local x = items[self.off + i]
      local r = self.rows[i]
      if x then fill(r or toolRow(self, i), x) elseif r then r:Hide() end
    end
    self.none:SetText(#items == 0 and empty or "")
    self:SetHeight(self.top + math.max(1, math.min(#items, self.n)) * ROW + 10 + (foot or 0))
  end
  f:Hide()
  if UISpecialFrames then table.insert(UISpecialFrames, name) end -- Échap ferme
  return f
end

---------------------------------------------------------------------------
-- Infos à montrer : { key, label, icon, on (montrée au départ), events, tick (relue chaque seconde), text(), tip(tt), page }
-- text() renvoie nil quand il n'y a rien à dire : l'info laisse sa place aux autres.
---------------------------------------------------------------------------
local goldStart
local GREY, GREEN, RED = { 0.75, 0.75, 0.75 }, { 0.3, 1, 0.4 }, { 1, 0.42, 0.38 }
local function add(tt, t, c) c = c or GREY; ns.TrAdd(tt, t, c[1], c[2], c[3], true) end
local function add2(tt, a, b, c) c = c or GREY; ns.TrAdd2(tt, a, b, 1, 1, 1, c[1], c[2], c[3]) end
local function pct(a, b) return math.floor(a / b * 100 + 0.5) end
local function slots()
  local C, free, size = C_Container, 0, 0
  if not (C and C.GetContainerNumFreeSlots) then return end
  for bag = 0, (NUM_BAG_SLOTS or 4) do
    local n, f, family = C.GetContainerNumSlots(bag), C.GetContainerNumFreeSlots(bag)
    -- (carquois et sacs de métier à part : un objet ordinaire n'y entre pas)
    if num(n) and num(f) and (family == nil or family == 0) then free, size = free + f, size + n end
  end
  return free, size
end
local function worn()
  local low
  if not GetInventoryItemDurability then return end
  for slot = 1, 19 do
    local cur, max = GetInventoryItemDurability(slot)
    if num(cur) and num(max) and max > 0 then low = math.min(low or 1, cur / max) end
  end
  return low
end
-- Temps avant de pouvoir réutiliser la pierre de foyer : 0 prête, nil sans pierre ou valeur illisible
local HEARTH = 6948
local function hearthLeft()
  local f = C_Container and C_Container.GetItemCooldown
  if not f or ns.ConfortItemCount(HEARTH) == 0 then return end
  local start, dur = f(HEARTH)
  if not (num(start) and num(dur)) then return end
  if dur <= 2 then return 0 end -- (temps global après un sort : pas une recharge de la pierre)
  if start > now() then start = start - 2 ^ 32 / 1000 end -- (compteur du jeu reparti de zéro : ordinateur allumé longtemps)
  return start > 0 and math.max(0, start + dur - now()) or 0
end
local function minutes(s) return s >= 60 and math.ceil(s / 60) .. " min" or math.ceil(s) .. " s" end
local function friendsOnline()
  local n = C_FriendList and C_FriendList.GetNumOnlineFriends and num(C_FriendList.GetNumOnlineFriends()) or 0
  if BNGetNumFriends then
    local _, bn = BNGetNumFriends()
    n = n + (num(bn) or 0)
  end
  return n
end

-- Usure pièce par pièce, la plus usée d'abord (emplacements qui s'usent : tête, épaules, torse, taille, jambes, pieds,
-- poignets, mains, armes)
local WEAR_SLOTS = { 1, 3, 5, 6, 7, 8, 9, 10, 16, 17, 18 }
local function wornPieces()
  local out = {}
  if not GetInventoryItemDurability then return out end
  for _, slot in ipairs(WEAR_SLOTS) do
    local cur, max = GetInventoryItemDurability(slot)
    if num(cur) and num(max) and max > 0 then
      local ok, link = pcall(GetInventoryItemLink, "player", slot)
      out[#out + 1] = { link = ok and str(link) or "?", p = cur / max }
    end
  end
  table.sort(out, function(a, b) return a.p < b.p end)
  return out
end
local function wearColor(p) return p < 0.2 and RED or p < 0.5 and { 1, 0.75, 0.3 } or { 1, 1, 1 } end

-- Membres de la guilde en ligne : nom (niveau) à la couleur de leur classe, et leur zone ; 20 au plus
local function guildOnline(max)
  local out, all = {}, num(GetNumGuildMembers and GetNumGuildMembers()) or 0
  for i = 1, math.min(all, 1000) do
    local ok, name, _, _, level, _, zone, _, _, online, _, class = pcall(GetGuildRosterInfo, i)
    if ok and online == true and str(name) then
      if #out >= max then out.more = true break end
      out[#out + 1] = { name = name:gsub("%-.*$", ""), level = num(level), zone = str(zone), class = str(class) }
    end
  end
  return out
end

-- Heure : 24 h, 12 h (AM / PM), ou comme l'horloge du jeu (Options › Interface : horloge sur 24 heures)
local function clock(h, m)
  local mode = ns:Confort("infoBarClock")
  if mode == "game" then
    local ok, v = pcall(C_CVar and C_CVar.GetCVarBool or function() end, "timeMgrUseMilitaryTime")
    mode = (ok and v == false) and "12" or "24"
  end
  if mode ~= "12" then return string.format("%02d:%02d", h, m) end
  return string.format("%d:%02d %s", (h % 12 == 0) and 12 or h % 12, m, h < 12 and "AM" or "PM")
end

-- Or : personnages retirés du total (fenêtre du détail, clic sur l'or) : WFO_DB.goldSkip[personnage] = true
local function goldSkip() ns.db.goldSkip = type(ns.db.goldSkip) == "table" and ns.db.goldSkip or {}; return ns.db.goldSkip end
local function goldChars()
  local out, skip = {}, goldSkip()
  for who, r in pairs(ns:Inventories()) do
    local m = who == ns.charKey and num(GetMoney and GetMoney()) or (type(r) == "table" and num(r.money))
    if m then out[#out + 1] = { key = who, name = (tostring(who):gsub("%-[^%-]*$", "")), money = m, class = type(r) == "table" and r.class or nil, skip = skip[who] == true } end
  end
  table.sort(out, function(a, b) return a.money > b.money end)
  return out
end
local function goldTotal()
  local t = 0
  for _, c in ipairs(goldChars()) do if not c.skip then t = t + c.money end end
  return t
end

-- Tes personnages : leurs recharges de métier (pas celles des autres membres), sans celles que tu ne suis pas. Un seul
-- choix pour les annonces et la barre (Cooldowns.lua, ns.db.cdOff), comme dans OneForAll (profCdOff)
local function myCooldowns(all)
  local out = {}
  for _, r in ipairs(ns.AllCooldowns and ns:AllCooldowns() or {}) do
    if r.mine and (all or not ns.CooldownAnnounced or ns.CooldownAnnounced(r.key)) then out[#out + 1] = r end
  end
  return out
end
-- Expérience gagnée depuis la connexion (les passages de niveau comptés)
local xpStart, xpLast, xpLastMax = nil, nil, nil
local xpGained = 0
local function xpTrack()
  local xp, max = num(UnitXP and UnitXP("player")), num(UnitXPMax and UnitXPMax("player"))
  if not (xp and max) then return end
  if not xpStart then xpStart, xpLast, xpLastMax = now(), xp, max return end
  if xp >= xpLast then xpGained = xpGained + (xp - xpLast) else xpGained = xpGained + (xpLastMax - xpLast) + xp end
  xpLast, xpLastMax = xp, max
end
local function xpRate()
  xpTrack()
  local lvl = num(UnitLevel("player"))
  if not xpStart or (lvl and GetMaxPlayerLevel and lvl >= (num(GetMaxPlayerLevel()) or 60)) then return nil end
  local t = now() - xpStart
  if t < 60 then return nil end -- (pas de chiffre la première minute)
  return xpGained / t * 3600
end
do -- (comptée dès la connexion, que l'info soit montrée ou non)
  local f = CreateFrame("Frame")
  f:RegisterEvent("PLAYER_ENTERING_WORLD"); f:RegisterEvent("PLAYER_XP_UPDATE")
  f:SetScript("OnEvent", function() xpTrack() end)
end
-- Clic sur l'expérience par heure : le compte repart de maintenant
local function xpReset()
  xpStart, xpGained = nil, 0
  xpTrack()
  ns.Notice("Expérience par heure : le compte repart de zéro.")
end
local function hours(s)
  s = math.max(0, s or 0)
  if s >= 3600 then return string.format("%d h %02d", math.floor(s / 3600), math.floor(s % 3600 / 60)) end
  return math.max(1, math.ceil(s / 60)) .. " min"
end
-- Composants de ta classe (Wowhead Classic) ; le chasseur, le guerrier et le voleur : leurs munitions
local REAGENTS = {
  WARLOCK = { 6265, 5565, 16583 }, SHAMAN = { 17030, 17057, 17058 }, PALADIN = { 17033, 21177 }, ROGUE = { 5140, 5530 }, PRIEST = { 17029, 17028, 17056 },
  MAGE = { 17020, 17031, 17032, 17056 }, DRUID = { 17026, 17021, 17038, 17037, 17036, 17035, 17034 },
}
ns.CLASS_REAGENTS = REAGENTS -- (bas du sac, accueil)
-- [composant] = { niveau du premier sort qui s'en sert, nombre sous lequel il t'en manque }. Niveaux : tables de Forever
-- (SpellReagents, et le niveau du sort chez ton maître) ; absent du maître (Illumination des Arcanes, Don du fauve, prières,
-- Inferno : livres et quêtes) : niveau du sort dans Classic.
local NEEDS = { [6265] = { 10, 3 }, [5565] = { 50, 1 }, [16583] = { 60, 1 }, [17030] = { 30, 3 }, [17057] = { 22, 3 }, [17058] = { 28, 3 },
  [17033] = { 30, 2 }, [21177] = { 52, 20 }, [5140] = { 22, 5 }, [5530] = { 34, 5 }, [17029] = { 60, 10 }, [17028] = { 48, 5 },
  [17020] = { 56, 10 }, [17031] = { 20, 5 }, [17032] = { 40, 3 }, [17026] = { 60, 10 }, [17021] = { 50, 5 }, [17038] = { 60, 3 },
  [17037] = { 50, 3 }, [17036] = { 40, 3 }, [17035] = { 30, 3 }, [17034] = { 20, 3 } }
function ns.ReagentLevel(id)
  if id == 17056 then return select(2, UnitClass("player")) == "MAGE" and 12 or 34 end -- (Chute lente ; Lévitation)
  return NEEDS[id] and NEEDS[id][1] or 1
end
function ns.ReagentLow(id) return NEEDS[id] and NEEDS[id][2] or 5 end
-- Poisons prêts à poser (voleur) : combien en tout
function ns.PoisonCount()
  local n = 0
  for id, row in pairs(ns.CONSUMABLES or {}) do
    if row:sub(1, 2) == "p|" then
      local ok, c = pcall(C_Item and C_Item.GetItemCount or function() end, id)
      if ok and num(c) then n = n + c end
    end
  end
  return n
end
local AMMO = { HUNTER = true, WARRIOR = true, ROGUE = true } -- (arc, arbalète ou fusil ; rien dans la case : rien à dire)
local function reagents()
  local out, class = {}, select(2, UnitClass("player"))
  if AMMO[class] then
    local ok, n = pcall(GetInventoryItemCount, "player", 0)
    local id = GetInventoryItemID and GetInventoryItemID("player", 0)
    if ok and num(n) and id then
      local name = (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)) or "Munitions"
      out[#out + 1] = { name = name, n = n, low = class == "HUNTER" and 200 or 50 }
    end
    if class ~= "ROGUE" then return out end
    local p = (UnitLevel("player") or 1) >= 20 and ns.PoisonCount() or 0
    if p > 0 then out[#out + 1] = { name = "Poisons", n = p, low = 5 } end
  end
  local level = UnitLevel("player") or 1
  for _, id in ipairs(REAGENTS[class] or {}) do
    local n = num(C_Item and C_Item.GetItemCount and C_Item.GetItemCount(id)) or 0
    -- (aucun : seulement le premier dont un de tes sorts a déjà besoin)
    if n > 0 or (#out == 0 and level >= ns.ReagentLevel(id)) then
      local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
      out[#out + 1] = { name = ns.isStr(name) and name or ns.KeptItemName(id) or ("Objet " .. id), n = n, low = ns.ReagentLow(id) }
    end
  end
  if out[1] and out[1].n == 0 and #out > 1 then table.remove(out, 1) end
  return out
end
local ITEMS = {
  { key = "gold", label = "Ton or", icon = "INV_Misc_Coin_01", on = true, events = { "PLAYER_MONEY" },
    text = function()
      local m = num(GetMoney and GetMoney())
      if not m then return end
      if not goldStart and m > 0 then goldStart = m end
      return ns.MoneyShort(m)
    end,
    tip = function(tt)
      local m = num(GetMoney()) or 0
      local d = m - (goldStart or m)
      add2(tt, "Depuis ta connexion", (d < 0 and "- " or "+ ") .. ns.MoneyText(math.abs(d)), d < 0 and RED or GREEN)
      local list, shown = goldChars(), 0
      for _, c in ipairs(list) do
        if c.key ~= ns.charKey and not c.skip and shown < 8 then shown = shown + 1; add2(tt, c.name, ns.MoneyText(c.money)) end
      end
      if #list > 1 then add2(tt, "Tous tes personnages", ns.MoneyText(goldTotal()), { 1, 0.82, 0 }) end
    end,
    hint = "Clic : le détail par personnage", click = function() ns:ShowGoldDetail() end },
  { key = "bags", label = "Places libres", icon = "INV_Misc_Bag_08", on = true, events = { "BAG_UPDATE_DELAYED" }, page = "bags",
    text = function()
      local free, size = slots()
      -- (en rouge à 2 places ou moins, comme le nombre du sac à dos : ConfortCadres.lua)
      return free and size > 0 and ((free <= 2 and "|cffff6b61" or "") .. free .. " / " .. size .. (free <= 2 and "|r" or "")) or nil
    end,
    tip = function(tt) local free, size = slots(); add(tt, (free or 0) .. ((free or 0) > 1 and " places libres sur " or " place libre sur ") .. (size or 0) .. ", sans les sacs spéciaux.") end },
  { key = "durability", label = "Usure", icon = "Trade_BlackSmithing", on = true, events = { "UPDATE_INVENTORY_DURABILITY" },
    text = function()
      local low = worn()
      if not low then return end
      local c = low < 0.2 and "|cffff6b61" or low < 0.5 and "|cffffc04d" or ""
      return c .. pct(low, 1) .. " %" .. (c ~= "" and "|r" or "")
    end,
    tip = function(tt)
      local list = wornPieces()
      if #list == 0 then add(tt, "La durabilité de ta pièce la plus usée.") end
      for _, x in ipairs(list) do local c = wearColor(x.p); tt:AddDoubleLine(x.link, pct(x.p, 1) .. " %", 1, 1, 1, c[1], c[2], c[3]) end
    end,
    secure = { "CharacterMicroButton" }, hint = "Clic : ta fiche de personnage" },
  { key = "xp", label = "Expérience", icon = "Spell_Holy_SurgeOfLight", on = true, events = { "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "UPDATE_EXHAUSTION" },
    text = function()
      local xp, max, lvl = num(UnitXP and UnitXP("player")), num(UnitXPMax and UnitXPMax("player")), num(UnitLevel("player"))
      if not (xp and max and lvl) or max <= 0 or (GetMaxPlayerLevel and lvl >= (num(GetMaxPlayerLevel()) or 60)) then return end
      return "Niv. " .. lvl .. " · " .. pct(xp, max) .. " %"
    end,
    tip = function(tt)
      local xp, max, rest = num(UnitXP("player")) or 0, num(UnitXPMax("player")) or 0, num(GetXPExhaustion and GetXPExhaustion())
      add2(tt, "Avant le prochain niveau", (BreakUpLargeNumbers or tostring)(max - xp) .. " points")
      if rest and max > 0 then add2(tt, "Expérience de repos", pct(rest, max) .. " %", { 0.4, 0.65, 1 }) end
    end },
  { key = "zone", label = "Lieu", icon = "INV_Misc_Map_01", on = true, events = { "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA" },
    text = function() return str(GetMinimapZoneText and GetMinimapZoneText()) or str(GetZoneText and GetZoneText()) end,
    tip = function(tt) local z = str(GetZoneText and GetZoneText()); if z then tt:AddLine(z, 1, 1, 1) end end },
  { key = "coords", label = "Coordonnées", icon = "INV_Misc_Spyglass_03", on = true, tick = true, events = { "ZONE_CHANGED_NEW_AREA" },
    text = function()
      local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
      local p = map and C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(map, "player")
      if not p then return end -- (donjon, raid : le jeu ne les donne pas)
      local x, y = p:GetXY()
      return num(x) and num(y) and string.format("%d, %d", math.floor(x * 100 + 0.5), math.floor(y * 100 + 0.5)) or nil
    end },
  { key = "time", label = "Heure locale", icon = "INV_Misc_PocketWatch_01", on = true, tick = true,
    text = function() return clock(tonumber(date("%H")) or 0, tonumber(date("%M")) or 0) end,
    tip = function(tt)
      local h, m = GetGameTime()
      if num(h) and num(m) then add2(tt, "Heure du royaume", clock(h, m)) end
    end },
  { key = "fps", label = "Images par seconde et latence", icon = "Spell_Nature_TimeStop", on = true, tick = true,
    text = function()
      local fps = num(GetFramerate and GetFramerate())
      local _, _, home, world = GetNetStats()
      if not fps then return end
      return math.floor(fps + 0.5) .. " i/s · " .. (num(world) or num(home) or 0) .. " ms"
    end,
    tip = function(tt)
      local _, _, home, world = GetNetStats()
      add2(tt, "Latence du royaume", (num(home) or 0) .. " ms"); add2(tt, "Latence du monde", (num(world) or 0) .. " ms")
    end },
  { key = "spells", label = "Sorts à apprendre", icon = "INV_Misc_Book_11", events = { "PLAYER_LEVEL_UP", "SPELLS_CHANGED", "TRAINER_CLOSED" }, page = "trainer",
    text = function()
      local list = ns:TrainerList(0)
      return #list > 0 and #list .. (#list > 1 and " sorts" or " sort") or nil
    end,
    tip = function(tt)
      local list, _, cost = ns:TrainerList(0)
      for i = 1, math.min(10, #list) do
        local name, rank = ns:SpellLabel(list[i].id)
        add(tt, name .. (rank and " (" .. rank .. ")" or ""), { 1, 1, 1 })
      end
      if #list > 10 then add(tt, "… et " .. (#list - 10) .. " autres") end
      add2(tt, "Prix chez ton maître", ns.MoneyText(cost), { 1, 0.82, 0 })
    end },
  { key = "hearth", label = "Pierre de foyer", icon = "INV_Misc_Rune_01", tick = true, events = { "HEARTHSTONE_BOUND", "BAG_UPDATE_COOLDOWN" },
    text = function()
      local left = hearthLeft()
      return left and (left > 0 and minutes(left) or "Prête") or nil
    end,
    tip = function(tt) local home = str(GetBindLocation and GetBindLocation()); if home then add2(tt, "Ton foyer", home, { 1, 1, 1 }) end end,
    secure = { item = "item:" .. HEARTH }, hint = "Clic : utiliser ta pierre de foyer" },
  { key = "guild", label = "Guilde en ligne", icon = "INV_Shirt_GuildTabard_01", events = { "GUILD_ROSTER_UPDATE", "PLAYER_GUILD_UPDATE" }, page = "guild",
    text = function()
      if not (IsInGuild and IsInGuild() and GetNumGuildMembers) then return end
      local _, online = GetNumGuildMembers()
      return num(online) and tostring(online) or nil
    end,
    tip = function(tt)
      local all, online = GetNumGuildMembers()
      add(tt, (num(online) or 0) .. " en ligne sur " .. (num(all) or 0) .. " membres")
      local list = guildOnline(20)
      for _, m in ipairs(list) do
        local c = m.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[m.class]
        tt:AddDoubleLine(m.name .. (m.level and (" (" .. m.level .. ")") or ""), m.zone or "", c and c.r or 1, c and c.g or 1, c and c.b or 1, 0.75, 0.75, 0.75)
      end
      if list.more then add(tt, "… et d'autres") end
    end },
  { key = "friends", label = "Amis en ligne", icon = "Spell_Holy_PrayerOfHealing", events = { "FRIENDLIST_UPDATE", "BN_FRIEND_INFO_CHANGED", "BN_FRIEND_ACCOUNT_ONLINE", "BN_FRIEND_ACCOUNT_OFFLINE" },
    text = function() return tostring(friendsOnline()) end,
    tip = function(tt)
      local L, shown = C_FriendList, 0
      for i = 1, L and L.GetNumFriends and num(L.GetNumFriends()) or 0 do
        local f = L.GetFriendInfoByIndex(i)
        if f and f.connected and str(f.name) and shown < 12 then shown = shown + 1; tt:AddDoubleLine(f.name, str(f.area) or "", 1, 1, 1, 0.75, 0.75, 0.75) end
      end
    end },
  { key = "mail", label = "Courrier", icon = "INV_Letter_15", on = true, events = { "UPDATE_PENDING_MAIL", "MAIL_CLOSED" },
    text = function() return HasNewMail and HasNewMail() and "Courrier" or nil end,
    tip = function(tt)
      local wrote = ns.SalesTip and ns.SalesTip(tt)
      if ns.MailItemsTip then pcall(ns.MailItemsTip, tt, wrote and true or false) end
      add(tt, "Du courrier t'attend à la boîte aux lettres.")
      local ok, a, b, c = pcall(GetLatestThreeSenders or function() end)
      if ok and (str(a) or str(b) or str(c)) then
        add(tt, "Derniers expéditeurs :", { 1, 0.82, 0 })
        for _, who in ipairs({ str(a) or false, str(b) or false, str(c) or false }) do if who then add(tt, who, { 1, 1, 1 }) end end
      end
    end },
  { key = "cooldowns", label = "Recharges de métier", icon = "INV_Misc_Gem_Variety_01", tick = true, page = "profs",
    text = function()
      local ready, soon = 0, nil
      for _, r in ipairs(myCooldowns()) do
        if r.e <= time() then ready = ready + 1 elseif not soon or r.e < soon then soon = r.e end
      end
      if ready > 0 then return "|cff40ff40" .. ready .. (ready > 1 and " prêtes" or " prête") .. "|r" end
      return soon and (ns:CooldownText(soon)) or nil
    end,
    tip = function(tt)
      local list = myCooldowns()
      for i = 1, math.min(12, #list) do local r = list[i]; add2(tt, r.who .. " · " .. r.label, (ns:CooldownText(r.e)), { 1, 1, 1 }) end
    end,
    setup = function() ns:ShowInfoBarCooldowns() end },
  { key = "xph", label = "Expérience par heure", icon = "Spell_Holy_BorrowedTime", tick = true, events = { "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP" },
    text = function()
      local rate = xpRate()
      return rate and ((BreakUpLargeNumbers or tostring)(math.floor(rate + 0.5)) .. " XP/h") or nil
    end,
    tip = function(tt)
      local rate = xpRate()
      local xp, max = num(UnitXP("player")) or 0, num(UnitXPMax("player")) or 0
      add2(tt, "Gagnée depuis ta connexion", (BreakUpLargeNumbers or tostring)(xpGained) .. " points")
      if rate and rate > 0 and max > xp then add2(tt, "Prochain niveau dans", hours((max - xp) / rate * 3600), { 1, 1, 1 }) end
    end,
    hint = "Clic : remettre le compte à zéro", click = function() xpReset() end },
  { key = "reagent", label = "Munitions et composants", icon = "INV_Ammo_Arrow_02", events = { "BAG_UPDATE_DELAYED", "UNIT_INVENTORY_CHANGED" },
    text = function()
      local list = reagents()
      if not list[1] then return end
      local c = list[1].n < (list[1].low or 20) and "|cffff6b61" or ""
      return c .. list[1].n .. (c ~= "" and "|r" or "")
    end,
    tip = function(tt) for _, r in ipairs(reagents()) do add2(tt, r.name, tostring(r.n), { 1, 1, 1 }) end end },
  { key = "books", label = "Livres de la bibliothèque", icon = "INV_Misc_Book_09", events = { "QUEST_TURNED_IN", "BAG_UPDATE_DELAYED" }, page = "books",
    text = function()
      if not ns.LibraryBooks then return end
      local list, n = ns.LibraryBooks()
      return #list > 0 and (n.done .. " / " .. #list) or nil
    end,
    tip = function(tt)
      local _, n = ns.LibraryBooks()
      add2(tt, "Rendus", tostring(n.done)); add2(tt, "Dans tes sacs", tostring(n.bag)); add2(tt, "À la banque", tostring(n.bank)); add2(tt, "Encore à trouver", tostring(n.todo))
    end },
  { key = "reals", label = "Réaux", icon = "INV_Misc_Coin_17", events = { "CURRENCY_DISPLAY_UPDATE" }, page = "reals",
    text = function()
      if not ns.RealCount then return end
      local q, max = ns:RealCount()
      return max and (q .. " / " .. max) or tostring(q)
    end },
  { key = "gearset", label = "Ensemble porté", icon = "INV_Chest_Plate06", events = { "PLAYER_EQUIPMENT_CHANGED" },
    text = function()
      if not ns.GearSets then return end
      for _, x in ipairs(ns:GearSets()) do if x.set and ns:GearSetWorn(x.key) then return x.name end end
      return "Aucun"
    end,
    tip = function(tt) add(tt, "Clic : mettre l'équipement d'une autre spé.") end,
    click = function(i) if ns._GearSetMenu then ns._GearSetMenu(i) end end },
  { key = "spec", label = "Spécialisation", icon = "Spell_Holy_MagicalSentry", events = { "PLAYER_TALENT_UPDATE", "CHARACTER_POINTS_CHANGED", "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_EQUIPMENT_CHANGED" },
    text = function()
      if not ns.SpecState then return end
      local ok, st = pcall(ns.SpecState, ns)
      return ok and type(st) == "table" and str(st.short) or nil
    end,
    tip = function(tt)
      local ok, st = pcall(ns.SpecState, ns)
      if not (ok and type(st) == "table") then return end
      add(tt, st.auto and "Suivie d'après tes talents." or "Choisie à la main.")
      if ns.isStr(st.split) then add2(tt, "Tes points", st.split, { 1, 1, 1 }) end
    end,
    hint = "Clic : choisir ta spécialisation", click = function(i) if ns.OpenSpecMenu then ns:OpenSpecMenu(i) end end },
}
-- Boutons vers les fenêtres du jeu : un clic passe par le bouton du jeu lui-même (bouton sécurisé, comme un clic sur la
-- barre de menus du jeu). Montrés seulement si ce bouton existe dans le jeu.
local function microButton(names)
  for _, n in ipairs(names) do local b = _G[n]; if type(b) == "table" and b.Click then return b end end
end
for _, w in ipairs({
  { "w_char", "Personnage", "Fiche du personnage", "INV_Chest_Cloth_17", { "CharacterMicroButton" } },
  { "w_spells", "Sorts", "Livre des sorts", "INV_Misc_Book_09", { "SpellbookMicroButton", "PlayerSpellsMicroButton" } },
  { "w_talents", "Talents", "Talents", "Ability_Marksmanship", { "TalentMicroButton", "PlayerSpellsMicroButton" } },
  { "w_quests", "Quêtes", "Journal de quêtes", "INV_Misc_Book_08", { "QuestLogMicroButton" } },
  { "w_lfd", "Groupes", "Recherche de groupe", "INV_Misc_Head_Dragon_01", { "LFDMicroButton" } },
  { "w_social", "Guilde", "Guilde et communautés", "INV_Shirt_GuildTabard_01", { "GuildMicroButton" } },
  { "w_calendar", "Calendrier", "Calendrier", "INV_Misc_Note_06", { "GameTimeFrame" } },
  -- (boutons du jeu de Forever : héritage, boutique, hauts faits, collections, métiers, journal d'aventure, menu)
  { "w_legacy", "Héritage", "Héritage", "INV_Misc_Coin_17", { "LegacyMicroButton" } },
  { "w_store", "Boutique", "Boutique du jeu", "INV_Misc_Coin_02", { "StoreMicroButton" } },
  { "w_ach", "Hauts faits", "Hauts faits", "Achievement_General", { "AchievementMicroButton" } },
  { "w_coll", "Collections", "Collections", "INV_Box_PetCarrier_01", { "CollectionsMicroButton" } },
  { "w_prof", "Métiers", "Métiers", "INV_Misc_Note_01", { "ProfessionMicroButton" } },
  { "w_ej", "Journal", "Journal d'aventure", "INV_Misc_Book_17", { "EJMicroButton" } },
  { "w_menu", "Menu", "Menu du jeu", "INV_Misc_Gear_01", { "MainMenuMicroButton" } },
}) do
  local key, short, label, icon, buttons = w[1], w[2], w[3], w[4], w[5]
  ITEMS[#ITEMS + 1] = { key = key, label = label, icon = icon, game = true, secure = buttons, hint = "Clic : ouvrir cette fenêtre du jeu",
    text = function() return microButton(buttons) and short or nil end }
end
ns._InfoBarItems = ITEMS -- (tests)
local function chosen(d)
  local v = store().items[d.key]
  if v == nil then return d.on or false end
  return v
end
-- Ordre des infos : celui que tu as choisi (Maj + glisser une info sur la barre), sinon celui de la liste ; une info
-- ajoutée plus tard prend place après sa voisine de la liste
local orderCache
local function ordered()
  if orderCache then return orderCache end
  local byKey, list, at = {}, {}, {}
  for _, d in ipairs(ITEMS) do byKey[d.key] = d end
  for _, k in ipairs(type(store().order) == "table" and store().order or {}) do
    local d = byKey[k]
    if d and not at[k] then list[#list + 1] = d; at[k] = true end
  end
  for i, d in ipairs(ITEMS) do
    if not at[d.key] then
      local pos = 1
      for j = i - 1, 1, -1 do
        local prev = ITEMS[j].key
        if at[prev] then for n, x in ipairs(list) do if x.key == prev then pos = n + 1 break end end break end
      end
      table.insert(list, pos, d); at[d.key] = true
    end
  end
  orderCache = list
  return list
end
-- Place l'info « key » juste avant « before » (nil : à la fin)
local function moveItem(key, before)
  if key == before then return false end
  local keys = {}
  for _, d in ipairs(ordered()) do if d.key ~= key then keys[#keys + 1] = d.key end end
  local pos = #keys + 1
  for i, k in ipairs(keys) do if k == before then pos = i break end end
  table.insert(keys, pos, key)
  store().order, orderCache = keys, nil
  return true
end
ns._InfoBarOrder = function() local out = {}; for i, d in ipairs(ordered()) do out[i] = d.key end return out end -- (tests)

---------------------------------------------------------------------------
-- La barre
---------------------------------------------------------------------------
local H, GAP = 24, 14
local bar, chooser, drawChooser
local active, folded, over, ticker, pending = false, false, 0, nil, false
local texts, dirty = {}, {}
local ev = CreateFrame("Frame")
local syncSecure

local function layout()
  local x = 10
  for _, d in ipairs(ordered()) do
    local b = bar.btn[d.key]
    local t = not folded and chosen(d) and texts[d.key]
    if t then
      if not b then b = bar:NewItem(d) end
      b.text:SetText(t)
      local w = num(b.text:GetStringWidth())
      w = 14 + 5 + math.ceil(w and w > 0 and w or #t * 6)
      b:SetSize(w, H); b:ClearAllPoints(); b:SetPoint("LEFT", x, 0); b:Show()
      x = x + w + GAP
    elseif b then b:Hide() end
  end
  bar.grip:SetShown(folded or x == 10)
  if folded or x == 10 then bar:SetSize(90, 10) else bar:SetSize(x - GAP + 10, H) end
  syncSecure()
end
local function draw()
  pending = false
  if not active or folded then return end
  local changed = false
  for _, d in ipairs(ITEMS) do
    if chosen(d) and (dirty[d.key] or dirty.all) then
      local ok, t = pcall(d.text)
      t = ok and str(t) or false
      if t ~= texts[d.key] then texts[d.key], changed = t, true end
    end
  end
  if changed or dirty.all then layout() end
  wipe(dirty)
end
local function soon()
  if pending then return end
  pending = true
  C_Timer.After(0.2, draw)
end
ev:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_REGEN_ENABLED" then syncSecure() return end
  for _, d in ipairs(ITEMS) do
    for _, e in ipairs(d.events or {}) do if e == event then dirty[d.key] = true end end
  end
  soon()
end)

---------------------------------------------------------------------------
-- Boutons sécurisés (pierre de foyer, fenêtres du jeu, fiche du personnage) : c'est ton clic qui agit, par les
-- boutons du jeu (SecureActionButtonTemplate). Posés sur l'écran par-dessus leur info, jamais attachés à la barre (elle
-- reste libre de bouger), créés, placés et cachés seulement hors combat ; en combat ils restent où ils sont, et la
-- barre ne se replie pas tant qu'il y en a un.
---------------------------------------------------------------------------
local secure, secureDirty = {}, false
local function secureTarget(d)
  if not d.secure then return nil end
  if d.secure.item then return d.secure end
  local b = microButton(d.secure)
  return b and { click = b } or nil
end
local showTip
local function overlay(d)
  local o = secure[d.key]
  if o then return o end
  o = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate")
  o:SetFrameStrata("LOW"); o:SetFrameLevel((num(bar:GetFrameLevel()) or 1) + 10)
  o:RegisterForClicks("LeftButtonUp", "RightButtonUp"); o:RegisterForDrag("LeftButton")
  o:SetAttribute("useOnKeyDown", false)
  o:SetScript("OnEnter", function(s) showTip(s, d) end)
  o:SetScript("OnLeave", function() GameTooltip:Hide() end)
  o:SetScript("PostClick", function(_, btn) if btn == "RightButton" then ns:ShowInfoBarChoice() end end)
  o:SetScript("OnDragStart", function() local c = bar.btn[d.key]; if c then c:GetScript("OnDragStart")(c) end end)
  o:SetScript("OnDragStop", function() local c = bar.btn[d.key]; if c then c:GetScript("OnDragStop")(c) end end)
  secure[d.key] = o
  return o
end
function syncSecure()
  if inCombat() then secureDirty = true return end
  secureDirty = false
  local uis = num(UIParent:GetEffectiveScale()) or 1
  if uis <= 0 then uis = 1 end
  for _, d in ipairs(ITEMS) do
    if d.secure then
      local cell = bar and bar.btn[d.key]
      local target = active and not folded and chosen(d) and texts[d.key] and cell and cell:IsShown() and secureTarget(d)
      local o = secure[d.key]
      if target then
        o = o or overlay(d)
        -- (un clic gauche : l'objet ou le bouton du jeu ; le clic droit reste celui de la barre)
        if target.item then o:SetAttribute("type1", "item"); o:SetAttribute("item1", target.item); o.wfoAct = target.item
        else o:SetAttribute("type1", "click"); o:SetAttribute("clickbutton1", target.click); o.wfoAct = target.click end
        local s = (num(cell:GetEffectiveScale()) or uis) / uis
        local l, b, w, h = num(cell:GetLeft()), num(cell:GetBottom()), num(cell:GetWidth()), num(cell:GetHeight())
        o:ClearAllPoints()
        if l and b then o:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l * s, b * s) end
        o:SetSize((w or 0) * s, (h or H) * s)
        o:Show()
      elseif o then o:Hide() end
    end
  end
end
local function secureShown()
  for _, o in pairs(secure) do if o:IsShown() then return true end end
  return false
end
ns._InfoBarSecure = function() return secure end -- (tests)

local setFolded
local function tick()
  for _, d in ipairs(ITEMS) do if d.tick then dirty[d.key] = true end end
  draw()
  if ns:Confort("infoBarPinned") then return end
  if bar:IsMouseOver() or (chooser and chooser:IsShown()) or (inCombat() and secureShown()) then over = now()
  elseif now() - over >= (tonumber(ns:Confort("infoBarDelay")) or 3) then setFolded(true) end
end
-- Écoute et minuterie : seulement pour ce qui est montré, rien une fois repliée ou l'option coupée
local function listen()
  if ev.UnregisterAllEvents then ev:UnregisterAllEvents() end
  if ticker then ticker:Cancel(); ticker = nil end
  -- (fin du combat : les boutons sécurisés reprennent leur place, ou partent si la barre a été coupée entre-temps)
  if secureDirty or (active and not folded) then pcall(ev.RegisterEvent, ev, "PLAYER_REGEN_ENABLED") end
  if not active or folded then return end
  local needTick = not ns:Confort("infoBarPinned")
  for _, d in ipairs(ITEMS) do
    if chosen(d) then
      for _, e in ipairs(d.events or {}) do pcall(ev.RegisterEvent, ev, e) end
      needTick = needTick or d.tick
    end
  end
  if needTick then ticker = C_Timer.NewTicker(1, tick) end
end
function setFolded(v)
  if v == folded and not dirty.all then return end
  folded, over = v, now()
  dirty.all = not v or nil
  listen()
  if v then layout() else draw() end
end

-- Place gardée en points de l'écran, par rapport au milieu du bord haut : elle tient quand la taille ou le contenu change
function place()
  if not bar then return end -- (barre jamais montrée : la place oubliée suffit, elle naîtra en haut)
  local s, p = bar:GetScale(), store().pos
  s = num(s) and s > 0 and s or 1
  bar:ClearAllPoints()
  bar:SetPoint("TOP", UIParent, "TOP", (p and p[1] or 0) / s, (p and p[2] or -2) / s)
end
local function savePlace()
  bar:StopMovingOrSizing()
  local s, cx, top = num(bar:GetScale()) or 1, bar:GetCenter(), bar:GetTop()
  local ux, utop = UIParent:GetCenter(), UIParent:GetTop()
  if num(cx) and num(top) and num(ux) and num(utop) then
    store().pos = { math.floor(cx * s - ux + 0.5), math.floor(top * s - utop + 0.5) }
  end
  place()
  syncSecure()
end

-- Maj + glisser une info : elle change de place ; un trait doré montre où elle ira
local dragging
local function cursorX()
  local x = GetCursorPosition()
  local s = num(bar:GetEffectiveScale()) or 1
  return (num(x) or 0) / (s > 0 and s or 1)
end
-- Info devant laquelle le curseur dépose (nil : à la fin), et l'abscisse du trait sur la barre
local function dropTarget()
  local cx, bl = cursorX(), num(bar:GetLeft()) or 0
  local last
  for _, d in ipairs(ordered()) do
    local c = bar.btn[d.key]
    if c and c:IsShown() then
      local l, w = num(c:GetLeft()) or 0, num(c:GetWidth()) or 0
      if cx < l + w / 2 then return d.key, l - bl - GAP / 2 end
      last = l + w - bl + GAP / 2
    end
  end
  return nil, last or 10
end
local function reorderStart(d, cell)
  dragging = d.key
  bar.marker:Show()
  cell:SetScript("OnUpdate", function()
    local _, x = dropTarget()
    bar.marker:ClearAllPoints(); bar.marker:SetPoint("LEFT", bar, "LEFT", x, 0)
  end)
end
local function reorderStop(cell)
  cell:SetScript("OnUpdate", nil)
  bar.marker:Hide()
  local key = dragging
  dragging = nil
  if key and moveItem(key, (dropTarget())) then layout(); if chooser and chooser:IsShown() then drawChooser() end end
end
ns._InfoBarDrop = dropTarget -- (tests)
ns._InfoBarMove = function(key, before) local ok = moveItem(key, before); if ok and bar and active then layout() end return ok end -- (tests)

function showTip(owner, d)
  GameTooltip:SetOwner(owner, "ANCHOR_BOTTOM")
  ns.TrAdd(GameTooltip, d.label, 1, 0.82, 0)
  if d.tip then pcall(d.tip, GameTooltip) end
  local first = d.hint or ((d.page and not d.click) and "Clic : ouvrir la page") or nil
  if first then add(GameTooltip, first, { 0.55, 0.55, 0.55 }) end
  add(GameTooltip, "Clic droit : choisir les infos · Glisser : déplacer · Maj + glisser : changer l'ordre", { 0.55, 0.55, 0.55 })
  GameTooltip:Show()
end

local function create()
  local T = ns.Theme
  local b = CreateFrame("Button", "FORGEVERInfoBar", UIParent)
  b:SetFrameStrata("LOW"); b:SetClampedToScreen(true); b:SetMovable(true); b:SetSize(90, 10)
  b.btn = {}
  b.box = T.box(b, "BACKGROUND", 5)
  b.grip = b:CreateTexture(nil, "ARTWORK"); b.grip:SetTexture(T.WHITE); b.grip:SetSize(40, 2); b.grip:SetPoint("CENTER")
  b.marker = b:CreateTexture(nil, "OVERLAY"); b.marker:SetTexture(T.WHITE); b.marker:SetSize(2, H - 4)
  b.marker:SetVertexColor(1, 0.82, 0, 1); b.marker:Hide()
  local function wire(f, d)
    f:RegisterForClicks("LeftButtonUp", "RightButtonUp"); f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function()
      if d and IsShiftKeyDown and IsShiftKeyDown() then reorderStart(d, f) else b:StartMoving() end
    end)
    f:SetScript("OnDragStop", function() if dragging then reorderStop(f) else savePlace() end end)
  end
  wire(b)
  b:SetScript("OnClick", function(_, btn) if btn == "RightButton" then ns:ShowInfoBarChoice() end end)
  b:SetScript("OnEnter", function() if folded then setFolded(false) end end)
  function b:NewItem(d)
    local i = CreateFrame("Button", nil, self)
    i.icon = i:CreateTexture(nil, "ARTWORK"); i.icon:SetSize(14, 14); i.icon:SetPoint("LEFT")
    i.icon:SetTexture("Interface\\Icons\\" .. d.icon); i.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    i.text = ns.TrFS(i:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")); i.text:SetPoint("LEFT", 19, 0)
    T.font(i.text, "medium", 12); i.text:SetTextColor(0.95, 0.95, 0.95); i.text:SetWordWrap(false)
    wire(i, d)
    i:SetScript("OnClick", function(_, btn)
      if btn == "RightButton" then ns:ShowInfoBarChoice() elseif d.click then d.click(i) elseif d.page then ns:ShowHub(d.page) end
    end)
    i:SetScript("OnEnter", function(s) showTip(s, d) end)
    i:SetScript("OnLeave", function() GameTooltip:Hide() end)
    self.btn[d.key] = i
    return i
  end
  return b
end

-- (en champ de bataille, elle couvrait la ligne du score, 22/12/2026)
local function away()
  if not ns:ConfortOn("infoBarBG") or not IsInInstance then return false end
  local ok, _, kind = pcall(IsInInstance)
  return ok and kind == "pvp"
end
local function apply(on)
  on = on and not away()
  active = on
  if not on then
    listen()
    if bar then bar:Hide(); syncSecure(); listen() end
    if chooser then chooser:Hide() end
    return
  end
  bar = bar or create()
  bar:SetScale((tonumber(ns:Confort("infoBarScale")) or 100) / 100)
  local a = (tonumber(ns:Confort("infoBarAlpha")) or 75) / 100
  local s, c = ns.Theme.skin(), ns.Theme.accent()
  bar.box:SetColors(RGB[ns:Confort("infoBarColor") or ""] or s.bg, a >= 1 and s.border or nil, a); bar.grip:SetVertexColor(c[1], c[2], c[3], 0.9)
  place(); bar:Show()
  dirty.all = true
  setFolded(false) -- toujours dépliée d'abord : le joueur voit ce qu'il vient de régler
end
ns.ConfortWhen({ "infoBar", "infoBarBG", "infoBarPinned", "infoBarDelay", "infoBarScale", "infoBarAlpha", "infoBarColor", "infoBarClock" }, function(on)
  apply(ns:ConfortOn("infoBar"))
end)
ns.ConfortEvent("infoBar", "PLAYER_ENTERING_WORLD", function() if active == away() then apply(true) end end)
ns._InfoBar = function() return bar, folded, texts end -- (tests)
ns._InfoBarTick = tick

-- Choix des infos (clic droit sur la barre, ou bouton de la page Réglages), dans l'ordre de la barre. « Choisir… » : ce
-- qu'une info suit (les recharges de métier)
-- Ordre changé dans la liste (flèches) : la barre suit tout de suite (demandé le 18/12/2026 : « barre personnalisable »)
local function step(key, dir)
  local list = ordered()
  for i, d in ipairs(list) do
    if d.key == key then
      local before = dir < 0 and list[i - 1] and list[i - 1].key or (dir > 0 and list[i + 2] and list[i + 2].key) or nil
      if dir < 0 and i == 1 or dir > 0 and i == #list then return end
      moveItem(key, before)
      if bar and active then layout() end
      drawChooser()
      return
    end
  end
end
ns._InfoBarStep = step -- (tests)
function drawChooser()
  local list = ordered()
  chooser:List(list, function(r, d)
    local isOn = chosen(d)
    local first, last = list[1] == d, list[#list] == d
    r:Fill(d, { check = isOn, icon = "Interface\\Icons\\" .. d.icon, name = d.label, info = d.game and "fenêtre du jeu" or nil,
      up = not first and function() step(d.key, -1) end or false, down = not last and function() step(d.key, 1) end or false,
      button = d.setup and "Choisir…" or nil, act = d.setup and function() d.setup() end or nil,
      click = function()
        store().items[d.key] = not isOn
        texts[d.key] = false; dirty.all = true
        listen(); draw(); drawChooser()
      end })
  end)
end
function ns:ShowInfoBarChoice()
  if chooser and chooser:IsShown() then chooser:Hide() return end
  if not chooser then
    chooser = ns.ToolWindow("FORGEVERInfoBarChoice", "Infos de la barre", 340, 60, math.min(14, #ITEMS), function() drawChooser() end)
    chooser.hint:SetText("Coche ce que tu veux voir, les flèches changent l'ordre. Sur la barre, Maj + glisser aussi.")
  end
  chooser:Show(); drawChooser()
end

-- Recharges suivies : celles de tes personnages, chacune se coche ou se décoche
local cdWin
local function drawCooldowns()
  local kinds, seen = {}, {}
  for _, r in ipairs(myCooldowns(true)) do
    if not seen[r.key] then seen[r.key] = true; kinds[#kinds + 1] = { key = r.key, label = r.label } end
  end
  table.sort(kinds, function(a, b) return tostring(a.label) < tostring(b.label) end)
  -- (la même liste que Réglages › Alertes › « Choisir… » : ce que tu ne suis pas n'est ni compté ni annoncé)
  cdWin:List(kinds, function(r, k)
    r:Fill(k, { check = ns.CooldownAnnounced(k.key), icon = "Interface\\Icons\\INV_Misc_Gem_Variety_01", name = k.label, click = function()
      ns.db.cdOff = type(ns.db.cdOff) == "table" and ns.db.cdOff or {}
      ns.db.cdOff[k.key] = not ns.db.cdOff[k.key] or nil
      if not next(ns.db.cdOff) then ns.db.cdOff = nil end
      dirty.cooldowns = true; draw(); drawCooldowns()
    end })
  end, "Aucune recharge de métier connue pour tes personnages.")
end
function ns:ShowInfoBarCooldowns()
  if not cdWin then
    cdWin = ns.ToolWindow("FORGEVERInfoBarCooldowns", "Recharges suivies", 320, 60, 10, function() drawCooldowns() end)
    cdWin.hint:SetText("Décoche celles que tu ne suis pas : ni comptées sur la barre, ni annoncées.")
  end
  cdWin:Show(); drawCooldowns()
end

-- Or de tes personnages (clic sur l'or) : décocher un personnage le retire du total
local goldWin
local function drawGold()
  local list = goldChars()
  goldWin.hint:SetText(string.format(ns.FrEn("Total : %s · décoche un personnage pour le retirer du total.", "Total: %s · untick a character to leave them out of the total."), ns.MoneyText(goldTotal())))
  goldWin:List(list, function(r, c)
    local col = c.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[c.class]
    r:Fill(c, { check = not c.skip, icon = "Interface\\Icons\\INV_Misc_Coin_01", name = c.name .. (c.key == ns.charKey and ns.FrEn(" (toi)", " (you)") or ""),
      color = col and { col.r, col.g, col.b } or nil, info = ns.MoneyText(c.money), click = function()
        goldSkip()[c.key] = not c.skip or nil
        dirty.gold = true; draw(); drawGold()
      end })
  end, "Aucun personnage connu.")
end
function ns:ShowGoldDetail()
  if goldWin and goldWin:IsShown() then goldWin:Hide() return end
  if not goldWin then goldWin = ns.ToolWindow("FORGEVERGoldDetail", "Or de tes personnages", 360, 60, 12, function() drawGold() end) end
  goldWin:Show(); drawGold()
end
