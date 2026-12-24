-- Confort, infobulles et cadres (ConfortInfobulles.lua, ConfortCadres.lua) : chaque aide fait ce qu'elle annonce quand elle
-- est active, rien quand elle est éteinte, rien en combat sur les réglages du jeu, et ne lit jamais une valeur secrète.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
NOW = 1000
function GetTime() return NOW end
COMBAT = false
InCombatLockdown = function() return COMBAT end
local SECRET = setmetatable({}, { __tostring = function() error("valeur secrète lue") end, __concat = function() error("valeur secrète lue") end })
issecretvalue = function(v) return v == SECRET end
local CVARS = { alwaysCompareItems = "1", displayFreeBagSlots = "0", raidFramesDisplayClassColor = "0", raidFramesDisplayPowerBars = "0",
  SoftTargetInteract = "1", SoftTargetIconGameObject = "0", SoftTargetInteractRange = "10", SoftTargetInteractArc = "0",
  SoftTargetInteractOnlyInRange = "1", SoftTargetNameplateInteract = "0", GamePadEnable = "1" }
C_CVar = { GetCVar = function(n) return CVARS[n] end, GetCVarBool = function(n) return CVARS[n] == "1" end,
  SetCVar = function(n, v) assert(not COMBAT, "réglage du jeu changé en combat : " .. n); CVARS[n] = tostring(v) return true end }
hooksecurefunc = function(a, b, c)
  if type(a) == "string" then local old = _G[a]; _G[a] = function(...) local r = old(...); b(...); return r end
  else local old = a[b]; a[b] = function(...) local r = old(...); c(...); return r end end
end
-- Infobulles du jeu : fonctions branchées, par sorte
local POST, PRE = {}, {}
TooltipDataProcessor = { AllTypes = "ALL",
  AddTooltipPostCall = function(kind, fn) POST[kind] = POST[kind] or {}; table.insert(POST[kind], fn) end,
  AddLinePreCall = function(kind, fn) PRE[kind] = PRE[kind] or {}; table.insert(PRE[kind], fn) end }
-- Infobulle imitée : ses lignes sont lues et changées comme en jeu (NomTextLeft1, 2…)
local function fakeTip(name)
  local t = { n = 0, left = {}, right = {}, scripts = {}, shown = false }
  local function put(i, text)
    local fs = { GetText = function(s) return s.text end, SetText = function(s, x) s.text = x end, text = text }
    t.left[i] = fs; _G[name .. "TextLeft" .. i] = fs
  end
  function t:GetName() return name end
  function t:NumLines() return self.n end
  function t:AddLine(text) self.n = self.n + 1; put(self.n, text) end
  function t:AddDoubleLine(l, r) self.n = self.n + 1; put(self.n, l); self.right[self.n] = r end
  function t:ClearLines() for i = 1, self.n do _G[name .. "TextLeft" .. i] = nil end; self.n, self.left, self.right = 0, {}, {}; self:run("OnTooltipCleared") end
  function t:HookScript(k, fn) self.scripts[k] = self.scripts[k] or {}; table.insert(self.scripts[k], fn) end
  function t:run(k) for _, fn in ipairs(self.scripts[k] or {}) do fn(self) end end
  function t:Show() local was = self.shown; self.shown = true; if not was then self:run("OnShow") end end
  function t:Hide() self.shown = false; self:run("OnHide") end
  function t:IsShown() return self.shown end
  function t:FadeOut() self.fading = true end
  function t:SetOwner() end
  function t:ClearAllPoints() self.point = nil end
  function t:SetPoint(...) self.point = { ... } end
  function t:text() local o = {} for i = 1, self.n do o[i] = tostring(self.left[i].text) .. (self.right[i] and (" = " .. tostring(self.right[i])) or "") end return table.concat(o, "\n") end
  return t
end
GameTooltip = fakeTip("GameTooltip")
GameTooltip_SetDefaultAnchor = function(tt) tt.point = { "BOTTOMRIGHT", "écran" } end
PaperDollItemSlotButton_Update = function(btn) btn.Count:SetText("*") end
UnitFrameHealthBar_Update = function() end
ns = LoadAddon("FORGEVER")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function has(t, s) return tostring(t):find(s, 1, true) ~= nil end
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()

-- Tout ce qui est éteint au départ n'a rien branché
check("éteint au départ : rien de branché sur les lignes d'infobulle", PRE.ALL == nil)
check("réglages du jeu intacts", CVARS.SoftTargetInteract == "1" and CVARS.alwaysCompareItems == "1" and CVARS.displayFreeBagSlots == "0")

---------------------------------------------------------------------------
-- Bonus verts raccourcis
---------------------------------------------------------------------------
local short = ns._ConfortShort
for _, x in ipairs({
  { "fr", "Équipé : Augmente de 1 % vos chances de toucher.", "+1 % Toucher" },
  { "fr", "Équipé\194\160: augmente vos chances de toucher de 1.0%.", "+1 % Toucher" },
  { "fr", "Équipé\194\160: augmente vos chances de coup critique de 0.5%.", "+0,5 % Coup critique" },
  { "fr", "Équiper\194\160: Défense augmentée de +13.", "+13 Défense" },
  { "fr", "Équiper\194\160: +42 de puissance d\226\128\153attaque.", "+42 Puissance d'attaque" },
  { "fr", "Équipé : augmente les dégâts des sorts et effets magiques d\226\128\153ombre d\226\128\153un maximum de 14.", "+14 Dégâts d'ombre" },
  { "fr", "Équipé : augmente les soins d\226\128\153un maximum de 22 et les dégâts d\226\128\153un maximum de 8 pour tous les sorts et effets magiques.", "+22 Soins, +8 Dégâts des sorts" },
  { "fr", "Rend +4 points de mana toutes les 5 secondes.", "+4 Mana toutes les 5 s" },
  { "fr", "Augmente la valeur de blocage du bouclier de +24.", "+24 Valeur de blocage" },
  { "en", "Equip: Improves your chance to hit by 1.0%.", "+1% Hit" },
  { "en", "Equip: Increased Two-Handed Swords +7.", "+7 Two-Handed Swords" },
  { "en", "Equip: Increases damage done by Shadow spells and effects by up to 14.", "+14 Shadow Spell Damage" },
}) do check("court : " .. x[3], short(x[2], x[1]) == x[3], short(x[2], x[1])) end
check("texte inconnu : laissé", short("Équipé : Immunisé au désarmement.", "fr") == nil)
check("effet de groupe : laissé", short("Équipé : Rend 11 points de mana toutes les 5 secondes à tous les membres du groupe situés à moins de 30 mètres.", "fr") == nil)
check("sans « Équipé : » et pas écrit ainsi par le jeu : laissé", short("+42 de puissance d'attaque.", "fr") == nil)

GetLocale = function() return "frFR" end
local function itemTip(tt, link, ...)
  tt:ClearLines(); tt._link = link
  for _, l in ipairs({ ... }) do tt:AddLine(l) end
  for _, fn in ipairs(POST[0] or {}) do fn(tt) end
end
TooltipUtil.GetDisplayedItem = function(t) return nil, t._link end
local HIT = "Équipé : Augmente de 1 % vos chances de toucher."
itemTip(GameTooltip, nil, "Anneau", HIT)
check("bonus courts éteints : texte du jeu", has(GameTooltip:text(), HIT))
ns:SetConfort("shortStats", true)
itemTip(GameTooltip, nil, "Anneau", HIT)
check("bonus courts : ligne remplacée", GameTooltip.left[2].text == "+1 % Toucher", GameTooltip:text())
itemTip(GameTooltip, nil, "Anneau", SECRET, HIT)
check("ligne secrète : laissée, les autres raccourcies", GameTooltip.left[2].text == SECRET and GameTooltip.left[3].text == "+1 % Toucher")
local other = fakeTip("AutreAddonScan")
itemTip(other, nil, "Anneau", HIT)
check("infobulle cachée d'un autre addon : vrai texte gardé", other.left[2].text == HIT)
GetLocale = function() return "deDE" end
itemTip(GameTooltip, nil, "Anneau", HIT)
check("client dans une autre langue : rien de changé", GameTooltip.left[2].text == HIT)
GetLocale = function() return "frFR" end
ns:SetConfort("shortStats", false)
itemTip(GameTooltip, nil, "Anneau", HIT)
check("bonus courts éteints à nouveau : texte du jeu", GameTooltip.left[2].text == HIT)

---------------------------------------------------------------------------
-- Apparence non collectée
---------------------------------------------------------------------------
TRANSMOGRIFY_TOOLTIP_APPEARANCE_UNKNOWN = "Vous n'avez pas collecté cette apparence"
ns:SetConfort("hideAppearance", true)
local hide = PRE.ALL and PRE.ALL[1]
check("apparence : ligne du jeu retirée", hide and hide(GameTooltip, { leftText = TRANSMOGRIFY_TOOLTIP_APPEARANCE_UNKNOWN }) == true)
check("apparence : les autres lignes restent", not hide(GameTooltip, { leftText = "Armure : 12" }) and not hide(GameTooltip, {}))
check("apparence : texte secret laissé", not hide(GameTooltip, { leftText = SECRET }))
ns:SetConfort("hideAppearance", false)
check("apparence éteinte : ligne gardée", not hide(GameTooltip, { leftText = TRANSMOGRIFY_TOOLTIP_APPEARANCE_UNKNOWN }))

---------------------------------------------------------------------------
-- Désenchantement et recettes
---------------------------------------------------------------------------
local ITEM = { [101] = { 2, 57, "INVTYPE_CHEST", 4 }, [102] = { 2, 57, "INVTYPE_WEAPON", 2 }, [103] = { 3, 60, "INVTYPE_HEAD", 4 }, [104] = { 1, 20, "INVTYPE_HEAD", 4 },
  [105] = { 2, 20, "INVTYPE_TABARD", 4 }, [106] = { 4, 75, "INVTYPE_HEAD", 4 }, [107] = { 2, 12, "INVTYPE_CHEST", 4 },
  [11288] = { 2, 22, "INVTYPE_RANGEDRIGHT", 2 }, [249144] = { 3, 50, "INVTYPE_RANGEDRIGHT", 2 } } -- (baguettes d'enchanteur)
local RECIPES = {}
local oldInstant = C_Item.GetItemInfoInstant
C_Item.GetItemInfo = function(l)
  local i = ITEM[tonumber(l) or tonumber(tostring(l):match("item:(%d+)"))]
  if i then return "Objet", l, i[1], i[2], 50, "", "", 1, i[3], 0, 5000, i[4] end -- (un prix marchand : sans lui, pas de désenchantement)
end
C_Item.GetItemInfoInstant = function(l)
  local id = tonumber(l) or tonumber(tostring(l):match("item:(%d+)"))
  if RECIPES[id] then return id, "Recette", "", "", 0, 9, 8 end
  return oldInstant(l)
end
local PRICE = { [16204] = 1000, [16203] = 40000, [14344] = 100000 }
ns.AHPrice = function(_, id) return PRICE[id] end
local a, w = ns.DisenchantParts(2, 57, false), ns.DisenchantParts(2, 57, true)
check("armure verte : surtout de la poussière", a[1][1] == 16204 and a[1][2] == 0.75)
check("arme verte : surtout une essence", w[1][1] == 16203 and w[1][2] == 0.75)
for q = 2, 4 do for ilvl = 5, 90, 5 do for _, wp in ipairs({ false, true }) do
  local sum = 0
  for _, p in ipairs(ns.DisenchantParts(q, ilvl, wp) or {}) do sum = sum + p[2]; if not (p[1] and p[3] <= p[4]) then sum = 99 end end
  if math.abs(sum - 1) > 0.001 then check("chances qui font 100 %", false, q .. "/" .. ilvl .. " = " .. sum) end
end end end
check("gris, blanc : rien à désenchanter", ns.DisenchantParts(1, 20, false) == nil)
-- (24/12/2026) tables relues sur warcraft.wiki.gg
do
  local function of(q, il, wp) local t = {}; for _, p in ipairs(ns.DisenchantParts(q, il, wp) or {}) do t[p[1]] = p end; return t end
  local near = function(a, b) return a and math.abs(a - b) < 1e-9 end
  local g = of(2, 23, false)
  check("armure verte 21-25 : 75 % poussière, 15 % essence, 10 % éclat", near(g[10940][2], 0.75) and near(g[10998][2], 0.15) and near(g[10978][2], 0.10))
  g = of(2, 23, true)
  -- (WoW Forever : l'essence de magie supérieure, jamais l'astrale ; test_desenchant.lua)
  check("arme verte 21-25 : 75 % essence, 15 % poussière, 10 % éclat", near(g[10939][2], 0.75) and near(g[10940][2], 0.15) and near(g[10978][2], 0.10) and not g[10998])
  g = of(2, 53, true)
  check("arme verte 51-55 : 22 % poussière, 3 % éclat", near(g[16202][2], 0.75) and near(g[11176][2], 0.22) and near(g[14343][2], 0.03))
  g = of(2, 53, false)
  check("armure verte 51-55 : 75 / 20 / 5", near(g[11176][2], 0.75) and near(g[16202][2], 0.20) and near(g[14343][2], 0.05))
  g = of(2, 12, true)
  check("arme verte de bas niveau : 80 / 20, sans éclat", near(g[10938][2], 0.8) and near(g[10940][2], 0.2))
  g = of(4, 53, false)
  check("épique 51-55 : petits éclats brillants, 2 à 4", g[14343] and g[14343][3] == 2 and g[14343][4] == 4 and not g[14344])
  g = of(4, 58, false); check("épique 56-60 : un cristal de nexus", g[20725] and g[20725][4] == 1)
  g = of(3, 53, false); check("bleu 51-55 : un petit éclat brillant", near(g[14343][2], 1))
end
local total, missing = ns:DisenchantValue(a)
check("valeur moyenne : chances × quantités × tes prix", math.abs(total - (1000 * 0.75 * 1.5 + 40000 * 0.2 * 1.5 + 100000 * 0.05)) < 1 and not missing, total)

itemTip(GameTooltip, LINK(101), "Robe")
check("désenchantement éteint : rien", not has(GameTooltip:text(), "Désenchantement"))
ns:SetConfort("deValue", true)
itemTip(GameTooltip, LINK(101), "Robe")
check("valeur du désenchantement affichée", has(GameTooltip:text(), "Désenchantement = environ "), GameTooltip:text())
check("sans la liste des composants", not has(GameTooltip:text(), "75 %"))
check("sous le titre FORGEVER", has(GameTooltip:text(), "FORGEVER"))
ns:SetConfort("deMats", true)
itemTip(GameTooltip, LINK(101), "Robe")
check("composants et chances affichés", has(GameTooltip:text(), "×1-2 = 75 %") and has(GameTooltip:text(), "×1 = 5 %"), GameTooltip:text())
itemTip(GameTooltip, LINK(106), "Tiare")
-- (épique dès 56 sur Forever : cristal à 80 %, sinon de grands éclats ; le cristal n'a pas de prix ici)
check("un composant sans prix : « au moins », et les chances", has(GameTooltip:text(), "au moins") and not has(GameTooltip:text(), "environ") and has(GameTooltip:text(), "80 %") and has(GameTooltip:text(), "mal connues"), GameTooltip:text())
PRICE[14344] = nil
itemTip(GameTooltip, LINK(101), "Robe")
check("un prix manque : « au moins »", has(GameTooltip:text(), "au moins"), GameTooltip:text())
itemTip(GameTooltip, LINK(105), "Tabard"); check("tabard : rien", not has(GameTooltip:text(), "Désenchantement"))
-- (24/12/2026) les baguettes fabriquées par les enchanteurs ne se désenchantent pas
itemTip(GameTooltip, LINK(11288), "Baguette"); check("baguette d'enchanteur : rien", not has(GameTooltip:text(), "Désenchantement"), GameTooltip:text())
itemTip(GameTooltip, LINK(249144), "Baguette"); check("baguette d'enchanteur de WoW Forever : rien", not has(GameTooltip:text(), "Désenchantement"))
check("… ni valeur pour les bonnes affaires", ns:DisenchantOf(11288) == nil and ns:DisenchantOf(LINK(249144)) == nil and ns:DisenchantOf(102) ~= nil)
itemTip(GameTooltip, LINK(104), "Coiffe"); check("objet commun : rien", not has(GameTooltip:text(), "Désenchantement"))
local cmp = fakeTip("ShoppingTooltip1"); ShoppingTooltip1 = cmp
itemTip(cmp, LINK(101), "Robe"); check("infobulle de comparaison : pas de ligne en plus", not has(cmp:text(), "Désenchantement"), cmp:text())
ns:SetConfort("deValue", false); ns:SetConfort("deMats", false)

-- Recettes : une recette à lire de la couture (camp neutre) et son sort
local book, spell
for _, raw in ipairs(ns.RECIPES[165]) do
  local s, b = raw:match("^(%d+)|%d*|%d*|(%d+)|")
  if b and ns:RecipeBySpell(tonumber(s)) then spell, book = tonumber(s), tonumber(b); break end
end
check("une recette à lire trouvée dans les données", book ~= nil)
RECIPES[book] = true
local known, alts, guild = false, {}, {}
ns.RecipeKnown = function() return known end
ns.RecipeAlts = function() return alts end
ns.RecipeKnowers = function() return guild end
ns.IsMyCharName = function(_, n) return n == "Drakotan" end
itemTip(GameTooltip, LINK(book), "Patron")
check("recette : personne ne la connaît", has(GameTooltip:text(), "aucun de tes personnages") and has(GameTooltip:text(), "aucun artisan connu"), GameTooltip:text())
known, alts, guild = true, { "Boris" }, { "Drakotan", "Zoé", "Anna", "Luc", "Marc" }
itemTip(GameTooltip, LINK(book), "Patron")
check("recette : toi et tes personnages", has(GameTooltip:text(), "toi, Boris"), GameTooltip:text())
check("recette : la guilde sans toi, trois noms puis le reste", has(GameTooltip:text(), "Anna, Luc, Marc +1"), GameTooltip:text())
ns:SetConfort("recipeTip", false)
itemTip(GameTooltip, LINK(book), "Patron")
check("recette éteinte : rien", not has(GameTooltip:text(), "Recette connue"))
ns:SetConfort("recipeTip", true)
itemTip(GameTooltip, LINK(101), "Robe"); check("objet qui n'est pas une recette : rien", not has(GameTooltip:text(), "Recette connue"))

---------------------------------------------------------------------------
-- Herbes et filons
---------------------------------------------------------------------------
check("noms français et anglais reconnus", ns._ConfortNode("Filon de cuivre") == 186 and select(2, ns._ConfortNode("Églantine")) == 70 and ns._ConfortNode("Copper Vein") == 186)
check("autre objet du décor : inconnu", ns._ConfortNode("Boîte aux lettres") == nil)
ns.MyProfessionRanks = function() return { [186] = 132 } end
local function worldTip(text) GameTooltip:Hide(); GameTooltip:ClearLines(); GameTooltip:AddLine(text); GameTooltip:Show() end
worldTip("Gisement de mithril")
check("filon : compétence et la tienne", has(GameTooltip:text(), "Minage 175 = la tienne : 132"), GameTooltip:text())
GameTooltip:Show(); check("une seule fois par infobulle", GameTooltip.n == 2, GameTooltip.n)
worldTip("Feuillargent"); check("métier pas appris : seulement la compétence", GameTooltip:text() == "Feuillargent\nHerboristerie 1", GameTooltip:text())
worldTip(SECRET); check("texte secret (minicarte) : rien", GameTooltip.n == 1)
ns:SetConfort("nodeSkillTip", false); worldTip("Gisement de mithril"); check("éteint : rien", GameTooltip.n == 1)

---------------------------------------------------------------------------
-- Cible des joueurs
---------------------------------------------------------------------------
local U = { mouseover = { name = "Anna", player = true, class = "PRIEST" }, mouseovertarget = { name = "Sanglier" }, player = { name = "Drakotan", player = true, class = "HUNTER" } }
UnitExists = function(u) return U[u] ~= nil end
UnitIsPlayer = function(u) return U[u] and U[u].player or false end
UnitName = function(u) return U[u] and U[u].name end
UnitClass = function(u) return "x", U[u] and U[u].class end
UnitIsUnit = function(x, y) return U[x] == U[y] end
UnitGUID = function() return nil end
local function unitTip() GameTooltip:ClearLines(); GameTooltip:AddLine("Anna"); for _, fn in ipairs(POST[2] or {}) do fn(GameTooltip, {}) end end
unitTip(); check("cible éteinte : rien", not has(GameTooltip:text(), "Cible"))
ns:SetConfort("unitTarget", true)
unitTip(); check("cible d'un joueur affichée", has(GameTooltip:text(), "Cible = Sanglier"), GameTooltip:text())
do -- le jeu écrit déjà sa ligne « Cible : … » : pas de doublon (18/12/2026)
  GameTooltip:ClearLines(); GameTooltip:AddLine("Anna"); GameTooltip:AddLine("Cible : Sanglier")
  for _, fn in ipairs(POST[2] or {}) do fn(GameTooltip, {}) end
  check("ligne « Cible » du jeu déjà là : la nôtre ne s'ajoute pas", not has(GameTooltip:text(), "Cible = Sanglier"), GameTooltip:text())
end
U.mouseovertarget = U.player; unitTip(); check("c'est toi qu'il vise", has(GameTooltip:text(), "Cible = Toi"), GameTooltip:text())
U.mouseovertarget = { name = SECRET }; unitTip(); check("nom secret en combat : rien", not has(GameTooltip:text(), "Cible"))
U.mouseovertarget = nil; unitTip(); check("sans cible : rien", not has(GameTooltip:text(), "Cible"))
U.mouseovertarget, U.mouseover.player = U.player, false; unitTip(); check("monstre survolé : rien", not has(GameTooltip:text(), "Cible"))

---------------------------------------------------------------------------
-- Infobulle à la souris
---------------------------------------------------------------------------
local INSIDE, KIND = false, "none"
IsInInstance = function() return INSIDE, KIND end
GetCursorPosition = function() return 100, 200 end
UIParent.GetEffectiveScale = function() return 1 end
local function open() GameTooltip.fading = nil; GameTooltip_SetDefaultAnchor(GameTooltip); GameTooltip:Show(); return GameTooltip.point and GameTooltip.point[2] == ns._ConfortMouse and ns._ConfortMouse ~= nil end
check("éteinte : place du jeu", not open())
ns:SetConfort("tipMouse", true)
check("accrochée à la souris", open() and GameTooltip.point[1] == "TOPLEFT", GameTooltip.point and GameTooltip.point[1])
ns:SetConfort("tipMousePos", "TOP"); open(); check("au-dessus de la souris", GameTooltip.point[1] == "BOTTOM")
local moved = 0
ns._ConfortMouse.SetPoint = function() moved = moved + 1 end
ns._ConfortMouse._scripts.OnUpdate(ns._ConfortMouse, 0.1); check("suit la souris tant qu'elle est affichée", moved == 1)
GameTooltip:FadeOut(); ns._ConfortMouse._scripts.OnUpdate(ns._ConfortMouse, 0.1)
check("s'efface sur place, sans courir après la souris", moved == 1 and GameTooltip.shown)
open(); ns:SetConfort("tipMouseNoFade", true); GameTooltip:FadeOut(); check("sans fondu : fermée tout de suite", not GameTooltip.shown)
ns._ConfortMouse._scripts.OnUpdate(ns._ConfortMouse, 0.4); check("suivi arrêté une fois fermée", not ns._ConfortMouse._shown)
INSIDE, KIND = true, "party"; check("en donjon, permis au départ", open())
ns:SetConfort("tipMouseNoDungeon", true); check("pas en donjon", not open()); KIND = "raid"; check("pas en raid", not open())
KIND = "pvp"; check("champ de bataille : encore à la souris", open())
ns:SetConfort("tipMouseNoPvP", true); check("pas en champ de bataille", not open())
INSIDE = false; COMBAT = true; check("en combat, permis au départ", open())
ns:SetConfort("tipMouseNoCombat", true); check("pas en combat", not open()); COMBAT = false
ns:SetConfort("tipMouse", false); check("éteinte à nouveau : place du jeu", not open())

---------------------------------------------------------------------------
-- Réglages du jeu
---------------------------------------------------------------------------
-- 21/12/2026, « supprime ce qui est faisable dans les réglages du jeu » : plus aucune option qui ne fait que poser un
-- réglage du jeu (comparer avec Maj, places libres, cadres de raid, butin automatique, taille du texte, guilde, minicarte)
for _, k in ipairs({ "compareShift", "raidClass", "raidPower", "autoLoot", "chatFont", "guildDecline", "mmMove" }) do
  check("plus dans les réglages : " .. k, ns.ConfortRow(k) == nil)
end

---------------------------------------------------------------------------
-- Carquois
---------------------------------------------------------------------------
local CLASS = { [2512] = { 6, 2 }, [2516] = { 6, 3 }, [2101] = { 11, 2 }, [4500] = { 1, 0 } }
C_Item.GetItemInfoInstant = function(id) local c = CLASS[id]; if c then return id, "", "", "", 0, c[1], c[2] end end
C_Container.GetContainerNumSlots = function(b) return (b == 0 or b == 2) and 2 or 0 end
C_Container.GetContainerItemInfo = function(b, s)
  if b == 0 then return s == 1 and { itemID = 2512, stackCount = 150 } or { itemID = 2516, stackCount = 99 } end
  return s == 1 and { itemID = 2512, stackCount = 200 } or nil
end
local WORN = { [32] = 4500, [33] = 2101 }
GetInventoryItemID = function(_, slot) return WORN[slot] end
GetInventoryItemCount = function() return 200 end
for i = 0, 3 do
  _G["CharacterBag" .. i .. "Slot"] = { GetID = function() return 32 + i end, Count = { SetText = function(s, t) s.text = t end, Show = function(s) s.shown = true end, Hide = function(s) s.shown = false end } }
end
FireEvent("BAG_UPDATE_DELAYED"); RunTimers()
check("carquois : toutes les flèches des sacs, pas les balles", CharacterBag1Slot.Count.text == 350, CharacterBag1Slot.Count.text)
check("sac ordinaire : pas touché", CharacterBag0Slot.Count.text == nil)
PaperDollItemSlotButton_Update(CharacterBag1Slot); check("le jeu réécrit le bouton : le total revient", CharacterBag1Slot.Count.text == 350, CharacterBag1Slot.Count.text)
ns:SetConfort("quiverAmmo", false); check("éteint : le nombre du jeu", CharacterBag1Slot.Count.text == 200, CharacterBag1Slot.Count.text)
PaperDollItemSlotButton_Update(CharacterBag1Slot); check("éteint : le jeu garde la main", CharacterBag1Slot.Count.text == "*")

---------------------------------------------------------------------------
-- Couleurs de classe
---------------------------------------------------------------------------
RAID_CLASS_COLORS.PRIEST = { r = 1, g = 1, b = 1 }
RAID_CLASS_COLORS.MAGE = { r = 0.25, g = 0.78, b = 0.92 }
local function bar(unit)
  local tex = { atlas = "vert", SetAtlas = function(s, x) s.atlas, s.file = x, nil end, GetAtlas = function(s) return s.atlas end,
    SetTexture = function(s, f) s.file, s.atlas = f, nil end, SetDesaturated = function(s, v) s.grey = v end }
  return { unit = unit, tex = tex, GetStatusBarTexture = function(s) return s.tex end, SetStatusBarColor = function(s, r, g, b) s.color = { r, g, b }; s.sets = (s.sets or 0) + 1 end }
end
PlayerFrame = { healthbar = bar("player") }
TargetFrame = { healthbar = bar("target"), totFrame = { healthbar = bar("targettarget") }, UpdateHealthBarVisuals = function(f) f.healthbar.tex:SetAtlas("vert") end }
PartyFrame = { MemberFrame1 = { healthbar = bar("party1") } }
U.target = { name = "Loup", class = "WARRIOR" }; U.targettarget = U.player; U.party1 = { name = "Mia", player = true, class = "MAGE" }
UnitFrameHealthBar_Update(PlayerFrame.healthbar, "player"); check("couleurs éteintes : rien", PlayerFrame.healthbar.color == nil)
ns:SetConfort("classColors", true)
local pb, tb, gb = PlayerFrame.healthbar, TargetFrame.healthbar, PartyFrame.MemberFrame1.healthbar
check("ta barre à la couleur de ta classe", pb.color and pb.color[1] == 0.67 and pb.tex.grey == true)
check("plus vives : barre lisse", pb.tex.file and has(pb.tex.file, "UI-StatusBar"), pb.tex.file)
check("cible de la cible (toi) colorée", TargetFrame.totFrame.healthbar.color ~= nil)
check("groupe coloré", gb.color and gb.color[3] == 0.92)
check("monstre ciblé : barre du jeu", tb.color == nil and tb.tex.atlas == "vert")
U.target = { name = "Mia", player = true, class = "MAGE" }
FireEvent("PLAYER_TARGET_CHANGED"); check("joueur ciblé : coloré", tb.color and tb.color[3] == 0.92)
TargetFrame:UpdateHealthBarVisuals(); check("le jeu remet son image : la couleur revient", tb.tex.file ~= nil and tb.tex.atlas == nil)
local n = tb.sets
for _ = 1, 50 do UnitFrameHealthBar_Update(tb, "target") end
check("rien n'est refait pour rien", tb.sets == n, tb.sets - n)
U.target = { name = "Loup", class = "WARRIOR" }
FireEvent("PLAYER_TARGET_CHANGED"); check("retour sur un monstre : barre du jeu rendue", tb.tex.atlas == "vert" and tb.tex.grey == false and tb.color[2] == 1)
U.target = { name = "Mia", player = true, class = SECRET }
FireEvent("PLAYER_TARGET_CHANGED"); check("classe secrète : barre du jeu", tb.tex.atlas == "vert")
ns:SetConfort("classBright", false); check("moins vives : image du jeu teintée", pb.tex.atlas == "vert" and pb.tex.grey == true and pb.color[1] == 0.67, pb.tex.atlas)
ns:SetConfort("classColors", false); check("éteint : tout est rendu", pb.tex.atlas == "vert" and pb.tex.grey == false and pb.color[1] == 1 and next(ns._ConfortPainted) == nil)

---------------------------------------------------------------------------
-- Grimoire
---------------------------------------------------------------------------
check("grimoire pas encore chargé : pas de bouton", ns._ConfortTrainerBtn == nil)
PlayerSpellsFrame = MockFrame.new(); PlayerSpellsFrame.SpellBookFrame = MockFrame.new()
PlayerSpellsFrame.SpellBookFrame.CategoryTabSystem = MockFrame.new()
COMBAT = true; FireEvent("ADDON_LOADED", "Blizzard_PlayerSpells"); check("en combat : attend la fin", ns._ConfortTrainerBtn == nil)
COMBAT = false; FireEvent("PLAYER_REGEN_ENABLED")
check("bouton du maître de classe posé", ns._ConfortTrainerBtn and ns._ConfortTrainerBtn._shown)
local page
local oldHub = ns.ShowHub
ns.ShowHub = function(_, p) page = p end
ns._ConfortTrainerBtn._scripts.OnClick(ns._ConfortTrainerBtn); check("il ouvre la page du maître", page == "trainer")
ns.ShowHub = oldHub
ns:SetConfort("spellbookTrainer", false); check("éteint : bouton caché", not ns._ConfortTrainerBtn._shown)

---------------------------------------------------------------------------
-- Temps de fabrication
---------------------------------------------------------------------------
local LEFT, CAST = 12, { 5000, 8000 }
C_TradeSkillUI = C_TradeSkillUI or {}
C_TradeSkillUI.GetRemainingRecasts = function() return LEFT end
UnitCastingInfo = function() return "Sac", "Sac", 1, CAST[1], CAST[2] end
FireEvent("UNIT_SPELLCAST_START", "target"); check("incantation d'un autre : rien", ns._ConfortCraft == nil)
FireEvent("UNIT_SPELLCAST_START", "player")
local cr = ns._ConfortCraft
check("12 objets à 3 s : 36 s", cr and cr._shown and cr.text:GetText() == "12 objets restants · 0:36", cr and cr.text:GetText())
NOW = NOW + 6; cr._scripts.OnUpdate(cr, 0.3); check("le temps descend", has(cr.text:GetText(), "0:30"), cr.text:GetText())
LEFT = 1; FireEvent("UNIT_SPELLCAST_START", "player"); check("dernier objet : la barre du jeu suffit", not cr._shown)
LEFT = 12; FireEvent("UNIT_SPELLCAST_START", "player"); FireEvent("UNIT_SPELLCAST_INTERRUPTED", "player"); check("interrompu : caché", not cr._shown)
CAST = { SECRET, SECRET }; FireEvent("UNIT_SPELLCAST_START", "player"); check("temps secret : rien", not cr._shown)
CAST = { 5000, 8000 }; FireEvent("UNIT_SPELLCAST_START", "player"); ns:SetConfort("craftTimeLeft", false); check("éteint en cours de route : caché", not cr._shown)
FireEvent("UNIT_SPELLCAST_START", "player"); check("éteint : rien", not cr._shown)

---------------------------------------------------------------------------
-- Lueur des herbes et des minerais
---------------------------------------------------------------------------
local OBJECT, CURSOR, KNOWN, PLATE = false, nil, true, nil
UnitIsGameObject = function() return OBJECT end
GetFileIDFromPath = function(p) return ({ GatherHerbs = 1, UnableGatherHerbs = 2, Mine = 3, UnableMine = 4 })[p:match("([^\\]+)$")] end
SetUnitCursorTexture = function(t) t._tex = CURSOR return true end
UIParent.CreateTexture = function() local t = MockFrame.new(); t.GetTexture = function(s) return rawget(s, "_tex") end; return t end
C_SpellBook = { IsSpellKnown = function(id) return KNOWN and id == 2383 end }
C_NamePlate = { GetNamePlateForUnit = function() return PLATE end }
local before = {}
for k, v in pairs(CVARS) do before[k] = v end
FireEvent("PLAYER_SOFT_INTERACT_CHANGED"); check("lueur éteinte : aucun réglage touché", CVARS.SoftTargetInteract == "1" and not ns._ConfortGlow)
COMBAT = true; ns:SetConfort("nodeGlow", true); check("allumée en combat : réglages changés après", CVARS.SoftTargetInteract == "1")
COMBAT = false; FireEvent("PLAYER_REGEN_ENABLED"); check("réglages du jeu posés", CVARS.SoftTargetInteract == "3" and CVARS.SoftTargetIconGameObject == "1", CVARS.SoftTargetInteract)
FireEvent("PLAYER_SOFT_INTERACT_CHANGED"); check("PNJ à côté : pas de barre de nom, pas de lueur", CVARS.SoftTargetNameplateInteract == "0" and not ns._ConfortGlow)
OBJECT, CURSOR = true, 99; FireEvent("PLAYER_SOFT_INTERACT_CHANGED"); check("coffre ou boîte aux lettres : rien", CVARS.SoftTargetNameplateInteract == "0")
CURSOR = 3; FireEvent("PLAYER_SOFT_INTERACT_CHANGED"); check("filon sans le métier de mineur : rien", CVARS.SoftTargetNameplateInteract == "0")
CURSOR = 1; FireEvent("PLAYER_SOFT_INTERACT_CHANGED"); check("herbe : barre de nom demandée", CVARS.SoftTargetNameplateInteract == "1")
PLATE = MockFrame.new(); FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate1")
local gl = ns._ConfortGlow
check("lueur posée sur la plante", gl and gl._shown and rawget(gl, "plate") == PLATE)
gl._scripts.OnUpdate(gl, 0.05); check("animation sans erreur", true)
COMBAT = false; FireEvent("PLAYER_REGEN_DISABLED"); check("entrée en combat : lueur éteinte, barre refermée", not gl._shown and CVARS.SoftTargetNameplateInteract == "0")
COMBAT = true; FireEvent("PLAYER_SOFT_INTERACT_CHANGED"); check("en combat : aucun réglage changé", CVARS.SoftTargetNameplateInteract == "0")
COMBAT = false; FireEvent("PLAYER_REGEN_ENABLED"); check("fin du combat : la lueur revient", gl._shown)
FireEvent("NAME_PLATE_UNIT_REMOVED", "nameplate1"); check("plante récoltée ou loin : lueur cachée", not gl._shown)
CVARS.SoftTargetInteract, CVARS.SoftTargetInteractRange = "1", "10"
ns:SetConfort("nodeGlow", true) -- (comme à la connexion suivante : option déjà allumée)
check("touche d'interaction coupée par le joueur : pas rallumée", CVARS.SoftTargetInteract == "1" and CVARS.SoftTargetInteractRange == "15", CVARS.SoftTargetInteract)
ns:SetConfort("nodeGlow", false)
local same = true
for k, v in pairs(before) do if CVARS[k] ~= v then same = false; print("   ", k, v, CVARS[k]) end end
check("éteinte : tous les réglages du jeu rendus", same and ns.db.confortGlowVars == nil)
-- Réglages du jeu gardés par personnage : chacun retrouve les siens, même si l'option est coupée depuis un autre
do
  ns:SetConfort("nodeGlow", true)
  local first, varsA = ns.charKey, {}
  for k, v in pairs(CVARS) do varsA[k] = v end
  ns.charKey = "Autre Perso-"
  for k, v in pairs(before) do CVARS[k] = v end
  CVARS.SoftTargetInteractRange = "12"
  ns:SetConfort("nodeGlow", true); check("2e personnage : réglages posés aussi", CVARS.SoftTargetInteractRange == "15" and CVARS.SoftTargetInteract == "3")
  ns:SetConfort("nodeGlow", false); check("2e personnage : les siens rendus", CVARS.SoftTargetInteractRange == "12", CVARS.SoftTargetInteractRange)
  ns.charKey = first
  for k, v in pairs(varsA) do CVARS[k] = v end
  for _, fn in ipairs(ns._ConfortAtStart) do fn() end -- (sa connexion, option déjà coupée)
  check("1er personnage : les siens rendus à son tour", CVARS.SoftTargetInteractRange == before.SoftTargetInteractRange and ns.ConfortChar().glowVars == nil, CVARS.SoftTargetInteractRange)
end
C_GamePad = { GetAllDeviceIDs = function() return { 1 } end }
ns:SetConfort("nodeGlow", true); check("manette branchée : le jeu garde ses réglages", CVARS.SoftTargetInteract == "1")
ns:SetConfort("nodeGlow", false)

print(fails == 0 and "CONFORT CADRES OK" or (fails .. " ÉCHEC(S)"))
os.exit(fails == 0 and 0 or 1)
