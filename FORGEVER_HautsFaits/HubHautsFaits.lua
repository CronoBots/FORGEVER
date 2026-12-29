-- FORGEVER — Hauts faits : la page de la guilde (Classements › Hauts faits) ; données : HautsFaits.lua, même module.
-- Sans le module Guilde, pas de page (le message s'affiche quand même).
local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Hauts faits : la table partagée de FORGEVER, Data.lua)
if ns.AddGuildView then ns.AddGuildView("g:speed", { "g:ach", "Hauts faits", "Interface\\Icons\\Achievement_Level_60", desc = "Tes hauts faits, la guilde et les joueurs de l'addon croisés" }) end
ns.DeferModule("guild", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end
local GUILD_TABS = ns._GuildTabs
if not GUILD_TABS then return end
local FrEn = ns.FrEn
local GOLD, GREEN = { 1, 0.82, 0.3 }, { 0.35, 1, 0.45 }
local int, ordinal, colored = ns.NumOrDash, ns.Ordinal, ns.ClassColoredName -- (Commun.lua)
-- Hauts faits (HautsFaits.lua) : tes points, ceux de la guilde, puis tous les joueurs de l'addon croisés ; ensuite
-- chaque haut fait, obtenus d'abord, avec l'avancement de ceux qui se comptent
local function rankRows(list, rows)
  local myPlace
  for i, x in ipairs(rows) do if x.me and not myPlace then myPlace = i end end
  for i, x in ipairs(rows) do
    if i <= 10 or x.me then
      list[#list + 1] = { title = i .. ". " .. colored(x), quality = 1, noWish = true, icon = "Interface\\Icons\\Achievement_Level_60",
        sub = string.format(FrEn("%d hauts faits", "%d achievements"), x.n or 0), right = int(x.p) .. " pts",
        rightColor = i == 1 and GOLD or (x.me and GREEN or nil) }
    end
  end
  return myPlace
end
GUILD_TABS.ach = function()
  local list = {}
  if not (ns.ConfortOn and ns:ConfortOn("achievements")) then
    return {}, FrEn("Les hauts faits sont coupés. Allume-les dans Réglages › Hauts faits : ceux déjà faits sont notés tout de suite, les suivants s'annoncent comme dans le jeu.",
      "Achievements are off. Turn them on in Settings › Achievements: what you already did is noted at once, the next ones pop up like in the game.")
  end
  local p, n, total = ns.AchievementTotals()
  local guild = ns:AchievementRanking(true)
  local all = ns:AchievementRanking(false)
  list[#list + 1] = { header = FrEn("Classement de la guilde", "Guild ranking") }
  local gp = rankRows(list, guild)
  -- (rien que ta guilde : la même liste deux fois n'apprend rien)
  local others = false
  for _, x in ipairs(all) do if not x.guild and not x.me then others = true; break end end
  local rest = others and list or {}
  rest[#rest + 1] = { header = FrEn("Joueurs de l'addon croisés", "Addon players you met") }
  local ap = rankRows(rest, all)
  list[#list + 1] = { header = string.format(FrEn("Tes hauts faits : %d / %d · %d points", "Your achievements: %d / %d · %d points"), n, total, p) }
  local c = ns.ConfortChar() or {}
  local got = type(c.ach) == "table" and c.ach or {}
  local order = {}
  local at = {}
  for i, a in ipairs(ns.ACHIEVEMENTS or {}) do if not ns.AchForMe or ns.AchForMe(a) then order[#order + 1] = a; at[a] = i end end
  -- (obtenus d'abord, puis l'ordre de la liste)
  table.sort(order, function(a, b)
    local x, y = got[a.id] and 1 or 0, got[b.id] and 1 or 0
    if x ~= y then return x > y end
    return at[a] < at[b]
  end)
  local near = {}
  for _, a in ipairs(order) do
    local when = got[a.id]
    local sub = a.desc
    if not when and a.prog then
      local ok, v, goal = pcall(a.prog)
      if ok and ns.isNum(v) and ns.isNum(goal) then sub = sub .. "  ·  " .. int(math.min(v, goal)) .. " / " .. int(goal) end
      if ok and ns.isNum(v) and ns.isNum(goal) and goal > 1 and v > 0 and v < goal then near[#near + 1] = { _p = v / goal, icon = a.icon, title = a.name, sub = a.desc, right = int(v) .. " / " .. int(goal), color = GOLD } end
    end
    list[#list + 1] = { title = a.name, quality = when and 1 or 0, noWish = true, icon = a.icon, sub = sub, right = a.points .. " pts",
      right2 = when and date(FrEn("obtenu le %d/%m/%Y", "earned %m/%d/%Y"), when) or nil, rightColor = when and GOLD or { 0.5, 0.5, 0.5 }, dim = not when or nil }
  end
  if hub.page == "guild" and ns._GuildPageKey() == "g:ach" then
    table.sort(near, function(x, y) if x._p ~= y._p then return x._p > y._p end return x.title < y.title end)
    ns._Hero({ icon = "Interface\\Icons\\INV_Misc_Note_01", over = FrEn("Tes hauts faits", "Your achievements"), title = n .. " / " .. total, pct = total > 0 and n / total * 100 or nil, line = ns.N(p, FrEn("point", "point"), FrEn("points", "points")),
      stats = { { gp and ordinal(gp) or "—", FrEn("dans ta guilde", "in your guild") }, { ap and ordinal(ap) or "—", FrEn("parmi les joueurs croisés", "among players you met") }, { #all, FrEn("joueurs connus", "known players"), nil, ns.FrEn("joueur connu", "known player") } },
      head = FrEn("Les plus proches de la fin", "Closest to done"), rows = near, none = FrEn("Rien de commencé pour l'instant.", "Nothing started yet.") })
    hub.pageSub:SetText(FrEn("Le classement de ta guilde, puis celui des joueurs de l'addon que tu as croisés.", "Your guild's ranking, then the addon players you met."))
    return list
  end
  hub.pageSub:SetText(string.format(FrEn("Tu es %s dans ta guilde et %s parmi les %d joueurs de l'addon que tu connais.", "You are %s in your guild and %s among the %d addon players you know."),
    gp and ordinal(gp) or "-", ap and ordinal(ap) or "-", #all))
  return list
end
end)

---------------------------------------------------------------------------
-- Section « Hauts faits » de la fenêtre, dans le menu du personnage : la collection d'origine de WoW recréée par
-- FORGEVER (HautsFaitsData.lua, demandée le 19/12/2026 : « l'ancien système de haut fait que les joueurs adoraient
-- collectionner »), rangée comme la fenêtre d'origine : résumé, une entrée par catégorie, étapes FORGEVER, classements.
-- Les défis du jeu (Héritage) sont dans leur module, FORGEVER_Heritage.
---------------------------------------------------------------------------
local I = "Interface\\Icons\\"
local CAT_ICON = { general = "Achievement_Level_60", quetes = "Achievement_Quests_Completed_08", exploration = "Achievement_Zone_EasternKingdoms_01",
  jcj = "Achievement_BG_winWSG", donjons = "Achievement_Boss_Onyxia", metiers = "INV_Misc_Note_01", reputation = "Achievement_Reputation_01",
  exploits = "Achievement_PVP_A_14" }
local NAV = {
  { "ach:summary", "Hauts faits", I .. "Achievement_Level_60" },
}
for _, c in ipairs(ns.ACH_CATS or {}) do
  NAV[#NAV + 1] = { "ach:cat:" .. c.key, ns.FrEn(c.n[1], c.n[2]), I .. (CAT_ICON[c.key] or "Achievement_Level_60") }
end
NAV[#NAV + 1] = { "ach:forgever", "Étapes FORGEVER", I .. "INV_Misc_PocketWatch_01" }
NAV[#NAV + 1] = { "ach:stats", "Statistiques", I .. "INV_Misc_Book_09" }
NAV[#NAV + 1] = { "ach:rank", "Classements", I .. "INV_BannerPVP_01" }
ns.ACH_NAV = NAV
if ns.AddHubSection then
  ns.AddHubSection({ key = "ach", label = "Hauts faits", icon = I .. "Achievement_Level_60", page = "achievements", prefix = "ach:", nav = NAV,
    inPerso = true, column = true, --[[ ses catégories sont dans la page ]] first = "ach:summary", desc = "La collection d'origine, faits et à faire" })
end

ns.DeferModule("any", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end
local FrEn = ns.FrEn
local int = ns.NumOrDash
local filter = "all" -- tous · obtenus · à faire
-- Sous-parties d'une catégorie, dans l'ordre de la fenêtre d'origine (nil : les hauts faits de la catégorie elle-même)
local SUBS = {
  jcj = { { "av", { "Vallée d'Alterac", "Alterac Valley" } }, { "ab", { "Bassin Arathi", "Arathi Basin" } },
    { "wsg", { "Goulet des Chanteguerres", "Warsong Gulch" } }, { "ds", { "Îles des Sombrelances", "Darkspear Islands" } } },
  exploration = { { "ek", { "Royaumes de l'Est", "Eastern Kingdoms" } }, { "kal", { "Kalimdor", "Kalimdor" } } },
  donjons = { { "donjon", { "Donjons", "Dungeons" } }, { "raid", { "Raids", "Raids" } } },
  metiers = { { "cuisine", { "Cuisine", "Cooking" } }, { "peche", { "Pêche", "Fishing" } }, { "secourisme", { "Secourisme", "First Aid" } } },
  exploits = { { "rang", { "Titres JcJ", "PvP titles" } } },
}
local function got() local c = ns.ConfortChar() or {}; return type(c.ach) == "table" and c.ach or {} end
local function prog(a)
  if not a.prog then return nil end
  local ok, v, goal = pcall(a.prog)
  if ok and ns.isNum(v) and ns.isNum(goal) and goal > 0 then return math.min(v, goal), goal end
end
local function soon(a) return ns.AchSoon and ns.AchSoon(a) or false end
local function inCat(key, sub)
  local out = {}
  for _, a in ipairs(ns.ACHIEVEMENTS or {}) do
    if a.cat == key and ns.AchForMe(a) and (sub == false or a.sub == sub) then out[#out + 1] = a end
  end
  return out
end
-- Comptés : sans ceux qui ne sont pas encore sur Forever (sauf déjà obtenus)
local function counted(items, g)
  local d, all = 0, 0
  for _, a in ipairs(items) do
    if g[a.id] then d, all = d + 1, all + 1 elseif not soon(a) then all = all + 1 end
  end
  return d, all
end
local function matches(a, q) return q == "" or ns.Fold(a.name):find(q, 1, true) or ns.Fold(a.desc or ""):find(q, 1, true) end
local function catName(key)
  if key == "forgever" then return FrEn("Étapes FORGEVER", "FORGEVER milestones") end
  for _, c in ipairs(ns.ACH_CATS or {}) do if c.key == key then return FrEn(c.n[1], c.n[2]) end end
  return key
end
local function subName(key, sub)
  for _, s in ipairs(SUBS[key] or {}) do if s[1] == sub then return FrEn(s[2][1], s[2][2]) end end
end
local function off()
  hub.pageSub:SetText(FrEn("La collection d'origine de WoW, suivie par FORGEVER : ce que tu as déjà fait compte tout de suite.", "WoW's original collection, tracked by FORGEVER: what you already did counts at once."))
  toolButton(1, "Allumer les hauts faits", 180, function() ns:SetConfort("achievements", true); pcall(ns.AchievementCheck, true); ns:ShowHub(hub.secView or "ach:summary") end, nil, "primary")
  showRows({}, FrEn("Les hauts faits sont coupés. Allume-les : ce que tu as déjà fait est noté tout de suite, les suivants s'annoncent comme dans le jeu.",
    "Achievements are off. Turn them on: what you already did is noted at once, the next ones pop up like in the game."))
end

---------------------------------------------------------------------------
-- La fenêtre d'origine (demandée le 19/12/2026 : « c'était comme ceci dans le temps ») : catégories à gauche sur le
-- parchemin, résumé (derniers obtenus, aperçu de la progression), puis chaque haut fait sur son parchemin, avec son
-- bouclier de points et sa date. Dessins du jeu (Interface\AchievementFrame, Blizzard_AchievementUI) et leurs
-- positions d'origine ; un clic sur un haut fait déplie ce qu'il demande, coché quand c'est fait.
---------------------------------------------------------------------------
local A = "Interface\\AchievementFrame\\"
local GOLD_BORDER = { 1, 0.675, 0.125 }
local RED_BORDER = { 0.7, 0.15, 0.05 }
local CW = 206 -- largeur des catégories
local P -- le cadre en train d'être dessiné : celui de FORGEVER ou celui de la fenêtre du personnage
local panels = { hub = false, char = false }
local charOpen -- (plus bas)
-- Un clic reste dans la fenêtre où il est fait
local function go(view, own) if own and own.char then charOpen(view) else ns:ShowHub(view) end end
local selected = false -- haut fait déplié (un seul, comme dans le jeu)
local wantSel = false -- le mettre en vue au prochain dessin
local function tex(parent, layer, file, l, r, t, b, sub)
  local x = parent:CreateTexture(nil, layer, nil, sub)
  if file then x:SetTexture(A .. file) end
  if l then x:SetTexCoord(l, r, t, b) end
  return x
end
-- Plus clair que la fenêtre d'origine (19/12/2026 : « elle me semble fort foncée ») : le même dessin par-dessus, en
-- lumière ajoutée, éclaircit sans changer le style
local function lift(base, parent, file, l, r, t, b, alpha)
  local x = tex(parent, "BACKGROUND", file, l, r, t, b, 1)
  x:SetAllPoints(base); x:SetBlendMode("ADD"); x:SetAlpha(alpha)
  return x
end
local function fs(parent, font, layer)
  local f = parent:CreateFontString(nil, layer or "OVERLAY", font)
  return f
end
-- Fond « grimoire » (27/12/2026, « background haut fait avec ce thème ») : la page de parchemin du grimoire du jeu
-- (spellbook-Page-…-C60, les dessins que l'interface de Forever pose derrière ses sorts) remplace le parchemin doré.
-- Si le client ne connaît pas le dessin, l'ancien fond reste. Sur ce papier clair, les textes posés à même le fond
-- s'écrivent à l'encre brune, sans ombre, comme dans le grimoire.
local INK = { 0.22, 0.11, 0.04 }
local function paper(box, name, old)
  local t = box:CreateTexture(nil, "BACKGROUND", nil, 2)
  t:SetPoint("TOPLEFT", 3, -3); t:SetPoint("BOTTOMRIGHT", -3, 3)
  local ok = ns.GameArt and ns.GameArt(t, name) or false
  if not ok then t:Hide() end
  for _, x in ipairs(old) do x:SetShown(not ok) end
  box.paper = t
  return ok
end
local function ink(f, r, g, b)
  if P and P.paper then f:SetTextColor(INK[1], INK[2], INK[3]); f:SetShadowOffset(0, 0)
  elseif r then f:SetTextColor(r, g, b); f:SetShadowOffset(1, -1) end
end
-- Bord des cadres : celui des bulles d'aide du jeu, doré (catégories, contenu) ou de la couleur d'un haut fait
local function border(f, color, level)
  local b = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
  b:SetAllPoints()
  if b.SetBackdrop then
    b:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 } })
    b:SetBackdropBorderColor(color[1], color[2], color[3], 1)
  end
  b:SetFrameLevel(f:GetFrameLevel() + (level or 2))
  if b.EnableMouse then b:EnableMouse(false) end
  return b
end
-- Bandeau doré d'une barre (UI-Achievement-Header : gauche, milieu, droite)
local function headerArt(bar)
  local l = tex(bar, "OVERLAY", "UI-Achievement-Header", 0.423828125, 0.486, 0.56640625, 0.75); l:SetSize(32, 48); l:SetPoint("TOPLEFT", -15, 16)
  local r = tex(bar, "OVERLAY", "UI-Achievement-Header", 0.486, 0.423828125, 0.56640625, 0.75); r:SetSize(32, 48); r:SetPoint("TOPRIGHT", 15, 16)
  local m = tex(bar, "OVERLAY", "UI-Achievement-Header", 0.889224609375, 0.486, 0.56640625, 0.75)
  m:SetPoint("TOPLEFT", l, "TOPRIGHT"); m:SetPoint("BOTTOMRIGHT", r, "BOTTOMLEFT")
end
-- Barre d'avancement de l'aperçu (titre à gauche, compte à droite)
local function newBar(parent)
  local b = CreateFrame("StatusBar", nil, parent)
  b:SetHeight(21)
  b:SetStatusBarTexture("Interface\\PaperDollInfoFrame\\UI-Character-Skills-Bar")
  b:SetStatusBarColor(0, 0.6, 0, 1)
  b:SetMinMaxValues(0, 1)
  local bg = b:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(0, 0, 0, 0.5)
  headerArt(b)
  b.Label = fs(b, "GameFontNormal"); b.Label:SetPoint("LEFT", 6, 1)
  b.Text = fs(b, "GameFontHighlight"); b.Text:SetPoint("RIGHT", -5, 1)
  b:EnableMouse(true)
  b:SetScript("OnMouseUp", function(self) if self.go then self.go() end end)
  return b
end
-- Petite barre d'un haut fait déplié (AchievementProgressBarTemplate)
local function newProgress(parent)
  local b = CreateFrame("StatusBar", nil, parent)
  b:SetSize(212, 14)
  b:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
  b:SetStatusBarColor(0, 0.6, 0, 1)
  b:SetMinMaxValues(0, 1)
  local bg = b:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(0, 0, 0, 0.4)
  local l = tex(b, "ARTWORK", "UI-Achievement-ProgressBar-Border", 0, 0.0625, 0, 0.75); l:SetWidth(16); l:SetPoint("TOPLEFT", -6, 5); l:SetPoint("BOTTOMLEFT", -6, -5)
  local r = tex(b, "ARTWORK", "UI-Achievement-ProgressBar-Border", 0.812, 0.8745, 0, 0.75); r:SetWidth(16); r:SetPoint("TOPRIGHT", 6, 5); r:SetPoint("BOTTOMRIGHT", 6, -5)
  local m = tex(b, "ARTWORK", "UI-Achievement-ProgressBar-Border", 0.0625, 0.812, 0, 0.75); m:SetPoint("TOPLEFT", l, "TOPRIGHT"); m:SetPoint("BOTTOMRIGHT", r, "BOTTOMLEFT")
  b.Text = fs(b, "GameFontHighlightSmall"); b.Text:SetPoint("CENTER")
  return b
end
-- Contour lumineux au survol (UI-Character-ReputationBar-Highlight, comme les hauts faits du jeu)
local function newHighlight(f)
  local h = CreateFrame("Frame", nil, f)
  h:SetAllPoints(); h:Hide()
  local F = "Interface\\PaperDollInfoFrame\\UI-Character-ReputationBar-Highlight"
  local function t(l, r, tp, b) local x = h:CreateTexture(nil, "OVERLAY"); x:SetTexture(F); x:SetBlendMode("ADD"); x:SetTexCoord(l, r, tp, b); return x end
  local tl = t(0.06640625, 0, 0.4375, 0.65625); tl:SetSize(16, 16); tl:SetPoint("TOPLEFT", -1, 2)
  local bl = t(0.06640625, 0, 0.65625, 0.4375); bl:SetSize(16, 16); bl:SetPoint("BOTTOMLEFT", -1, -2)
  local tr = t(0, 0.06640625, 0.4375, 0.65625); tr:SetSize(16, 16); tr:SetPoint("TOPRIGHT", 1, 2)
  local br = t(0, 0.06640625, 0.65625, 0.4375); br:SetSize(16, 16); br:SetPoint("BOTTOMRIGHT", 1, -2)
  local top = t(0, 0.015, 0.4375, 0.65625); top:SetPoint("TOPLEFT", tl, "TOPRIGHT"); top:SetPoint("BOTTOMRIGHT", tr, "BOTTOMLEFT")
  local bot = t(0, 0.015, 0.65625, 0.4375); bot:SetPoint("TOPLEFT", bl, "TOPRIGHT"); bot:SetPoint("BOTTOMRIGHT", br, "BOTTOMLEFT")
  local lf = t(0.06640625, 0, 0.65625, 0.6); lf:SetPoint("TOPLEFT", tl, "BOTTOMLEFT"); lf:SetPoint("BOTTOMRIGHT", bl, "TOPRIGHT")
  local rt = t(0, 0.06640625, 0.65625, 0.6); rt:SetPoint("TOPLEFT", tr, "BOTTOMLEFT"); rt:SetPoint("BOTTOMRIGHT", br, "TOPRIGHT")
  return h
end
-- Icône dans son cadre doré (AchievementIconFrameTemplate)
local function newIcon(parent, size, inner, frame)
  local i = CreateFrame("Frame", nil, parent)
  i:SetSize(size, size)
  i.texture = i:CreateTexture(nil, "ARTWORK"); i.texture:SetSize(inner, inner); i.texture:SetPoint("CENTER", 0, 3)
  i.frame = tex(i, "OVERLAY", "UI-Achievement-IconFrame", 0, 0.5625, 0, 0.5625); i.frame:SetSize(frame, frame); i.frame:SetPoint("CENTER", -1, 2)
  return i
end
local function setIcon(t, icon)
  if type(icon) == "number" or (type(icon) == "string" and icon:find("\\")) then t:SetTexture(icon) else t:SetTexture("Interface\\Icons\\" .. tostring(icon or "INV_Misc_QuestionMark")) end
end
local function shieldCoords(t, done, points)
  t:SetTexture(A .. ((points or 0) > 0 and "UI-Achievement-Shields" or "UI-Achievement-Shields-NoPoints"))
  if done then t:SetTexCoord(0, 0.5, 0, 0.5) else t:SetTexCoord(0.5, 1, 0, 0.5) end
end
local function dateText(when) return date(FrEn("%d/%m/%y", "%m/%d/%y"), when) end

-- host : la fenêtre du personnage (cadre posé dessus, voir charOpen) ; sinon la page de FORGEVER
local function build(host)
  local p = CreateFrame("Frame", nil, host or hub.body)
  p.char, p.redraw, p.lastView, p.W = host ~= nil, false, false, false
  if host then p:SetFrameStrata("HIGH"); p:SetFrameLevel(700) end -- (avant ses enfants, posés à partir de ce niveau)
  local CW, foot = host and 170 or CW, host and 2 or 38 -- (38 : les onglets du bas ne touchent plus le bord, capture du 29/12/2026)
  p.CW = CW
  if not host then
    p:SetPoint("TOPLEFT", hub.body, "TOPLEFT", 0, LIST_TOP)
    p:SetPoint("BOTTOMRIGHT", hub.body, "BOTTOMRIGHT", 0, 0)
    ns._EXTRA_VIEWS = ns._EXTRA_VIEWS or {}
    ns._EXTRA_VIEWS.achievements = p
  end
  p:Hide()
  p.rock = p:CreateTexture(nil, "BACKGROUND", nil, -2)
  p.rock:SetAllPoints()
  if not (ns.GameArt and ns.GameArt(p.rock, "UI-Background-Rock-Brown")) then p.rock:Show(); p.rock:SetColorTexture(0.12, 0.08, 0.05, 1) end
  -- Points de hauts faits, dans le cadre du haut de la fenêtre d'origine
  p.points = CreateFrame("Frame", nil, p)
  -- (capture du 29/12/2026 : posé à cheval sur le trait du titre et sur le sous-titre ; dans la page : à droite, sur
  -- la ligne du titre, son libellé à sa gauche)
  p.points:SetSize(133, 39)
  if host then p.points:SetPoint("BOTTOM", p, "TOP", CW / 2, 0) else p.points:SetPoint("BOTTOMRIGHT", p, "TOPRIGHT", -6, 24) end
  p.points.bg = tex(p.points, "ARTWORK", "UI-Achievement-Header", 0.419921875, 0.6796875, 0.4140625, 0.56640625); p.points.bg:SetAllPoints()
  p.points.title = fs(p.points, "GameFontNormalSmall")
  if host then p.points.title:SetPoint("BOTTOM", p.points, "TOP", 0, -2) else p.points.title:SetPoint("RIGHT", p.points, "LEFT", -4, 1) end
  p.points.title:SetText(FrEn("Points de hauts faits", "Achievement Points"))
  p.points.value = fs(p.points, "GameFontHighlight"); p.points.value:SetPoint("CENTER", -8, 1)
  p.points.shield = tex(p.points, "OVERLAY", "UI-Achievement-TinyShield", 0, 0.625, 0, 0.625); p.points.shield:SetSize(20, 20)
  p.points.shield:SetPoint("LEFT", p.points.value, "RIGHT", 3, -1)

  -- Catégories : parchemin, filigrane et bord doré
  local c = CreateFrame("Frame", nil, p)
  c:SetPoint("TOPLEFT", 2, -2); c:SetPoint("BOTTOMLEFT", 2, foot); c:SetWidth(CW)
  c.bg = tex(c, "BACKGROUND", "UI-Achievement-Parchment", 0, 0.5, 0, 1); c.bg:SetPoint("TOPLEFT", 3, -3); c.bg:SetPoint("BOTTOMRIGHT", -3, 3)
  local cLift = lift(c.bg, c, "UI-Achievement-Parchment", 0, 0.5, 0, 1, 0.18)
  c.wm = tex(c, "BORDER", "UI-Achievement-AchievementWatermark"); c.wm:SetSize(CW - 6, CW - 6); c.wm:SetPoint("BOTTOMLEFT", 3, 3)
  local paperLeft = paper(c, "spellbook-Page-Left-C60", { c.bg, cLift })
  border(c, GOLD_BORDER)
  c.buttons = {}
  p.cats = c
  -- Contenu : fond des hauts faits et bord doré ; défile à la molette
  local r = CreateFrame("Frame", nil, p)
  r:SetPoint("TOPLEFT", c, "TOPRIGHT", 6, 0); r:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -2, foot)
  r.bg = tex(r, "BACKGROUND", "UI-Achievement-AchievementBackground", 0, 1, 0, 0.5); r.bg:SetPoint("TOPLEFT", 3, -3); r.bg:SetPoint("BOTTOMRIGHT", -3, 3)
  p.lift = lift(r.bg, r, "UI-Achievement-AchievementBackground", 0, 1, 0, 0.5, 0.4)
  -- (les deux pages ou aucune : un seul papier dans la fenêtre)
  local paperRight = paper(r, "spellbook-Page-Right-C60", { r.bg, p.lift })
  p.paper = paperLeft and paperRight
  if not p.paper then
    c.paper:Hide(); r.paper:Hide()
    c.bg:Show(); cLift:Show(); r.bg:Show(); p.lift:Show()
  end
  border(r, GOLD_BORDER, 6)
  local sf = CreateFrame("ScrollFrame", nil, r)
  sf:SetPoint("TOPLEFT", 8, -8); sf:SetPoint("BOTTOMRIGHT", -18, 8)
  local child = CreateFrame("Frame", nil, sf)
  child:SetSize(10, 10)
  sf:SetScrollChild(child)
  sf:EnableMouseWheel(true)
  local thumb = r:CreateTexture(nil, "OVERLAY")
  thumb:SetColorTexture(1, 0.82, 0.3, 0.55); thumb:SetWidth(5); thumb:Hide()
  local function place()
    local h, ch = sf:GetHeight() or 0, child:GetHeight() or 0
    local maxOff = math.max(0, ch - h)
    sf.maxOff = maxOff
    if maxOff <= 0 or h <= 0 then thumb:Hide() return end
    local off = sf:GetVerticalScroll() or 0
    local th = math.max(24, h * h / ch)
    thumb:SetHeight(th); thumb:ClearAllPoints()
    thumb:SetPoint("TOPRIGHT", r, "TOPRIGHT", -8, -8 - (h - th) * (off / maxOff)); thumb:Show()
  end
  sf:SetScript("OnMouseWheel", function(self, delta)
    local off = math.max(0, math.min(self.maxOff or 0, (self:GetVerticalScroll() or 0) - delta * 48))
    self:SetVerticalScroll(off); place()
  end)
  p.place, p.sf, p.child, p.content = place, sf, child, r
  -- Onglets du bas, comme la fenêtre d'origine : Hauts faits, Statistiques (UI-Achievement-Header)
  -- (dans la fenêtre du personnage : pas d'onglets, « Statistiques » est déjà un onglet du jeu, juste au-dessus)
  p.tabs = {}
  for i, t in ipairs(host and {} or { { "ach:summary", FrEn("Hauts faits", "Achievements") }, { "ach:stats", FrEn("Statistiques", "Statistics") } }) do
    local b = CreateFrame("Button", nil, p)
    b:SetSize(115, 32); b:SetPoint("TOPLEFT", c, "BOTTOMLEFT", 12 + (i - 1) * 118, 3)
    local H = "UI-Achievement-Header"
    b.l = tex(b, "BACKGROUND", H, 0.47265625, 0.513671875, 0.76953125, 0.89453125); b.l:SetSize(21, 32); b.l:SetPoint("TOPLEFT", -4, 0)
    b.r = tex(b, "BACKGROUND", H, 0.685546875, 0.720703125, 0.76953125, 0.89453125); b.r:SetSize(18, 32); b.r:SetPoint("TOPRIGHT", 4, 0)
    b.m = tex(b, "BACKGROUND", H, 0.513671875, 0.685546875, 0.76953125, 0.89453125); b.m:SetPoint("TOPLEFT", b.l, "TOPRIGHT"); b.m:SetPoint("BOTTOMRIGHT", b.r, "BOTTOMLEFT")
    b.hl = tex(b, "HIGHLIGHT", H, 0.783203125, 0.923828125, 0.76953125, 0.89453125); b.hl:SetBlendMode("ADD"); b.hl:SetPoint("TOPLEFT", 4, 0); b.hl:SetPoint("BOTTOMRIGHT", -4, 0)
    b.text = fs(b, "GameFontNormalSmall"); b.text:SetPoint("CENTER", 0, -3); b.text:SetText(t[2])
    b.view = t[1]
    b:SetScript("OnClick", function(self) selected = false; ns:ShowHub(self.view) end)
    p.tabs[i] = b
  end
  p.stats = {}
  p.pool = {} -- hauts faits
  p.rows = {} -- résumé, aperçu, classements
  p.bars = {}
  p.heads = {}
  p.sums, p.empty, p.redraw, p.selY = {}, false, false, false
  sf.maxOff = 0
  return p
end

-- Bouton de catégorie (AchievementCategoryTemplate) ; enfant : plus étroit, plus clair, écrit en blanc
local function catButton(i)
  local c = P.cats
  local b = c.buttons[i]
  if not b then
    b = CreateFrame("Button", nil, c)
    b:SetHeight(24)
    b.bg = tex(b, "BACKGROUND", "UI-Achievement-Category-Background", 0, 0.6640625, 0, 1)
    b.bg:SetPoint("TOPLEFT"); b.bg:SetPoint("TOPRIGHT"); b.bg:SetHeight(32)
    b.hl = tex(b, "HIGHLIGHT", "UI-Achievement-Category-Highlight", 0, 0.6640625, 0, 1)
    b.hl:SetBlendMode("ADD"); b.hl:SetPoint("TOPLEFT", 0, 0); b.hl:SetPoint("BOTTOMRIGHT", -1, -7)
    b.sel = tex(b, "ARTWORK", "UI-Achievement-Category-Highlight", 0, 0.6640625, 0, 1)
    b.sel:SetBlendMode("ADD"); b.sel:SetPoint("TOPLEFT", 0, 0); b.sel:SetPoint("BOTTOMRIGHT", -1, -7)
    b.label = fs(b, "GameFontNormalLeftBottom", "ARTWORK"); b.label:SetPoint("BOTTOMLEFT", 16, 4); b.label:SetPoint("TOPRIGHT", -8, -4)
    if b.label.SetWordWrap then b.label:SetWordWrap(false) end
    local own = P
    b:SetScript("OnClick", function(self) selected = false; go(self.view, own) end)
    -- Nom coupé (fenêtre du personnage, plus étroite) : entier en infobulle
    b:SetScript("OnEnter", function(self)
      if not (GameTooltip and self.label.IsTruncated and self.label:IsTruncated()) then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(self.label:GetText() or ""); GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    c.buttons[i] = b
  end
  return b
end
-- Statistiques du serveur (celles de la fenêtre du jeu) : catégories et valeurs, dans la langue du jeu
local function statCats()
  local fn = rawget(_G, "GetStatisticsCategoryList")
  local ok, list = false, nil
  if fn then ok, list = pcall(fn) end
  if not ok or type(list) ~= "table" then return {}, {}, {} end
  local set, info, tops, kids = {}, {}, {}, {}
  for _, id in ipairs(list) do set[id] = true end
  for _, id in ipairs(list) do
    local okI, title, parent = pcall(GetCategoryInfo, id)
    if okI and ns.isStr(title) then
      info[id] = title
      if parent and set[parent] then kids[parent] = kids[parent] or {}; table.insert(kids[parent], id) else tops[#tops + 1] = id end
    end
  end
  return tops, kids, info
end
local function statRows(cat)
  local out = {}
  local okN, n = pcall(GetCategoryNumAchievements, cat)
  for i = 1, (okN and ns.isNum(n) and n or 0) do
    local ok, id, name = pcall(GetAchievementInfo, cat, i)
    if ok and ns.isNum(id) and ns.isStr(name) then
      local okV, v = pcall(GetStatistic, id)
      -- (capture du 29/12/2026 : « 9301 (Humanoïdes) » et « 2009 » pièces d'or sous « 20 490 » : le nombre de tête
      -- prend son séparateur de milliers, le reste du texte du jeu n'est pas touché)
      local val = (okV and (ns.isStr(v) or ns.isNum(v))) and tostring(v) or "--"
      val = val:gsub("^(%d%d%d%d+)(%D?)", function(d, nxt) if nxt == "/" or nxt == ":" or nxt == "." or nxt == "," then return d .. nxt end return ns.BigNum(d) .. nxt end, 1)
      out[#out + 1] = { name = name, value = val }
    end
  end
  return out
end
local function statView(view, tops)
  local cur = tonumber(view:match("^ach:stats:(%d+)$"))
  return cur or tops[1]
end
local function drawCategories(view)
  if view:find("^ach:stats") then
    local tops, kids, info = statCats()
    local cur = statView(view, tops)
    local list = {}
    for _, id in ipairs(tops) do
      list[#list + 1] = { "ach:stats:" .. id, info[id] }
      local open = id == cur
      for _, k in ipairs(kids[id] or {}) do if k == cur then open = true end end
      if open then for _, k in ipairs(kids[id] or {}) do list[#list + 1] = { "ach:stats:" .. k, info[k], child = true } end end
    end
    return list, "ach:stats:" .. tostring(cur)
  end
  local list = { { "ach:summary", FrEn("Résumé", "Summary") } }
  for _, cat in ipairs(ns.ACH_CATS or {}) do
    local key = "ach:cat:" .. cat.key
    list[#list + 1] = { key, FrEn(cat.n[1], cat.n[2]) }
    -- (sous-catégories montrées sous la catégorie choisie, comme dans le jeu)
    if view == key or view:sub(1, #key + 1) == key .. ":" then
      for _, s in ipairs(SUBS[cat.key] or {}) do list[#list + 1] = { key .. ":" .. s[1], FrEn(s[2][1], s[2][2]), child = true } end
    end
  end
  list[#list + 1] = { "ach:forgever", FrEn("Étapes FORGEVER", "FORGEVER milestones") }
  if HX.viewOn("ach:rank") or view == "ach:rank" then list[#list + 1] = { "ach:rank", FrEn("Classements", "Rankings") } end
  return list, view
end
local function paintCategories(view)
  local list
  list, view = drawCategories(view)
  local y = -8
  for i, e in ipairs(list) do
    local b = catButton(i)
    b.view = e[1]
    b:ClearAllPoints()
    if e.child then
      b:SetPoint("TOPLEFT", P.cats, "TOPLEFT", 18, y); b:SetPoint("TOPRIGHT", P.cats, "TOPRIGHT", -8, y)
      b.label:SetFontObject("GameFontHighlight"); b.bg:SetVertexColor(0.6, 0.6, 0.6)
    else
      b:SetPoint("TOPLEFT", P.cats, "TOPLEFT", 8, y); b:SetPoint("TOPRIGHT", P.cats, "TOPRIGHT", -8, y)
      b.label:SetFontObject("GameFontNormal"); b.bg:SetVertexColor(1, 1, 1)
    end
    b.label:SetText(e[2])
    b.sel:SetShown(e[1] == view)
    b:Show()
    y = y - 24
  end
  for i = #list + 1, #P.cats.buttons do P.cats.buttons[i]:Hide() end
end

-- Haut fait sur son parchemin (AchievementTemplate) : obtenu en couleur, sinon terni
local function newAch()
  local own = P
  local b = CreateFrame("Button", nil, P.child, BackdropTemplateMixin and "BackdropTemplate" or nil)
  if b.SetBackdrop then b:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 } }) end
  b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetPoint("TOPLEFT", 3, -3); b.bg:SetPoint("BOTTOMRIGHT", -3, 3)
  local blt = tex(b, "BORDER", "UI-Achievement-Tsunami-Corners", 0, 0.5, 0, 1); blt:SetSize(32, 32); blt:SetPoint("BOTTOMLEFT", -2, -2); blt:SetVertexColor(1, 1, 1, 0.2)
  local brt = tex(b, "BORDER", "UI-Achievement-Tsunami-Corners", 0.5, 1, 0, 1); brt:SetSize(32, 32); brt:SetPoint("BOTTOMRIGHT", 2, -2); brt:SetVertexColor(1, 1, 1, 0.2)
  local bt = tex(b, "BORDER", "UI-Achievement-Borders", 0, 0.72265, 0.51953125, 0.58203125); bt:SetHeight(16)
  bt:SetPoint("BOTTOMLEFT", blt, "BOTTOMRIGHT", 0, 3); bt:SetPoint("BOTTOMRIGHT", brt, "BOTTOMLEFT"); bt:SetVertexColor(1, 1, 1, 0.35)
  b.titleBar = tex(b, "ARTWORK", "UI-Achievement-Borders"); b.titleBar:SetHeight(24)
  b.titleBar:SetPoint("TOPLEFT", 5, -4); b.titleBar:SetPoint("TOPRIGHT", -5, -4); b.titleBar:SetAlpha(0.8)
  b.glow = tex(b, "ARTWORK", "UI-Achievement-Borders", 0, 1, 0.00390625, 0.25390625); b.glow:SetHeight(64)
  b.glow:SetPoint("TOPLEFT", b.titleBar, "BOTTOMLEFT", 0, 4); b.glow:SetPoint("RIGHT", 0, 4)
  b.label = fs(b, "GameFontHighlightMedium"); b.label:SetHeight(20); b.label:SetPoint("TOP", b.titleBar, "TOP", 0, 0)
  b.desc = fs(b, "AchievementDescriptionFont"); b.desc:SetPoint("TOP", 0, -30)
  b.icon = newIcon(b, 60, 50, 72); b.icon:SetPoint("TOPLEFT", 8, -9)
  b.plus = tex(b, "OVERLAY", "UI-Achievement-PlusMinus", 0, 0.5, 0, 0.25); b.plus:SetSize(15, 15); b.plus:SetPoint("TOPLEFT", 72, -9)
  b.shield = CreateFrame("Frame", nil, b); b.shield:SetSize(64, 64); b.shield:SetPoint("TOPRIGHT", -6, 0)
  b.shield.icon = b.shield:CreateTexture(nil, "BACKGROUND"); b.shield.icon:SetSize(66, 64); b.shield.icon:SetPoint("TOPRIGHT", 0, -6)
  b.shield.points = fs(b.shield, "AchievementPointsFont"); b.shield.points:SetSize(42, 16); b.shield.points:SetPoint("TOPRIGHT", -13, -26)
  b.date = fs(b.shield, "AchievementDateFont"); b.date:SetSize(110, 14); b.date:SetPoint("TOP", b.shield, "BOTTOM", -2, 6); b.date:SetJustifyH("CENTER")
  b.hl = newHighlight(b)
  b.bar = newProgress(b)
  -- « Suivre » : en bas à droite, sur un haut fait à faire (case du jeu)
  b.track = CreateFrame("CheckButton", nil, b)
  b.track:SetSize(20, 20); b.track:SetPoint("BOTTOMRIGHT", -8, 6)
  b.track:SetNormalTexture("Interface\\Buttons\\UI-CheckBox-Up"); b.track:SetPushedTexture("Interface\\Buttons\\UI-CheckBox-Down")
  b.track:SetHighlightTexture("Interface\\Buttons\\UI-CheckBox-Highlight", "ADD"); b.track:SetCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check")
  b.trackText = fs(b, "GameFontNormalSmall"); b.trackText:SetPoint("RIGHT", b.track, "LEFT", 0, 1); b.trackText:SetText(FrEn("Suivre", "Track"))
  b.track:SetScript("OnClick", function(self)
    if ns.AchTrack then ns.AchTrack(b.a.id, self:GetChecked() and true or false) end
    self:SetChecked(ns.AchIsTracked and ns.AchIsTracked(b.a.id) or false)
  end)
  b.crit = {}
  b:SetScript("OnEnter", function(self) self.hl:Show() end)
  b:SetScript("OnLeave", function(self) self.hl:Hide() end)
  b:SetScript("OnClick", function(self)
    -- (Maj + clic : son nom dans ta discussion, comme les hauts faits du jeu)
    if IsShiftKeyDown and IsShiftKeyDown() and ns.ShareAchievement then ns.ShareAchievement(self.a) return end
    if not self.canOpen then return end
    selected = (selected ~= self.a.id) and self.a.id or false
    if own.redraw then own.redraw() end
  end)
  return b
end
local function critRow(b, i, meta)
  local r = b.crit[i]
  if not r then
    r = CreateFrame("Frame", nil, b)
    r.check = tex(r, "ARTWORK", "UI-Achievement-Criteria-Check", 0, 0.625, 0, 1); r.check:SetSize(20, 16)
    r.iconBorder = tex(r, "BORDER", "UI-Achievement-Progressive-IconBorder", 0, 0.65625, 0, 0.65625); r.iconBorder:SetSize(30, 30); r.iconBorder:SetPoint("TOPLEFT")
    r.icon = r:CreateTexture(nil, "BACKGROUND"); r.icon:SetSize(17, 17); r.icon:SetPoint("TOPLEFT", 6, -6)
    r.name = fs(r, "AchievementCriteriaFont"); r.name:SetJustifyH("LEFT")
    b.crit[i] = r
  end
  r.meta = meta
  r.check:ClearAllPoints(); r.name:ClearAllPoints()
  if meta then
    r:SetHeight(28)
    r.check:SetPoint("RIGHT", r, "LEFT", 0, 0)
    r.name:SetPoint("LEFT", r, "LEFT", 34, 2); r.name:SetPoint("RIGHT", r, "RIGHT", -4, 2)
  else
    r:SetHeight(15)
    r.check:SetPoint("LEFT", 0, -3)
    r.name:SetPoint("LEFT", r.check, "RIGHT", 5, 2); r.name:SetPoint("RIGHT", r, "RIGHT", -4, 2)
  end
  r.iconBorder:SetShown(meta); r.icon:SetShown(meta)
  return r
end
local function fillAch(b, a, g, w)
  local when = g[a.id]
  local done = when ~= nil
  local isSoon = not done and soon(a)
  b.a = a
  b:SetWidth(w)
  if b.SetBackdropBorderColor then
    if done then b:SetBackdropBorderColor(RED_BORDER[1], RED_BORDER[2], RED_BORDER[3]) else b:SetBackdropBorderColor(0.5, 0.5, 0.5) end
  end
  b.bg:SetTexture(A .. (done and "UI-Achievement-Parchment-Horizontal" or "UI-Achievement-Parchment-Horizontal-Desaturated"))
  if done then b.titleBar:SetTexCoord(0, 1, 0.66015625, 0.73828125) else b.titleBar:SetTexCoord(0, 1, 0.91796875, 0.99609375) end
  if done then b.glow:SetVertexColor(1, 1, 1) else b.glow:SetVertexColor(0.22, 0.17, 0.13) end
  b.label:SetText(a.name); b.label:SetWidth(math.max(200, w - 220))
  if done then b.label:SetVertexColor(1, 1, 1) else b.label:SetVertexColor(0.65, 0.65, 0.65) end
  b.desc:SetText(a.desc or ""); b.desc:SetWidth(math.max(200, w - 220))
  if done then b.desc:SetTextColor(0, 0, 0, 1); b.desc:SetShadowOffset(0, 0) else b.desc:SetTextColor(1, 1, 1, 1); b.desc:SetShadowOffset(1, -1) end
  setIcon(b.icon.texture, a.icon)
  local v = done and 1 or 0.55
  b.icon.texture:SetVertexColor(v, v, v, 1); b.icon.frame:SetVertexColor(done and 1 or 0.75, done and 1 or 0.75, done and 1 or 0.75, 1)
  if b.icon.texture.SetDesaturated then b.icon.texture:SetDesaturated(not done) end
  shieldCoords(b.shield.icon, done, a.points)
  b.shield.points:SetText((a.points or 0) > 0 and a.points or "")
  if done then b.shield.points:SetVertexColor(1, 1, 1) else b.shield.points:SetVertexColor(0.65, 0.65, 0.65) end
  if done then b.date:SetText(dateText(when)); b.date:SetTextColor(1, 1, 1)
  elseif isSoon then b.date:SetText(FrEn("À venir sur Forever", "Coming to Forever")); b.date:SetTextColor(1, 0.6, 0.2)
  else b.date:SetText("") end
  local canTrack = not done and not isSoon and ns.ConfortOn and ns:ConfortOn("achTrack") and ns.AchIsTracked ~= nil
  b.track:SetShown(canTrack and true or false); b.trackText:SetShown(canTrack and true or false)
  if canTrack then b.track:SetChecked(ns.AchIsTracked(a.id)) end
  -- Déplié : ce qu'il demande (coché quand c'est fait) ou sa barre d'avancement
  local list, meta = ns.AchCriteria(a)
  local cur, goal = nil, nil
  if not done then cur, goal = prog(a) end
  local hasBar = #list == 0 and cur and goal and goal > 1
  b.canOpen = #list > 0 or hasBar
  b.plus:SetShown(b.canOpen and true or false)
  local open = b.canOpen and selected == a.id
  if open then b.plus:SetTexCoord(0.5, 1, 0, 0.25) else b.plus:SetTexCoord(0, 0.5, 0, 0.25) end
  local h = 84
  for _, r in ipairs(b.crit) do r:Hide() end
  b.bar:Hide()
  if open and hasBar then
    b.bar:ClearAllPoints(); b.bar:SetPoint("TOP", b, "TOP", 0, -64)
    b.bar:SetMinMaxValues(0, goal); b.bar:SetValue(cur); b.bar.Text:SetText(int(cur) .. " / " .. int(goal)); b.bar:Show()
    h = 94
  elseif open then
    local cols = (meta or #list > 6) and 2 or 1
    local colW = math.floor((w - 160) / cols)
    local rowH = meta and 28 or 15
    local top = -60
    for i, x in ipairs(list) do
      local r = critRow(b, i, meta)
      local col, line = (i - 1) % cols, math.floor((i - 1) / cols)
      r:ClearAllPoints(); r:SetWidth(colW - 10)
      r:SetPoint("TOPLEFT", b, "TOPLEFT", 90 + col * colW, top - line * rowH)
      r.name:SetText(x.name)
      r.check:SetShown(x.done)
      if meta then setIcon(r.icon, x.icon); r.icon:SetDesaturated(not x.done) end
      if done then
        if x.done then r.name:SetTextColor(0, 0, 0) else r.name:SetTextColor(0.25, 0.25, 0.25) end
        r.name:SetShadowOffset(0, 0)
      else
        if x.done then r.name:SetTextColor(1, 1, 1) else r.name:SetTextColor(0.6, 0.6, 0.6) end
        r.name:SetShadowOffset(1, -1)
      end
      r:Show()
    end
    h = math.max(84, -top + math.ceil(#list / cols) * rowH + 12)
  end
  -- (parchemin coupé à la hauteur du bouton, comme le jeu)
  b.bg:SetTexCoord(0, 1, math.max(0, 1 - h / 256), 1)
  b:SetHeight(h)
  return h
end

-- Ligne de résumé (derniers obtenus) : petit parchemin, icône, nom, description, date et bouclier
local function newSummary()
  local own = P
  local b = CreateFrame("Button", nil, P.child, BackdropTemplateMixin and "BackdropTemplate" or nil)
  if b.SetBackdrop then
    b:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 } })
    b:SetBackdropBorderColor(RED_BORDER[1], RED_BORDER[2], RED_BORDER[3])
  end
  b:SetHeight(50)
  b.bg = tex(b, "BACKGROUND", "UI-Achievement-Parchment-Horizontal", 0, 1, 0, 0.25); b.bg:SetPoint("TOPLEFT", 3, -3); b.bg:SetPoint("BOTTOMRIGHT", -3, 3)
  b.titleBar = tex(b, "ARTWORK", "UI-Achievement-Borders", 0, 0.9765625, 0.66015625, 0.73828125); b.titleBar:SetHeight(20)
  b.titleBar:SetPoint("TOPLEFT", 5, -4); b.titleBar:SetPoint("TOPRIGHT", -5, -4); b.titleBar:SetAlpha(0.8)
  b.glow = tex(b, "ARTWORK", "UI-Achievement-Borders", 0, 1, 0.00390625, 0.25390625)
  b.glow:SetPoint("TOPLEFT", b.titleBar, "BOTTOMLEFT", 0, 2); b.glow:SetPoint("BOTTOMRIGHT", 0, 4)
  b.label = fs(b, "GameFontHighlightMedium"); b.label:SetHeight(20); b.label:SetPoint("TOP", b.titleBar, "TOP", 0, 0)
  b.desc = fs(b, "AchievementDescriptionFont"); b.desc:SetHeight(13); b.desc:SetPoint("TOP", 0, -30)
  b.date = fs(b, "AchievementDateFont"); b.date:SetSize(100, 14); b.date:SetPoint("TOPRIGHT", -63, -8); b.date:SetJustifyH("RIGHT")
  b.icon = newIcon(b, 48, 36, 46); b.icon:SetPoint("TOPLEFT", 3, -3)
  b.shield = CreateFrame("Frame", nil, b); b.shield:SetSize(48, 48); b.shield:SetPoint("TOPRIGHT", -10, -4)
  b.shield.icon = b.shield:CreateTexture(nil, "BACKGROUND"); b.shield.icon:SetSize(48, 48); b.shield.icon:SetPoint("TOPRIGHT")
  b.shield.points = fs(b.shield, "GameFontNormal"); b.shield.points:SetSize(40, 26); b.shield.points:SetPoint("CENTER", 0, 3)
  b.hl = newHighlight(b)
  b:SetScript("OnEnter", function(self) self.hl:Show() end)
  b:SetScript("OnLeave", function(self) self.hl:Hide() end)
  b:SetScript("OnClick", function(self)
    if IsShiftKeyDown and IsShiftKeyDown() and ns.ShareAchievement then ns.ShareAchievement(self.a) return end
    ns.ShowAchievement(self.a, own)
  end)
  return b
end
-- Bandeau de titre (UI-Achievement-RecentHeader)
local function head(i, text, y, w)
  local h = P.heads[i]
  if not h then
    h = CreateFrame("Frame", nil, P.child)
    h:SetHeight(20)
    h.t = tex(h, "ARTWORK", "UI-Achievement-RecentHeader", 0, 1, 0, 0.71875); h.t:SetPoint("TOPLEFT", -20, 0); h.t:SetPoint("BOTTOMRIGHT", 20, 0)
    h.text = fs(h, "GameFontNormal"); h.text:SetPoint("CENTER")
    P.heads[i] = h
  end
  h:ClearAllPoints(); h:SetPoint("TOPLEFT", P.child, "TOPLEFT", 20, y); h:SetWidth(w - 40)
  -- (capture du 29/12/2026 : écrit à l'encre sombre sur le bandeau brun, le titre ne se lisait pas ; doré comme dans le jeu)
  h.text:SetText(text); h.text:SetTextColor(1, 0.82, 0); h.text:SetShadowOffset(1, -1); h:Show()
  return h
end
-- Ligne d'un classement : rang, nom en couleur de classe, hauts faits et points
local function rankRow(i)
  local r = P.rows[i]
  if not r then
    r = CreateFrame("Frame", nil, P.child)
    r:SetHeight(22)
    r.bg = r:CreateTexture(nil, "BACKGROUND"); r.bg:SetAllPoints()
    r.name = fs(r, "GameFontHighlight"); r.name:SetPoint("LEFT", 10, 0); r.name:SetJustifyH("LEFT")
    r.count = fs(r, "GameFontNormalSmall"); r.count:SetPoint("RIGHT", -120, 0)
    r.points = fs(r, "GameFontHighlight"); r.points:SetPoint("RIGHT", -34, 0)
    r.shield = tex(r, "OVERLAY", "UI-Achievement-TinyShield", 0, 0.625, 0, 0.625); r.shield:SetSize(18, 18); r.shield:SetPoint("LEFT", r.points, "RIGHT", 3, -1)
    P.rows[i] = r
  end
  return r
end

-- Ouvrir la fenêtre sur un haut fait, déplié (résumé, suivi à l'écran, lien de la discussion)
function ns.ShowAchievement(a, own)
  if type(a) ~= "table" then return end
  selected = a.id
  wantSel = true
  go(a.cat == "forgever" and "ach:forgever" or ("ach:cat:" .. a.cat .. (a.sub and (":" .. a.sub) or "")), own)
end
local function hideAll()
  for _, b in ipairs(P.pool) do b:Hide() end
  for _, b in ipairs(P.sums) do b:Hide() end
  for _, h in ipairs(P.heads) do h:Hide() end
  for _, r in ipairs(P.rows) do r:Hide() end
  for _, b in ipairs(P.bars) do b:Hide() end
  for _, r in ipairs(P.stats) do r:Hide() end
  if P.empty then P.empty:Hide() end
end
local function emptyText(y, text)
  if not P.empty then P.empty = fs(P.child, "GameFontHighlight") end
  P.empty:ClearAllPoints(); P.empty:SetPoint("TOP", P.child, "TOP", 0, y)
  P.empty:SetText(text); ink(P.empty); P.empty:Show()
end
local function innerWidth() return math.max(260, (P.W or BODY_W) - P.CW - 4 - 6 - 2 - 26) end

local function drawSummary(g)
  local w = innerWidth()
  local y = -4
  head(1, FrEn("Hauts faits récents", "Recent Achievements"), y, w)
  y = y - 24
  local recent = {}
  for _, a in ipairs(ns.ACHIEVEMENTS or {}) do if g[a.id] and ns.AchForMe(a) then recent[#recent + 1] = a end end
  table.sort(recent, function(x, z) if g[x.id] ~= g[z.id] then return g[x.id] > g[z.id] end return tostring(x.id) < tostring(z.id) end)
  if #recent == 0 then
    emptyText(y - 10, FrEn("Aucun haut fait obtenu pour l'instant.", "No achievements earned yet."))
    y = y - 40
  end
  for i = 1, math.min(4, #recent) do
    local a = recent[i]
    local b = P.sums[i] or newSummary()
    P.sums[i] = b
    b.a = a
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", P.child, "TOPLEFT", 18, y); b:SetWidth(w - 36)
    b.label:SetText(a.name); b.label:SetWidth(math.max(200, w - 240))
    b.desc:SetText(a.desc or ""); b.desc:SetWidth(math.max(200, w - 200)); b.desc:SetTextColor(0, 0, 0, 1)
    b.date:SetText(dateText(g[a.id]))
    setIcon(b.icon.texture, a.icon)
    shieldCoords(b.shield.icon, true, a.points)
    b.shield.points:SetText((a.points or 0) > 0 and a.points or "")
    b:Show()
    y = y - 47
  end
  y = y - (P.char and 8 or 26) -- (fenêtre du personnage, moins haute : toutes les barres tiennent)
  head(2, FrEn("Aperçu de la progression", "Progress Overview"), y, w)
  y = y - 32
  local _, n, total = ns.AchievementTotals()
  local nb = 0
  local function bar()
    nb = nb + 1
    P.bars[nb] = P.bars[nb] or newBar(P.child)
    return P.bars[nb]
  end
  local big = bar()
  big:ClearAllPoints(); big:SetPoint("TOPLEFT", P.child, "TOPLEFT", 20, y); big:SetWidth(w - 40)
  big.Label:SetText(FrEn("Hauts faits obtenus", "Achievements Earned"))
  big.Text:SetText(int(n) .. " / " .. int(total))
  big:SetMinMaxValues(0, math.max(1, total)); big:SetValue(n); big.go = nil; big:Show()
  y = y - 34
  local cats = {}
  for _, cat in ipairs(ns.ACH_CATS or {}) do cats[#cats + 1] = cat.key end
  cats[#cats + 1] = "forgever"
  local colW = math.floor((w - 40 - 24) / 2)
  local i = 0
  for _, key in ipairs(cats) do
    local d, all = counted(inCat(key, false), g)
    if all > 0 then
      local b = bar()
      local col, line = i % 2, math.floor(i / 2)
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", P.child, "TOPLEFT", 20 + col * (colW + 24), y - line * 32); b:SetWidth(colW)
      b.Label:SetText(catName(key)); b.Text:SetText(d .. " / " .. all)
      b:SetMinMaxValues(0, all); b:SetValue(d)
      local own = P
      b.go = function() selected = false; go(key == "forgever" and "ach:forgever" or ("ach:cat:" .. key), own) end
      b:Show()
      i = i + 1
    end
  end
  y = y - math.ceil(i / 2) * 32
  return -y + 10
end

local function drawCategory(key, sub, g, q)
  local w = innerWidth()
  local items
  if sub then items = inCat(key, sub)
  else
    -- (catégorie : ses hauts faits à elle ; sans, tous ceux de ses sous-catégories)
    items = inCat(key, nil)
    if #items == 0 then items = inCat(key, false) end
  end
  local done, todo, later = {}, {}, {}
  for _, a in ipairs(items) do
    if matches(a, q) then
      if g[a.id] then done[#done + 1] = a elseif soon(a) then later[#later + 1] = a else todo[#todo + 1] = a end
    end
  end
  -- (comme le jeu : obtenus d'abord, les plus récents en haut ; puis à faire, dans l'ordre de la collection)
  table.sort(done, function(x, z) return g[x.id] > g[z.id] end)
  local show = {}
  if filter ~= "todo" then for _, a in ipairs(done) do show[#show + 1] = a end end
  if filter ~= "done" then
    for _, a in ipairs(todo) do show[#show + 1] = a end
    for _, a in ipairs(later) do show[#show + 1] = a end
  end
  local y = -2
  if #show == 0 then emptyText(-30, FrEn("Rien ici avec ce filtre.", "Nothing here with this filter.")) return 60 end
  for i, a in ipairs(show) do
    local b = P.pool[i] or newAch()
    P.pool[i] = b
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", P.child, "TOPLEFT", 0, y)
    if a.id == selected then P.selY = -y end
    local h = fillAch(b, a, g, w)
    b:Show()
    y = y - h - 2
  end
  local d, all = counted(items, g)
  return -y + 4, d, all
end

local function statRow(i)
  local r = P.stats[i]
  if not r then
    r = CreateFrame("Frame", nil, P.child)
    r:SetHeight(24)
    r.bg = tex(r, "BACKGROUND", "UI-Achievement-Stat-Buttons"); r.bg:SetAllPoints()
    r.l = tex(r, "BACKGROUND", "UI-Achievement-Stat-Buttons", 0, 0.08984375, 0, 0.1796875); r.l:SetSize(23, 23); r.l:SetPoint("BOTTOMLEFT", 0, -1)
    r.r = tex(r, "BACKGROUND", "UI-Achievement-Stat-Buttons", 0.91015625, 1, 0, 0.1796875); r.r:SetSize(23, 23); r.r:SetPoint("BOTTOMRIGHT", 0, -1)
    r.m = tex(r, "BACKGROUND", "UI-Achievement-Stat-Buttons", 0.08984375, 0.91015625, 0, 0.1796875); r.m:SetHeight(23)
    r.m:SetPoint("TOPLEFT", r.l, "TOPRIGHT"); r.m:SetPoint("TOPRIGHT", r.r, "TOPLEFT")
    r.title = fs(r, "GameFontNormalLarge"); r.title:SetPoint("CENTER")
    r.name = fs(r, "GameFontHighlight"); r.name:SetPoint("LEFT", 8, 0); r.name:SetJustifyH("LEFT")
    r.value = fs(r, "GameFontHighlightRight"); r.value:SetPoint("RIGHT", -8, 0)
    P.stats[i] = r
  end
  return r
end
local function drawStats(view, q)
  local w = innerWidth()
  local tops, kids, info = statCats()
  local cur = statView(view, tops)
  if not cur then emptyText(-30, FrEn("Les statistiques du serveur ne sont pas disponibles.", "Server statistics are not available.")) return 60, nil end
  local blocks = { { cur, false } }
  for _, k in ipairs(kids[cur] or {}) do blocks[#blocks + 1] = { k, true } end
  local y, n = -2, 0
  for _, bl in ipairs(blocks) do
    local rows = {}
    for _, x in ipairs(statRows(bl[1])) do if q == "" or ns.Fold(x.name):find(q, 1, true) then rows[#rows + 1] = x end end
    if #rows > 0 then
      if bl[2] then
        n = n + 1
        local r = statRow(n)
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", P.child, "TOPLEFT", 0, y); r:SetWidth(w)
        r.bg:Hide(); r.l:Show(); r.m:Show(); r.r:Show(); r.title:SetText(info[bl[1]] or ""); r.title:Show(); r.name:SetText(""); r.value:SetText("")
        r.isHead = true; r:Show()
        y = y - 26
      end
      for i, x in ipairs(rows) do
        n = n + 1
        local r = statRow(n)
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", P.child, "TOPLEFT", 0, y); r:SetWidth(w)
        r.l:Hide(); r.m:Hide(); r.r:Hide(); r.title:Hide(); r.bg:Show()
        -- (une ligne sur deux en jaune, comme le jeu)
        if i % 2 == 1 then r.bg:SetTexCoord(0, 1, 0.1875, 0.3671875); r.bg:SetBlendMode("BLEND"); r.bg:SetAlpha(1)
        else r.bg:SetTexCoord(0, 1, 0.375, 0.5390625); r.bg:SetBlendMode("ADD"); r.bg:SetAlpha(0.5) end
        -- (sur le papier clair : la bande claire ajoutée ne se verrait pas, et le texte s'écrit à l'encre)
        if P.paper then r.bg:SetShown(i % 2 == 1); r.bg:SetAlpha(0.45) end
        ink(r.name, 1, 1, 1); ink(r.value, 1, 1, 1)
        r.name:SetText(x.name); r.value:SetText(x.value)
        r.isHead = false; r:Show()
        y = y - 24
      end
    end
  end
  if n == 0 then emptyText(-30, FrEn("Rien ici avec cette recherche.", "Nothing here with this search.")) return 60, info[cur] end
  return -y + 4, info[cur]
end

local function drawRanks()
  local w = innerWidth()
  local y = -4
  local n = 0
  local function block(hi, title, rows)
    head(hi, title, y, w)
    y = y - 26
    if #rows == 0 then
      n = n + 1
      local r = rankRow(n)
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", P.child, "TOPLEFT", 20, y); r:SetWidth(w - 40)
      r.bg:SetColorTexture(0, 0, 0, 0); r.name:SetText(FrEn("Personne à classer pour l'instant.", "Nobody to rank yet.")); ink(r.name, 1, 1, 1); r.count:SetText(""); r.points:SetText(""); r.shield:Hide(); r:Show()
      y = y - 24
    end
    for i, x in ipairs(rows) do
      if i <= 15 or x.me then
        n = n + 1
        local r = rankRow(n)
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", P.child, "TOPLEFT", 20, y); r:SetWidth(w - 40)
        -- (sur le papier clair : une bande brune assez sombre pour que les couleurs de classe restent lisibles)
        if P.paper then r.bg:SetColorTexture(x.me and 0.12 or 0.13, x.me and 0.3 or 0.08, x.me and 0.04 or 0.04, (x.me and 0.8) or (n % 2 == 0 and 0.72 or 0.6))
        else r.bg:SetColorTexture(x.me and 0.2 or 0, x.me and 0.5 or 0, 0, (x.me and 0.35) or (n % 2 == 0 and 0.18 or 0.08)) end
        r.name:SetTextColor(1, 1, 1); r.name:SetShadowOffset(1, -1)
        ns.SetShownText(r.name, i .. ". " .. ns.ClassColoredName(x))
        r.count:SetText(string.format(FrEn((x.n or 0) > 1 and "%d hauts faits" or "%d haut fait", "%d achievements"), x.n or 0))
        r.points:SetText(int(x.p)); r.shield:Show()
        if i == 1 then r.points:SetTextColor(1, 0.82, 0) else r.points:SetTextColor(1, 1, 1) end
        r:Show()
        y = y - 24
      end
    end
    y = y - 16
  end
  block(1, FrEn("Classement de la guilde", "Guild ranking"), ns:AchievementRanking(true))
  block(2, FrEn("Joueurs de l'addon croisés", "Addon players you met"), ns:AchievementRanking(false))
  return -y
end

-- Texte montré par la fenêtre (tests)
function ns._AchPanelText()
  if not (P and P:IsShown()) then return "" end
  local out = {}
  local function add(...) local t = {}; for _, v in ipairs({ ... }) do t[#t + 1] = tostring(v or "") end; out[#out + 1] = table.concat(t, " | ") end
  add("points", P.points.value:GetText())
  for _, b in ipairs(P.cats.buttons) do if b:IsShown() then add("cat", b.label:GetText(), b.sel:IsShown() and "choisie" or "") end end
  for _, h in ipairs(P.heads) do if h:IsShown() then add("titre", h.text:GetText()) end end
  for _, b in ipairs(P.sums) do if b:IsShown() then add("récent", b.label:GetText(), b.date:GetText(), b.shield.points:GetText()) end end
  for _, b in ipairs(P.bars) do if b:IsShown() then add("barre", b.Label:GetText(), b.Text:GetText()) end end
  for _, b in ipairs(P.pool) do
    if b:IsShown() then
      add("haut fait", b.label:GetText(), b.date:GetText(), b.shield.points:GetText(), b.bar:IsShown() and b.bar.Text:GetText() or "")
      for _, r in ipairs(b.crit) do if r:IsShown() then add("  critère", r.name:GetText(), r.check:IsShown() and "fait" or "") end end
    end
  end
  for _, r in ipairs(P.stats) do if r:IsShown() then if r.isHead then add("en-tête", r.title:GetText()) else add("stat", r.name:GetText(), r.value:GetText()) end end end
  for _, t in ipairs(P.tabs) do add("onglet", t.text:GetText()) end
  for _, r in ipairs(P.rows) do if r:IsShown() then add("rang", r.name:GetText(), r.count:GetText(), r.points:GetText()) end end
  if P.empty and P.empty:IsShown() then add("vide", P.empty:GetText()) end
  return table.concat(out, "\n")
end
ns._AchBuild = function() -- (tests : un cadre neuf, sans le montrer ni prendre la place de celui de la page)
  local keep = ns._EXTRA_VIEWS and ns._EXTRA_VIEWS.achievements
  local p = build()
  if ns._EXTRA_VIEWS then ns._EXTRA_VIEWS.achievements = keep end
  return p
end
ns._AchPanel = function(char) return char and panels.char or panels.hub or nil end -- (tests)

local function titleOf(view)
  local key, sub = view:match("^ach:cat:(%a+):?(%a*)$")
  if sub == "" then sub = nil end
  if view == "ach:forgever" then key = "forgever" end
  local stats = view:find("^ach:stats") ~= nil
  return key and (sub and subName(key, sub) or catName(key)) or (view == "ach:rank" and FrEn("Classements", "Rankings")) or (stats and FrEn("Statistiques", "Statistics")) or "Hauts faits", key, sub, stats
end
-- Dessine une vue dans le cadre p ; say(titre, phrase) les affiche là où la fenêtre les montre
local function paint(p, view, q, say)
  P = p
  local title, key, sub, stats = titleOf(view)
  if view ~= p.lastView then p.sf:SetVerticalScroll(0); if not (selected and key) then selected = false end end
  p.lastView = view
  local g = got()
  p.points.value:SetText(int((ns.AchievementTotals())))
  paintCategories(view)
  for _, t in ipairs(p.tabs) do
    local active = (t.view == "ach:stats") == stats
    local v = active and 1 or 0.6
    t.l:SetVertexColor(v, v, v); t.m:SetVertexColor(v, v, v); t.r:SetVertexColor(v, v, v)
    t.text:SetFontObject(active and "GameFontHighlightSmall" or "GameFontNormalSmall")
  end
  local function redraw()
    P = p
    hideAll()
    p.selY = false
    local h, d, all, statTitle
    if key then h, d, all = drawCategory(key, sub, g, q)
    elseif stats then h, statTitle = drawStats(view, q)
    elseif view == "ach:rank" then h = drawRanks()
    else h = drawSummary(g) end
    p.child:SetSize(innerWidth(), math.max(10, h or 10))
    say(statTitle or title, key and string.format(FrEn((d or 0) > 1 and "%d obtenus sur %d." or "%d obtenu sur %d.", "%d of %d earned."), d or 0, all or 0)
      or stats and FrEn("Les statistiques du serveur, comme dans la fenêtre du jeu.", "The server's statistics, as in the game's window.")
      or view == "ach:rank" and FrEn("Points de hauts faits : ta guilde, et les joueurs de l'addon croisés en groupe ou en champ de bataille.", "Achievement points: your guild, and the addon players you met in groups or battlegrounds.")
      or FrEn("La collection d'origine de WoW. Clique sur un haut fait pour voir ce qu'il demande.", "WoW's original collection. Click an achievement to see what it takes."))
    local off = math.min(p.sf:GetVerticalScroll() or 0, math.max(0, (h or 0) - (p.sf:GetHeight() or 0)))
    -- (ouvert depuis un lien, le suivi ou le résumé : le haut fait choisi bien en vue)
    if wantSel and p.selY then off = math.min(math.max(0, p.selY - 10), math.max(0, (h or 0) - (p.sf:GetHeight() or 0))) end
    wantSel = false
    p.sf:SetVerticalScroll(math.max(0, off))
    p.place()
  end
  p.redraw = redraw
  p:Show()
  redraw()
end
local FILTERS = { { "all", FrEn("Tous", "All") }, { "done", FrEn("Obtenus", "Earned") }, { "todo", FrEn("À faire", "To do") } }
PAGE_FUNCS.achievements = function()
  clearToolbar()
  local view = hub.secView or "ach:summary"
  local title, key = titleOf(view)
  hub.pageTitle:SetText(title)
  if not ns:ConfortOn("achievements") then return off() end
  if key then ns._ToolChoice(1, "Afficher", FILTERS, filter, function(v) filter = v; ns:ShowHub(view) end) end
  hub.scroll:Hide()
  ns._HideRows()
  hub.free:SetText("")
  panels.hub = panels.hub or build()
  paint(panels.hub, view, hub.query and ns.Fold(hub.query) or "", function(t, s) hub.pageTitle:SetText(t); hub.pageSub:SetText(s) end)
end

---------------------------------------------------------------------------
-- Dans la fenêtre du personnage du jeu (21/12/2026, « afficher les hauts faits comme avant dans ce cadre là, au lieu de
-- renvoyer vers mon addon ») : un cadre posé sur son contenu, sous sa bordure et le portrait. La page du jeu reste
-- ouverte dessous ; rien n'est écrit dans la fenêtre du jeu, qui marche comme avant dès qu'un autre onglet est cliqué.
---------------------------------------------------------------------------
local SC = 0.9
local host, tab
local dress -- ce que la fenêtre du jeu montre par-dessus : { onglets marqués, titre }
local function CF() return CharacterFrame end
local function undress()
  if not dress then return end
  for t in pairs(dress.tabs) do t.SelectedTexture:Show() end
  local tt = CF().TitleContainer and CF().TitleContainer.TitleText
  if tt and dress.title then tt:SetText(dress.title); tt:SetTextColor(dress.r, dress.g, dress.b) end
  if CF().RightPaneHost then CF().RightPaneHost:SetAlpha(1) end
  local fold = CF().RightPaneToggleButton
  if type(fold) == "table" then fold:SetAlpha(1); fold:EnableMouse(true) end
  dress = nil
end
local function dressUp()
  dress = dress or { tabs = {} }
  for _, t in ipairs(CF().ModeTabs.Tabs or {}) do
    if type(t.SelectedTexture) == "table" and t.SelectedTexture:IsShown() then dress.tabs = { [t] = true }; t.SelectedTexture:Hide() end
  end
  local tt = CF().TitleContainer and CF().TitleContainer.TitleText
  if tt then
    if tt:GetText() ~= ns.Tr("Hauts faits") then dress.title = tt:GetText(); dress.r, dress.g, dress.b = tt:GetTextColor() end
    ns.SetShownText(tt, ns.Tr("Hauts faits")); tt:SetTextColor(1, 0.82, 0)
  end
  -- (la barre qui sépare les deux volets passe devant tout)
  if CF().RightPaneHost then CF().RightPaneHost:SetAlpha(0) end
  -- (ni la flèche qui replie le volet de droite)
  local fold = CF().RightPaneToggleButton
  if type(fold) == "table" then fold:SetAlpha(0); fold:EnableMouse(false) end
end
function ns.AchCharShown() return host ~= nil and host:IsShown() end
function ns.AchCharClose()
  if not host then return end
  host.on = false; host:Hide()
  undress()
  if tab then tab:SetChecked(false) end
end
local function buildHost()
  host = CreateFrame("Frame", nil, CF())
  host.on = false
  host:SetPoint("TOPLEFT", 3, -21); host:SetPoint("BOTTOMRIGHT", -3, 3)
  local pc = CF().PortraitContainer
  host:SetFrameLevel(type(pc) == "table" and math.max(1, pc:GetFrameLevel() - 12) or 388) -- (contenu du jeu en dessous ; portrait 400, bordure 500, titre et croix 510)
  host:EnableMouse(true); host:EnableMouseWheel(true); host:SetScript("OnMouseWheel", function() end)
  host.bg = host:CreateTexture(nil, "BACKGROUND", nil, -4); host.bg:SetAllPoints(); host.bg:SetColorTexture(0.07, 0.05, 0.04, 1)
  -- Couche haute : le jeu y met son niveau, ses statistiques et ses compétences, par-dessus sa propre fenêtre
  -- (21/12/2026, « incroyable mais bug d'affichage »). Le haut s'arrête au portrait, qui reste devant.
  local top = CreateFrame("Frame", nil, host); host.top = top
  top:SetPoint("TOPLEFT", 58, 0); top:SetPoint("TOPRIGHT", -2, 0); top:SetHeight(40)
  top:SetFrameStrata("HIGH"); top:SetFrameLevel(700); top:EnableMouse(true)
  top.bg = top:CreateTexture(nil, "BACKGROUND"); top.bg:SetAllPoints(); top.bg:SetColorTexture(0.07, 0.05, 0.04, 1)
  host.title = fs(top, "GameFontNormal"); host.title:SetPoint("TOPLEFT", host, "TOPLEFT", 62, -8); host.title:SetJustifyH("LEFT")
  host.sub = fs(top, "GameFontHighlightSmall"); host.sub:SetPoint("TOPLEFT", host.title, "BOTTOMLEFT", 0, -3); host.sub:SetJustifyH("LEFT"); host.sub:SetTextColor(0.75, 0.7, 0.62)
  -- Tous, obtenus, à faire : un clic passe au suivant
  local b = CreateFrame("Button", nil, top, "UIPanelButtonTemplate"); host.filter = b
  b:SetSize(130, 22); b:SetPoint("TOPRIGHT", host, "TOPRIGHT", -8, -9)
  b:SetScript("OnClick", function()
    for i, x in ipairs(FILTERS) do if x[1] == filter then filter = FILTERS[i % #FILTERS + 1][1]; break end end
    charOpen(host.view)
  end)
  host.view = "ach:summary"
  local p = build(host)
  panels.char = p
  p:SetScale(SC); p:EnableMouse(true)
  p:SetPoint("TOPLEFT", host, "TOPLEFT", 2 / SC, -40 / SC); p:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -2 / SC, 2 / SC)
  p.points:ClearAllPoints(); p.points.title:Hide()
  host:Hide()
  -- Un autre onglet, la fenêtre refermée ou un autre volet du jeu : les hauts faits se retirent
  hooksecurefunc(CF(), "OnModeTabClicked", ns.AchCharClose)
  hooksecurefunc(CF(), "ShowSubFrame", ns.AchCharClose)
  -- (la fenêtre du jeu se redessine : son titre et son onglet reprennent leur marque)
  hooksecurefunc(CF(), "RefreshDisplay", function() if host.on then dressUp(); charOpen(host.view) end end)
  CF():HookScript("OnHide", ns.AchCharClose)
end
charOpen = function(view)
  if not host then buildHost() end
  view = view or host.view
  host.view, host.on = view, true
  host:Show()
  -- Volet de droite du jeu replié : la fenêtre est étroite, le contenu rapetisse
  local w = host:GetWidth()
  w = (ns.isNum(w) and w > 100) and w or 625
  local sc = w < 500 and 0.74 or SC
  local p = panels.char
  if sc ~= p:GetScale() then p:SetScale(sc); p:ClearAllPoints(); p:SetPoint("TOPLEFT", host, "TOPLEFT", 2 / sc, -40 / sc); p:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -2 / sc, 2 / sc) end
  p.W = (w - 4) / sc
  local _, key = titleOf(view)
  p.points:SetShown(w >= 500)
  p.points:ClearAllPoints(); p.points:SetPoint("BOTTOMRIGHT", p, "TOPRIGHT", key and -154 or -6, 1)
  host.filter:SetShown(key ~= nil)
  for _, x in ipairs(FILTERS) do if x[1] == filter then host.filter:SetText(ns.Tr("Afficher") .. " : " .. x[2]) end end
  paint(p, view, "", function(t, s)
    host.title:SetText(t); host.sub:SetText(s)
    host.sub:SetWidth(w - 70 - (key and 140 or 0) - (w >= 500 and 128 or 0)); host.sub:SetWordWrap(false)
  end)
end
function ns.AchCharToggle(charTab)
  tab = charTab
  if ns.AchCharShown() then ns.AchCharClose() return end
  charOpen()
  dressUp()
  if tab then tab:SetChecked(true) end
end
end)
