local _, ns = ...

-- Liste de courses (RecipeBook.lua, page Métiers › Liste de courses) : ce qu'elle compte, et deux aides à allumer.
--   * chaque fabrication réussie d'une recette de la liste baisse son nombre (UNIT_SPELLCAST_SUCCEEDED du joueur : le sort
--     de la recette) ; arrivée à zéro, la recette quitte la liste ;
--   * l'infobulle d'un composant dit combien il en manque encore pour la liste.
local function redraw()
  if ns._DrawCraftList then ns._DrawCraftList() end
  if ns.UpdateCraftTracker then ns:UpdateCraftTracker() end
end
ns.ConfortDefine("metiers", "Liste de courses", {
  { key = "listCount", kind = "choice", def = "all", label = "Ce que la liste compte", desc = "Ce que tu as déjà, retiré de ce qu'il faut réunir.",
    options = { { "all", "Sacs, banque et autres personnages" }, { "char", "Ce personnage, sacs et banque" }, { "bagsAlts", "Sacs de tous tes personnages, sans la banque" }, { "bags", "Tes sacs seulement" } }, changed = redraw },
  { key = "listCraftDone", label = "Retirer ce que tu fabriques", def = false, desc = "Chaque fabrication réussie baisse son nombre dans ta liste de courses." },
  { key = "listTip", label = "Ce qu'il manque, dans l'infobulle", def = false, desc = "Sur les composants qui manquent : combien il en faut encore pour ta liste de courses." },
  { key = "trackScale", kind = "choice", def = "1", label = "Taille de la petite fenêtre de la liste", desc = "La liste de courses à l'écran, et ses boutons pour fabriquer.",
    options = { { "0.8", "Petite" }, { "1", "Normale" }, { "1.25", "Grande" }, { "1.5", "Très grande" } }, changed = function() if ns.ApplyCraftTrackerScale then ns.ApplyCraftTrackerScale() end end },
  { key = "reagentTip", label = "Où trouver un composant, dans son infobulle", def = false, desc = "Le marchand de ton camp le plus proche, ou la créature qui le donne." },
})

-- Plan pour monter un métier (PlanMetier.lua) : réglages du calcul, ouverts à tous
local function replan() if ns.RefreshHub then pcall(ns.RefreshHub, ns, "profs") end end
ns.ConfortDefine("metiers", "Monter son métier", {
  { key = "planBookVendor", parent = "page:plan", label = "Recettes achetées aux marchands", def = true, desc = "Le plan peut te faire acheter une recette à un marchand.", changed = replan },
  { key = "planBookAH", parent = "page:plan", label = "Recettes achetées à l'hôtel des ventes", def = true, desc = "Le plan peut te faire acheter une recette à l'hôtel des ventes quand c'est le moins cher.", changed = replan },
  { key = "planOwnFree", parent = "page:plan", label = "Ce que tu as déjà ne compte pas", def = true, desc = "Le coût du plan retire les composants déjà dans tes sacs et ta banque.", changed = replan },
  { key = "planAlts", parent = "page:plan", label = "Compter ce qu'ont tes autres personnages", def = true, desc = "Les composants de tes autres personnages comptent comme déjà réunis.", changed = replan },
  { key = "planOvertime", parent = "page:plan", label = "Compter « Heures supplémentaires »", def = true, desc = "Si tu as pris ce talent d'héritage, tes chances de gagner un point sont plus hautes : le plan demande moins de fabrications.", changed = replan },
  { key = "planMargin", parent = "page:plan", label = "Assez 9 fois sur 10", def = true, desc = "Le plan prévoit un peu plus que la moyenne : assez de composants presque à chaque fois, pas une fois sur deux.", changed = replan },
})

ns.ConfortEvent("listCraftDone", "UNIT_SPELLCAST_SUCCEEDED", function(_, unit, _, spell)
  if unit ~= "player" or not ns.isNum(spell) then return end
  local n = ns:CraftListGet(spell)
  if n < 1 then return end
  ns:CraftListSet(spell, n - 1)
  if n == 1 then
    local e = ns:RecipeBySpell(spell)
    ns.NoticeAuto("listDoneSay", ns.Tr("Liste de courses :") .. " " .. (e and ns:RecipeTitle(e) or "") .. " " .. ns.Tr("c'est fait"))
  end
  redraw()
end)

-- Où trouver un composant (ComposantsData.lua) : deux lignes au plus
table.insert(ns.TOOLTIP_EXTRA, function(tip, id, _, head, _, _, place)
  if not (id and ns:ConfortOn("reagentTip")) then return end
  -- (version courte : pas sur un composant que tu as en main, ni sur une page qui dit déjà d'où il vient)
  if place and (place.own or place.has and place.has.source) then return end
  local where = ns.ReagentWhere(id, 2)
  if not where then return end
  head()
  for _, l in ipairs(where) do ns.TrAdd2(tip, l[1] ~= "" and "|cffffd100" .. l[1] .. "|r" or " ", l[2], 1, 1, 1, 1, 1, 1) end
end)
table.insert(ns.TOOLTIP_EXTRA, function(tip, id, _, head)
  if not (ns:ConfortOn("listTip") and id and #ns:CraftList() > 0) then return end
  local m = ns:CraftListTotalsSoon().by[id]
  if not m then return end
  head()
  if m.miss > 0 then ns.TrAdd2(tip, "|cffffd100" .. ns.Tr("Liste de courses") .. "|r", ns.FrEn("encore " .. m.miss, m.miss .. " more"), 1, 1, 1, 1, 0.5, 0.42)
  else ns.TrAdd2(tip, "|cffffd100" .. ns.Tr("Liste de courses") .. "|r", ns.FrEn("tout est là (" .. m.need .. ")", "all there (" .. m.need .. ")"), 1, 1, 1, 0.35, 1, 0.45) end
end)
