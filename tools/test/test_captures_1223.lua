-- Relecture des captures du 23/12/2026 au soir : ce qui se voyait encore à l'écran
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(name, ok, got)
  if not ok then fails = fails + 1 end
  print((ok and "OK     " or "ÉCHEC  ") .. name .. ((not ok and got ~= nil) and ("  → " .. tostring(got)) or ""))
end
ns:ShowHub("home")
local hub = WFOHubFrame

-- Accueil : deux pages du même nom, une seule ligne
ns.db.hubRecent = { "g:ach", "gear", "g:artisans" }
ns:ShowHub("gear"); ns:ShowHub("home")
local seen, twice = {}, nil
for _, r in ipairs(hub.topNav.row) do if r.b then local t = r.b.label._text; if seen[t] then twice = t end; seen[t] = true end end
check("accueil : aucun nom de page en double", twice == nil, twice)

-- Ensembles : seule l'origine ouverte s'allume ; clic sur « Ensembles » : toutes
ns._SetsView.group = "raid"; ns:ShowHub("sets")
check("ensembles : l'origine allumée, pas la page", hub.navButtons["sets:raid"].active and hub.navButtons.sets.subOn)
hub.navButtons.sets._scripts.OnClick(hub.navButtons.sets, "LeftButton")
check("clic sur Ensembles : toutes les origines", ns._SetsView.group == nil and not hub.navButtons.sets.subOn)

-- Tous les objets : le nom arrive après coup
hub.query = ""; ns:ShowHub("lookup")
local row
for _, r in ipairs(hub.rows) do if r._shown and r.data and r.data.right2Item then row = row or r end end
check("tous les objets : l'objet à droite est relu", row ~= nil)
if row then
  local real = C_Item.GetItemInfo
  C_Item.GetItemInfo = function(id, ...) if id == row.data.right2Item then return "Nom français", "|Hitem:1|h[Nom français]|h", 4 end return real(id, ...) end
  ns:RefreshHubItems()
  check("nom arrivé : la ligne le montre", row.right2._text:find("Nom français", 1, true) ~= nil, row.right2._text)
  C_Item.GetItemInfo = real
end

-- Récompenses JcJ : la même pièce une seule fois
ns:ShowHub("pvpshop"); hub.navButtons["pvpshop:armor"]._scripts.OnClick(hub.navButtons["pvpshop:armor"], "LeftButton")
local names, dup, n = {}, nil, 0
for _, d in ipairs(hub.list) do
  if d.id then
    n = n + 1
    local x = ns.DBItem(d.id)
    local st = {}
    for k, v in pairs(x.stats or {}) do st[#st + 1] = k .. v end
    table.sort(st)
    local k = tostring(ns.KeptItemName(d.id)) .. (x.loc or "") .. (x.ilvl or 0) .. table.concat(st)
    if names[k] then dup = k end
    names[k] = true
  end
end
check("armures JcJ : aucune pièce en double (" .. n .. ")", n > 5 and dup == nil, dup)

-- Prix marchand pas encore chargé : demandé une fois, la page est refaite à son arrivée
local realI, asked = C_Item.GetItemInfo, 0
local realR = C_Item.RequestLoadItemDataByID
C_Item.GetItemInfo = function() return nil end
C_Item.RequestLoadItemDataByID = function() asked = asked + 1 end
ns._sellWait = nil
ns:VendorSellPrice(987654); ns:VendorSellPrice(987654)
check("prix marchand : demandé une seule fois", asked == 1 and ns._sellWait == true, asked)
C_Item.GetItemInfo, C_Item.RequestLoadItemDataByID = realI, realR
ns:RefreshHubItems()
check("prix arrivé : plus rien en attente", ns._sellWait == nil)

-- Techniques des familiers : ce qui reste à apprendre avant ce qui est fini
local known = {}
for _, a in ipairs(ns.PET_ABILITIES) do if a[1] == "Bite" then for _, r in ipairs(a.r) do known[r[4]] = true end elseif a[1] == "Claw" then known[a.r[1][4]] = true end end
ns.PetSpellKnown = function(id) return known[id] or false end
ns._PetsView.view = "abi"; ns:ShowHub("pets")
local order = {}
for _, d in ipairs(hub.list) do if tostring(d.key):find("^pa:") then order[#order + 1] = d.key end end
check("techniques : commencée d'abord, finie à la fin", order[1] == "pa:Claw" and order[#order] == "pa:Bite", (order[1] or "?") .. " … " .. (order[#order] or "?"))

-- Accueil : même cadrage que la page Équipement (proportions, pieds au même endroit du sol)
do
  hub.query = ""; ns:ShowHub("home"); RunTimers()
  local w, h = ns._ArmoryModelSize()
  local m, H = hub.homeView.hero.model, ns.HubEnv.BODY_H
  m.SetSize = function(self, x, y) self._w, self._h = x, y end
  m.SetPoint = function(self, ...) self._pt = { ... } end
  -- (le cadre du personnage : la page moins « À régler », rangé dessous depuis le tableau de bord du 26/12/2026)
  local hero = hub.homeView.hero
  hero.SetHeight = function(self, x) self._hh = x end
  ns:ShowHub("home")
  H = rawget(hero, "_hh") or H
  check("accueil : proportions du personnage", math.abs(m._w / m._h - w / h) < 0.001, m._w .. " x " .. m._h)
  local top = -m._pt[#m._pt]
  check("accueil : les pieds à 76 % du cadre", math.abs((top + 0.825 * m._h) / H - 0.76) < 0.001, (top + 0.825 * m._h) / H)
end
-- Plan du jour : l'appel aux armes de la semaine, et la réputation la plus proche du rang suivant
do
  local real, f0 = ns.RepStatus, ns:RepCatalog()[1]
  ns.RepStatus = function(_, f) if f == f0 then return 5, "Long-Guet", 5000, 6000 end return 4, "X", 0, 3000 end
  local call, rep
  for _, d in ipairs(ns._HomeTodo()) do if d.key == "todo:call" then call = d elseif d.key == "todo:rep" then rep = d end end
  check("plan du jour : l'appel aux armes", call and type(call.onClick) == "function")
  check("plan du jour : la réputation tout près", rep and rep.title == "Long-Guet" and rep.sub:find("Honoré", 1, true) and rep.right == "83 %", rep and rep.sub .. " " .. rep.right)
  ns.RepStatus = real
end
-- Ensembles : une origine de trois ensembles au plus montre leurs pièces d'emblée ; un clic les referme
do
  local V, ok = ns._SetsView, nil
  for _, g in ipairs({ "world", "raid", "craft", "dungeon", "pvp" }) do
    V.group, V.tier, V.open, V.started, V.shut = g, nil, nil, false, nil
    ns:ShowHub("sets")
    local sets, pieces = {}, 0
    for _, d in ipairs(hub.list) do if tostring(d.key):find("^set:") then sets[#sets + 1] = d elseif d.id and d.indent then pieces = pieces + 1 end end
    if #sets > 0 and #sets <= 3 then
      ok = pieces > 0
      sets[1].onClick()
      local after = 0
      for _, d in ipairs(hub.list) do if d.id and d.indent then after = after + 1 end end
      ok = ok and after < pieces
      break
    end
  end
  check("ensembles : peu d'ensembles, pièces visibles et refermables", ok == true, ok)
end
-- Raids de la semaine : ce que chaque raid t'apporte
do
  ns:ShowHub("saves")
  local n, bad = 0, false
  for _, d in ipairs(hub.list) do if d.id and d.indent then n = n + 1; bad = bad or not (d.sub and d.right:find("^%+") and d.onClick) end end
  check("raids : leurs meilleurs objets pour toi (" .. n .. ")", n >= 3 and not bad, n)
end
-- Quêtes de classe : la suite à faire est ouverte, et se referme
do
  ns._ClassQuestsView.open = nil; ns:ShowHub("cquests")
  local steps, head = 0, nil
  for _, d in ipairs(hub.list) do if d.indent then steps = steps + 1 elseif not head and tostring(d.title):find("^▼") then head = d end end
  check("quêtes de classe : les étapes visibles", steps > 0 and head ~= nil, steps)
  if head then head.onClick(); local left = 0; for _, d in ipairs(hub.list) do if d.indent then left = left + 1 end end; check("… et un clic les referme", left == 0, left) end
end

print(fails == 0 and "OK" or (fails .. " échec(s)"))
if fails > 0 then error(fails .. " échec(s)") end
