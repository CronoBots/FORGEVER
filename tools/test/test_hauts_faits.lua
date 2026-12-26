-- Hauts faits de FORGEVER (15/12/2026, puis 19/12/2026 : la collection d'origine de WoW) : déjà faits notés sans message
-- la première fois, puis annoncés par un message dessiné comme celui du jeu ; comptés avec les statistiques du serveur ;
-- points partagés dans la fiche de guilde (32e champ) et en groupe (« WFOH ») ; classements.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 58, faction = "Horde", name = "Drakotan" }
CLOCK = 1000
function GetTime() return CLOCK end
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function clean(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local MONEY, HK = 150 * 10000, 120
function GetMoney() return MONEY end
GetPVPLifetimeStats = function() return HK, 0 end
STAT = {}
function GetStatistic(id) return STAT[id] or "--" end
local GROUP = false
function IsInGroup() return GROUP end
function IsInRaid() return false end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local byId = {}
for _, a in ipairs(ns.ACHIEVEMENTS) do byId[a.id] = a end
check("collection d'origine : niveaux, quêtes, exploration, JcJ, donjons, métiers, réputations, tours de force",
  byId[11] and byId[978] and byId[42] and byId[870] and byId[646] and byId[732] and byId[946] and byId[433] and byId.d_lordaeron and byId.r_hyjal, #ns.ACHIEVEMENTS)
check("étapes FORGEVER gardées à part (sans doublon des niveaux ni des victoires)", byId.gold1000 and byId.bg250 and byId.dung20 and byId.keys and byId.att_mc and byId.gold1000.cat == "forgever" and not byId.lvl60 and not byId.hk100)

-- 1) Coupé par défaut : rien n'est noté, rien n'est partagé
check("coupé : rien noté", ns.AchievementCheck() == 0 and ns.ConfortChar().ach == nil)
check("coupé : fiche sans hauts faits", ns.AchievementShare() == "")
ns.db.confort = ns.db.confort or {}
ns:SetConfort("achievements", true)

-- 2) Première fois : ce qui est déjà fait est noté sans message
local got = ns.AchievementCheck()
local alert = ns._AchievementAlert()
check("déjà faits notés : niveaux 10 à 50, 100 po, 100 victoires", got >= 8 and ns.ConfortChar().ach[10] and ns.ConfortChar().ach.gold100 and ns.ConfortChar().ach[513] and not ns.ConfortChar().ach[11], got)
check("sans message la première fois", not (alert and alert:IsShown()))
local p, n = ns.AchievementTotals()
check("points : ceux des hauts faits notés", p >= 10 * n and n >= 8, p .. " / " .. n)

-- 3) Niveau 60 : le message du jeu
PLAYER.level = 60
check("niveau 60 obtenu", ns.AchievementCheck() == 1)
alert = ns._AchievementAlert()
check("message affiché, avec le nom, les points et l'icône", alert and alert:IsShown() and clean(alert.Name._text) == "Niveau 60" and clean(alert.Shield.Points._text) == "10", alert and alert.Name._text)
-- Deux d'un coup : l'un après l'autre
alert:Hide(); RunTimers()
MONEY, HK = 1200 * 10000, 600
check("deux d'un coup", ns.AchievementCheck() == 2)
check("le premier affiché", alert:IsShown() and clean(alert.Name._text) == "Fortune", alert.Name._text)
alert:Hide(); NOW = (NOW or 0) + 1; RunTimers()
check("puis le second", alert:IsShown() and clean(alert.Name._text) == "500 victoires honorables", alert.Name._text)
alert:Hide(); RunTimers()

-- 4) Partage : fiche de guilde et groupe
p, n = ns.AchievementTotals()
check("fiche : « points.nombre »", ns.AchievementShare() == p .. "." .. n, ns.AchievementShare())
check("lecture : refus des valeurs absurdes", ns.ParseAchievementShare("120.9") == 120 and ns.ParseAchievementShare("99999.1") == nil and ns.ParseAchievementShare("x") == nil)
for k in pairs(SENT) do SENT[k] = nil end
GROUP = true
check("en groupe : tes points envoyés", ns.AchievementSendGroup() and SENT[#SENT][1] == "WFOH" and SENT[#SENT][2] == "1~P~" .. p .. "~" .. n .. "~HUNTER" and SENT[#SENT][3] == "PARTY", SENT[#SENT] and SENT[#SENT][2])
check("pas deux fois en 2 minutes", not ns.AchievementSendGroup())
check("reçu d'un joueur croisé", ns.AchievementGroupMessage("1~P~240~14~MAGE", "INSTANCE_CHAT", "Zorg-Ashbringer") == "Zorg-Ashbringer")
check("refusé : canal de guilde ou texte faux", ns.AchievementGroupMessage("1~P~240~14~MAGE", "GUILD", "X-Y") == nil and ns.AchievementGroupMessage("1~P~99999~14~MAGE", "PARTY", "X-Y") == nil)
-- Guilde : un membre avec ses points
local f = { "Orizine-Hurlesang", "MAGE", "Troll", 60, "Spé", "D", "60.0", "80", "", "000000000", string.rep("0", 21), "", time(), "3.10.4", "", "", "",
  "", "", "", "", "", "", "2", "", "", "", "", "", "", "", "300.20" }
table.insert(GUILD_ROSTER, { f[1], "Membre", 3, 60, "", "", "", "", true, 0, "MAGE" })
ns:OnGuildMessage("WFOG", "1~P~" .. table.concat(f, "^"), "GUILD", f[1]); CLOCK = CLOCK + 30
ns:UpdateMyRecord()
local G = ns:AchievementRanking(true)
local function names(L) local t = {}; for _, x in ipairs(L) do t[#t + 1] = ns.FirstName(x.name) .. "=" .. x.p end return table.concat(t, " ") end
check("classement de la guilde : Orizine puis toi", names(G) == "Orizine=300 Drakotan=" .. p, names(G))
check("joueurs de l'addon : le joueur croisé aussi", names(ns:AchievementRanking(false)) == "Orizine=300 Zorg=240 Drakotan=" .. p, names(ns:AchievementRanking(false)))

-- 5) La page
ns:ShowHub("g:ach"); RunTimers()
local hub = WFOHubFrame
local rows = {}
for _, r in ipairs(hub.rows) do if r._shown then rows[#rows + 1] = clean(r.name._text) .. " | " .. clean(r.right and r.right._text or "") end end
local txt = table.concat(rows, "\n")
check("page : classements puis tes hauts faits", txt:find("1. Orizine | 300 pts", 1, true) and txt:find("Niveau 60 | 10 pts", 1, true) ~= nil, txt)
check("page : ta place dans la guilde, dans la fiche", ns._HeroFrame:IsShown() and tostring(ns._HeroFrame.stats[1].value:GetText()):find("^%d") ~= nil, ns._HeroFrame.stats[1].value:GetText())
check("menu : titre Hauts faits", clean(hub.pageTitle._text):find("Hauts faits", 1, true) ~= nil, hub.pageTitle._text)

-- 6) Statistiques du serveur : ce qui est déjà fait compte (quêtes, argent ramassé, boss), même avant le module
check("statistique en texte : « 1 234 » = 1234", (function() STAT[98] = "1 234"; return ns.StatValue(98) == 1234 end)())
STAT[333] = "123|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t 45|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t"
check("argent : pièces d'or et d'argent lues", ns.StatValue(333) == 1234500, ns.StatValue(333))
STAT[63571] = "2"
local before = ns.AchievementCheck()
local ach = ns.ConfortChar().ach
check("1 234 quêtes : 50 à 1 000 obtenus, pas 1 500", ach[503] and ach[507] and not ach[508], before)
check("123 po ramassées : « Le fric, c'est chic » (100)", ach[1176] and not ach[1177])
check("boss d'un donjon de Forever tué : son haut fait", ach.d_lordaeron ~= nil)
alert = ns._AchievementAlert(); alert:Hide(); RunTimers(); while alert:IsShown() do alert:Hide(); RunTimers() end
-- Camp : la Horde ne voit pas ceux de l'Alliance
check("camp : Horde voit Loup-de-givre, pas Foudrepique", ns.AchForMe(byId[708]) and not ns.AchForMe(byId[709]))
-- Raid que le serveur ne compte pas : fin de rencontre réussie notée
FireEvent("ENCOUNTER_END", 672, "Ragnaros", 9, 40, 1); RunTimers()
check("Ragnaros vaincu : Cœur du Magma", ns.ConfortChar().ach[686] ~= nil)
while alert:IsShown() do alert:Hide(); RunTimers() end

-- 7) Section « Hauts faits » dans le menu du personnage
local secs = {}
for _, s in ipairs(ns._HubSections()) do secs[#secs + 1] = s.label end
check("pas de section Hauts faits en haut de la fenêtre", table.concat(secs, " | "):find("Hauts faits", 1, true) == nil, table.concat(secs, " | "))
ns:ShowHub("achievements")
check("catégories dans la page, pas dans la liste de gauche", hub.navButtons["ach:cat:general"] == nil and hub.subject[1] == "progress" and hub.navButtons.achievements.bar:IsShown())
check("ouverte sur le résumé, dans le menu du personnage", hub.page == "achievements" and hub.secView == "ach:summary" and hub.navButtons.achievements ~= nil and hub.side == "perso")
-- La fenêtre d'origine (19/12/2026 : « c'était comme ceci dans le temps ») : catégories, résumé, parchemins
local function panel() return clean(ns._AchPanelText()) end
local sum = panel()
check("résumé : points, catégories à gauche, récents, aperçu", sum:find("points | ", 1, true) and sum:find("cat | Résumé | choisie", 1, true) and sum:find("cat | Joueur contre Joueur", 1, true)
  and sum:find("titre | Hauts faits récents", 1, true) and sum:find("récent | ", 1, true) and sum:find("barre | Hauts faits obtenus | ", 1, true) and sum:find("barre | Quêtes | ", 1, true), sum)
check("fenêtre d'origine : la liste de la page est cachée", not hub.scroll:IsShown() and ns._AchPanel():IsShown())
ns:ShowHub("ach:cat:jcj")
local pvp = panel()
check("JcJ : sous-catégories dépliées sous la catégorie choisie", pvp:find("cat | Joueur contre Joueur | choisie", 1, true) and pvp:find("cat | Vallée d'Alterac", 1, true) and pvp:find("cat | Îles des Sombrelances", 1, true), pvp)
check("JcJ : obtenu avec sa date et ses points", pvp:find("haut fait | 500 victoires honorables | %d%d/%d%d/%d%d | 10") ~= nil, pvp)
-- un clic déplie : sa barre d'avancement
local thousand
for _, b in ipairs(ns._AchPanel().pool) do if b:IsShown() and b.a and b.a.name == "1 000 victoires honorables" then thousand = b end end
check("à faire : signe + pour déplier", thousand ~= nil and thousand.canOpen)
if thousand then thousand._scripts.OnClick(thousand, "LeftButton") end
check("déplié : avancement compté", panel():find("haut fait | 1 000 victoires honorables |  | 10 | 600 / 1 000", 1, true) ~= nil, panel())
ns:ShowHub("ach:cat:jcj:av")
check("sous-catégorie : la Vallée d'Alterac seule", panel():find("cat | Vallée d'Alterac | choisie", 1, true) and not panel():find("500 victoires honorables", 1, true), panel())
ns:ShowHub("ach:cat:donjons")
check("donjons : boss de fin de Forever", panel():find("haut fait | Ruines de Lordaeron | %d%d/") ~= nil, panel())
ns:ShowHub("ach:cat:exploration")
local ek
for _, b in ipairs(ns._AchPanel().pool) do if b:IsShown() and b.a and b.a.t == "all" then ek = b end end
if ek then ek._scripts.OnClick(ek, "LeftButton") end
check("méta : chaque haut fait demandé, coché quand fait", ek ~= nil and panel():find("  critère | ", 1, true) ~= nil, panel())
ns:ShowHub("ach:forgever")
check("étapes FORGEVER à part", panel():find("haut fait | Fortune | %d%d/") ~= nil, panel())
ns:ShowHub("ach:rank")
check("classements dans la fenêtre", panel():find("titre | Classement de la guilde", 1, true) ~= nil, panel())
-- Statistiques du serveur : onglet du bas, catégories du jeu, une ligne par statistique
local STATCATS = { [130] = { "Personnage", -1 }, [140] = { "Richesse", 130 }, [141] = { "Combat", -1 } }
GetStatisticsCategoryList = function() return { 130, 140, 141 } end
GetCategoryInfo = function(id) local c = STATCATS[id]; if c then return c[1], c[2], 0 end end
local STATLIST = { [130] = { { 60, "Morts" } }, [140] = { { 333, "Or ramassé en butin" }, { 334, "Or le plus élevé" } }, [141] = { { 70, "Dégâts infligés" } } }
local oldNum, oldInfo = GetCategoryNumAchievements, GetAchievementInfo
GetCategoryNumAchievements = function(cat) return STATLIST[cat] and #STATLIST[cat] or 0 end
GetAchievementInfo = function(cat, i) local x = STATLIST[cat] and STATLIST[cat][i]; if x then return x[1], x[2] end if oldInfo then return oldInfo(cat, i) end end
STAT[60] = "12"
ns:ShowHub("ach:stats")
local st = panel()
check("statistiques : catégories du jeu, sous-catégories sous celle choisie", st:find("cat | Personnage | choisie", 1, true) and st:find("cat | Richesse", 1, true) and st:find("cat | Combat", 1, true), st)
check("statistiques : valeurs du serveur, et celles de la sous-catégorie sous son titre", st:find("stat | Morts | 12", 1, true) and st:find("en-tête | Richesse", 1, true) and st:find("stat | Or le plus élevé | --", 1, true), st)
check("onglets du bas : Hauts faits et Statistiques", st:find("onglet | Hauts faits", 1, true) and st:find("onglet | Statistiques", 1, true), st)
ns:ShowHub("ach:stats:141")
check("statistiques : autre catégorie", panel():find("stat | Dégâts infligés", 1, true) and not panel():find("Morts", 1, true), panel())
GetCategoryNumAchievements, GetAchievementInfo = oldNum, oldInfo

-- Liens dans la discussion : Maj + clic écrit le nom ; reçu, il devient un lien ; un clic montre la fiche
local inserted
ns.InsertLink = function(t) inserted = t; return true end
local shift = false
IsShiftKeyDown = function() return shift end
ns:ShowHub("ach:cat:jcj")
local b500
for _, b in ipairs(ns._AchPanel().pool) do if b:IsShown() and b.a and b.a.name == "500 victoires honorables" then b500 = b end end
shift = true; b500._scripts.OnClick(b500, "LeftButton"); shift = false
check("Maj + clic : « [Haut fait : Nom] » dans ta discussion", inserted == "[Haut fait : 500 victoires honorables]", inserted)
local _, linked = ns._AchChatFilter(nil, "CHAT_MSG_GUILD", "Regarde [Haut fait : 500 victoires honorables] !", "Zelina")
check("message reçu : lien jaune de l'addon", linked and linked:find("|Haddon:FORGEVER:ach:%d+|h%[500 victoires honorables%]|h") ~= nil, linked)
local _, en = ns._AchChatFilter(nil, "CHAT_MSG_GUILD", "gz [Achievement: Level 60]", "Bob")
check("message en anglais : reconnu aussi", en and en:find("[Niveau 60]", 1, true) ~= nil, en)
check("texte sans haut fait : laissé tel quel", ns._AchChatFilter(nil, "CHAT_MSG_SAY", "[Quelque chose] et |cff|Hitem:1|h[Épée]|h|r", "Bob") == false)
local tipLines = {}
ItemRefTooltip = CreateFrame("GameTooltip", "ItemRefTooltip", UIParent)
ItemRefTooltip.AddLine = function(_, t) tipLines[#tipLines + 1] = clean(t) end
ItemRefTooltip.AddDoubleLine = function(_, a, b) tipLines[#tipLines + 1] = clean(a) .. " · " .. clean(b) end
ns._AchOnLink(nil, linked:match("|H(addon:FORGEVER:ach:[^|]+)|h"), "", "LeftButton")
local tip = table.concat(tipLines, "\n")
check("clic sur le lien : la fiche et où tu en es", tip:find("500 victoires honorables", 1, true) and tip:find("Obtenu le", 1, true), tip)

-- Suivi à l'écran : « Suivre » sur un haut fait à faire, fenêtre à l'écran, retiré une fois obtenu
local thou
for _, b in ipairs(ns._AchPanel().pool) do if b:IsShown() and b.a and b.a.name == "1 000 victoires honorables" then thou = b end end
check("« Suivre » sur un haut fait à faire, pas sur un obtenu", thou and thou.track:IsShown() and not b500.track:IsShown())
thou.track:SetChecked(true); thou.track._scripts.OnClick(thou.track, "LeftButton")
local tr = ns._AchTracker()
check("suivi : fenêtre à l'écran avec l'avancement", tr and tr:IsShown() and clean(tr.entries[1].name._text) == "1 000 victoires honorables" and clean(tr.entries[1].lines._text):find("600 / 1 000", 1, true), tr and tr.entries[1] and tr.entries[1].lines._text)
tr.entries[1]._scripts.OnClick(tr.entries[1], "RightButton")
check("clic droit : plus suivi, fenêtre cachée", not ns.AchIsTracked(thou.a.id) and not tr:IsShown())
ns.AchTrack(thou.a.id, true)
HK = 1200; ns.AchievementCheck(); RunTimers()
check("obtenu : quitte le suivi", not ns.AchIsTracked(thou.a.id) and not tr:IsShown())
while ns._AchievementAlert() and ns._AchievementAlert():IsShown() do ns._AchievementAlert():Hide(); RunTimers() end

ns:ShowHub("home")
check("autre page : fenêtre des hauts faits cachée", not ns._AchPanel():IsShown())
ns:ShowHub("ach:summary")
-- Coupés : la page le dit, un bouton les allume
local was = ns:Confort("achievements")
ns:SetConfort("achievements", false)
ns:ShowHub("ach:summary")
check("coupés : message et bouton pour allumer", clean(hub.free._text):find("coupés", 1, true) ~= nil and clean(hub.toolButtons[1].text._text) == "Allumer les hauts faits", hub.free._text)
hub.toolButtons[1]._scripts.OnClick(hub.toolButtons[1], "LeftButton")
check("un clic : allumés", ns:Confort("achievements") == true)
ns:SetConfort("achievements", was)
ns:ShowHub("home")
check("retour à l'accueil : entrée éteinte", hub.navButtons.home.bar:IsShown() and not hub.navButtons.achievements.bar:IsShown() and hub.side == "perso")
-- Pas encore sur Forever : faction « pas encore dans Forever » (Hydraxiens) à venir, hors du total ; une ouverte compte
check("Hydraxiens : à venir, hors du total", ns.AchSoon(byId[955]) and not ns.AchSoon(byId[946]))
-- Accès des raids (23/12/2026) : Cœur du Magma, Aile noire et Naxxramas pas encore ouverts, Onyxia si ; ouverts le jour venu
do
  local real = ns.InstanceOpen
  local open = { [2159] = true }
  ns.InstanceOpen = function(_, z) return open[z] or false end
  check("accès des raids fermés : à venir", ns.AchSoon(byId.att_mc) and ns.AchSoon(byId.att_bwl) and ns.AchSoon(byId.att_naxx))
  check("Onyxia, ouverte : à faire", not ns.AchSoon(byId.att_ony))
  local _, _, all = ns.AchievementTotals(); open[2677] = true
  local _, _, all2 = ns.AchievementTotals()
  check("raid ouvert : revient à faire, et compte", not ns.AchSoon(byId.att_bwl) and all2 > all, all .. " " .. all2)
  ns.InstanceOpen = real
  check("vraies données : Naxxramas à venir", ns.AchSoon(byId.att_naxx) and true)
end
-- (27/12/2026, « background haut fait avec ce thème ») Le parchemin du grimoire du jeu derrière les hauts faits
do
  local pn = ns._AchPanel()
  check("client sans ce dessin : l'ancien fond reste, textes clairs", pn.paper == false and pn.cats.bg:IsShown() and pn.content.bg:IsShown() and not pn.cats.paper:IsShown())
  local ATLAS, FAIL = {}, nil
  C_Texture = C_Texture or {}
  local old = C_Texture.GetAtlasInfo
  C_Texture.GetAtlasInfo = function(name) if name:find("^spellbook%-Page") and name ~= FAIL then ATLAS[name] = true; return { width = 512, height = 512 } end return old and old(name) or nil end
  local made = ns._AchBuild()
  check("les deux pages du grimoire sont demandées au jeu", ATLAS["spellbook-Page-Left-C60"] and ATLAS["spellbook-Page-Right-C60"])
  check("le parchemin remplace l'ancien fond, à gauche et à droite", made.paper ~= false and made.cats.paper:IsShown() and made.content.paper:IsShown() and not made.cats.bg:IsShown() and not made.content.bg:IsShown() and not made.lift:IsShown())
  FAIL = "spellbook-Page-Right-C60"
  local half = ns._AchBuild()
  check("une seule des deux pages connue : l'ancien fond partout, pas de mélange", half.paper == false and half.cats.bg:IsShown() and not half.cats.paper:IsShown() and half.content.bg:IsShown())
  C_Texture.GetAtlasInfo = old
end

print(fails == 0 and "OK" or "")
-- Onglet sur la fiche de personnage, sous « Statistiques » (21/12/2026)
do
  local real = CreateFrame
  CreateFrame = function(kind, name, parent, tpl, ...)
    local b = real(kind, name, parent, tpl, ...)
    b.SetFrameStrata = function(self, v) self._strata = v end; b.SetFrameLevel = function(self, v) self._lv = v end
    if tpl == "LargeSideTabButtonTemplate" then
      b.Icon = b:CreateTexture(); b.SetFillToInterior = function() end; b.SetChecked = function() end
      b.SetCustomOnMouseUpHandler = function(self, fn) self.up = fn end; b.SetPoint = function(self, _, rel) self.rel = rel end
    end
    return b
  end
  CharacterFrame = real("Frame"); CharacterFrame.ModeTabs = real("Frame", nil, CharacterFrame)
  local t1, t2, t3 = real("Frame"), real("Frame"), real("Frame"); t1:Show(); t2:Show(); t3:Hide()
  CharacterFrame.ModeTabs.Tabs = { t1, t2, t3 }
  ns:SetConfort("achTab", false); ns:SetConfort("achTab", true); RunTimers()
  local b = ns._AchCharTab
  local hooks = {}
  for _, k in ipairs({ "OnModeTabClicked", "ShowSubFrame", "RefreshDisplay" }) do CharacterFrame[k] = function() end end
  local HS = hooksecurefunc
  hooksecurefunc = function(o, k, fn) if o == CharacterFrame then hooks[k] = fn else return HS(o, k, fn) end end
  t2.SelectedTexture = t2:CreateTexture(); t2.SelectedTexture:Show()
  CharacterFrame.RightPaneHost = real("Frame"); CharacterFrame.TitleContainer = { TitleText = CharacterFrame:CreateFontString() }
  CharacterFrame.TitleContainer.TitleText:SetText("Champion"); CharacterFrame:Show()
  check("fiche de personnage : onglet sous le dernier onglet montré", type(b) == "table" and b:IsShown() and b.rel == t2, tostring(b.rel) .. " " .. tostring(t1:IsShown()) .. tostring(t2:IsShown()) .. tostring(t3:IsShown()) .. " " .. tostring(b:IsShown()))
  WFOHubFrame:Hide(); b.up(b, "LeftButton", true)
  local p = ns._AchPanel(true)
  local tt = CharacterFrame.TitleContainer.TitleText
  check("au-dessus de ce que le jeu met en couche haute (niveau, statistiques, compétences)", p._strata == "HIGH" and p._lv > 520 and p:GetParent().top._strata == "HIGH" and p:GetParent().top._lv > 520)
  check("un clic : les hauts faits dans la fenêtre du personnage, pas dans FORGEVER", ns.AchCharShown() and p:IsShown() and not WFOHubFrame:IsShown())
  check("son titre et son onglet le disent", clean(tt:GetText()) == "Hauts faits" and not t2.SelectedTexture:IsShown())
  local cat
  for _, c in ipairs(p.cats.buttons) do if c:IsShown() and c.view:find("^ach:cat:") then cat = c break end end
  cat:GetScript("OnClick")(cat)
  check("une catégorie : on y reste, ses hauts faits dépliables", not WFOHubFrame:IsShown() and p.pool[1] and p.pool[1]:IsShown() and #p.tabs == 0)
  hooks.RefreshDisplay(); check("la fenêtre du jeu se redessine : toujours là", ns.AchCharShown())
  hooks.OnModeTabClicked(); check("un autre onglet : la page du jeu revient telle quelle", not ns.AchCharShown() and tt:GetText() == "Champion" and t2.SelectedTexture:IsShown())
  b.up(b, "LeftButton", true); b.up(b, "LeftButton", true); check("un autre clic : refermés", not ns.AchCharShown())
  hooksecurefunc = HS
  ns:SetConfort("achTab", false); check("option coupée : plus d'onglet", not b:IsShown())
  ns:SetConfort("achTab", true); check("rallumée", b:IsShown())
  CreateFrame = real
end
if fails > 0 then error(fails .. " échec(s)") end
