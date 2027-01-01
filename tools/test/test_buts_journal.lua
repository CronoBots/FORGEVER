-- Objectifs dans le journal des quêtes (01/01/2027, « les ajouter dans quêtes sous Objectifs FORGEVER »)
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
MockFrame.GetStringHeight = function() return 12 end
IsShiftKeyDown = function() return false end
-- Le journal du jeu : un cadre qui défile, son contenu, sa recherche ; sa relecture
local typed, relus = "", 0
local sf = CreateFrame("ScrollFrame", "QuestScrollFrame")
QuestScrollFrame = sf
sf.Contents = CreateFrame("Frame", nil, sf)
sf.SearchBox = CreateFrame("EditBox", nil, sf); sf.SearchBox.GetText = function() return typed end
sf.EmptyText = sf:CreateFontString(); sf.EmptyText:Hide()
sf.NoSearchResultsText = sf:CreateFontString(); sf.NoSearchResultsText:Hide()
sf.IsVisible = function() return true end
QuestLogQuests_Update = function() relus = relus + 1 end

-- (le faux jeu ne suit pas les fonctions globales : ici, si)
local rawHook = hooksecurefunc
hooksecurefunc = function(a, b, c)
  if a == "QuestLogQuests_Update" then
    local old = QuestLogQuests_Update
    QuestLogQuests_Update = function(...) old(...); b(...) end
    return
  end
  return rawHook(a, b, c)
end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local G, J = ns.Goals, ns._GoalsLog
ns:SetConfort("goals", true)

for i = #G.list(), 1, -1 do local g = G.list()[i]; G.remove(g.kind, g.id) end
QuestLogQuests_Update()
check("aucun objectif : pas de rubrique", J.shown() == 0 and not (J.sec() and J.sec():IsShown()))
check("la relecture du jeu passe toujours", relus == 1, relus)
G.add("item", 647); G.add("item", 744)
check("deux objectifs : la rubrique les montre, journal ouvert", J.shown() == 2, J.shown())
check("elle s'appelle « FORGEVER », avec le logo", J.head().text:GetText() == "FORGEVER" and J.head().logo:IsShown(), J.head().text:GetText())
do -- (le « moins » du jeu est un trait fin : jamais étiré en pavé jaune)
  local had, art, size = C_Texture, ns.GameArt, nil
  C_Texture = { GetAtlasInfo = function() return { width = 20, height = 5 } end }
  ns.GameArt = function() return "nom" end
  J.head().icon.SetSize = function(_, w, h) size = { w, h } end
  J.draw(); check("le signe garde ses proportions", size and size[1] == 16 and size[2] == 4, size and size[1] .. "x" .. size[2])
  C_Texture, ns.GameArt = had, art; J.head().icon.SetSize = nil; J.draw()
end
check("elle est dans le contenu qui défile, sans place dans sa mise en page", J.sec():GetParent() == sf.Contents and rawget(J.sec(), "layoutIndex") == nil)
local p, rel, rp
J.sec().SetPoint = function(_, a, b, c) p, rel, rp = a, b, c end
QuestLogQuests_Update()
check("sous la dernière quête", p == "TOPLEFT" and rel == sf.Contents and rp == "BOTTOMLEFT", tostring(rp))
local SCREEN = ns._GoalsScreen.shown()
local t1 = J.pool[1].title:GetText()
check("l'objectif et ses étapes, comme à l'écran", t1 == G.steps(G.list()[1]).title and J.pool[1].lines[1]:GetText():find("^%- ") ~= nil, t1)
-- Le bloc à l'écran garde les siens
check("le bloc à l'écran n'a pas perdu ses lignes", ns._GoalsScreen.blocks[1] and ns._GoalsScreen.blocks[1] ~= J.pool[1] and SCREEN >= 1, ns._GoalsScreen.shown())
-- Recherche
typed = "zzzz introuvable"; sf.NoSearchResultsText:Show(); QuestLogQuests_Update()
check("recherche sans rapport : rubrique cachée", not J.sec():IsShown())
typed = ns.Fold(t1):sub(1, 6):upper(); QuestLogQuests_Update()
check("recherche sur le nom : l'objectif reste", J.shown() >= 1 and J.pool[1].btn.goal ~= nil)
check("sous « aucun résultat », sans le recouvrir", rp == "TOPLEFT")
typed = ""; sf.NoSearchResultsText:Hide()
sf.EmptyText:Show(); QuestLogQuests_Update()
check("journal vide : sous la phrase du jeu", rp == "TOPLEFT")
sf.EmptyText:Hide(); QuestLogQuests_Update()
-- Replier
J.head():GetScript("OnClick")(J.head())
check("un clic replie la rubrique", J.shown() == 0 and J.sec():IsShown() and ns.db.goalsLogFolded == true)
check("le bloc à l'écran n'est pas replié pour autant", ns._GoalsScreen.shown() == SCREEN)
J.head():GetScript("OnClick")(J.head())
check("un autre la déplie", J.shown() == 2 and ns.db.goalsLogFolded == nil)
-- Le moins de texte possible à l'écran : « · 33 % »
local o = G.steps(G.list()[1])
local short
for _, g in ipairs(G.list()) do for _, s in ipairs(G.steps(g).steps) do if s.short then short = s end end end
if short then check("à l'écran, le pourcentage sans « de chance »", not short.short:find("de chance", 1, true) and short.text:find("de chance", 1, true) ~= nil, short.short) end
-- Réglages
ns:SetConfort("goalsLog", false)
check("réglage coupé : rubrique cachée, le bloc à l'écran reste", not J.sec():IsShown() and ns._GoalsScreen.shown() == SCREEN)
ns:SetConfort("goalsLog", true)
check("rallumé : elle revient", J.shown() == 2)
ns:SetConfort("goals", false)
check("objectifs coupés : plus rien", not J.sec():IsShown())
print(fails == 0 and "TOUT EST BON" or (fails .. " échec(s)"))
if fails > 0 then os.exit(1) end
