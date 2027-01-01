-- Lot B2 : armurerie (Équipement › Ensembles). Choix du palier (T0, T0.5, T1 de Forever, T1, T2, T3, JcJ) et « Afficher »
-- sur chaque pièce : la page du donjon sur le boss qui la donne (pièce de palier : le boss de son jeton), sa quête, ou les
-- métiers pour une pièce d'artisanat.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 60, faction = "Horde", name = "Test" }
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()
local function rows() return WFOHubFrame.list end
local function find(pred) for _, d in ipairs(rows()) do if pred(d) then return d end end end
local S = ns._SetsView

-- Paliers (avec les ensembles à venir : le Cœur du Magma et la suite ne sont pas encore ouverts)
S.soon = true
ns:ShowHub("sets")
local hub = WFOHubFrame
local function subsShown()
  local subs = {}
  for _, d in ipairs(rows()) do if d.key and d.key:find("^set:") then subs[#subs + 1] = d.sub end end
  return subs
end
for _, t in ipairs({ { "t1", "Palier 1 · Cœur du Magma" }, { "t2", "Palier 2 · Repaire de l'Aile noire" }, { "t3", "Palier 3 · Naxxramas" },
  { "t0", "Ensemble de donjon 1" }, { "t05", "Ensemble de donjon 2" }, { "t1f", "Palier 1 de Forever" }, { "pvpr", "Sans rang (rare)" } }) do
  S.tier = t[1]; ns:ShowHub("sets")
  local subs, ok = subsShown(), true
  for _, s in ipairs(subs) do if not s:find(t[2], 1, true) then ok = false end end
  check("palier " .. t[1] .. " : ses ensembles seulement", #subs >= 1 and ok, #subs .. " · " .. table.concat(subs, " | "))
end
S.tier = false; ns:ShowHub("sets")
local all = #subsShown()
check("tous les paliers : plus d'ensembles", all > 7, all)

-- « Afficher » : une pièce du T1 de Forever mène au boss qui la donne (son jeton)
S.tier = "t1f"; ns:ShowHub("sets")
local set = find(function(d) return d.key and d.key:find("^set:") end)
set.onClick()
local piece = find(function(d) return d.indent == 24 and d.id and d.onClick and ns.DBItem(d.id).src:sub(1, 2) == "d:" end)
check("pièce : « Afficher » et ce qu'il fait", piece and piece.right2 == "Afficher ›" and piece.extraTip and piece.extraTip:find("boss", 1, true), piece and piece.right2)
local d = ns.DBItem(piece.id)
local t, a, b = ns.ParseSource(d.src)
check("pièce de palier : elle tombe sous forme de jeton", ns.TOKEN_ITEMS[piece.id] ~= nil)
piece.onClick()
check("clic : page des donjons, sur le bon raid et le bon boss", hub.page == "instances" and hub.instTab == "boss" and hub.instBoss == tonumber(b)
  and (hub.instSel == tonumber(a) or hub.instSel == ns.WingOf(tonumber(a), "d", b)), tostring(hub.page) .. " " .. tostring(hub.instSel) .. " " .. tostring(hub.instBoss))
-- Pièce vendue (jeton à échanger) : pas de bouton
S.tier = "t1f"; ns:ShowHub("sets"); set = find(function(d) return d.key and d.key:find("^set:") end); S.open = nil; set.onClick()
local vend = find(function(d) return d.indent == 24 and d.id and ns.DBItem(d.id).src:sub(1, 2) == "v:" end)
-- (depuis le 20/12/2026, plus aucune pièce de palier n'est vendue : toutes ont leur boss)
check("pièce de marchand : pas d'« Afficher »", vend == nil or (not vend.onClick and not vend.right2))
-- T3 : une quête de Naxxramas
local q
for _, s in ipairs(ns:SetCatalog("WARRIOR", "raid", true)) do
  if s.sub == "Palier 3 · Naxxramas" then for _, id in ipairs(s.i) do local x = ns.DBItem(id); if x and x.src:sub(1, 2) == "q:" then q = id end end end
end
local go, kind = ns.SetPieceAction(q)
check("pièce du T3 : sa quête", go and kind == "quest")
go()
check("clic : le raid, onglet des quêtes", hub.page == "instances" and hub.instTab == "quests" and hub.instQuest ~= nil, tostring(hub.instTab))
-- Pièce qui tombe sur les monstres du donjon : la page du donjon, sans boss
local trash
for _, s in ipairs(ns:SetCatalog("WARRIOR", "dungeon", true)) do
  for _, id in ipairs(s.i) do local x = ns.DBItem(id); if x and x.src and x.src:match("^d:%d+:0:") then trash = id end end
end
go = ns.SetPieceAction(trash)
if go then go() end
check("monstres du donjon : la page du donjon, sans boss", go and hub.page == "instances" and hub.instBoss == false, trash)

-- Pièce d'artisanat : la page des métiers ; pièce de marchand JcJ : rien
local craft, pvp
for _, s in ipairs(ns.SET_CATALOG) do
  for _, id in ipairs(s.i) do
    local x = ns.DBItem(id)
    local tt = x and ns.ParseSource(x.src)
    if tt == "c" and not craft then craft = id end
    if s.g == "pvp" and tt ~= "d" and tt ~= "q" and tt ~= "c" and not pvp then pvp = id end
  end
end
local go, kind = ns.SetPieceAction(craft)
check("pièce d'artisanat : sa recette", go and kind == "recipe", kind)
go(); check("clic : page des métiers", hub.page == "profs", hub.page)
do
  local act, what = ns.SetPieceAction(15051) -- (Epaulières en écailles de dragon noir, travail du cuir)
  for _, b in pairs(ns.db.craftBook or {}) do b.line = 393 end -- (dernier métier regardé : le dépeçage)
  act(); RunTimers()
  local e = ns:RecipeBySpell(19094)
  check("pièce fabriquée : sa recette, dans son métier", what == "recipe" and e.item == 15051 and (function() for _, b in pairs(ns.db.craftBook) do if b.line == e.line then return true end end end)()
    and hub.craftView and hub.craftView:IsShown(), tostring(what) .. " " .. tostring(hub.page))
end
check("pièce PvP de marchand : pas de bouton", pvp and ns.SetPieceAction(pvp) == nil, pvp)
S.tier = false; S.open = nil

-- Pièces à toi mais pas sur toi (captures du 31/12/2026 : « prochain bonus à 2 pièces » sous un 2 / 2 vert) : la ligne
-- dit de les porter ; avec trop peu de pièces, elle annonce toujours le prochain palier
do
  local keep = ns.SetPieces
  local function with(n)
    ns.SetPieces = function(_, set)
      local out, have = {}, math.min(n, #set.i)
      for i, id in ipairs(set.i) do out[i] = { id = id, st = i <= have and "bags" or nil } end
      return out, have, 0, 0
    end
    S.tier, S.open = false, nil; ns:ShowHub("sets")
    local t = {}
    for _, d in ipairs(rows()) do if d.key and d.key:find("^set:") and d.right2 then t[#t + 1] = d end end
    return t
  end
  local all, bad = with(99), 0
  for _, d in ipairs(all) do if not d.right2:find("^porte %d+ pièces pour le bonus$") then bad = bad + 1 end end
  check("toutes les pièces en sac : « porte N pièces pour le bonus »", #all > 5 and bad == 0, #all .. " lignes, " .. bad .. " · " .. tostring(all[1] and all[1].right2))
  local one, nxt, wear = with(1), 0, 0
  for _, d in ipairs(one) do if d.right2:find("^prochain bonus à") then nxt = nxt + 1 elseif d.right2:find("^porte") then wear = wear + 1 end end
  check("une seule pièce : « prochain bonus à N pièces », jamais « porte »", nxt > 5 and wear == 0, nxt .. " / " .. wear)
  ns.SetPieces = keep
end
print(fails == 0 and "ENSEMBLES B2 OK" or (fails .. " échec(s)"))
if fails > 0 then os.exit(1) end
