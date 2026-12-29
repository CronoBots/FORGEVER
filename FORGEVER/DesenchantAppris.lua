local _, ns = ...

-- Apprendre de tes désenchantements : chaque objet que tu désenchantes est noté (palier, composant, quantité), pour tout
-- le compte, et les chances affichées se corrigent d'après ce que tu obtiens vraiment. Rien n'est envoyé nulle part.
-- Idée et règles de mélange reprises de l'addon « Disenchant Forever » d'aur3o (MIT, voir NOTICE.md) ; code écrit pour
-- FORGEVER (24/12/2026).
--   WFO_DB.disSeen[palier]["composant x quantité"] = nombre de fois. Le palier : ns.DisenchantParts(…).key, suivi de
--   « + » à côté d'un Récupérateur arcanique. L'objet lui-même n'est pas gardé.
-- Un résultat n'est noté que sans aucun doute : le sort du jeu a réussi, un seul composant est arrivé, et un seul objet
-- a quitté les sacs. Au moindre écart, rien n'est noté.

local SPELL = 13262
local WEIGHT = 500 -- la table d'origine pèse autant que ce nombre de désenchantements
local ENOUGH = 30  -- relevés à partir desquels tes résultats remplacent un taux mal connu
local WRONG = 6    -- écarts types au-delà desquels la table est tenue pour fausse
local WAIT = 20    -- secondes laissées au butin pour arriver et à l'objet pour partir
ns.DIS_LEARN_ENOUGH = ENOUGH

local function on() return ns.ConfortOn and ns:ConfortOn("deLearn") end
local function seen()
  local db = ns.db
  if type(db) ~= "table" then return nil end
  if type(db.disSeen) ~= "table" then db.disSeen = {} end
  return db.disSeen
end

---------------------------------------------------------------------------
-- Ce qui a été vu
---------------------------------------------------------------------------
local totals = {}
function ns.DisenchantNote(key, mat, count)
  local all = seen()
  if not (all and ns.isStr(key) and ns.isNum(mat) and ns.isNum(count) and count >= 1) then return false end
  if type(all[key]) ~= "table" then all[key] = {} end
  local what = mat .. "x" .. count
  all[key][what] = (ns.isNum(all[key][what]) and all[key][what] or 0) + 1
  totals[key] = nil
  return true
end
-- { n = relevés, mats = { [composant] = { times, sum, low, high } } }
local function total(key)
  if totals[key] then return totals[key] end
  local t = { n = 0, mats = {} }
  local all = seen()
  for what, times in pairs(all and type(all[key]) == "table" and all[key] or {}) do
    local mat, count = tostring(what):match("^(%d+)x(%d+)$")
    mat, count = tonumber(mat), tonumber(count)
    if mat and count and ns.isNum(times) and times > 0 then
      local m = t.mats[mat] or { times = 0, sum = 0, low = count, high = count }
      t.mats[mat] = m
      m.times, m.sum = m.times + times, m.sum + times * count
      m.low, m.high = math.min(m.low, count), math.max(m.high, count)
      t.n = t.n + times
    end
  end
  totals[key] = t
  return t
end
-- Nombre de désenchantements notés, tous paliers confondus
function ns.DisenchantSeenCount()
  local n = 0
  for key in pairs(seen() or {}) do n = n + total(key).n end
  return n
end
function ns.DisenchantForget()
  if ns.db then ns.db.disSeen = {} end
  totals = {}
end
-- Réglages : repartir de zéro (après une mise à jour du jeu qui change les chances, par exemple), demandé avant
function ns.DisenchantAskForget()
  local n = ns.DisenchantSeenCount()
  if n == 0 then ns.Notice(ns.FrEn("Aucun désenchantement relevé pour l'instant.", "No disenchant recorded yet.")) return end
  ns.Ask({ text = string.format(ns.FrEn("Oublier tes %d désenchantements relevés ? Les chances affichées reviennent à celles de départ.",
      "Forget your %d recorded disenchants? The chances shown go back to the starting ones."), n),
    accept = ns.FrEn("Oublier", "Forget"), onAccept = function()
      ns.DisenchantForget()
      ns.Notice(ns.FrEn("Relevés de désenchantement oubliés.", "Disenchant records forgotten."))
    end })
end

---------------------------------------------------------------------------
-- La table, corrigée par ce qui a été vu
---------------------------------------------------------------------------
-- La table ne colle pas à tes résultats, même avec beaucoup de malchance
local function wrong(parts, t)
  if t.n < ENOUGH then return false end
  local known = {}
  for _, p in ipairs(parts) do
    known[p[1]] = true
    local m = t.mats[p[1]] or { times = 0, sum = 0 }
    local spread = math.sqrt(t.n * p[2] * (1 - p[2]) + 1)
    if math.abs(m.times - t.n * p[2]) > WRONG * spread then return true end
    local width = p[4] - p[3] + 1
    spread = math.sqrt(m.times * (width * width - 1) / 12 + 1)
    if math.abs(m.sum - m.times * (p[3] + p[4]) / 2) > WRONG * spread then return true end
  end
  for mat, m in pairs(t.mats) do if not known[mat] and m.times > WRONG then return true end end
  return false
end
local function base(parts, t) return { key = parts.key, salvager = parts.salvager, own = t.n } end
-- Seulement ce que tu as vu : { composant, chance, min, max, moyenne }
local function own(parts, t)
  local out = base(parts, t)
  out.learned = "own"
  for mat, m in pairs(t.mats) do out[#out + 1] = { mat, m.times / t.n, m.low, m.high, m.sum / m.times } end
  table.sort(out, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
  return out
end
-- La table, déplacée peu à peu par ce que tu as vu
local function blend(parts, t)
  local got = 0
  for _, p in ipairs(parts) do local m = t.mats[p[1]]; got = got + (m and m.times or 0) end
  local out = base(parts, t)
  out.learned = "blend"
  for i, p in ipairs(parts) do
    local m = t.mats[p[1]] or { times = 0, sum = 0 }
    local w = WEIGHT * p[2]
    out[i] = { p[1], (w + m.times) / (WEIGHT + got), p[3], p[4], w + m.times > 0 and (w * (p[3] + p[4]) / 2 + m.sum) / (w + m.times) or (p[3] + p[4]) / 2 }
  end
  return out
end
function ns.DisenchantLearned(parts)
  if type(parts) ~= "table" or not parts.key or not on() then return parts end
  local t = total(parts.key)
  if t.n == 0 then return parts end
  if parts.unsure and t.n < ENOUGH then parts.own = t.n; return parts end
  if parts.unsure or wrong(parts, t) then return own(parts, t) end
  return blend(parts, t)
end

---------------------------------------------------------------------------
-- Noter un désenchantement
---------------------------------------------------------------------------
local cast -- { t, bags = { [lien] = nombre }, salvager, done, mat, count }
local dropped -- (tests) pourquoi le dernier relevé a été laissé
local function now() return GetTime and GetTime() or 0 end
local function drop(why) cast, dropped = nil, why end
-- Armes et armures vertes ou mieux des sacs, par lien
local function gear()
  if ns._DisBags then return ns._DisBags() end
  local out = {}
  if not ns.ConfortEachBagSlot then return out end
  ns.ConfortEachBagSlot(function(i)
    local link = ns.isStr(i.hyperlink) and i.hyperlink
    if link and ns.isNum(i.quality) and i.quality >= 2 then out[link] = (out[link] or 0) + (ns.isNum(i.stackCount) and i.stackCount or 1) end
  end)
  return out
end
local function materials()
  if not ns.DIS_MATS_ALL then
    local t = {}
    local function add(row) for _, p in ipairs(row) do if type(p) == "table" then t[p[1]] = true end end end
    for _, g in ipairs(ns.DISENCHANT_GREEN) do t[g[2]] = true; t[g[5]] = true; if g[8] then t[g[8]] = true end end
    for _, q in pairs(ns.DISENCHANT_HIGH) do for _, g in ipairs(q) do for i = 2, #g do t[g[i][1]] = true end end end
    for _, g in ipairs(ns.DISENCHANT_RARE_LOW) do add(g[2]); add(g[3]) end
    for _, g in ipairs(ns.DISENCHANT_EPIC_HIGH) do add(g[2]) end
    for _, id in pairs(ns.DISENCHANT_WEAPON_ESSENCE) do t[id] = true end
    ns.DIS_MATS_ALL = t
  end
  return ns.DIS_MATS_ALL
end
local function save(link, c)
  local f = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if type(f) ~= "function" then return drop("pas d'information sur l'objet") end
  local id = tonumber(link:match("item:(%d+)"))
  local ok, _, _, quality, ilvl, _, _, _, _, _, _, _, class = pcall(f, link)
  if not (ok and id and ns.isNum(quality) and ns.isNum(ilvl) and (class == 2 or class == 4)) then return drop("objet inconnu") end
  local parts = ns.DisenchantParts(quality, ilvl, class == 2, id, c.salvager)
  if not (parts and parts.key) then return drop("objet à part") end
  -- (un bleu qui ne donne pas son éclat est un cas à part : il ne dit rien des autres)
  if quality == 3 and ilvl > 20 then
    local expected = false
    for _, p in ipairs(parts) do expected = expected or p[1] == c.mat end
    if not expected then return drop("bleu à part") end
  end
  dropped = nil
  ns.DisenchantNote(parts.key, c.mat, c.count)
end
local function resolve(last)
  local c = cast
  if not (c and c.done and c.mat) then return end
  local gone, n = nil, 0
  local have = gear()
  for link, before in pairs(c.bags) do
    local less = before - (have[link] or 0)
    if less > 0 then gone, n = link, n + less end
  end
  if n == 1 then cast = nil; save(gone, c)
  elseif n > 1 then drop("plusieurs objets partis")
  elseif last then drop("l'objet n'est pas parti") end
end
local R = {}
ns._DisRecorder = R -- (tests)
function R.Dropped() return dropped end
-- guid : l'identifiant que le jeu donne à cette incantation. Un second appui pendant l'incantation fait dire au jeu
-- « échec » pour une AUTRE incantation : il ne doit ni effacer le relevé en cours ni le valider (24/12/2026).
function R.Start(guid)
  resolve(true)
  cast = nil
  if not on() then return end
  local salvager = ns.NearSalvager and ns.NearSalvager()
  if salvager == nil then return drop("récupérateur illisible") end
  cast = { t = now(), bags = gear(), salvager = salvager, guid = guid }
end
local function other(guid) return cast and cast.guid ~= nil and guid ~= nil and guid ~= cast.guid end
function R.Stop(guid) if cast and not cast.done and not other(guid) then cast = nil end end
local function expired() if cast and now() > cast.t + WAIT then drop("trop long") end end
function R.Success(guid)
  expired()
  if not cast or other(guid) then return end
  cast.done, cast.t = true, now()
  if (ns.NearSalvager and ns.NearSalvager()) ~= cast.salvager then return drop("récupérateur changé en route") end
  resolve()
end
-- kind : la sorte du message (ns.LootMessage). Un composant que tu viens de fabriquer n'est pas le butin d'un
-- désenchantement.
function R.Loot(id, n, kind)
  expired()
  if kind == "craft" then return end
  if not (cast and ns.isNum(id) and materials()[id]) then return end
  if cast.mat and cast.mat ~= id then return drop("deux composants") end
  cast.mat, cast.count = id, (cast.count or 0) + (ns.isNum(n) and n or 1)
  resolve()
end
function R.Bags() expired(); resolve() end

local f = CreateFrame("Frame")
for _, e in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED" }) do
  pcall(f.RegisterUnitEvent, f, e, "player")
end
pcall(f.RegisterEvent, f, "CHAT_MSG_LOOT"); pcall(f.RegisterEvent, f, "BAG_UPDATE_DELAYED")
-- (une seule fonction, écrite une fois : avant, une nouvelle était créée à chaque sort lancé, chaque butin et chaque
-- changement des sacs, chez toutes les classes)
local function handle(ev, a, guid, spell)
  if ev == "CHAT_MSG_LOOT" then
    local id, _, n, _, kind = ns.LootMessage(a)
    if id then R.Loot(id, n, kind) end
  elseif ev == "BAG_UPDATE_DELAYED" then R.Bags()
  elseif not ns.isNum(spell) or spell ~= SPELL then return
  elseif ev == "UNIT_SPELLCAST_START" then R.Start(ns.isStr(guid) and guid or nil)
  elseif ev == "UNIT_SPELLCAST_SUCCEEDED" then R.Success(ns.isStr(guid) and guid or nil)
  else R.Stop(ns.isStr(guid) and guid or nil) end
end
f:SetScript("OnEvent", function(_, ev, a, guid, spell)
  -- (aucun désenchantement en cours : le butin et les sacs ne nous apprennent rien)
  if not cast and (ev == "CHAT_MSG_LOOT" or ev == "BAG_UPDATE_DELAYED") then return end
  -- (une erreur ici ne doit jamais gêner un désenchantement ; en combat le jeu cache ces valeurs)
  pcall(handle, ev, a, guid, spell)
end)
