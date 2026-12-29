-- OneForAll en entier (12/12/2026), premier lot : touches, /rl, /wfo où, avis de nouvelle version, BiS de ta classe ou
-- de ta spé, rangs gardés, opacité et place de la fenêtre, dernière page, sacs pleins qui ne s'ouvrent pas, infos de la
-- barre, journal des remerciements, livres marqués, taille des boutons de la minicarte, buff ajouté à la main, partage
-- des réglages, Maj + clic droit dans l'ensemble, gain sur tout l'équipement, spés des infobulles, liste de souhaits
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
for _, k in ipairs({ "versionNotice" }) do ns:SetConfort(k, true) end; RunTimers() -- (nouveautés, coupées au départ)
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local printed, notices = {}, {}
ns.Print = function(t) printed[#printed + 1] = tostring(t) end
local realNotice = ns.Notice
ns.Notice = function(t) notices[#notices + 1] = tostring(t) end

-- Touches
check("nom de la touche « ouvrir FORGEVER »", type(BINDING_NAME_FORGEVER_TOGGLE) == "string" and BINDING_NAME_FORGEVER_TOGGLE ~= "")
check("touche d'une page", type(BINDING_NAME_FORGEVER_BAGS) == "string")
local xml = io.open("FORGEVER/Bindings.xml"):read("*a")
check("touches déclarées au jeu", xml:find('name="FORGEVER_TOGGLE"', 1, true) and xml:find('name="FORGEVER_CHAT"', 1, true))
FORGEVER_Key("gear")
check("touche : la page s'ouvre", WFOHubFrame and WFOHubFrame:IsShown() and WFOHubFrame.page == "gear", WFOHubFrame and WFOHubFrame.page)
FORGEVER_Key("gear")
check("même touche : la fenêtre se ferme", not WFOHubFrame:IsShown())
FORGEVER_Key("nimportequoi")
check("page inconnue : rien ne s'ouvre", not WFOHubFrame:IsShown())

-- /rl et /wfo où
check("/rl existe", SLASH_FORGEVERRELOAD1 == "/rl" and type(SlashCmdList.FORGEVERRELOAD) == "function")
printed = {}
SlashCmdList.WFOPTIMIZER("où")
check("/wfo où répond", #printed == 1, #printed)

-- Version plus récente chez deux membres
check("comparaison de versions", ns._VersionNewer("3.10.0", "3.9.5") and not ns._VersionNewer("3.9.5", "3.10.0") and not ns._VersionNewer("3.9", "3.9.0"))
local realMembers = ns.GuildMembers
ns.GuildMembers = function() return { a = { ver = "99.0.0" }, b = { ver = "99.0.0" }, c = { ver = "1.0" } } end
notices = {}
check("nouvelle version vue chez deux membres", ns:CheckNewerVersion() == "99.0.0" and #notices == 1, #notices)
check("dite une seule fois", ns:CheckNewerVersion() == nil)
ns.GuildMembers = realMembers

-- BiS : seulement ta classe / ta spé
do
  local id, rows
  for k, list in pairs(ns.BIS_CONSENSUS or {}) do
    for _, g in pairs(list) do for _, v in ipairs(g) do
      local r = ns:BisSpecs(v[1])
      if r and #r > 1 then
        local other, mine = false, false
        for _, x in ipairs(r) do if x.class ~= "HUNTER" then other = true else mine = true end end
        if other and mine then id, rows = v[1], r end
      end
      if id then break end
    end if id then break end end
    if id then break end
  end
  if id then
    local all = ns._BisLines(id)
    ns:SetConfort("bisTipClass", true)
    local only = ns._BisLines(id)
    local foreign = false
    for _, l in ipairs(only or {}) do for _, c in ipairs({ "Guerrier", "Mage", "Prêtre", "Voleur", "Druide", "Chaman", "Démoniste", "Paladin" }) do if tostring(l[1]):find(c, 1, true) then foreign = true end end end
    check("BiS : seulement ta classe", only and not foreign and #only <= #all, #only)
    ns:SetConfort("bisTipClass", false)
  else check("objet BiS pour plusieurs classes trouvé", false) end
end

-- Rangs gardés : la liste et le retrait
local keep = ns.ConfortChar()
keep.keepRank = { [5116] = true }
check("liste des rangs gardés", ns.CONFORT_LISTS.ranks and ns.CONFORT_LISTS.ranks.spell and ns.CONFORT_LISTS.ranks.ids()[5116])
ns.CONFORT_LISTS.ranks.remove(5116)
check("rang repris", not keep.keepRank[5116])
ns:ShowConfortList("ranks")
check("fenêtre des rangs gardés ouverte", FORGEVERConfortList and FORGEVERConfortList:IsShown())
FORGEVERConfortList:Hide()

-- Fenêtre : opacité, remise à zéro, dernière page
ns:ShowHub("bags"); RunTimers()
ns:SetConfort("hubAlpha", 80)
check("opacité de la fenêtre lue", math.abs(ns._HubBaseAlpha() - 0.8) < 0.001)
ns.db.hubPos, ns.db.hubScale = { "TOPLEFT", "TOPLEFT", 10, -10 }, 1.3
ns:ResetHubPlace()
check("place et taille remises", ns.db.hubPos == nil and ns.db.hubScale == nil)
check("dernière page retenue", ns.db.hubLastPage == "bags", ns.db.hubLastPage)
ns:SetConfort("hubAlpha", 100)
WFOHubFrame:Hide()

-- Sacs pleins : un butin de la liste n'ouvre pas la fenêtre
check("liste « ne s'ouvre jamais pour »", ns.CONFORT_LISTS.noOpen ~= nil)
ns.CONFORT_LISTS.noOpen.add(6265)
check("fragment d'âme dans la liste", ns.ConfortChar().bagsNoOpen[6265] == true)
ns.CONFORT_LISTS.noOpen.remove(6265)

-- Barre d'infos : nouvelles infos
local items = {}
for _, d in ipairs(ns._InfoBarItems) do items[d.key] = d end
for _, k in ipairs({ "cooldowns", "xph", "reagent", "books", "reals", "gearset" }) do check("info de la barre : " .. k, items[k] ~= nil) end
GetInventoryItemCount = function(_, slot) return slot == 0 and 812 or 0 end
GetInventoryItemID = function(_, slot) return slot == 0 and 2512 or nil end
C_Item.GetItemNameByID = function(id) return id == 2512 and "Flèche brute" or nil end
check("munitions du chasseur", items.reagent.text() == "812", items.reagent.text())
check("ensemble porté : un menu au clic", type(items.gearset.click) == "function" and items.gearset.text() ~= nil)
check("jeux de la guilde retirés : plus d'info sur la barre", items.games == nil)

-- Journal des remerciements
printed = {}
SlashCmdList.WFOPTIMIZER("merci")
check("/wfo merci répond", #printed == 1)
table.insert(ns._ThanksLog, { who = "Ami Test", spell = "Marque du fauve", at = 0, done = true })
printed = {}
SlashCmdList.WFOPTIMIZER("merci")
check("/wfo merci : le buff reçu", printed[1] and printed[1]:find("Marque du fauve", 1, true), printed[1])

-- Livres : marque à la main
if ns.LIEUX and ns.LIEUX.livres and ns.LIEUX.livres[1] then
  local q = ns.LIEUX.livres[1][1]
  local _, before = ns.LibraryBooks()
  ns.ToggleBookMark(q)
  local _, after = ns.LibraryBooks()
  check("livre marqué rapporté", after.done == before.done + 1, after.done)
  ns.ToggleBookMark(q)
end

-- Minicarte : taille des boutons
if ns.minimapButton then
  rawset(ns.minimapButton, "SetScale", function(self, v) rawset(self, "_scale", v) end)
  rawset(ns.minimapButton, "GetScale", function(self) return rawget(self, "_scale") or 1 end)
end
ns:SetConfort("minimapSize", 130)
check("boutons agrandis", ns.minimapButton ~= nil and math.abs(ns.minimapButton:GetScale() - 1.3) < 0.01, ns.minimapButton and ns.minimapButton:GetScale())
ns:SetConfort("minimapSize", 100)
-- (29/12/2026, « possible d'augmenter la taille du bouton comme celui de l'œil ? », « il faut donc que le logo suive la
-- taille », puis « remets la taille comme avant, mais ajoute une option pour l'agrandir (la meilleure taille serait la
-- même que la lune) ») taille de départ : 100 % ; choix 135 % « comme la lune » et 150 % ; tout le bouton grandit
do
  local row = ns.ConfortRow("minimapSize")
  local has150, moon = false, false
  for _, o in ipairs(row.options) do if o[1] == 150 then has150 = true end if o[1] == 135 and o[2]:find("lune", 1, true) then moon = true end end
  -- (puis « par défaut le bouton de mini carte soit à 115 % chez tout le monde, avec toujours la possibilité de la changer »)
  local has115, has100 = false, false
  for _, o in ipairs(row.options) do if o[1] == 115 then has115 = true end if o[1] == 100 then has100 = true end end
  check("taille de départ des boutons : 115 % ; 100 %, 135 % « comme la lune » et 150 % au choix", row.def == 115 and has115 and has100 and has150 and moon)
  do
    local keep = ns.db.confort.minimapSize
    ns.db.confort.minimapSize = nil; ns:UpdateMinimapButton()
    check("sans choix : le bouton est à 115 %", math.abs(ns.minimapButton:GetScale() - 1.15) < 0.01, ns.minimapButton:GetScale())
    ns.db.confort.minimapSize = keep
    local core = io.open("FORGEVER/Core.lua", "rb"):read("a")
    check("bascule unique : l'ancienne taille de départ passe à 115 %, un autre choix est gardé",
      core:find("if not db.minimap115 then", 1, true) ~= nil and core:find("(tonumber(db.confort.minimapSize) or 100) == 100 then db.confort.minimapSize = nil end", 1, true) ~= nil)
  end
  ns:SetConfort("minimapSize", 135)
  check("135 % : la taille de la lune", math.abs(ns.minimapButton:GetScale() - 1.35) < 0.01)
  ns:SetConfort("minimapSize", 150)
  check("150 % : le bouton entier est agrandi (anneau, fond et logo ensemble)", math.abs(ns.minimapButton:GetScale() - 1.5) < 0.01 and ns.minimapButton.icon ~= nil)
  ns:SetConfort("minimapSize", 100)
end

-- Partager ses réglages
ns:SetConfort("bagsLowOnly", false)
ns.opts.tooltipSpecs = not ns.DEFAULT_OPTS.tooltipSpecs
local text = ns.SettingsText()
check("texte des réglages", text:sub(1, 10) == "FORGEVER2;" and text:find("c.bagsLowOnly=b0", 1, true) and text:find("o.tooltipSpecs=", 1, true), text)
local list = ns.ParseSettings(text)
check("texte relu", list and #list >= 2)
check("texte étranger refusé", ns.ParseSettings("bonjour") == nil)
check("clé inconnue ignorée", #ns.ParseSettings("FORGEVER1;c.pasunreglage=b1;o.pasunreglage=b0") == 0)
ns:SetConfort("bagsLowOnly", true); ns.opts.tooltipSpecs = ns.DEFAULT_OPTS.tooltipSpecs
ns.ApplySettings(list)
check("réglages repris", ns.db.confort.bagsLowOnly == false and ns.opts.tooltipSpecs == not ns.DEFAULT_OPTS.tooltipSpecs)
ns.ApplySettings({})
check("tout revient au départ", ns.db.confort.bagsLowOnly == nil and ns.opts.tooltipSpecs == ns.DEFAULT_OPTS.tooltipSpecs)
local s = ns.ParseSettings("FORGEVER1;" .. "c.junkKey=sctrl%3Bright")
check("texte avec signes spéciaux", s and s[1] and s[1][3] == "ctrl;right", s and s[1] and s[1][3])

-- Gain sur tout l'équipement
check("mode du gain : sur la pièce par défaut", ns:Confort("tipMode") == "item")
check("total de l'équipement lu", type(ns._TotalWorn(ns:GetProfileKey())) == "number")

-- Spés des infobulles
ns:ShowTipSpecChoice()
check("fenêtre des spés des infobulles", FORGEVERTipSpecs and FORGEVERTipSpecs:IsShown())
FORGEVERTipSpecs:Hide()

-- Liste de souhaits : vider
local w = ns:Wishlist()
w[12345] = true
ns.UpgradeGain = function() return -1 end
ns:CleanWishlist(false)
check("souhait qui n'améliore plus : retiré", not w[12345])
w[23456] = true
ns:CleanWishlist(true)
check("tout vider : demandé d'abord", w[23456] == true)

-- Maj + clic droit : la fonction existe, et rien hors des sacs
check("Maj + clic droit prêt", type(ns.QuickSetAdd) == "function" and ns:QuickSetAdd("|cffffffff|Hitem:999999::::::::60:::::|h[x]|h|r") == false)
check("réglages Maj + clic droit et spé de l'ensemble : coupés au départ (nouveautés)", ns:Confort("setQuick") == false and ns:Confort("setSpec") == false)

-- Buff ajouté à la main
check("buffs ajoutés à la main : liste vide au départ", next(ns.ConfortChar().buffsExtra or {}) == nil)

ns.Notice = realNotice
print(fails == 0 and "ONEFORALL COMPLET OK" or ("ONEFORALL COMPLET : " .. fails .. " échec(s)"))
if fails > 0 then os.exit(1) end
