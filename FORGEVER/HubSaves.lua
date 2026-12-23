-- FORGEVER — Mon personnage : page « Raids de la semaine » (données : Saves.lua)
local _, ns = ...
-- Partie « Mon personnage » : exécutée au démarrage seulement si le choix d'utilisation la comprend (Modules.lua)
ns.DeferModule("perso", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end
local now = ns.ServerNow
local GREEN_T, RED_T, GOLD_T = { 0.35, 1, 0.45 }, { 1, 0.45, 0.4 }, { 1, 0.82, 0.3 }

-- Personnages de niveau 60, celui que tu joues en tête, puis par niveau d'objet
local function sixties()
  local out = {}
  for key, c in pairs(ns.db.chars or {}) do
    if (tonumber(c.level) or 0) >= 60 then out[#out + 1] = { key = key, c = c } end
  end
  table.sort(out, function(a, b)
    local ma, mb = a.key == ns.charKey, b.key == ns.charKey
    if ma ~= mb then return ma end
    if (a.c.ilvl or 0) ~= (b.c.ilvl or 0) then return (a.c.ilvl or 0) > (b.c.ilvl or 0) end
    return a.key < b.key
  end)
  return out
end

-- Ce que ce raid peut t'apporter : le meilleur objet de chaque emplacement, trois au plus
local function raidGains(zid)
  local z, out, seen = ns:InstanceIndex()[zid], {}, {}
  for _, e in ipairs(z and ns:GearEntries(z.ids) or {}) do
    local loc = e.d.loc or ""
    if e.wear and e.gain > 0.05 and not seen[loc] then
      seen[loc] = true
      out[#out + 1] = e
      if #out == 3 then break end
    end
  end
  return out
end
PAGE_FUNCS.saves = function()
  ns:AskSaves()
  clearToolbar()
  hub.pageTitle:SetText("Raids de la semaine")
  local t, reset = now(), ns:RaidReset()
  hub.pageSub:SetText((reset and "Remise à zéro " .. ns.ResetText(reset) .. ". " or "") .. "Tes personnages de niveau 60, lus à leur connexion.")
  local raids, chars = ns:OpenRaids(), sixties()
  local list, free, mine = {}, 0, 0
  local todo = {} -- (la fiche : tes raids encore libres)
  for _, r in ipairs(raids) do
    local n, rows = 0, {}
    local z = r.zid and ns:InstanceIndex()[r.zid]
    local loot = z and next(z.bosses) ~= nil -- (raid dont le butin est connu)
    for _, x in ipairs(chars) do
      local s, unknown = ns:SaveOf(x.key, r)
      local me = x.key == ns.charKey
      local lock = me and not s and ns:RaidLock(r.map) or nil -- (accès pas encore obtenu : le dire avant « Libre »)
      local steps = lock and lock.total > 0 and (lock.done .. " / " .. lock.total) or ""
      local function goLock() hub.attOpen[lock.a.key] = true; ns:ShowHub("attune") end
      if s and me then mine = mine + 1 end
      if me and not (s and (s.k or 0) > 0 and s.d >= s.k) and not (s and (s.k or 0) == 0) then
        todo[#todo + 1] = { icon = "Interface\\Icons\\INV_Misc_Head_Dragon_01", title = ns.RaidName(r), sub = s and string.format("%d boss vaincu%s sur %d", s.d, s.d > 1 and "s" or "", s.k) or lock and ns.FrEn("accès à finir d'abord", "finish its access first") or ns.FrEn("pas encore fait cette semaine", "not done yet this week"),
          right = lock and steps or ns.N(r.size, "joueur", "joueurs"), color = lock and GOLD_T or nil, tip = lock and "Clic : voir la chaîne" or loot and "Clic : boss et butin de ce raid" or nil,
          go = lock and goLock or loot and function() hub.instSel, hub.instTab, hub.instBoss = r.zid, "boss", false; ns:ShowHub("instances") end or nil }
      end
      if not s and not unknown and not lock then n = n + 1 end
      local total = s and s.k or 0 -- (0 : le jeu ne dit pas combien de boss, seulement que le raid est enregistré)
      local all = s and total > 0 and s.d >= total
      rows[#rows + 1] = { key = "save:" .. r.map .. ":" .. x.key, rawTitle = true, title = ns.ShortName(x.key), titleColor = classColor(x.c.class), quality = 1, icon = classIcon(x.c.class),
        sub = s and (total > 0 and string.format("%d boss vaincu%s sur %d", s.d, s.d > 1 and "s" or "", total) or "Déjà enregistré dans ce raid")
          or lock and ns.FrEn("Accès à finir : ", "Access to finish: ") .. ns.Tr(lock.a.name)
          or (unknown and "Connecte-toi une fois avec lui pour le savoir" or "Pas encore fait cette semaine"),
        right = s and ((all or total == 0) and "Fait" or "Commencé") or lock and ns.FrEn("Accès à faire", "Access needed") or (unknown and "?" or "Libre"),
        rightColor = s and ((all or total == 0) and RED_T or GOLD_T) or lock and GOLD_T or (unknown and skin().muted or GREEN_T),
        right2 = s and "libre dans " .. ns.SpanText(s.at - t) or steps, pct = total > 0 and s.d / total * 100 or lock and lock.total > 0 and lock.done > 0 and lock.done / lock.total * 100 or nil,
        tip = lock and "Clic : voir la chaîne" or loot and "Clic : boss et butin de ce raid" or nil,
        onClick = lock and goLock or loot and function() hub.instSel, hub.instTab, hub.instBoss = r.zid, "boss", false; ns:ShowHub("instances") end or nil }
    end
    free = free + n
    if #rows > 0 then
      list[#list + 1] = { header = ns.RaidName(r) .. " · " .. r.size .. " joueurs", count = n .. " libre" .. (n > 1 and "s" or "") }
      for _, x in ipairs(rows) do list[#list + 1] = x end
      if loot and (UnitLevel("player") or 0) >= 60 then
        for _, e in ipairs(raidGains(r.zid)) do
          list[#list + 1] = { id = e.d.id, indent = 24, sub = ns:SourceText(e.d), right = string.format("+%.1f", e.gain), rightColor = GREEN_T,
            right2 = string.format("+%.0f %%", e.pct), extraTip = "Clic : boss et butin de ce raid",
            onClick = function() hub.instSel, hub.instTab, hub.instBoss = r.zid, "boss", false; ns:ShowHub("instances") end }
        end
      end
    end
  end
  if #chars == 0 then
    list[#list + 1] = { title = "Aucun personnage de niveau 60 pour l'instant", quality = 1, icon = "Interface\\Icons\\INV_Misc_Head_Dragon_01",
      sub = "Dès que l'un d'eux y arrive, ses raids de la semaine s'affichent ici." }
  end
  -- Autres instances que le jeu garde en mémoire (donjons à sauvegarde)
  local other = {}
  for key, s in pairs(ns.db.saves or {}) do
    for _, x in ipairs(s.l) do
      if x.at > t and not x.raid then
        local c = (ns.db.chars or {})[key] or {}
        other[#other + 1] = { title = x.n, quality = 1, icon = "Interface\\Icons\\INV_Misc_Key_10", sub = ns.ShortName(key) .. (x.k > 0 and string.format(" · %d boss sur %d", x.d, x.k) or ""),
          right = "Fait", rightColor = RED_T, right2 = "libre dans " .. ns.SpanText(x.at - t), _at = x.at, _c = c.class }
      end
    end
  end
  table.sort(other, function(a, b) if a._at ~= b._at then return a._at < b._at end return a.title .. a.sub < b.title .. b.sub end)
  if #other > 0 then
    list[#list + 1] = { header = "Donjons enregistrés", count = #other }
    for _, x in ipairs(other) do list[#list + 1] = x end
  end
  -- Donjons de la dernière heure
  local hour, max = ns:HourEntries()
  local most = hour[1] and hour[1].count or 0
  list[#list + 1] = { header = "Donjons de la dernière heure", count = #hour }
  for _, x in ipairs(hour) do
    local who = {}
    for _, w in ipairs(x.who) do who[#who + 1] = ns.ShortName(w) end
    local full = x.count >= max
    list[#list + 1] = { key = "heure:" .. x.m, title = x.n, quality = 1, icon = "Interface\\Icons\\INV_Misc_PocketWatch_01",
      sub = (full and "|cffff7366Limite atteinte|r : prochaine entrée à " .. date("%H:%M", x.free) or "Dernière entrée à " .. date("%H:%M", x.last)) .. (#who > 0 and " · " .. table.concat(who, ", ") or ""),
      right = x.count .. " / " .. max, rightColor = full and RED_T or (x.count == max - 1 and GOLD_T or nil), right2 = "", pct = x.count / max * 100 }
  end
  if #hour == 0 then
    list[#list + 1] = { title = "Aucun donjon", quality = 1, icon = "Interface\\Icons\\INV_Misc_PocketWatch_01", sub = "Le jeu permet " .. max .. " entrées par heure dans un même donjon." }
  end
  local me60 = (UnitLevel("player") or 0) >= 60
  ns._Hero({ icon = "Interface\\Icons\\INV_Misc_Head_Dragon_01", over = reset and ns.Tr("Avant la remise à zéro") .. " : " .. ns.SpanText(reset - t) or ns.FrEn("Cette semaine", "This week"),
    title = me60 and ns.N(mine, ns.FrEn("raid fait", "raid done"), ns.FrEn("raids faits", "raids done")) .. ns.FrEn(" sur ", " out of ") .. #raids or ns.FrEn("Au niveau 60", "At level 60"), pct = me60 and #raids > 0 and mine / #raids * 100 or nil,
    line = me60 and ns.FrEn("Ton personnage, cette semaine", "Your character, this week") or ns.FrEn("Les raids s'ouvrent au niveau 60", "Raids open at level 60"),
    stats = { { me60 and (mine .. " / " .. #raids) or "—", "Tes raids faits cette semaine" }, { tostring(free), "Places encore libres en tout" }, { most .. " / " .. max, "Entrées cette heure, même donjon", most >= max and RED_T or nil } },
    head = ns.FrEn("Encore libres pour toi", "Still open for you"), rows = me60 and todo or {}, none = me60 and ns.FrEn("Tous tes raids de la semaine sont faits.", "All your raids are done this week.") or "" })
  showRows(list)
end
end)
