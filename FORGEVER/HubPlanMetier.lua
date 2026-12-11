-- FORGEVER — Mon personnage : page « Monter son métier » (calcul : PlanMetier.lua)
local _, ns = ...
-- Partie « Mon personnage » : exécutée au démarrage seulement si le choix d'utilisation la comprend (Modules.lua)
ns.DeferModule("perso", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end
local GOLD_T, GREEN_T = { 1, 0.82, 0.3 }, { 0.35, 1, 0.45 }
local RANK = { Journeyman = { "Compagnon", "Journeyman" }, Expert = { "Expert", "Expert" }, Artisan = { "Artisan", "Artisan" } }
local HOW = { t = "chez le maître", v = "chez un marchand", ah = "à l'hôtel des ventes" }
local M = function(v) return ns.MoneyText(math.floor((v or 0) + 0.5)) end
local TIER = { orange = { 1, 0.5, 0.25 }, yellow = { 1, 1, 0 }, green = { 0.25, 0.75, 0.25 } }

function ns._ProfPlanPage(cur, left)
  local line, rank, max = cur.skillLine, cur.rank, cur.max
  local name = ns.RecipeLineLabel(line)
  hub.pageTitle:SetText("Monter son métier")
  if ns.GATHERING[line] then
    hub.pageSub:SetText(name .. " " .. rank .. "/" .. max)
    showText("Ce métier monte en récoltant : rien à fabriquer.")
    return
  end
  local targets = ns:SkillTargets(line, rank, max)
  if #targets == 0 then
    hub.pageSub:SetText(name .. " " .. rank .. "/" .. max)
    showText("Métier au maximum, bravo ! Plus un point à gagner.")
    return
  end
  local to = targets[#targets]
  for _, t in ipairs(targets) do if t == hub.planTo then to = t end end
  local open, scanning = ns:IsAHOpen(), ns:IsReagentScanning()
  local choices = {}
  for _, t in ipairs(targets) do choices[#choices + 1] = { t, tostring(t) } end
  ns._ToolChoice(1, "Jusqu'à", choices, to, function(v) hub.planTo = v; resetScroll(); ns:ShowHub("profs") end)
  local b = toolButton(2, scanning and "Lecture…" or "Lire les prix (HV)", 150, function() ns:ScanReagentPrices() end)
  b.tip = "Lit à l'hôtel des ventes le prix de tous les composants. Il doit être ouvert."
  b:SetUsable(open and not scanning)
  local plan = ns:SkillPlan(line, rank, max, to)
  local crafts = 0
  for _, st in ipairs(plan.steps) do if st.kind == "craft" then crafts = crafts + 1 end end
  if crafts > 0 then
    toolButton(3, "Tout ajouter à mes courses", 180, function() ns:SkillPlanToList(plan); ns:OpenCraftList() end).tip = "Les composants de tout le plan vont dans ta liste de courses"
  end
  hub.pageSub:SetText(name .. " " .. rank .. "/" .. max .. ". Le chemin le moins cher avec les prix de ton royaume, revente au marchand déduite.")

  local list = {}
  for _, st in ipairs(plan.steps) do
    if st.kind == "rank" then
      local r = RANK[st.rank] or { st.rank, st.rank }
      list[#list + 1] = { header = ns.FrEn("Rang " .. r[1], r[2] .. " rank") }
      list[#list + 1] = { key = "planr:" .. st.rank, title = ns.FrEn("Apprendre le rang " .. r[1], "Learn the " .. r[2] .. " rank"), titleColor = GOLD_T, quality = 1, icon = "Interface\\Icons\\INV_Misc_Book_11",
        sub = (st.quest and "Par une quête" or "Chez le maître") .. ", dès " .. st.from .. " de compétence. Indispensable pour dépasser " .. st.at .. ".", right = st.cost > 0 and M(st.cost) or "" }
    else
      local e = st.e
      local tips = { "Composants :" }
      for _, m in ipairs(st.mats) do
        tips[#tips + 1] = string.format("%d × %s", m.n, ns.CraftItemName(m.id)) .. (m.own >= m.n and " · déjà fabriqué plus haut" or " · " .. M(m.unit) .. " l'unité")
      end
      tips[#tips + 1] = "Nombre moyen : une recette jaune ou verte ne donne pas un point à chaque fois."
      local tier = TIER[ns.RecipeTier(e, st.from) or ""]
      list[#list + 1] = { key = "plan:" .. e.spell .. ":" .. st.from, id = e.item, title = st.n .. " × " .. ns:RecipeTitle(e), titleColor = tier, quality = 1, icon = ns:RecipeIcon(e), noWish = true,
        sub = "De " .. st.from .. " à " .. st.to .. (st.new and " · |cffffd100à apprendre " .. (HOW[st.how] or "") .. (st.learn > 0 and " (" .. M(st.learn) .. ")" or "") .. "|r" or ""),
        right = M(st.cost), right2 = ns.FrEn(M(st.cost / math.max(1, st.to - st.from)) .. " le point", M(st.cost / math.max(1, st.to - st.from)) .. " per point"),
        tipLines = tips, tip = "Clic : voir la recette", onClick = function() ns:_ShowRecipe(e.spell) end }
    end
  end
  if plan.blocked then
    local r = RANK[plan.blocked.rank] or { plan.blocked.rank, plan.blocked.rank }
    list[#list + 1] = { title = ns.FrEn("Rang " .. r[1] .. " au niveau " .. plan.blocked.level, r[2] .. " rank at level " .. plan.blocked.level), titleColor = GOLD_T, quality = 1, icon = "Interface\\Icons\\INV_Misc_PocketWatch_01",
      sub = "Ton personnage est encore trop bas pour aller plus loin que " .. plan.blocked.at .. "." }
  end
  if plan.gap or plan.unpriced > 0 then
    local say = plan.gap and "Il manque des prix pour aller plus loin que " .. plan.gap .. "." or ns.N(plan.unpriced, "recette laissée de côté : un de ses composants n'a pas de prix.", "recettes laissées de côté : un de leurs composants n'a pas de prix.")
    list[#list + 1] = { title = plan.gap and "Prix à lire" or "Peut-être encore moins cher", titleColor = plan.gap and GOLD_T or nil, quality = 1, icon = "Interface\\Icons\\INV_Misc_Coin_01",
      sub = say .. (open and "" or " Ouvre l'hôtel des ventes, puis « Lire les prix »."), onClick = open and not scanning and function() ns:ScanReagentPrices() end or nil }
  end
  local done = plan.to - rank
  showTiles({
    { done > 0 and ns.MoneyShort(plan.cost + 0.5) or "—", done > 0 and ns.FrEn("Pour arriver à " .. plan.to, "To reach " .. plan.to) or "Coût du plan", "Interface\\Icons\\INV_Misc_Coin_01" },
    { rank .. " / " .. to, "Ta compétence", ns.RecipeLineIcon(line), rank / to * 100 },
    { tostring(plan.crafts), "Fabrications à prévoir", "Interface\\Icons\\Trade_BlackSmithing" },
    { plan.learn > 0 and ns.MoneyShort(plan.learn) or "0", "Recettes et rangs à apprendre", "Interface\\Icons\\INV_Scroll_03" },
  }, nil, left)
  placeList(LIST_TOP - 88, left)
  showRows(list, "Rien à proposer pour l'instant.")
end
end)
