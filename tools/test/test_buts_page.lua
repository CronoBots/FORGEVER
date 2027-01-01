-- La page d'un objectif DANS le journal des quêtes (01/01/2027 : « les objectifs Forever ne possèdent pas de cadres comme
-- les quêtes dans le journal : suivre, ne pas suivre, explication et récompense »). Le journal du jeu est imité (liste,
-- page d'une quête, carte fermée, autre onglet) ; chaque sorte d'objectif y passe, pour les deux camps.
dofile("tools/test/wowmock.lua")
MockFrame.GetStringHeight = function() return 12 end
local SHIFT = false
IsShiftKeyDown = function() return SHIFT end
GetMoney = GetMoney or function() return 123456 end
local fails = 0
local function check(label, ok, why) if not ok or why == nil then print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")) end if not ok then fails = fails + 1 end end
local rawHook = hooksecurefunc
hooksecurefunc = function(a, b, c)
  if a == "QuestLogQuests_Update" then local old = QuestLogQuests_Update; QuestLogQuests_Update = function(...) old(...); b(...) end return end
  return rawHook(a, b, c)
end
-- Le journal du jeu
local function journal()
  local Q = CreateFrame("Frame", "QuestMapFrame"); QuestMapFrame = Q; Q:Show()
  Q.QuestsFrame = CreateFrame("Frame", nil, Q); Q.QuestsFrame:Show()
  local sf = CreateFrame("ScrollFrame", "QuestScrollFrame", Q.QuestsFrame); QuestScrollFrame = sf
  sf.Contents = CreateFrame("Frame", nil, sf)
  sf.SearchBox = CreateFrame("EditBox", nil, sf); sf.SearchBox.GetText = function() return "" end
  sf.EmptyText = sf:CreateFontString(); sf.EmptyText:Hide(); sf.NoSearchResultsText = sf:CreateFontString(); sf.NoSearchResultsText:Hide()
  sf.IsVisible = function(f) return f:IsShown() end
  sf.IsProtected = function() return false end
  Q.DetailsFrame = CreateFrame("Frame", nil, Q.QuestsFrame); Q.DetailsFrame:Hide()
  sf:Show()
  QuestLogQuests_Update = function() end
  return sf, Q.DetailsFrame
end
local function click(b, how) b:GetScript("OnClick")(b, how or "LeftButton") end
local WAY
C_Map = C_Map or {}; C_Map.SetUserWaypoint = function(p) WAY = p end; C_Map.GetUserWaypoint = function() return WAY end; C_Map.ClearUserWaypoint = function() WAY = nil end
C_Map.CanSetUserWaypointOnMap = function() return true end
C_QuestLog = C_QuestLog or {}; C_QuestLog.IsQuestFlaggedCompleted = function() return false end
UiMapPoint = { CreateFromCoordinates = function(m, x, y) return { uiMapID = m, position = { x = x, y = y } } end }
-- (une liste du jeu en haut de l'écran : toute la place qu'il faut dessous)
ObjectiveTrackerFrame = nil
local MENU
MenuUtil = { CreateContextMenu = function(_, fn)
  MENU = { list = {} }
  fn(nil, { CreateTitle = function(_, t) MENU.title = t end, CreateButton = function(_, t, f) MENU.list[#MENU.list + 1] = t; MENU[t] = f end })
end }

local KINDS = { { "item", 18832 }, { "item", 647 }, { "ench", 5 }, { "ench", 1 }, { "prof", 197 }, { "rep", 529 }, { "cls", "class" }, { "cls", "pet" }, { "arme", 200 }, { "tal", "plan" }, { "craft", 18455 },
  { "inst", 1584 }, { "inst", 2717 }, { "att", "brd" }, { "att", "mc" }, { "coll", "mount" }, { "rank", 4 }, { "books", "all" }, { "cq", 8151 }, { "pet", 7434 }, { "her", 736 } }
for _, who in ipairs({ { class = "HUNTER", level = 60, faction = "Horde", name = "Test", race = "Troll" }, { class = "MAGE", level = 42, faction = "Alliance", name = "Essai", race = "Human" } }) do
  PLAYER = who
  WFO_DB, EVENT_FRAMES, WFOHubFrame = nil, {}, nil
  local sf, D = journal()
  local ns = LoadAddon("FORGEVER")
  local logged = {}
  ns.LogError = function(_, m) logged[#logged + 1] = tostring(m) end
  FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()
  local G, J, S = ns.Goals, ns._GoalsLog, ns._GoalsScreen
  local NOTE = ""; local rawNote = ns.Notice; ns.Notice = function(t, ...) NOTE = tostring(t); return rawNote(t, ...) end
  ns:SetConfort("goals", true); RunTimers()
  for i = #G.list(), 1, -1 do table.remove(G.list(), i) end
  local function seenOn(g) for _, x in ipairs(S.blocks) do if x.btn.goal == g and x.btn:IsShown() then return S.win():IsShown() end end return false end
  local camp = who.faction .. " : "

  -- 1) Le parcours complet sur un objectif
  G.add("item", 647); G.add("item", 744)
  local a, b = G.list()[1], G.list()[2]
  check(camp .. "chaque objectif a sa case, cochée ; la croix du bloc à l'écran n'y est pas", J.shown() == 2 and J.pool[1].check.mark:IsShown() and J.pool[2].check:IsShown() and not J.pool[1].x:IsShown())
  click(J.pool[1].btn)
  local P = J.sheet()
  check(camp .. "un clic : sa page prend la place de la liste", P and P:IsShown() and not sf:IsShown() and P.goal == a and P:GetParent() == QuestMapFrame.QuestsFrame)
  check(camp .. "… et pas de flèche lancée sans le demander", G.guided() == nil)
  check(camp .. "l'explication", P.story:GetText():find("Tu veux obtenir cette pièce", 1, true) ~= nil and #P.story:GetText() > 30)
  check(camp .. "les étapes", P.rows[1]:IsShown() and P.rows[1].text:GetText() ~= "")
  check(camp .. "la récompense : la pièce elle-même", P.foot:IsShown() and P.gift:IsShown() and P.gift.item == 647 and P.foot.head:GetText() == "Récompense")
  check(camp .. "les trois boutons d'une quête", P.drop:GetText() == "Abandonner" and P.goTo:GetText() == "M'y emmener" and P.stop:GetText() == "Ne plus suivre")
  check(camp .. "le bouton « Retour »", P.back:GetText() == "Retour" or P.back:GetText() == BACK)
  do -- (mot trop long pour son bouton, en allemand ou en russe : écrit plus petit)
    local k, fs = {}, CreateFrame("Frame"); fs.GetStringWidth = function() return 121 end; fs.SetTextScale = function(_, v) k[#k + 1] = v end
    P.stop.GetFontString = function() return fs end; P.stop.GetWidth = function() return 105 end
    G.page.draw(P)
    check(camp .. "un mot trop long tient dans son bouton", k[1] == 1 and k[2] and 121 * k[2] <= 93.01, tostring(k[2]))
    P.stop.GetFontString = nil; P.stop.GetWidth = nil
  end
  local c0 = os.clock(); for _ = 1, 50 do G.page.draw(P) end
  local each = (os.clock() - c0) * 20
  check(camp .. "redessiner la page : moins de 2 ms", each < 2, string.format("%.2f ms", each))
  -- Ne plus suivre : il quitte l'écran, reste au journal
  check(camp .. "suivi : il est à l'écran", seenOn(a))
  click(P.stop)
  check(camp .. "« Ne plus suivre » : plus à l'écran, toujours au journal, page ouverte", G.isOff(a) and not seenOn(a) and seenOn(b) and #G.list() == 2 and P:IsShown() and P.stop:GetText() == "Suivre" and NOTE:find("reste dans ton journal", 1, true) ~= nil, NOTE)
  click(P.back)
  check(camp .. "« Retour » : la liste revient, la case est vide", not P:IsShown() and sf:IsShown() and J.shown() == 2 and not J.pool[1].check.mark:IsShown() and J.pool[2].check.mark:IsShown() and G.reading == nil)
  click(J.pool[1].check)
  check(camp .. "la case : suivi de nouveau", not G.isOff(a) and seenOn(a) and J.pool[1].check.mark:IsShown())
  SHIFT = true; click(J.pool[1].btn); SHIFT = false
  check(camp .. "Maj + clic : comme la case, sans ouvrir la page", G.isOff(a) and not P:IsShown())
  -- Y aller, c'est le suivre
  click(J.pool[1].btn); ns:SetConfort("arrow", true); click(P.goTo)
  check(camp .. "« M'y emmener » : la flèche part et l'objectif est suivi", not G.steps(a).at or (G.guided() == a and not G.isOff(a)))
  click(P.stop)
  check(camp .. "ne plus suivre : la flèche le lâche", G.guided() == nil and G.isOff(a))
  click(P.back)
  -- Clic droit : les choix d'une quête
  click(J.pool[1].btn, "RightButton")
  check(camp .. "clic droit : le menu du jeu", MENU and MENU.list[1] == "Suivre" and MENU["Voir sa fiche"] and MENU["Abandonner"] ~= nil)
  MENU["Suivre"](); check(camp .. "… « Suivre » le suit", not G.isOff(a))
  -- Abandonner : demande, puis retire
  click(J.pool[1].btn); click(P.drop)
  check(camp .. "« Abandonner » demande d'abord", P.drop:GetText() == "Sûr ?" and G.get("item", 647) == a)
  click(P.back); click(J.pool[1].btn)
  check(camp .. "page rouverte : la question est oubliée", P.drop:GetText() == "Abandonner")
  click(P.drop); click(P.drop)
  check(camp .. "deuxième clic : retiré, retour à la liste", G.get("item", 647) == nil and not P:IsShown() and sf:IsShown() and J.shown() == 1)

  -- 2) Le jeu reprend la main
  click(J.pool[1].btn)
  sf:Hide(); D:Show()
  check(camp .. "la page d'une vraie quête s'ouvre : la nôtre s'efface, sans rouvrir la liste", not P:IsShown() and not sf:IsShown() and D:IsShown())
  D:Hide(); sf:Show(); click(J.pool[1].btn); sf:Show()
  check(camp .. "le jeu rouvre sa liste : notre page s'efface", not P:IsShown() and sf:IsShown())
  click(J.pool[1].btn); P:GetScript("OnHide")(P)
  check(camp .. "carte fermée ou autre onglet : la liste est rendue", not P:IsShown() and sf:IsShown() and G.reading == nil)
  click(J.pool[1].btn); ns:SetConfort("goalsLog", false)
  check(camp .. "rubrique coupée page ouverte : elle se ferme, la liste revient", not P:IsShown() and sf:IsShown() and not J.sec():IsShown())
  ns:SetConfort("goalsLog", true)
  G.track(b, false); check(camp .. "plus suivi : plus rien à l'écran", S.shown() == 0)
  ns:SetConfort("goalsLog", false); check(camp .. "rubrique coupée : il revient à l'écran, jamais perdu", S.shown() == 1)
  ns:SetConfort("goalsLog", true); check(camp .. "rallumée : à nouveau au journal seulement", S.shown() == 0 and J.shown() == 1)
  -- Une liste protégée en plein combat (interface changée par un autre addon) : on n'y touche pas
  local rawCombat = InCombatLockdown
  InCombatLockdown = function() return true end; sf.IsProtected = function() return true end
  sf.Hide = function() error("interdit en combat") end
  click(J.pool[1].btn); sf.Hide = nil
  check(camp .. "liste protégée en combat : la page s'ouvre dans sa fenêtre", sf:IsShown() and not P:IsShown() and ns._GoalSheet.win():IsShown())
  ns._GoalSheet.win():Hide(); InCombatLockdown = rawCombat; sf.IsProtected = function() return false end

  -- 3) Les limites : 12 suivis, 30 gardés
  for i = #G.list(), 1, -1 do table.remove(G.list(), i) end
  for i = 1, 12 do table.insert(G.list(), { kind = "item", id = 900000 + i }) end
  G.changed()
  check(camp .. "12 suivis : un de plus est refusé", select(2, G.add("item", 647)) == "full")
  local first = G.list()[1]
  G.track(first, false)
  check(camp .. "un de moins suivi : la place se libère", G.add("item", 647) == true and #G.list() == 13)
  check(camp .. "le reprendre quand c'est plein : refusé et dit", select(2, G.trackSay(first, true)) == "full" and G.isOff(first) and NOTE:find("cesse d'en suivre un", 1, true) ~= nil, NOTE)
  for _, g in ipairs(G.list()) do g.off = true end
  for i = #G.list() + 1, 30 do table.insert(G.list(), { kind = "item", id = 900100 + i, off = true }) end
  check(camp .. "30 au journal : refusé, et la raison est la bonne", select(2, G.follow("item", 744)) == "full" and NOTE:find("journal garde déjà 30", 1, true) ~= nil, NOTE)
  local t0 = os.clock(); for _ = 1, 20 do G.refresh() end
  local ms = (os.clock() - t0) * 1000 / 20
  print(string.format("  %spage %.2f ms · 30 objectifs relus %.1f ms", camp, each, ms))
  check(camp .. "30 objectifs relus en moins de 15 ms", ms < 15, string.format("%.1f ms", ms))

  -- 4) Chaque sorte : explication, étapes et récompense, et la carte
  ns.EnchantAdvice = function() return { { slot = 5, status = "missing", best = { spell = 20025, effect = 1891, stats = { AGI = 4 }, name = "x" } } } end
  ns.EnchantPick = function(_, x) return x.best end
  ns.EnchantNeeds = function() return { rows = { { id = 14344, n = 4, have = 1 }, { id = 16204, n = 15, have = 0 } } } end
  local plan = { line = 197, to = 300, on = true, steps = {} }
  ns.PlanFollowed = function() return plan end
  ns._PlanNow = function() return { title = "12 × Barre de bronze", sub = "jusqu'à 125", mats = { { id = 2840, need = 12, have = 5 } }, left = 5000 }, plan, 110, 150 end
  ns.RepWatched = function() return 529 end
  ns.PvPRankState = function() return { rank = 3, cur = 400, max = 1000, left = 600, room = 200 } end
  local code; for k, e in pairs(ns.TalentClassTrees(who.class).all) do if (e.max or 0) >= 5 and (not code or k < code) then code = k end end
  ns.TalentPlanOf = function() return { order = { code, code, code } }, 1 end
  ns.TalentMineByCode = function() return { [code] = 1 } end
  local mount; for id = 1, 3000 do local e = ns.CollectionEntry and ns.CollectionEntry("m", id); if e and not mount and e.item then mount = "m" .. id end end
  local arm; for _, w in ipairs(ns:WeaponsToLearn(true)) do if not w.known then arm = arm or w.id end end
  local seen = {}
  for _, k in ipairs(KINDS) do
    if k[1] == "coll" then k = { "coll", mount or "m1" } end
    if k[1] == "arme" then k = { "arme", arm or 200 } end
    for i = #G.list(), 1, -1 do table.remove(G.list(), i) end
    if G.kinds[k[1]] then
      local g = { kind = k[1], id = k[2], t = 1 }
      if k[1] == "her" and not (ns.HerSteps and ns.HerSteps(k[2])) then g = nil end
      if g then
        G.list()[1] = g; G.changed()
        local o = G.steps(g)
        local ok = pcall(click, J.pool[1].btn)
        local name = camp .. k[1] .. " " .. tostring(k[2])
        if J.pool[1].btn.goal == g then
          check(name .. " : sa page s'ouvre", ok and P:IsShown() and P.goal == g and P.name:GetText() ~= "", tostring(o.title))
          check(name .. " : une explication", #P.story:GetText() > 20 and not P.story:GetText():find("%%[sd]"), P.story:GetText())
          check(name .. " : une étape", P.rows[1]:IsShown() and P.rows[1].text:GetText() ~= "", P.rows[1].text:GetText())
          local real = o.steps[1] and not o.done and (#o.steps > 1 or o.reward)
          if real then
            check(name .. " : une récompense", P.gift:IsShown() and P.gift.text:GetText() ~= "" and not P.gift.text:GetText():find("^%s*$"), tostring(P.gift.text:GetText()))
            seen[k[1]] = (seen[k[1]] or 0) + 1
            if os.getenv("TEXTES") then
              local w = {}; for _, x in ipairs(P.gifts) do if x:IsShown() then w[#w + 1] = x.text:GetText():gsub("\n.*", "") end end
              print("  ~ " .. P.name:GetText() .. " || " .. P.story:GetText() .. " || " .. P.foot.head:GetText() .. " : " .. table.concat(w, " + ") .. (P.cost:IsShown() and " || " .. P.cost:GetText() or ""))
            end
          else print("  (" .. name .. " : " .. tostring(o.steps[1] and o.steps[1].text) .. ")") end
          local text = table.concat({ P.name:GetText(), P.story:GetText(), P.gift.text:GetText() or "" }, " ")
          check(name .. " : ni code de couleur ni « nil »", not text:find("nil", 1, true) and not P.name:GetText():find("|c", 1, true), text)
          G.track(g, false); G.mapSpots(1411); check(name .. " : au journal seulement", G.isOff(g) and S.shown() == 0 and P:IsShown(), S.shown())
          click(P.back)
          check(name .. " : pas suivi, page fermée : rien sur la carte", #G.mapSpots(o.at and o.at.map or 1411) == 0, #G.mapSpots(o.at and o.at.map or 1411))
        end
      end
    end
  end
  local n = 0; for _ in pairs(seen) do n = n + 1 end
  print("  " .. camp .. n .. " sortes vues en entier")
  check(camp .. "assez de sortes ont une vraie page", n >= 7, n)
  -- 5) Objectif atteint
  for i = #G.list(), 1, -1 do table.remove(G.list(), i) end
  G.add("item", 744); local g = G.list()[1]; g.done = 1; G.changed()
  check(camp .. "atteint : plus de case", not J.pool[1].check:IsShown())
  click(J.pool[1].btn)
  check(camp .. "atteint : « Retirer », sans question", P.drop:GetText() == "Retirer" and P.story:GetText():find("C'est fait", 1, true) ~= nil)
  click(P.drop); check(camp .. "… rangé d'un clic", #G.list() == 0 and not P:IsShown())
  check(camp .. "aucune erreur notée", #logged == 0, table.concat(logged, " / "):sub(1, 600))
end
if fails > 0 then error(fails .. " échec(s)") end
print("PAGE DU JOURNAL : OK")
