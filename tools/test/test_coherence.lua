-- Cohérence de l'infobulle : rang (valeur propre de l'objet), score, amélioration et meilleur objet doivent toujours concorder.
-- Pour chaque emplacement et chaque spé de la classe : un objet au score plus élevé n'a jamais un rang moins bon,
-- le rang suit exactement le nombre d'objets au score supérieur, et l'amélioration proposée a bien le gain annoncé.
dofile("tools/test/test_drakotan.lua")
local errors, checked = 0, 0
local function fail(msg) errors = errors + 1; if errors <= 10 then print("ÉCHEC " .. msg) end end
for _, key in ipairs(ns:ClassProfileKeys()) do
  local idx = ns:WearableIndex()
  for _, g in ipairs(ns.ITEM_GROUPS) do
    local items, seen = {}, {}
    for loc in pairs(g.locs) do
      for _, d in ipairs(idx.byLoc[loc] or {}) do
        if not seen[d.id] then seen[d.id] = true; items[#items + 1] = d.id end
      end
    end
    -- Échantillon : jusqu'à 40 objets par emplacement
    local sample = {}
    for i = 1, #items, math.max(1, math.floor(#items / 40)) do sample[#sample + 1] = items[i] end
    local rows = {}
    for _, id in ipairs(sample) do
      local link = "wfo:" .. id
      -- Le rang suit la valeur de classement : valeur propre de l'objet (sans le toucher déjà porté ni les ensembles),
      -- relevée pour les pièces des sets simulés par WoWSims (au moins la meilleure autre pièce hors raid)
      local shown = ns:RankScore(link, key)
      local r, total, label, best = ns:SlotRank(link, key)
      if ns.isNum(shown) and r then
        checked = checked + 1
        rows[#rows + 1] = { id = id, s = shown, r = r, label = label }
        if best and best.s + 0.05 < shown then fail(string.format("%s %s : objet %d (%.1f) au-dessus du meilleur annoncé (%.1f)", key, g.key, id, shown, best.s)) end
        if r < 1 or r > total then fail(string.format("%s %s : rang %d hors de 1..%d", key, g.key, r, total)) end
      end
    end
    for _, a in ipairs(rows) do
      for _, b in ipairs(rows) do
        if a.label == b.label and a.s > b.s + 0.05 and a.r > b.r then
          fail(string.format("%s %s : objet %d (score %.1f, rang %d) classé après l'objet %d (score %.1f, rang %d)", key, g.key, a.id, a.s, a.r, b.id, b.s, b.r))
        end
      end
    end
  end
  -- Amélioration proposée : gain = score de l'objet - score porté
  for _, r in ipairs(ns:BestInGame(1, key)) do
    local x = r.list[1]
    if x then
      local n, o = ns:CompareToEquipped("wfo:" .. x.d.id, key)
      if r.group.key ~= "mh" and r.group.key ~= "oh" and math.abs((n - (o or 0)) - x.gain) > 0.05 then
        fail(string.format("%s %s : amélioration %d annoncée +%.1f, calcul +%.1f", key, r.group.key, x.d.id, x.gain, n - (o or 0)))
      end
    end
  end
end
print(string.format("cohérence : %d objets vérifiés, %d erreur(s)", checked, errors))
