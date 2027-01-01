local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module JcJ : la table partagée de FORGEVER, Data.lua)

do -- (variables à part : rien ne se mêle au reste du fichier)
-- Aide pendant un champ de bataille (Réglages › Donjons et raids › « Aide pendant la partie ») : une petite fenêtre
-- avec les bases attaquées et le temps avant leur prise, les drapeaux, et le score avec la fin estimée.
-- Lecture seule de ce que le jeu affiche déjà : points de la carte (C_AreaPoiInfo), barre du haut de l'écran
-- (C_UIWidgetManager), drapeaux de la carte (C_PvP.GetBattlefieldFlagPosition) et annonces du champ de bataille.
-- Jamais le journal de combat, aucune action du joueur faite à sa place.
--
-- Durée avant la prise d'une base attaquée, si personne ne la défend. Le jeu la donne parfois lui-même
-- (GetAreaPOISecondsLeft) : elle prime alors. Sinon, valeur de départ puis durée réellement vue en partie, retenue et
-- qui la remplace peu à peu. Alterac : 5 minutes avant le patch 2.3.0, 4 minutes ensuite (warcraft.wiki.gg, page
-- « Alterac Valley », historique des patchs) ; Forever suit le jeu d'origine, d'où 5. Arathi : 1 minute, vérifiée en
-- partie par le joueur le 19/12/2026 ; la durée vue en partie la corrige au besoin.
-- Le rythme de points par base n'est pas pris dans une table : celle du wiki date d'après le jeu d'origine (victoire à
-- 1 500 et non 2 000). Il est mesuré en partie, depuis la dernière base prise ou défendue.

local overlayOn, overflow -- (plus bas)
local function num(v) return ns.isNum(v) and v or nil end
local function str(v) return ns.isStr(v) and v or nil end
local function now() return GetTime and GetTime() or 0 end
local DEFAULT_DUR = { [529] = 60, [2997] = 60, [30] = 300 } -- (numéro d'instance : bassin d'Arathi, îles des Sombrelances, vallée d'Alterac)
local FALLBACK_DUR = 60
-- Couleur d'un temps de prise : celle du camp qui capture, jusqu'à la fin (21/12/2026, « les temps affichés doivent avoir la
-- couleur de la faction qui capture » : le rouge des dix dernières secondes se confondait avec la Horde) ; jaune : pas su
local SIDE = { Alliance = { 0.35, 0.6, 1 }, Horde = { 1, 0.3, 0.3 } }
local function sideColor(side) return SIDE[side or ""] or { 1, 0.82, 0 } end
-- Camp qui attaque, d'après le dessin de la base sur la carte (planche des points de la carte du jeu d'origine : Arathi, cinq
-- dessins par base, neutre, attaquée puis tenue par l'Alliance, attaquée puis tenue par la Horde ; Alterac : cimetières et tours)
local AV_SIDE = { [4] = "Alliance", [9] = "Alliance", [12] = "Horde", [14] = "Horde" }
-- Îles des Sombrelances : état de chaque dessin, table AreaPOIState du client de Forever (23/12/2026, « plus de temps sur
-- objectif » : 149 et 154, attaquées par la Horde, avaient été retenus comme des bases tenues). Camp, ruines, tour, crique.
local DS_FIGHT = { [32] = "Alliance", [218] = "Alliance", [152] = "Alliance", [147] = "Alliance",
  [34] = "Horde", [219] = "Horde", [154] = "Horde", [149] = "Horde" }
local DS_CALM = { [31] = true, [217] = true, [150] = true, [145] = true, [33] = true, [215] = true, [151] = true, [146] = true,
  [35] = true, [216] = true, [153] = true, [148] = true }
local UI_MAP = { [2997] = 2524 } -- (sa carte)
local function iconSide(map, i)
  if not num(i) then return nil end
  if map == 2997 then return DS_FIGHT[i] end
  if map == 30 then return AV_SIDE[i] end
  if map == 529 and i >= 16 and i <= 40 then return ({ [1] = "Alliance", [3] = "Horde" })[(i - 16) % 5] end
end
-- Dessin connu : "contested" (attaquée) ou "held" (tenue ou neutre) ; nil : pas su, appris en jouant
local function iconState(map, i)
  if iconSide(map, i) then return "contested" end
  if num(i) and ((map == 2997 and DS_CALM[i]) or (map == 529 and i >= 16 and i <= 40)) then return "held" end
end
-- Camp qui tient la base (Arathi, même planche)
local function iconOwner(map, i)
  if num(i) and map == 529 and i >= 16 and i <= 40 then return ({ [2] = "Alliance", [4] = "Horde" })[(i - 16) % 5] end
end
local function mySide() local ok, f = pcall(UnitFactionGroup, "player"); return ok and SIDE[f or ""] and f or nil end

local function on(key) return ns.ConfortOn and ns:ConfortOn("bgHelper") and (not key or ns:ConfortOn(key)) end
local function inBattleground()
  local ok, name, kind, _, _, _, _, _, map = pcall(GetInstanceInfo)
  if ok and kind == "pvp" then return true, num(map) or 0, str(name) end
  return false
end
-- Ce qui a été appris en jouant, par champ de bataille : états d'une base (attaquée ou tenue) et durée réelle d'une prise
local function learned(map)
  ns.db.bgLearn = type(ns.db.bgLearn) == "table" and ns.db.bgLearn or {}
  local l = ns.db.bgLearn[map]
  if type(l) ~= "table" then l = { contested = {}, owned = {}, sum = 0, n = 0 }; ns.db.bgLearn[map] = l end
  return l
end
local function duration(map)
  local l = learned(map)
  local base = DEFAULT_DUR[map] or FALLBACK_DUR
  -- (une minute est sûre dans ces deux-là : une moyenne trop loin vient d'une base mal lue)
  if (l.n or 0) >= 2 and not (base == 60 and math.abs(l.sum / l.n - 60) > 3) then return l.sum / l.n end
  return base
end

---------------------------------------------------------------------------
-- Bases : un changement de dessin d'un point de la carte = une base attaquée, défendue ou prise
---------------------------------------------------------------------------
local game -- partie en cours : { map, uiMap, name, nodes = {}, flags = {}, carrier = {}, score = {}, started }
local function sigOf(p)
  return tostring(p.atlasName or "") .. "#" .. tostring(p.textureIndex or "")
end
-- Une base change de numéro quand elle change d'état : elle est reconnue à sa place, sinon à son nom, et garde sa fiche
-- (21/12/2026, « Tu tiens 4 bases » avec deux : l'ancienne restait comptée). Les fiches d'une base disparue sont oubliées.
local bare -- (plus bas)
local function sameBases(here)
  local now = {}
  for _, e in ipairs(here) do now[e[1]] = true end
  for _, e in ipairs(here) do
    local id, p = e[1], e[2]
    if not game.nodes[id] then
      local pos = (type(p.position) == "table" or type(p.position) == "userdata") and p.position or {}
      local x, y, key = num(pos.x), num(pos.y), bare(p.name)
      for old, n in pairs(game.nodes) do
        if not now[old] and not tostring(old):find("^say:") and ((x and y and n.x and n.y and math.abs(x - n.x) + math.abs(y - n.y) < 0.02) or bare(n.name) == key) then
          game.nodes[old] = nil; game.nodes[id] = n
          break
        end
      end
    end
  end
  if #here > 0 then for old in pairs(game.nodes) do if not now[old] and not tostring(old):find("^say:") then game.nodes[old] = nil end end end
end
local function scanNodes(t)
  local C = C_AreaPoiInfo
  if not (C and C.GetAreaPOIForMap and C.GetAreaPOIInfo and game.uiMap) then return end
  local ok, ids = pcall(C.GetAreaPOIForMap, game.uiMap)
  if not ok or type(ids) ~= "table" then return end
  local L, dur = learned(game.map), duration(game.map)
  local here = {}
  for _, id in ipairs(ids) do
    local ok2, p = pcall(C.GetAreaPOIInfo, game.uiMap, id)
    if ok2 and type(p) == "table" and str(p.name) then here[#here + 1] = { id, p } end
  end
  -- (entré avant que le jeu sache où tu es : la carte de la ville d'avant restait lue toute la partie)
  if #here == 0 and not UI_MAP[game.map] then
    local okM, m = pcall(C_Map and C_Map.GetBestMapForUnit or function() end, "player")
    if okM and num(m) then game.uiMap = m end
  end
  sameBases(here)
  for _, e in ipairs(here) do
    local id, p = e[1], e[2]
    do
      local sig = sigOf(p)
      local left
      if C.GetAreaPOISecondsLeft then
        local ok3, s = pcall(C.GetAreaPOISecondsLeft, id)
        left = ok3 and num(s) and s > 0 and s or nil
      end
      local n = game.nodes[id]
      if not n then
        -- Vue pour la première fois : tenue ou neutre, sauf si le jeu donne un temps
        n = { name = p.name, sig = sig, t = t, ends = left and t + left or false, exact = left ~= nil }
        game.nodes[id] = n
        -- (début de partie seulement : arrivé en cours de partie, une base peut déjà être attaquée)
        if not left and game.fresh and (game.started or 0) >= t - 5 and not L.contested[sig] then L.owned[sig] = true end
      elseif sig ~= n.sig then
        local was, since = n.sig, t - n.t
        local contested
        local known = iconState(game.map, p.textureIndex)
        local said = n.said and t - n.said < 5 and (not known or (n.said_kind == "assault") == (known == "contested"))
        if left then contested = true
        elseif known then
          contested = known == "contested"
          if not contested then
            game.controlAt = t
            if n.ends and not said and math.abs(since - dur) <= 8 then
              L.sum, L.n = (L.sum or 0) + since, (L.n or 0) + 1
              if L.n > 20 then L.sum, L.n = L.sum / L.n * 20, 20 end
            end
          end
        elseif said then contested = n.said_kind == "assault" -- (annonce du champ de bataille juste avant : elle prime)
        elseif n.ends and math.abs(since - dur) <= 8 then
          -- Fin du temps : la base est prise (durée réelle retenue)
          contested = false
          L.contested[was] = true; L.owned[sig] = true
          game.controlAt = t
          L.sum, L.n = (L.sum or 0) + since, (L.n or 0) + 1
          if L.n > 20 then L.sum, L.n = L.sum / L.n * 20, 20 end
        elseif n.ends and sig == n.prev then contested = false; L.owned[sig] = true; game.controlAt = t -- (revenue à l'état d'avant : défendue)
        elseif L.owned[sig] then contested = false
        else contested = true end
        if contested then L.contested[sig] = true; L.owned[sig] = nil end
        n.prev, n.sig, n.t = was, sig, t
        -- (annoncée : son temps vient de l'annonce, gardé)
        if not said then n.ends = contested and (left and t + left or t + dur) or false; n.exact = left ~= nil; n.side = nil end
        if contested and not n.side then n.side = iconSide(game.map, p.textureIndex) end
      elseif left then
        n.ends, n.exact = t + left, true
        n.side = n.side or iconSide(game.map, p.textureIndex)
      end
      n.name = p.name
      n.seen = t
      n.atlas, n.tex = str(p.atlasName), num(p.textureIndex) -- (son dessin sur la carte, repris devant son nom)
      -- (dessin en retard sur la prise : l'annonce, ou le temps écoulé, donne déjà le camp ; 21/12/2026, « 4 sur 3 » avec
      -- les cinq bases)
      n.owner = iconOwner(game.map, p.textureIndex) or (n.tookAt and t - n.tookAt < 10 and n.took) or (n.ends and n.ends <= t and t - n.ends < 15 and n.side) or nil
      -- (place sur la carte, pour le temps écrit sous le point)
      local pos = p.position
      if type(pos) == "table" or type(pos) == "userdata" then n.x, n.y = num(pos.x), num(pos.y) end
    end
  end
  game.fresh = false
end

---------------------------------------------------------------------------
-- Drapeaux : sur la carte quand ils ont quitté leur base ; le porteur, d'après l'annonce du champ de bataille
---------------------------------------------------------------------------
local function flagSide(tex)
  local s = tostring(tex or ""):lower()
  if s:find("alliance") then return "Alliance" end
  if s:find("horde") then return "Horde" end
end
local function scanFlags(t)
  local count = rawget(_G, "GetNumBattlefieldFlagPositions")
  local pos = C_PvP and C_PvP.GetBattlefieldFlagPosition
  if not (count and pos and game.uiMap) then return end
  local ok, n = pcall(count)
  n = ok and num(n) or 0
  local out = {}
  for i = 1, n do
    local ok2, x, _, tex = pcall(pos, i, game.uiMap)
    if ok2 and num(x) then out[flagSide(tex) or ("#" .. i)] = true end
  end
  for side in pairs(out) do game.flags[side] = game.flags[side] or t end
  for side in pairs(game.flags) do if not out[side] then game.flags[side] = nil; game.carrier[side] = nil end end
end
-- « Le drapeau de la Horde a été ramassé par X ! » / « The Horde flag was picked up by X! »
-- Bases annoncées par le champ de bataille (19/12/2026 : rien n'était vu sur la carte) : « X a pris l'écurie ! Si
-- personne n'intervient, l'Alliance s'en emparera dans 1 minute ! », « X a défendu la ferme ! », « La Horde a pris la
-- mine ! » (et en anglais : « has assaulted the Stables! … in 1 minute! », « has defended », « has taken »). Le nom de
-- la base est cherché parmi les points de la carte ; l'annonce donne la durée, la carte ne sert plus qu'à la place.
local function fold(s) return ns.Fold and ns.Fold(s) or s:lower() end
-- Nom d'une base sans article ni pluriel (« l'écurie », « L’Écurie », « les écuries » → « ecurie »)
function bare(s)
  s = fold(s):gsub("’", "'")
  s = s:gsub("^l'", ""):gsub("^la ", ""):gsub("^le ", ""):gsub("^les ", ""):gsub("^the ", "")
  return (s:gsub("s$", ""))
end
-- Même base sous deux noms (22/12/2026 : « Mine d'or » sur la carte, « la mine » dans l'annonce, comptée deux fois) : le nom
-- court est le premier ou le dernier mot de l'autre, et aucune autre base de la partie n'a ce mot
local function sameName(a, b)
  if a == b then return true end
  if #a > #b then a, b = b, a end
  if #a < 4 or not (b:sub(1, #a + 1) == a .. " " or b:sub(-#a - 1) == " " .. a) then return false end
  local k = 0
  for id, n in pairs(game.nodes) do
    local nm = not tostring(id):find("^say:") and str(n.name) and bare(n.name)
    if nm and (nm == a or nm:sub(1, #a + 1) == a .. " " or nm:sub(-#a - 1) == " " .. a) then k = k + 1 end
  end
  return k <= 1
end
local function nodeIn(low)
  local best, bl
  low = low:gsub("’", "'")
  for id, n in pairs(game.nodes) do
    local nm = str(n.name) and bare(n.name)
    if nm and #nm >= 3 and low:find(nm, 1, true) and (not bl or #nm > bl) and not (tostring(id):find("^say:") and best) then best, bl = n, #nm end
  end
  return best
end
-- Nom court d'une base (« la mine » pour « Mine d'or »)
local function wordIn(low)
  low = low:gsub("’", "'")
  for id, x in pairs(game.nodes) do
    local nm = not tostring(id):find("^say:") and str(x.name) and bare(x.name)
    if nm then
      for _, w in ipairs({ nm:match("^(%S+) ") or "", nm:match(" (%S+)$") or "" }) do
        if #w >= 4 and low:find("%f[%a]" .. w:gsub("%p", "%%%0") .. "%f[%A]") and sameName(w, nm) then return x end
      end
    end
  end
end
-- Base vue d'abord dans une annonce puis sur la carte : réunies (la place sur la carte, pour le temps sous le point)
local function mergeSaid()
  for id, s in pairs(game.nodes) do
    if tostring(id):find("^say:") then
      local key = bare(s.name)
      for id2, n in pairs(game.nodes) do
        if id2 ~= id and not tostring(id2):find("^say:") and str(n.name) and sameName(bare(n.name), key) then
          n.ends, n.exact, n.side, n.said, n.said_kind, n.start = s.ends, s.exact, s.side, s.said, s.said_kind, s.start
          game.nodes[id] = nil
          break
        end
      end
    end
  end
end
local function onBaseAnnounce(msg, t, channel)
  local low = fold(msg)
  local mins = low:match("dans (%d+) minute") or low:match("in (%d+) minute")
  local secs = mins and tonumber(mins) * 60
  local kind = secs and "assault" or ((low:find("defendu") or low:find("defended")) and "defend")
    or ((low:find("empare") or low:find("a pris") or low:find("has taken") or low:find("captured") or low:find("pris le controle")) and "taken") or nil
  if not kind then return false end
  local n = nodeIn(low) or wordIn(low)
  if not n and kind == "assault" then
    -- (base pas encore vue sur la carte : son nom pris dans l'annonce)
    local nm = msg:match("a pris (.-)%s*!") or msg:match("a attaqué (.-)%s*!") or msg:match("assaulted (.-)%s*!")
    if nm then
      nm = nm:gsub("’", "'"):gsub("^[lL]'", ""):gsub("^[lL]a ", ""):gsub("^[lL]e ", ""):gsub("^[lL]es ", ""):gsub("^[tT]he ", "")
      if #nm >= 3 then n = { name = ns.CapFirst and ns.CapFirst(nm) or nm }; game.nodes["say:" .. bare(nm)] = n end
    end
  end
  if not n then return false end
  local L = learned(game.map)
  n.said, n.said_kind = t, kind
  if kind == "assault" then
    n.took, n.tookAt = nil, nil
    -- (temps donné par l'annonce, à la seconde près : sans « ~ » ; camp qui la prendra : couleur de la base)
    n.ends, n.exact = t + secs, true
    local after = low:match("!(.*)$") or low
    n.side = after:find("horde") and "Horde" or after:find("alliance") and "Alliance" or channel
    if n.sig then L.contested[n.sig] = nil end
  else
    if kind == "taken" and n.ends and n.start and math.abs((t - n.start) - duration(game.map)) <= 15 then
      L.sum, L.n = (L.sum or 0) + (t - n.start), (L.n or 0) + 1
      if L.n > 20 then L.sum, L.n = L.sum / L.n * 20, 20 end
    end
    n.ends, n.side = false, nil
    if kind == "taken" then
      n.took, n.tookAt = low:find("horde") and "Horde" or low:find("alliance") and "Alliance" or channel, t
      if game.map == 529 and n.took then n.owner = n.took end
    end
    game.controlAt = t
  end
  if kind == "assault" then n.start = t end
  return true
end
ns._BGBaseAnnounce = function(msg) if game then return onBaseAnnounce(msg, now()) end end -- (tests)
-- (channel : le camp de l'annonce, donné par le jeu : CHAT_MSG_BG_SYSTEM_ALLIANCE ou _HORDE)
local function onAnnounce(msg, channel)
  if not game or not str(msg) or (issecretvalue and issecretvalue(msg)) then return end
  if on("bgHelperBases") and onBaseAnnounce(msg, now(), channel) then return end
  local low = msg:lower()
  local side = low:find("horde") and "Horde" or low:find("alliance") and "Alliance" or nil
  if not side then return end
  local who = msg:match("ramassé par (.-)%s*!") or msg:match("picked up by (.-)%s*!")
  if who then game.carrier[side] = who; game.flags[side] = game.flags[side] or now(); return end
  if low:find("capturé") or low:find("captured") or low:find("renvoyé") or low:find("returned") or low:find("replacé") then
    game.carrier[side] = nil
  elseif low:find("lâché") or low:find("dropped") then
    game.carrier[side] = false
  end
end

---------------------------------------------------------------------------
-- Score : la barre du haut de l'écran (Alliance à gauche, Horde à droite) ; la fin estimée au rythme de la dernière minute
---------------------------------------------------------------------------
local function readScore()
  local W = C_UIWidgetManager
  if not (W and W.GetTopCenterWidgetSetID and W.GetAllWidgetsBySetID) then return end
  local ok, set = pcall(W.GetTopCenterWidgetSetID)
  if not ok or not num(set) then return end
  local ok2, list = pcall(W.GetAllWidgetsBySetID, set)
  if not ok2 or type(list) ~= "table" then return end
  local vals = {}
  for _, w in ipairs(list) do
    local id = type(w) == "table" and num(w.widgetID)
    if id then
      local d = W.GetDoubleStatusBarWidgetVisualizationInfo and select(2, pcall(W.GetDoubleStatusBarWidgetVisualizationInfo, id))
      if type(d) == "table" and num(d.leftBarValue) and num(d.rightBarValue) then
        return d.leftBarValue, d.rightBarValue, num(d.leftBarMax) or num(d.rightBarMax)
      end
      local i = W.GetIconAndTextWidgetVisualizationInfo and select(2, pcall(W.GetIconAndTextWidgetVisualizationInfo, id))
      local text = type(i) == "table" and str(i.text)
      if text and not (issecretvalue and issecretvalue(text)) then
        local v, m = text:match("(%d+)%s*/%s*(%d+)")
        if v then vals[#vals + 1] = { tonumber(v), tonumber(m) } end
      end
    end
  end
  if #vals >= 2 then return vals[1][1], vals[2][1], vals[1][2] end
end
local WINDOW = 120
local SURE = 90 -- (secondes : au-delà, la fin estimée n'est pas montrée)
local function scanScore(t)
  local a, h, max = readScore()
  if not a then game.score.a = nil return end
  local s = game.score
  s.a, s.h, s.max = a, h, max
  s.hist = s.hist or {}
  local last = s.hist[#s.hist]
  if not last or last.a ~= a or last.h ~= h then s.hist[#s.hist + 1] = { t = t, a = a, h = h } end
  while #s.hist > 2 and t - s.hist[2].t > WINDOW do table.remove(s.hist, 1) end
end
-- Points par seconde (Bassin d'Arathi ; 21/12/2026) selon le nombre de bases tenues :
-- départ, le jeu d'origine (10 points toutes les 12, 9, 6 et 3 secondes, 30 par seconde avec les cinq ; warcraft.wiki.gg,
-- « Arathi Basin ») ; puis ce qui est mesuré en partie, une minute au moins avec le même nombre de bases, le remplace.
local BASE_RATE = { 10 / 12, 10 / 9, 10 / 6, 10 / 3, 30 }
-- (« pace » : les rythmes retenus avant le 21/12/2026 venaient d'un compte de bases faux ; un rythme trop loin de celui de
-- départ n'est jamais retenu)
local function rateOf(k) local r = learned(529).pace; return type(r) == "table" and num(r[k]) or BASE_RATE[k] end
local function held()
  local c = { Alliance = 0, Horde = 0 }
  for _, n in pairs(game.nodes) do if n.owner then c[n.owner] = c[n.owner] + 1 end end
  return c
end
local function measureRate(t)
  local s = game.score
  if game.map ~= 529 or not s.a then return end
  local c = held()
  local g = game.pace
  if not g or g.na ~= c.Alliance or g.nh ~= c.Horde then game.pace = { t = t, a = s.a, h = s.h, na = c.Alliance, nh = c.Horde }; return end
  local span = t - g.t
  if span < 60 then return end
  local L = learned(529)
  L.rate = nil
  L.pace = type(L.pace) == "table" and L.pace or {}
  for _, x in ipairs({ { g.na, s.a - g.a }, { g.nh, s.h - g.h } }) do
    local v, base = x[2] / span, BASE_RATE[x[1]]
    if base and v > base * 0.6 and v < base * 1.6 then L.pace[x[1]] = v end
  end
end
---------------------------------------------------------------------------
-- Alliés à chaque base (21/12/2026) : la place des joueurs de ton groupe sur la carte (C_Map.GetPlayerMapPosition), à
-- moins de 70 mètres de la base. Trop de places que le jeu ne donne pas : aucun nombre, plutôt qu'un faux « 0 allié ».
---------------------------------------------------------------------------
local NEAR = 70
local function countAllies(t)
  if game.alliesAt and t - game.alliesAt < 1 then return end
  -- (22/12/2026 : le jeu n'a donné aucune place sur 15 joueurs ; dix lectures vides de suite, plus d'essai cette partie)
  if (game.alliesNone or 0) >= 10 then game.allies = nil return end
  game.alliesAt, game.allies = t, nil
  local get = C_Map and C_Map.GetPlayerMapPosition
  if not (get and game.uiMap) then return end
  if game.mapW == nil then
    local ok, w, h = pcall(C_Map.GetMapWorldSize or function() end, game.uiMap)
    game.mapW, game.mapH = ok and num(w) and w > 0 and w or false, ok and num(h) or 0
  end
  local W, H = game.mapW or 1756, game.mapW and game.mapH or 1171 -- (sans taille : celle du Bassin d'Arathi)
  local raid = IsInRaid and IsInRaid()
  local out, seen, read = {}, 0, 0
  for i = raid and 1 or 0, raid and 40 or 4 do
    local u = raid and ("raid" .. i) or i == 0 and "player" or ("party" .. i)
    local ok, there = pcall(UnitExists, u)
    local okD, dead = pcall(UnitIsDeadOrGhost or function() end, u)
    if ok and there and not (okD and not (issecretvalue and issecretvalue(dead)) and dead) then
      seen = seen + 1
      local okP, p = pcall(get, game.uiMap, u)
      local x, y = okP and p and num(p.x), okP and p and num(p.y)
      if x and y and (x > 0 or y > 0) then
        read = read + 1
        for id, n in pairs(game.nodes) do
          if n.x and n.y and ((x - n.x) * W) ^ 2 + ((y - n.y) * H) ^ 2 <= NEAR * NEAR then out[id] = (out[id] or 0) + 1 end
        end
      end
    end
  end
  if seen > 0 then game.alliesNone = read == 0 and (game.alliesNone or 0) + 1 or 0 end
  game.alliesBest = math.max(game.alliesBest or 0, read)
  ns.db.bgAllies = { read = game.alliesBest, of = seen } -- (le plus de places données dans la partie)
  if seen > 0 and read >= seen * 0.8 then game.allies = out end
end
local function alliesText(k) return k and ns.N(k, ns.Tr("allié"), ns.Tr("alliés")) or nil end
-- Secondes avant que chaque camp atteigne le maximum, au rythme vu ; nil si personne n'avance
-- Bassin d'Arathi : le rythme suit les bases tenues, et change à l'instant où l'une est prise (21/12/2026, « ~6:40 » à 690
-- points, partie finie une minute plus tard : la cinquième base venait de tomber). Les prises en cours comptent à leur heure.
local function etaBases(t)
  local s, c = game.score, held()
  if c.Alliance + c.Horde == 0 or s.a >= s.max or s.h >= s.max then return nil end
  local ev = {}
  for _, n in pairs(game.nodes) do if n.ends and n.ends > t and n.side and not n.owner then ev[#ev + 1] = n end end
  table.sort(ev, function(x, y) return x.ends < y.ends end)
  local a, h, at = s.a, s.h, t
  for i = 1, #ev + 1 do
    local ra, rh = c.Alliance > 0 and rateOf(math.min(5, c.Alliance)) or 0, c.Horde > 0 and rateOf(math.min(5, c.Horde)) or 0
    local ta, th = ra > 0 and (s.max - a) / ra or math.huge, rh > 0 and (s.max - h) / rh or math.huge
    local stop = ev[i] and ev[i].ends - at or math.huge
    if math.min(ta, th) <= stop then
      if ta == math.huge and th == math.huge then return nil end
      return ta < math.huge and at - t + ta or nil, th < math.huge and at - t + th or nil
    end
    a, h, at = a + ra * stop, h + rh * stop, ev[i].ends
    c[ev[i].side] = c[ev[i].side] + 1
  end
end
local function eta(t)
  local s = game.score
  if not (s.a and s.max and s.max >= 100 and s.hist and #s.hist >= 2) then return nil end
  if game.map == 529 then
    local ea, eh = etaBases(t)
    if ea or eh then return ea, eh end
  end
  -- Rythme depuis la dernière base prise ou défendue (les points suivent les bases tenues), sinon sur 2 minutes
  local first = s.hist[1]
  local since = game.controlAt
  if since then
    for _, e in ipairs(s.hist) do if e.t >= since then if s.hist[#s.hist].t - e.t >= 6 then first = e end break end end
  end
  local span = t - first.t
  if span < 6 then return nil end
  local ra, rh = (s.a - first.a) / span, (s.h - first.h) / span
  local ea = ra > 0 and (s.max - s.a) / ra or nil
  local eh = rh > 0 and (s.max - s.h) / rh or nil
  return ea, eh
end

---------------------------------------------------------------------------
-- Équipes : le tableau des scores du jeu (C_PvP.GetScoreInfo, faction 0 = Horde, 1 = Alliance) donne chaque joueur,
-- sa classe, son rang (colonne des insignes, honorLevel : PVPMatchTable.lua de l'interface de Forever) et, quand le jeu
-- le sait, son rôle ; sans rang dans le tableau, le titre des joueurs croisés (UnitPVPName : « Centurion Drakotan »). Soigneur : rôle donné par le jeu, sinon spécialisation de soin, sinon
-- (marqué « ~ ») une classe qui soigne et dont les soins dépassent de loin les dégâts.
---------------------------------------------------------------------------
local HEAL_SPEC = { ["sacré"] = true, ["restauration"] = true, ["discipline"] = true, holy = true, restoration = true, discipline = true }
-- Joueurs par camp (BattlemasterList.db2, build 1.60.1.71542) : Alterac 40, Goulet 10, Arathi 15, Sombrelances 15
local TEAM_SIZE = { [30] = 40, [489] = 10, [529] = 15, [2997] = 15 }
local HEAL_CLASS = { PRIEST = true, DRUID = true, PALADIN = true, SHAMAN = true }
local EN_H = { "Scout", "Grunt", "Sergeant", "Senior Sergeant", "First Sergeant", "Stone Guard", "Blood Guard", "Legionnaire",
  "Centurion", "Champion", "Lieutenant General", "General", "Warlord", "High Warlord" }
local EN_A = { "Private", "Corporal", "Sergeant", "Master Sergeant", "Sergeant Major", "Knight", "Knight-Lieutenant",
  "Knight-Captain", "Knight-Champion", "Lieutenant Commander", "Commander", "Marshal", "Field Marshal", "Grand Marshal" }
local function safe(v) if v == nil or (issecretvalue and issecretvalue(v)) then return nil end return v end
local function hidden(v) return v ~= nil and issecretvalue ~= nil and issecretvalue(v) == true end
local titleRank
local function rankOfTitle(title)
  if not titleRank then
    titleRank = {}
    for r = 1, 14 do
      for _, horde in ipairs({ true, false }) do
        local t = ns.PvPRankTitle and ns:PvPRankTitle(r, horde)
        if str(t) then titleRank[t:lower()] = r end
        for _, sex in ipairs({ 2, 3 }) do
          local ok, x = pcall(GetText or function() end, "PVP_RANK_" .. (r + 4) .. "_" .. (horde and 0 or 1), sex)
          if ok and str(x) and not x:find("PVP_RANK", 1, true) then titleRank[x:lower()] = r end
        end
      end
      titleRank[EN_H[r]:lower()], titleRank[EN_A[r]:lower()] = r, r
    end
  end
  return titleRank[title:lower()]
end
local UNITS = { "target", "focus", "mouseover" }
for i = 1, 40 do UNITS[#UNITS + 1] = "raid" .. i; UNITS[#UNITS + 1] = "nameplate" .. i end
local function call(fn, ...) if not fn then return nil end local ok, a, b = pcall(fn, ...); if ok then return safe(a), safe(b) end end
-- Titre affiché par ce joueur, sans son nom (« Centurion ») ; "" : aucun titre
local function titleOf(u, full, name)
  local pvp = str(call(UnitPVPName, u))
  if not (pvp and name) then return nil end
  local a, b = pvp:find(full or name, 1, true)
  if not a and full then a, b = pvp:find(name, 1, true) end
  return a and strtrim((pvp:sub(1, a - 1) .. " " .. pvp:sub(b + 1))) or nil
end
-- Le rang que dit ce titre ; nil : pas de titre JcJ affiché, son rang reste inconnu (InsigneRang.lua, rang moyen du groupe)
function ns.PvPTitleRank(u)
  local first, last = call(UnitName, u)
  local name = str(first)
  local t = titleOf(u, name and str(last) and (name .. " " .. last) or nil, name)
  return t and t ~= "" and rankOfTitle(t) or nil
end
local function scanRanks()
  for _, u in ipairs(UNITS) do
    if call(UnitExists, u) and call(UnitIsPlayer, u) then
      local first, last = call(UnitName, u)
      local name = str(first)
      -- (nom complet sur Forever, « Prénom Nom » : c'est lui que donne le tableau des scores ; audit du 19/12/2026)
      local full = name and str(last) and (name .. " " .. last) or nil
      if name and game.ranks[full or name] == nil then
        local title = titleOf(u, full, name)
        local r = (title == "" and 0) or (title and rankOfTitle(title)) or nil
        if r then game.ranks[name] = r; if full then game.ranks[full] = r end end
      end
    end
  end
end
local function scanTeams(t)
  -- (toutes les 3 secondes tant que le détail est ouvert)
  if t - (game.askedAt or -99) >= (game.watched and 3 or 10) then game.askedAt = t; call(rawget(_G, "RequestBattlefieldScoreData")) end
  local count, get = rawget(_G, "GetNumBattlefieldScores"), C_PvP and C_PvP.GetScoreInfo
  if not (count and get) then return end
  scanRanks()
  local n = num(call(count)) or 0
  local function team() return { n = 0, heal = 0, class = {}, rs = 0, rn = 0, kb = 0, deaths = 0, dmg = 0, hp = 0, stats = {}, rows = {} } end
  local teams = { [0] = team(), [1] = team() }
  local prevMe = game.me
  game.me = nil
  for i = 1, n do
    local ok, sc = pcall(get, i)
    local T = ok and type(sc) == "table" and teams[safe(sc.faction) or -1]
    if T then
      T.n = T.n + 1
      -- Totaux du camp et objectifs (colonnes propres à chaque champ de bataille : bases, drapeaux, tours…)
      local kb, deaths, dmg, hp = num(safe(sc.killingBlows)), num(safe(sc.deaths)), num(safe(sc.damageDone)), num(safe(sc.healingDone))
      T.kb, T.deaths, T.dmg, T.hp = T.kb + (kb or 0), T.deaths + (deaths or 0), T.dmg + (dmg or 0), T.hp + (hp or 0)
      -- (en partie, le jeu peut tenir ces chiffres secrets : on ne montre alors pas des zéros, 19/12/2026)
      if kb or deaths or dmg or hp then T.read = true end
      if type(sc.stats) == "table" then
        for _, st in ipairs(sc.stats) do
          local sn, sv = type(st) == "table" and str(safe(st.name)), type(st) == "table" and num(safe(st.pvpStatValue))
          if sn and sn ~= "" and sv then
            local e = T.stats[sn]
            if not e then e = { name = sn, v = 0, o = num(safe(st.orderIndex)) or 99 }; T.stats[sn] = e end
            e.v = e.v + sv
          end
        end
      end
      local row = { name = str(safe(sc.name)), class = str(safe(sc.classToken)), kb = kb, deaths = deaths, dmg = dmg, hp = hp,
        hk = num(safe(sc.honorableKills)), honor = num(safe(sc.honorGained)) }
      T.rows[#T.rows + 1] = row
      -- Chiffres cachés aux addons pendant la partie (SecretInActivePvPMatch) : gardés tels quels, seulement pour être affichés
      if hidden(sc.killingBlows) or hidden(sc.honorableKills) or hidden(sc.deaths) then row.blind = { sc.killingBlows, sc.honorableKills, sc.deaths, sc.honorGained } end
      if row.name and ns.IsMyName(row.name) then game.me = row; row.fac = safe(sc.faction) end
      local c = str(safe(sc.classToken))
      if c then T.class[c] = (T.class[c] or 0) + 1 end
      local spec = str(safe(sc.talentSpec))
      local heal, hd, dd = safe(sc.roleAssigned) == 4 or (spec and HEAL_SPEC[spec:lower()]), num(safe(sc.healingDone)), num(safe(sc.damageDone))
      if safe(sc.roleAssigned) ~= nil or spec or hd then T.healKnown = true end
      if not heal and c and HEAL_CLASS[c] and hd and dd and hd > 3000 and hd > 2 * dd then heal = true; T.guess = true end
      if heal then T.heal = T.heal + 1; row.healer = true end
      local hl = num(safe(sc.honorLevel))
      row.hl = hl and hl >= 0 and hl <= 14 and hl or nil
    end
  end
  -- Rang : la première colonne du tableau (honorLevel), si elle donne bien le rang (ta ligne comparée à ton rang
  -- connu, faction n° 2800) ; sinon le titre lu au-dessus des joueurs croisés. Toi : ton rang connu.
  local mine = ns.PvPRank and select(2, pcall(ns.PvPRank, ns))
  mine = num(mine)
  if game.me and mine and game.hlTrusted == nil and game.me.hl ~= nil then game.hlTrusted = game.me.hl == mine end
  for _, fac in ipairs({ 0, 1 }) do
    local T = teams[fac]
    for _, row in ipairs(T.rows) do
      local r
      if row == game.me and mine then r = mine
      elseif row.hl and game.hlTrusted ~= false then r = row.hl
      else r = row.name and game.ranks[row.name:match("^[^%-]+")] end
      if r then T.rs, T.rn = T.rs + r, T.rn + 1 end
    end
  end
  -- Onglet « Alliance » ou « Horde » du tableau des scores (22/12/2026) : le jeu ne rend plus que ce camp, même tableau
  -- refermé. L'autre camp, et ta ligne s'il s'agit du tien, gardent leur dernière lecture.
  for _, fac in ipairs({ 0, 1 }) do
    local last = game.teams and game.teams[fac]
    if teams[fac].n == 0 and teams[1 - fac].n > 0 and last and last.n > 0 then
      teams[fac] = last
      if not game.me and prevMe and prevMe.fac == fac then game.me = prevMe end
    end
  end
  game.teams = n > 0 and teams or nil
  -- Ta place dans ton camp (dégâts, soins) et les joueurs adverses à surveiller (plus de soins, plus de coups fatals)
  local me = game.me
  if me and teams[me.fac] then
    local function place(key)
      if not me[key] or me[key] <= 0 then return nil end
      local k = 1
      for _, r in ipairs(teams[me.fac].rows) do if r ~= me and (r[key] or 0) > me[key] then k = k + 1 end end
      return k
    end
    me.dmgPlace, me.hpPlace = place("dmg"), place("hp")
  end
  local myFac = me and me.fac
  if myFac == nil then local f = call(UnitFactionGroup, "player"); myFac = f == "Horde" and 0 or f == "Alliance" and 1 or nil end
  local foe = myFac and teams[1 - myFac]
  game.threat = nil
  if foe then
    local healer, killer
    for _, r in ipairs(foe.rows) do
      if r.healer and (r.hp or 0) > 0 and (not healer or r.hp > healer.hp) then healer = r end
      if (r.kb or 0) > 0 and (not killer or r.kb > killer.kb) then killer = r end
    end
    game.threat = (healer or killer) and { healer = healer, killer = killer } or nil
  end
end
-- Nombre court : « 950 », « 45,2 k », « 1,3 M »
local function short(v)
  v = v or 0
  local t
  if v < 1000 then return tostring(math.floor(v + 0.5)) end
  if v < 1e6 then t = string.format("%.1f k", v / 1000) else t = string.format("%.1f M", v / 1e6) end
  t = t:gsub("%.0 ", " ")
  return ns.LANG == "en" and t or (t:gsub("%.", ","))
end
local function coloredName(r) return ns.ClassColoredName(r, true) end -- (Commun.lua)
local ordinal = ns.Ordinal
local function classList(T)
  local list = {}
  for c, k in pairs(T.class) do list[#list + 1] = { c, k } end
  table.sort(list, function(x, y) return x[2] > y[2] or (x[2] == y[2] and x[1] < y[1]) end)
  local out = {}
  for _, x in ipairs(list) do
    -- (22/12/2026, « avoir les logos de classe au lieu de texte »)
    out[#out + 1] = string.format("|TInterface\\Icons\\ClassIcon_%s:16:16:0:0:64:64:5:59:5:59|t %d", x[1]:sub(1, 1) .. x[1]:sub(2):lower(), x[2])
  end
  return table.concat(out, "   ")
end
local function decimal(v) return string.format("%.1f", v) end -- (un point, 22/12/2026)

---------------------------------------------------------------------------
-- Fenêtre
---------------------------------------------------------------------------
local win, tick, closed
local ROW = 18
local function clock(s)
  s = math.max(0, math.floor(s + 0.5))
  return string.format("%d:%02d", math.floor(s / 60), s % 60)
end
-- Temps sous les points de capture, sur la carte du monde et sur la carte de zone (Maj + M) : demandé le 19/12/2026
-- (« un timer sous les points de capture pour suivre la prise, la reprise »). Rien qu'un texte posé sur la carte.
local onMap = {} -- [carte] = { holder, labels = {} }
-- Où poser chaque temps (30/12/2026, capture d'Alterac : « 3:53 » sur « 2:44 », deux temps l'un sur l'autre au donjon
-- Loup-de-givre) : sous son point si la place est libre, sinon à droite, à gauche, au-dessus, puis plus bas. Jamais sur
-- un autre temps, ni sur le point d'une autre base. pts : { { x, y } } de 0 à 1 ; rend { { cx, cy } } en points de la
-- carte, depuis son coin haut gauche (cy vers le bas), dans le même ordre. tw, th : taille d'un temps ; r : demi-icône.
function ns.BGMapSpots(pts, w, h, tw, th, r)
  local out, boxes, order = {}, {}, {}
  for i, p in ipairs(pts) do
    order[i] = i
    boxes[#boxes + 1] = { p.x * w, p.y * h, r * 2, r * 2, i } -- (les points eux-mêmes : à ne pas couvrir)
  end
  table.sort(order, function(a, b)
    if pts[a].y ~= pts[b].y then return pts[a].y < pts[b].y end
    if pts[a].x ~= pts[b].x then return pts[a].x < pts[b].x end
    return a < b
  end)
  local function free(cx, cy, me)
    for _, b in ipairs(boxes) do
      if b[5] ~= me and math.abs(cx - b[1]) < (tw + b[3]) / 2 and math.abs(cy - b[2]) < (th + b[4]) / 2 then return false end
    end
    return true
  end
  for _, i in ipairs(order) do
    local px, py = pts[i].x * w, pts[i].y * h
    local tries = { { 0, r + th / 2 }, { r + tw / 2 + 1, 0 }, { -(r + tw / 2 + 1), 0 }, { 0, -(r + th / 2) },
      { r + tw / 2 + 1, r + th / 2 }, { -(r + tw / 2 + 1), r + th / 2 } }
    for k = 2, 6 do tries[#tries + 1] = { 0, r + th / 2 + (k - 1) * th } end
    local cx, cy
    for _, o in ipairs(tries) do
      if free(px + o[1], py + o[2], i) then cx, cy = px + o[1], py + o[2] break end
    end
    if not cx then cx, cy = px, py + r + th / 2 end
    out[i] = { cx, cy }
    boxes[#boxes + 1] = { cx, cy, tw, th, 0 }
  end
  return out
end
local function mapTimers(t)
  for _, name in ipairs({ "WorldMapFrame", "BattlefieldMapFrame" }) do
    local f = _G[name]
    local m = onMap[name]
    local canvas = f and f.ScrollContainer and f.ScrollContainer.Child
    local show = canvas and f:IsShown() and game and on("bgHelperMap") and on("bgHelperBases") and f.GetMapID and num(f:GetMapID()) == game.uiMap
    if m then for _, l in ipairs(m.labels) do l:Hide() end end
    if show then
      local w, h = canvas:GetWidth(), canvas:GetHeight()
      if num(w) and num(h) and w > 0 then
        if not m then
          m = { holder = CreateFrame("Frame", nil, canvas), labels = {} }
          m.holder:SetAllPoints(canvas); m.holder:SetFrameStrata("HIGH")
          onMap[name] = m
        end
        -- (taille faite pour la carte : la même place sur la grande carte et sur la petite ; plus petite qu'avant, les
        -- temps se lisaient mal les uns sur les autres)
        local fs = math.max(8, math.floor(w * 0.015))
        local list = {}
        for key, n in pairs(game.nodes) do
          if n.ends and n.x and n.y and n.ends - t > -1 then list[#list + 1] = { x = n.x, y = n.y, n = n, key = tostring(key) } end
        end
        -- (toujours dans le même ordre : un temps ne change pas de place d'une seconde à l'autre)
        table.sort(list, function(a, b) if a.y ~= b.y then return a.y < b.y end if a.x ~= b.x then return a.x < b.x end return a.key < b.key end)
        local spots = ns.BGMapSpots(list, w, h, fs * 2.5, fs * 1.15, w * 0.011)
        for i, x in ipairs(list) do
          local n = x.n
          local l = m.labels[i]
          if not l then l = m.holder:CreateFontString(nil, "OVERLAY"); m.labels[i] = l end
          l:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", fs, "OUTLINE")
          l:SetText(clock(n.ends - t))
          local c = sideColor(n.side)
          l:SetTextColor(c[1], c[2], c[3])
          l:ClearAllPoints(); l:SetPoint("CENTER", m.holder, "TOPLEFT", spots[i][1], -spots[i][2])
          l:Show()
        end
      end
    end
  end
end
ns._BGMapTimers = function() return onMap end -- (tests)
local function build()
  local w = ns.ConfortWindow("champ", 330, 60, 0, function() closed = true; if win then win:Hide() end end, { "TOP", 0, -236 })
  w.rows = {}
  return w
end
local function row(i)
  local r = win.rows[i]
  if not r then
    r = { l = ns.ConfortText(win, "regular", 12), r = ns.ConfortText(win, "regular", 12) }
    win.rows[i] = r
  end
  return r
end
-- Aperçu sous le score du jeu, en haut de l'écran : du texte posé comme les indications du jeu, sans fenêtre (fin
-- estimée, bases attaquées, drapeaux, tes gains). Le reste (camps, joueurs à surveiller, ta partie) dans la fenêtre.
-- Demandé le 19/12/2026 : « un aperçu sur l'écran près des autres indications de bg officielles »
local function topScore() local f = _G.UIWidgetTopCenterContainerFrame; return f and f.GetBottom and f or nil end
overlayOn = function() return on("bgHelperOverlay") end
-- Équipes et ta partie dans l'aperçu aussi, sans deuxième fenêtre (21/12/2026, « moyen d'intégrer ceci dans le haut avec ? »)
local function allInOne() return overlayOn() and on("bgHelperOne") end
-- Ce qui dépasse sous le cadre du score : la ligne des bases tenues (icônes et nombres) déborde du cadre ; l'aperçu
-- passe dessous (19/12/2026 : « ça se superpose »)
function overflow(top)
  local b0, s0 = top:GetBottom(), top.GetEffectiveScale and top:GetEffectiveScale() or 1
  if not num(b0) then return 0 end
  local low = b0 * s0
  local function walk(f, depth)
    if depth > 4 then return end
    local okR, regions = pcall(function() return { f:GetRegions() } end)
    for _, r in ipairs(okR and regions or {}) do
      if type(r) == "table" and r.IsShown and r:IsShown() and r.GetBottom then
        local b, s = r:GetBottom(), r.GetEffectiveScale and r:GetEffectiveScale() or s0
        if num(b) and num(s) and (r.GetText == nil or (r:GetText() or "") ~= "" ) then low = math.min(low, b * s) end
      end
    end
    local okC, kids = pcall(function() return { f:GetChildren() } end)
    for _, c in ipairs(okC and kids or {}) do
      if type(c) == "table" and c.IsShown and c:IsShown() then
        local b, s = c:GetBottom(), c.GetEffectiveScale and c:GetEffectiveScale() or s0
        if num(b) and num(s) then low = math.min(low, b * s) end
        walk(c, depth + 1)
      end
    end
  end
  walk(top, 1)
  -- (au plus 40 px : des cadres vides du jeu, plus bas, repoussaient l'aperçu au milieu de l'écran, 19/12/2026)
  return math.max(0, math.min(40, (b0 * s0 - low) / s0))
end
local ov
local QUICK = { gains = true, base = true, flag = true, eta = true }
-- (22/12/2026, « pas pro du tout », « le style officiel », puis « plus discret et vraiment le nécessaire ») Les secondes sous les
-- icônes de bases du jeu, le rang moyen à côté de chaque logo, la fin quand elle est sûre ; le reste au survol.
local CHIP_H, CHIP_W, GAP, ICON = 22, 110, 12, 18
local GREY, WHITE = { 0.66, 0.68, 0.72 }, { 0.94, 0.94, 0.94 }
-- Tes chiffres quand le jeu les cache : le texte les montre, l'addon ne les lit pas
local function blindOf(list) for _, x in ipairs(list) do if x.blind then return x.blind end end end
local function showMine(l, v)
  l:SetTextColor(1, 0.82, 0)
  local f = ns.Tr("Toi : %d coups fatals · %d victoires honorables · %d morts")
  if v[4] ~= nil then f = f .. " · " .. ns.FrEn("%d honneur", "%d honor") end
  if not pcall(l.SetFormattedText, l, f, v[1], v[2], v[3], v[4]) then l:SetText("") end
end
local function overlayRows(list)
  local rows, bases = {}, {}
  local eta
  for _, x in ipairs(list) do
    if x.k == "base" then bases[#bases + 1] = x
    elseif x.k == "eta" then eta = x
    elseif x.k == "flag" then rows[#rows + 1] = { x[1], x[2], WHITE, x[3] } end
  end
  if eta then table.insert(rows, 1, { eta.brief, "", eta[3], WHITE, status = true }) end
  -- (30/12/2026, « les tours etc. doivent être dans l'ordre du champ de bataille ») du nord au sud, comme sur la carte :
  -- la même base est toujours au même endroit ; sans place connue : après, la base qui tombe le plus tôt d'abord
  local order = {}
  for i, x in ipairs(bases) do order[x] = i end
  table.sort(bases, function(a, b)
    local ya, yb = num(a.y), num(b.y)
    if ya and yb and ya ~= yb then return ya < yb end
    if (ya ~= nil) ~= (yb ~= nil) then return ya ~= nil end
    local ea, eb = num(a.ends) or math.huge, num(b.ends) or math.huge
    if ea ~= eb then return ea < eb end
    return order[a] < order[b]
  end)
  return rows, bases
end
ns._BGOverlayRows = overlayRows -- (tests)
local function myRows(list)
  local out, mine, more = {}, nil, nil
  local gains
  for _, x in ipairs(list) do
    if x.k == "gains" then gains = ns.BGGainsText and ns.BGGainsText(true) or x[1]
    elseif allInOne() and x.k == "threat" then out[#out + 1] = { x[1], x[2], WHITE, x[3] }
    elseif allInOne() and x.k == "me" then if x.brief then mine = x.brief else more = x[1] end end
  end
  local dur = allInOne() and num(call(C_PvP and C_PvP.GetActiveMatchDuration)) or nil
  local left = {}
  if dur and dur > 0 then
    -- (avec la durée moyenne de tes parties ici, 22/12/2026)
    if game.avg == nil then game.avg = ns.BGAverage and ns.BGAverage(game.map) or false end
    left[#left + 1] = clock(dur) .. (game.avg and (" / " .. string.format(ns.Tr("%s en moyenne"), math.max(1, math.floor(game.avg + 0.5)) .. " min")) or "")
  end
  if gains then left[#left + 1] = gains end
  if #left > 0 or (mine and mine ~= "") then out[#out + 1] = { table.concat(left, "  ·  "), mine or "", GREY, WHITE } end
  if more then out[#out + 1] = { more, "", GREY, WHITE } end
  return out
end
local FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local function gameText(f, size) -- (police du jeu, au trait noir comme les points des barres : lisible sans fond)
  local l = f:CreateFontString(nil, "OVERLAY"); l:SetFont(FONT, size or 12, "OUTLINE"); l:SetWordWrap(false)
  return l
end
-- Cadre des barres de score du jeu : les dessins sont lus sur la barre affichée, donc toujours ceux du champ de bataille en cours
local PARTS = { { "bg", "BG", "widgetstatusbar-bgcenter" }, { "bl", "BorderLeft", "widgetstatusbar-borderleft" }, { "br", "BorderRight", "widgetstatusbar-borderright" }, { "bc", "BorderCenter", "widgetstatusbar-bordercenter" } }
-- (30/12/2026, capture de la barre de score du jeu, « pour Alterac je veux ces icônes-là ») les logos de camp de la barre de
-- score du jeu sont retenus dès qu'un champ de bataille la montre ; là où le jeu n'en montre pas (Alterac), les nôtres
-- sont ces mêmes dessins
local function keepLogo(side, icon)
  if type(icon) ~= "table" or not ns.db then return end
  local atlas = str(call(icon.GetAtlas, icon))
  if atlas == "" then atlas = nil end
  local tex = not atlas and call(icon.GetTexture, icon) or nil
  if not (atlas or (ns.isNum(tex) and tex > 0) or (str(tex) and tex ~= "")) then return end
  ns.db.bgLogos = ns.db.bgLogos or {}
  local m = ns.db.bgLogos[side]
  if m and m.atlas == atlas and m.tex == tex then return end
  ns.db.bgLogos[side] = { atlas = atlas, tex = tex }
end
-- Le logo d'un camp : celui retenu du jeu, sinon l'emblème d'honneur du camp
local function sideLogo(b, side)
  local m = ns.db and ns.db.bgLogos and ns.db.bgLogos[side]
  local sig = m and tostring(m.atlas or m.tex) or "own"
  if b.logoSig == sig then return end
  b.logoSig = sig
  local shown = b.logo:IsShown()
  local done = m and m.atlas and ns.GameArt(b.logo, m.atlas)
  if not done and m and m.tex then
    local ok, found = pcall(b.logo.SetTexture, b.logo, m.tex)
    done = ok and found ~= false
    if done then pcall(b.logo.SetTexCoord, b.logo, 0, 1, 0, 1) end
  end
  if not done then pcall(b.logo.SetTexCoord, b.logo, 0, 1, 0, 1); b.logo:SetTexture("Interface\\PVPFrame\\PVP-Currency-" .. side) end
  b.logo:SetShown(shown)
end
ns._BGSideLogo = function(side) local m = ns.db and ns.db.bgLogos and ns.db.bgLogos[side]; return m and (m.atlas or m.tex) or nil end -- (tests)
local function gameWidgets()
  local top = topScore()
  local all, bars, rows, flags = top and rawget(top, "widgetFrames"), nil, {}, {}
  for _, w in pairs(type(all) == "table" and all or {}) do
    if type(w) == "table" then
      if type(rawget(w, "LeftBar")) == "table" and type(rawget(w, "RightBar")) == "table" then bars = w end
      if type(rawget(w, "iconPool")) == "table" then rows[#rows + 1] = w end
      -- (Goulet : pas de barres, une ligne par camp, logo et « 2/3 »)
      local icon, label = rawget(w, "Icon"), rawget(w, "Text")
      if type(icon) == "table" and type(label) == "table" and label.GetText then
        local ok, s = pcall(label.GetText, label)
        if ok and str(s) and s:find("%d+%s*/%s*%d+") and w:IsShown() then flags[#flags + 1] = { icon = icon, label = label, top = num(call(w.GetTop, w)) or 0 } end
      end
    end
  end
  local logos
  if bars then
    logos = { Alliance = rawget(bars.LeftBar, "Icon"), Horde = rawget(bars.RightBar, "Icon") }
    keepLogo("Alliance", logos.Alliance); keepLogo("Horde", logos.Horde)
  elseif #flags == 2 then
    -- (le camp vient du début du nom du dessin, « alliance_icon_horde_flag-icon » : logo Alliance, drapeau de la Horde pris ;
    -- « horde » cherché n'importe où inversait les rangs, 22/12/2026 ; à défaut l'Alliance est en haut, comme dans le jeu)
    table.sort(flags, function(a, b) return a.top > b.top end)
    local first = str(call(flags[1].icon.GetAtlas, flags[1].icon))
    local swap = first and first:lower():find("^horde") ~= nil
    logos = { Alliance = flags[swap and 2 or 1].icon, Horde = flags[swap and 1 or 2].icon, stacked = true,
      text = { Alliance = flags[swap and 2 or 1].label, Horde = flags[swap and 1 or 2].label } }
  end
  return bars, rows, logos
end
local function dress(f, bars)
  if not rawget(f, "art") then
    f.bg = f:CreateTexture(nil, "BACKGROUND"); f.bg:SetAllPoints()
    f.bl = f:CreateTexture(nil, "BORDER"); f.bl:SetSize(10, 32); f.bl:SetPoint("LEFT", -4, 0)
    f.br = f:CreateTexture(nil, "BORDER"); f.br:SetSize(10, 32); f.br:SetPoint("RIGHT", 4, 0)
    f.bc = f:CreateTexture(nil, "BORDER"); f.bc:SetPoint("TOPLEFT", f.bl, "TOPRIGHT"); f.bc:SetPoint("BOTTOMRIGHT", f.br, "BOTTOMLEFT")
    f.art = {}
  end
  for _, p in ipairs(PARTS) do
    local from = bars and rawget(bars.LeftBar, p[2])
    local ok, name = pcall(function() return from and from:GetAtlas() end)
    name = ok and str(name) or p[3]
    if f.art[p[1]] ~= name then
      f.art[p[1]] = name
      if not ns.GameArt(f[p[1]], name) and p[1] == "bg" then f.bg:SetColorTexture(0, 0, 0, 0.6); f.bg:Show() end
    end
  end
end
-- (22/12/2026 : les messages d'un clic au groupe sont retirés, le jeu ferme le chat aux addons pendant presque tout le match)
local function hoverable(b)
  b:SetScript("OnEnter", function(self)
    if not self.x then return end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine(self.x[1], self.x.col[1], self.x.col[2], self.x.col[3])
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  if b.SetMouseClickEnabled then b:SetMouseClickEnabled(false) end -- (les clics restent au jeu)
end
local function widthOf(l) local ok, v = pcall(l.GetUnboundedStringWidth or l.GetStringWidth, l); return ok and num(v) or 0 end
local function alliesColor(l, x)
  -- (l'adversaire la prend et personne n'y est : en orange)
  if x.allies == 0 and x.side ~= mySide() then l:SetTextColor(1, 0.6, 0.1) else l:SetTextColor(GREY[1], GREY[2], GREY[3]) end
end
-- Temps sous l'icône de la base dans la rangée du jeu, comme un temps de recharge (22/12/2026, « moyen d'avoir le style officiel
-- et de l'intégrer à ceci ? »). L'icône est reconnue à son infobulle. Rend les bases sans icône, et la hauteur prise dessous.
local function onIcons(bases, rows)
  local spots, n, h, left = {}, 0, 0, {}
  for _, w in ipairs(rows) do
    pcall(function()
      for ic in w.iconPool:EnumerateActive() do
        local tip = ic:IsShown() and str(ic.tooltip)
        local low = tip and fold(tip)
        local node = low and (nodeIn(low) or wordIn(low))
        -- (deux icônes pour la même base : celle qui dit l'attaque n'est pas sûre, la première suffit)
        if node and not spots[node] then spots[node] = ic end
      end
    end)
  end
  for _, x in ipairs(bases) do
    local ic = spots[game.nodes[x.id]]
    if ic then
      n = n + 1
      local b = ov.times[n]
      if not b then
        b = CreateFrame("Button", nil, ov); b.t = gameText(b, 13); b.t:SetPoint("TOP", 0, 0); b.s = gameText(b, 12); b.s:SetPoint("TOP", 0, -14)
        hoverable(b); ov.times[n] = b
      end
      b.x = x
      local s = math.max(0, math.floor(x.ends - now() + 0.5))
      b.t:SetText(s >= 100 and math.ceil(s / 60) .. "m" or tostring(s)); b.t:SetTextColor(x.col[1], x.col[2], x.col[3])
      b.s:SetText(x.allies and ("×" .. x.allies) or ""); alliesColor(b.s, x)
      b:SetSize(22, x.allies and 28 or 14)
      b:ClearAllPoints()
      if pcall(b.SetPoint, b, "TOP", ic, "BOTTOM", 0, -1) then b:Show(); h = math.max(h, x.allies and 30 or 16) else b:Hide(); left[#left + 1] = x end
    else left[#left + 1] = x end
  end
  for i = n + 1, #ov.times do ov.times[i]:Hide(); ov.times[i].x = nil end
  return left, h
end
-- Base sans icône (Alterac, ou icône pas reconnue) : une petite barre au même cadre, nom et temps, qui se vide
local function chip(i)
  local b = ov.cells[i]
  if b then return b end
  b = CreateFrame("Button", nil, ov); b:SetHeight(CHIP_H)
  b.t = gameText(b); b.t:SetPoint("LEFT", 7, 0)
  b.c = gameText(b); b.c:SetPoint("RIGHT", -7, 0)
  b.s = gameText(b); b.s:SetPoint("TOP", b, "BOTTOM", 0, -4)
  b.bar = b:CreateTexture(nil, "BACKGROUND", nil, 1); b.bar:SetPoint("TOPLEFT", 0, -1); b.bar:SetPoint("BOTTOMLEFT", 0, 1)
  b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(16, 16); b.icon:SetPoint("LEFT", 4, 0); b.icon:Hide()
  hoverable(b)
  ov.cells[i] = b
  return b
end
-- Dessin de la base devant son nom (30/12/2026, « avoir les icônes de tours/cimetière/mine en haut avec les captures ») :
-- celui que le jeu pose sur la carte, tour, cimetière ou mine. Rend true s'il est montré.
local POI_ICONS = "Interface\\Minimap\\POIIcons"
local function chipIcon(tex, x)
  tex:Hide()
  if str(x.atlas) and x.atlas ~= "" and ns.GameArt and ns.GameArt(tex, x.atlas) then tex:Show() return true end
  if not (num(x.tex) and C_Minimap and C_Minimap.GetPOITextureCoords) then return false end
  local ok, l, r, t, b = pcall(C_Minimap.GetPOITextureCoords, x.tex)
  if not (ok and num(l) and num(r) and num(t) and num(b)) then return false end
  tex:SetTexture(POI_ICONS); tex:SetTexCoord(l, r, t, b); tex:Show()
  return true
end
-- Nom court d'une base quand son dessin est devant (30/12/2026, « pas besoin du nom complet ») : le dessin dit déjà tour,
-- cimetière ou mine ; reste le nom du lieu (« Fortin de Gîtepierre » → « Gîtepierre », « Stonehearth Bunker » →
-- « Stonehearth »). Le nom complet reste au survol.
local KIND_FR = { "Cimetière", "Fortin", "Tour", "Mine", "Poste de secours", "Camp de secours", "Hutte de secours", "Hutte de guérison" }
local KIND_EN = { "Graveyard", "Bunker", "Tower", "Mine", "Aid Station", "Relief Hut" }
function ns.BGShortName(name)
  if not str(name) then return name end
  local out = name
  for _, k in ipairs(KIND_FR) do
    local rest = name:match("^" .. k .. "%s+(.+)$")
    if rest then
      rest = rest:gsub("’", "'") -- (trois octets : jamais dans un ensemble [ ] de Lua)
      out = rest:gsub("^de la%s+", ""):gsub("^de l'%s*", ""):gsub("^des%s+", ""):gsub("^du%s+", ""):gsub("^de%s+", ""):gsub("^d'%s*", "")
      break
    end
  end
  if out == name then
    for _, k in ipairs(KIND_EN) do
      local rest = name:match("^(.+)%s+" .. k .. "$")
      if rest then out = rest break end
    end
  end
  out = strtrim(out)
  if #out < 3 then return name end
  -- (première lettre en capitale : « l'Aile de glace » se lit « Aile de glace »)
  return (out:gsub("^%l", string.upper))
end
-- Place des cases : l'Alliance à gauche du milieu, la Horde à droite (30/12/2026, « mettre Alliance à gauche et Horde à
-- droite »), chaque camp sur la moitié des cases d'une ligne, la plus proche du milieu d'abord ; les bases sans camp connu
-- dessous, centrées. sides : camp de chaque case, dans l'ordre ; rend { { x, line } } (x depuis le milieu) et le nombre de lignes.
function ns.BGChipSpots(sides, cw, per, gap)
  gap = gap or GAP
  local half = math.max(1, math.floor(per / 2))
  local out, nA, nH, rest = {}, 0, 0, {}
  for i, side in ipairs(sides) do
    if side == "Alliance" then
      local col = nA % half
      out[i] = { -gap / 2 - (col + 1) * cw - col * gap, math.floor(nA / half) }; nA = nA + 1
    elseif side == "Horde" then
      local col = nH % half
      out[i] = { gap / 2 + col * (cw + gap), math.floor(nH / half) }; nH = nH + 1
    else rest[#rest + 1] = i end
  end
  local lines = math.max(math.ceil(nA / half), math.ceil(nH / half))
  for k, i in ipairs(rest) do
    local line, col = math.floor((k - 1) / per), (k - 1) % per
    local n = math.min(per, #rest - line * per) -- (la dernière ligne, plus courte, reste centrée)
    out[i] = { -(n * (cw + gap) - gap) / 2 + col * (cw + gap), lines + line }
  end
  return out, lines + math.ceil(#rest / per)
end
-- Remplit les cases et rend leur largeur (la même pour toutes)
-- Cases par ligne : ce qui tient dans ROW_W, quatre au plus, une au moins
local ROW_W, ROW_MAX = 760, 4
function ns.BGChipsPerRow(cw)
  cw = num(cw) and cw > 0 and cw or CHIP_W
  return math.max(1, math.min(ROW_MAX, math.floor((ROW_W + GAP) / (cw + GAP))))
end
local function fillChips(bases, bars)
  local w = CHIP_W
  for i, x in ipairs(bases) do
    local b = chip(i)
    dress(b, bars)
    b.x = x
    b:EnableMouse(true)
    b.t:SetTextColor(WHITE[1], WHITE[2], WHITE[3])
    b.c:SetText(x.time); b.c:SetTextColor(WHITE[1], WHITE[2], WHITE[3])
    b.s:SetText(alliesText(x.allies) or ""); alliesColor(b.s, x)
    b.bar:SetColorTexture(x.col[1] * 0.7, x.col[2] * 0.7, x.col[3] * 0.7, 0.8)
    b.part = math.max(0, math.min(1, (x.ends - now()) / duration(game.map)))
    local drawn = chipIcon(b.icon, x)
    b.t:SetText(drawn and ns.BGShortName(x.short) or x.short)
    b.t:ClearAllPoints(); b.t:SetPoint("LEFT", drawn and 24 or 7, 0)
    w = math.max(w, widthOf(b.t) + widthOf(b.c) + 26 + (drawn and 17 or 0))
  end
  for i = #bases + 1, #ov.cells do ov.cells[i]:Hide(); ov.cells[i].x = nil end
  return math.ceil(w)
end
ns._BGChipFill = function(bases) return fillChips(bases, false) end -- (tests)
local function teamCell(side)
  local b = ov.teams[side]
  if b then return b end
  b = CreateFrame("Frame", nil, ov); b:SetHeight(ICON); ov.teams[side] = b
  b.t = gameText(b, 13); b.t:SetPoint("CENTER")
  -- (30/12/2026, capture d'Alterac : « les rangs apparaissent vides, on peut y ajouter les logos Horde et Alliance tout
  -- près ») là où le jeu ne montre pas de logo, le nôtre devant le chiffre : l'emblème d'honneur du camp, dessin du jeu
  b.logo = b:CreateTexture(nil, "ARTWORK"); b.logo:SetSize(ICON, ICON); b.logo:SetPoint("LEFT", 0, 0)
  b.logoSig = false
  b.logo:Hide(); sideLogo(b, side)
  b.tw = 20
  b:EnableMouse(true)
  if b.SetMouseClickEnabled then b:SetMouseClickEnabled(false) end -- (les clics restent au jeu)
  b:SetScript("OnEnter", function(self) if ov.showDetail then ov.showDetail(self) end end) -- (tout le détail, comme la ligne)
  b:SetScript("OnLeave", function() if ov.hideDetail then ov.hideDetail() end end)
  return b
end
-- Rang moyen de chaque camp, à côté de son logo (22/12/2026, « supprime les classes, indique la moyenne de rang à gauche du logo
-- Alliance et à droite du logo Horde ») ; sans logo reconnu, sous le score. Rend « true » si un rang est à placer.
local function fillTeams(list)
  local any = false
  for _, b in pairs(ov.teams) do b:Hide(); b.use = false end
  if not allInOne() then return any end
  for _, x in ipairs(list) do
    if x.k == "team" and x.T and x[2] ~= "" then
      local b = teamCell(x.side)
      -- (à côté du logo : la moyenne seule, sans le mot « rang », 26/12/2026 ; le détail au survol garde le mot)
      b.t:SetText(x.short or x[2]); b.t:SetTextColor(SIDE[x.side][1], SIDE[x.side][2], SIDE[x.side][3])
      b.tw = math.max(20, math.ceil(widthOf(b.t)))
      b:SetWidth(b.tw)
      b.use, any = true, true
    end
  end
  return any
end
-- Place les rangs ; « true » s'ils sont à côté des logos (rien à réserver sous le score)
local function placeTeams(logos, y)
  local beside = logos ~= nil
  for side, b in pairs(ov.teams) do
    if b.use then
      local left = side == "Alliance"
      local logo = logos and logos[side]
      -- (Goulet, 22/12/2026, « mettre le rang à gauche des logos » : les deux logos sont l'un sous l'autre)
      local before = left or (logos and logos.stacked)
      b:ClearAllPoints()
      b.logo:Hide(); b:SetWidth(b.tw); b.t:ClearAllPoints(); b.t:SetPoint("CENTER")
      -- (le dessin du logo n'occupe que le haut de son image : calé sur la hauteur du « 0/3 », 29 px avant lui)
      if logos and logos.stacked and pcall(b.SetPoint, b, "RIGHT", logos.text[side], "LEFT", -29, 0) then
      elseif not (logo and pcall(b.SetPoint, b, before and "RIGHT" or "LEFT", logo, before and "LEFT" or "RIGHT", before and -5 or 5, 0)) then
        beside = false
        -- (pas de logo du jeu à côté : le nôtre, collé au chiffre)
        sideLogo(b, side); b.logo:Show(); b:SetWidth(ICON + 4 + b.tw); b.t:ClearAllPoints(); b.t:SetPoint("LEFT", b.logo, "RIGHT", 4, 0)
        b:ClearAllPoints(); b:SetPoint(left and "TOPRIGHT" or "TOPLEFT", ov, "TOP", left and -12 or 12, y)
      end
      b:Show()
    end
  end
  return beside
end
local function overlayRow(i)
  local l, r = ov.lines[i * 2 - 1], ov.lines[i * 2]
  if not l then
    -- (la première ligne est dans la barre)
    l, r = gameText(i == 1 and ov.box or ov), gameText(i == 1 and ov.box or ov)
    ov.lines[i * 2 - 1], ov.lines[i * 2] = l, r
  end
  return l, r
end
-- Détail au survol de la ligne (22/12/2026, « plus discret et vraiment le nécessaire ») : tout ce qui n'est plus affiché
local function detail(list)
  local out = {}
  local function add(l, r, c) out[#out + 1] = { l, r or "", c or WHITE } end
  local dur = num(call(C_PvP and C_PvP.GetActiveMatchDuration))
  if dur and dur > 0 then
    if game.avg == nil then game.avg = ns.BGAverage and ns.BGAverage(game.map) or false end
    add(ns.FrEn("Durée", "Length"), clock(dur) .. (game.avg and (" / " .. string.format(ns.Tr("%s en moyenne"), math.max(1, math.floor(game.avg + 0.5)) .. " min")) or ""))
  end
  local both
  for _, k in ipairs({ "eta", "team", "threat", "me", "gains" }) do
    for _, x in ipairs(list) do
      -- (22/12/2026, « moyen de faire mieux ») les deux camps dans un tableau : une colonne par classe, l'un sous l'autre
      if k == "team" and x.k == k and allInOne() and (x.T or x.classes) then
        if x.T then
          if not both then both = {}; add("", ""); out[#out].teams = both end
          both[#both + 1] = x
          if x.healers then add(x.side .. x.healers, "", GREY) end
        end
      elseif x.k == k and (allInOne() or QUICK[k]) then
        if k == "gains" then add(ns.BGGainsText and ns.BGGainsText(true) or x[1], "", GREY) else add(x[1], x[2], x[3] or GREY); out[#out].vals = x.vals end
      end
    end
  end
  return out
end
-- (22/12/2026, « les stats coup fatal, victoire et mort n'évoluent pas ») Pendant la partie, le jeu cache ces chiffres aux
-- addons : illisibles, ils passaient pour des zéros. Un texte de notre fenêtre a le droit de les montrer sans les lire.
-- D'où ce cadre à nous, sans mesure de ces textes, plutôt que l'infobulle du jeu, partagée avec les autres addons.
local card
local COLS = { { "Coups fatals", 1 }, { "Victoires honorables", 2 }, { "Morts", 3 }, { "Honneur", 4 } }
local CELL, LEFT, TALL = 28, 118, 21
-- Tableau des deux camps : icônes de classe en tête, puis une ligne par camp ; un tiret quand le camp n'en a pas
local function teamTable(teams, y)
  local g = card.grid
  if not g then g = { icons = {}, sides = {} }; card.grid = g end
  for _, i in ipairs(g.icons) do i:Hide() end
  for _, s in ipairs(g.sides) do s.bg:Hide(); s.name:Hide(); s.rank:Hide(); for _, c in ipairs(s.n) do c:Hide() end end
  if not teams then return 0, 0 end
  local sum, list = {}, {}
  for _, x in ipairs(teams) do for c, k in pairs(x.T.class) do sum[c] = (sum[c] or 0) + k end end
  for c, k in pairs(sum) do list[#list + 1] = { c, k } end
  table.sort(list, function(a, b) return a[2] > b[2] or (a[2] == b[2] and a[1] < b[1]) end)
  for i, x in ipairs(list) do
    local t = g.icons[i]
    if not t then t = card:CreateTexture(nil, "ARTWORK"); t:SetSize(20, 20); t:SetTexCoord(0.08, 0.92, 0.08, 0.92); g.icons[i] = t end
    t:SetTexture("Interface\\Icons\\ClassIcon_" .. x[1]:sub(1, 1) .. x[1]:sub(2):lower())
    t:ClearAllPoints(); t:SetPoint("TOP", card, "TOPLEFT", LEFT + (i - 0.5) * CELL, y); t:Show()
  end
  for r, x in ipairs(teams) do
    local s, c = g.sides[r], SIDE[x.side]
    if not s then
      s = { bg = card:CreateTexture(nil, "BORDER"), name = gameText(card, 13), rank = gameText(card, 13), n = {} }
      g.sides[r] = s
    end
    local top = y - 25 - (r - 1) * (TALL + 2)
    s.bg:ClearAllPoints(); s.bg:SetPoint("TOPLEFT", card, "TOPLEFT", 6, top); s.bg:SetPoint("TOPRIGHT", card, "TOPRIGHT", -6, top); s.bg:SetHeight(TALL)
    s.bg:SetColorTexture(c[1], c[2], c[3], 0.13); s.bg:Show()
    local size = TEAM_SIZE[game.map]
    s.name:SetText(x.side .. " " .. x.T.n .. (size and "/" .. size or "")); s.rank:SetText(x[2])
    s.name:ClearAllPoints(); s.name:SetPoint("LEFT", card, "TOPLEFT", 12, top - TALL / 2); s.rank:ClearAllPoints(); s.rank:SetPoint("RIGHT", card, "TOPRIGHT", -12, top - TALL / 2)
    for _, l in ipairs({ s.name, s.rank }) do l:SetTextColor(c[1], c[2], c[3]); l:Show() end
    for i, k in ipairs(list) do
      local l, n = s.n[i], x.T.class[k[1]]
      if not l then l = gameText(card, 13); s.n[i] = l end
      l:SetText(n or "–"); if n then l:SetTextColor(1, 1, 1) else l:SetTextColor(0.45, 0.45, 0.5) end
      l:ClearAllPoints(); l:SetPoint("CENTER", card, "TOPLEFT", LEFT + (i - 0.5) * CELL, top - TALL / 2); l:Show()
    end
  end
  return 25 + #teams * (TALL + 2) + 8, LEFT + #list * CELL + 76
end
local function showNumber(l, v) -- (vrai chiffre, caché ou non ; « – » si le jeu ne le donne pas)
  if v == nil or not pcall(l.SetFormattedText, l, "%d", v) then l:SetText("–") end
end
local function hideDetail() if card then card:Hide(); card.owner = false end if game then game.watched = nil end end
local function showDetail(self)
  local tip = ov and ov.box.tip
  if not tip or #tip == 0 then hideDetail() return end
  if not card then
    card = CreateFrame("Frame", "FORGEVERChampDetail", UIParent, "TooltipBackdropTemplate")
    if ns.Theme and ns.Theme.panel then ns.Theme.panel(card, nil, nil, 1) end -- (opaque : la fenêtre du jeu derrière se lisait au travers)
    card.grid = false
    card:SetFrameStrata("TOOLTIP"); card:SetClampedToScreen(true); card:EnableMouse(false)
    card.title = gameText(card, 14); card.title:SetPoint("TOPLEFT", 12, -10); card.title:SetTextColor(1, 0.82, 0)
    card.rows, card.nums, card.owner = {}, {}, false
    for i, c in ipairs(COLS) do
      local v, l = gameText(card, 17), gameText(card, 10)
      v:SetTextColor(1, 0.82, 0); l:SetTextColor(GREY[1], GREY[2], GREY[3]); ns.TrFS(l); l:SetText(c[1])
      card.nums[i] = { v = v, l = l }
    end
  end
  card.owner = self
  if game then game.watched = true end
  card.title:SetText(game and game.name or ns.Tr("Champ de bataille"))
  local w, y, nums = math.max(360, widthOf(card.title) + 24), -32, nil
  local table1
  for i, x in ipairs(tip) do
    local r = card.rows[i]
    if not r then r = { l = gameText(card), r = gameText(card) }; card.rows[i] = r end
    r.l:ClearAllPoints(); r.r:ClearAllPoints()
    if x.vals then
      nums = { x.vals, y - 4 }; r.l:Hide(); r.r:Hide(); y = y - 48
    elseif x.teams then
      local tall, wide = teamTable(x.teams, y - 4)
      r.l:Hide(); r.r:Hide(); w, y, table1 = math.max(w, wide), y - 4 - tall, true
    else
      r.l:SetText(x[1]); r.r:SetText(x[2]); r.l:SetTextColor(x[3][1], x[3][2], x[3][3]); r.r:SetTextColor(x[3][1], x[3][2], x[3][3])
      r.l:SetPoint("TOPLEFT", 12, y); r.r:SetPoint("TOPRIGHT", -12, y); r.l:Show(); r.r:Show()
      w = math.max(w, widthOf(r.l) + (x[2] ~= "" and widthOf(r.r) + 16 or 0) + 24)
      y = y - 19
    end
  end
  if not table1 then teamTable(nil) end
  for i = #tip + 1, #card.rows do card.rows[i].l:Hide(); card.rows[i].r:Hide() end
  w = math.ceil(w)
  for i, n in ipairs(card.nums) do
    n.v:SetShown(nums ~= nil); n.l:SetShown(nums ~= nil)
    if nums then
      local at = w * (2 * i - 1) / 8
      n.v:ClearAllPoints(); n.v:SetPoint("TOP", card, "TOPLEFT", at, nums[2]); n.l:ClearAllPoints(); n.l:SetPoint("TOP", card, "TOPLEFT", at, nums[2] - 22)
      showNumber(n.v, nums[1][COLS[i][2]])
    end
  end
  card:SetSize(w, 8 - y); card:ClearAllPoints(); card:SetPoint("TOP", self, "BOTTOM", 0, -6); card:Show()
end
ns._BGDetail = function() return card end -- (tests)
-- Bas des barres et des icônes de bases du jeu : la ligne se pose juste dessous (le cadre du jeu, plus grand que ce qu'il
-- montre, laissait un vide de 40 px, capture du 22/12/2026) ; nil : pas de barres ni d'icônes reconnues
local function below(top, bars, icons, logos)
  local b0, s0 = num(top:GetBottom()), num(top.GetEffectiveScale and top:GetEffectiveScale()) or 1
  local low
  local function see(f)
    local ok, b, s = pcall(function() return f:GetBottom(), f:GetEffectiveScale() end)
    if ok and num(b) and num(s) then low = math.min(low or b * s, b * s) end
  end
  if bars then see(bars.LeftBar) elseif logos then see(logos.Alliance); see(logos.Horde) end
  for _, w in ipairs(icons) do pcall(function() for ic in w.iconPool:EnumerateActive() do if ic:IsShown() then see(ic) end end end) end
  local v = b0 and low and (b0 * s0 - low) / s0
  return v and math.abs(v) <= 80 and v or nil -- (mesure impossible : l'autre méthode)
end
local function drawOverlay(list)
  if not overlayOn() then if ov then ov:Hide() end return end
  if not ov then
    ov = CreateFrame("Frame", "FORGEVERChampApercu", UIParent); ov:SetSize(300, 20); ov:EnableMouse(false)
    ov:SetFrameStrata("LOW"); ov.lines, ov.cells, ov.teams, ov.times, ov.under = {}, {}, {}, {}, false
    ov.box = CreateFrame("Frame", nil, ov); ov.box:SetHeight(16); ov.showDetail, ov.hideDetail = showDetail, hideDetail
    ov:SetScript("OnHide", hideDetail)
    ov.box:EnableMouse(true)
    if ov.box.SetMouseClickEnabled then ov.box:SetMouseClickEnabled(false) end -- (les clics restent au jeu)
    ov.box:SetScript("OnEnter", showDetail)
    ov.box:SetScript("OnLeave", hideDetail)
    ov.me = gameText(ov) -- (« Toi », chiffres cachés : un texte à part, jamais mesuré)
  end
  local bars, icons, logos = gameWidgets()
  local rows, bases = overlayRows(list)
  local status = rows[1] and rows[1].status and table.remove(rows, 1) or nil
  local more = allInOne() and on("bgHelperMore")
  if more then for _, x in ipairs(myRows(list)) do rows[#rows + 1] = x end end
  local under
  bases, under = onIcons(bases, icons)
  local cw, ranks = fillChips(bases, bars), fillTeams(list)
  local tip = detail(list)
  ov.box.tip = tip
  -- (ni équipes ni fin estimée : la durée porte le survol)
  if not status and not more and not ranks and tip[1] then status = { tip[1][2] ~= "" and tip[1][2] or tip[1][1], "", GREY, WHITE } end
  if not status and #rows + #bases == 0 and not ranks and under == 0 then ov:Hide() return end
  -- (place des secondes toujours gardée sous les icônes : la ligne ne saute pas quand une base est attaquée)
  local y = -(#icons > 0 and math.max(under, 16) or under)
  if #bases > 0 then
    -- (30/12/2026, capture d'Alterac : cinq tours attaquées sur une seule ligne, d'un bord de l'écran à l'autre, par-dessus
    -- le portrait et les améliorations) plusieurs lignes centrées, jamais plus larges que ROW_W
    local per = ns.BGChipsPerRow(cw)
    local tall = false
    for i = 1, #bases do tall = tall or bases[i].allies end
    local step = CHIP_H + (tall and 22 or 8)
    local sides = {}
    for i = 1, #bases do sides[i] = bases[i].side or false end
    local spots, lines = ns.BGChipSpots(sides, cw, per)
    for i = 1, #bases do
      local b = ov.cells[i]
      b:SetWidth(cw); b:ClearAllPoints(); b:SetPoint("TOPLEFT", ov, "TOP", spots[i][1], y - 2 - spots[i][2] * step)
      b.bar:SetWidth(math.max(1, cw * b.part)); b:Show()
      b.line, b.at = spots[i][2], spots[i][1]
    end
    y = y - 2 - lines * step
  end
  if ranks and not placeTeams(logos, y) then y = y - ICON - 2 end
  -- La fin, dans la couleur du camp qui gagne, seulement quand elle est sûre
  local l, r = overlayRow(1)
  l:SetText(status and status[1] or ""); r:SetText(status and status[2] or "")
  if status then
    l:SetTextColor(status[3][1], status[3][2], status[3][3]); r:SetTextColor(status[4][1], status[4][2], status[4][3])
    local gap = status[1] ~= "" and status[2] ~= "" and 14 or 0
    local a, b = widthOf(l), widthOf(r)
    ov.box:SetWidth(math.max(40, math.ceil(a + b + gap))); ov.box:ClearAllPoints(); ov.box:SetPoint("TOP", ov, "TOP", 0, y)
    l:ClearAllPoints(); r:ClearAllPoints()
    l:SetPoint("LEFT", ov.box, "CENTER", -(a + b + gap) / 2, 0); r:SetPoint("LEFT", ov.box, "CENTER", -(a + b + gap) / 2 + a + gap, 0)
    l:Show(); r:Show(); ov.box:Show()
    y = y - 20
  else l:Hide(); r:Hide(); ov.box:Hide() end
  for i, x in ipairs(rows) do
    l, r = overlayRow(i + 1)
    l:SetText(x[1]); r:SetText(x[2]); l:SetTextColor(x[3][1], x[3][2], x[3][3]); r:SetTextColor(x[4][1], x[4][2], x[4][3])
    l:ClearAllPoints(); r:ClearAllPoints()
    -- (les deux textes côte à côte, l'ensemble centré)
    local gap = x[1] ~= "" and x[2] ~= "" and 12 or 0
    local a, b = widthOf(l), widthOf(r)
    l:SetPoint("TOPLEFT", ov, "TOP", -(a + b + gap) / 2, y); r:SetPoint("TOPLEFT", ov, "TOP", -(a + b + gap) / 2 + a + gap, y)
    l:Show(); r:Show()
    y = y - 16
  end
  for i = (#rows + 1) * 2 + 1, #ov.lines do ov.lines[i]:Hide() end
  local blind = more and blindOf(list)
  ov.me:SetShown(blind and true or false)
  if blind then
    ov.me:ClearAllPoints(); ov.me:SetPoint("TOP", ov, "TOP", 0, y); showMine(ov.me, blind)
    y = y - 16
  end
  -- (détail ouvert : il suit la partie, d'où que vienne la souris)
  if card and card.owner then if card.owner:IsShown() then showDetail(card.owner) else hideDetail() end end
  ov:SetHeight(math.max(1, -y))
  ov:ClearAllPoints()
  local top = topScore()
  if top then
    -- (place sous le score : mesurée une fois par seconde)
    local m = ov.under
    if not m or m.top ~= top or math.abs(now() - m.t) >= 1 then m = { top = top, t = now(), v = below(top, bars, icons, logos) or overflow(top) }; ov.under = m end
    ov:SetPoint("TOP", top, "BOTTOM", 0, -4 - m.v)
  else ov:SetPoint("TOP", UIParent, "TOP", 0, -96) end
  ov:Show()
end
ns._BGOverlay = function() return ov end -- (tests)
local function lines(t)
  local out = {}
  -- Tes gains depuis l'entrée (compteur de la partie, Parties.lua) : ici plutôt que dans une deuxième fenêtre
  local gains = ns.BGGainsText and ns.BGGainsText()
  if gains then out[#out + 1] = { gains, "", { 1, 0.82, 0 }, true, k = "gains" } end
  if on("bgHelperBases") then
    local list = {}
    for id, n in pairs(game.nodes) do if n.ends and n.ends - t > 0 then n.id = id; list[#list + 1] = n end end
    if #list > 0 and on("bgHelperAllies") then countAllies(t) else game.allies = nil end
    table.sort(list, function(x, y) return x.ends < y.ends end)
    for _, n in ipairs(list) do
      local left = n.ends - t
      local col = sideColor(n.side)
      local who = n.side and (" · " .. ns.Tr(n.side == "Alliance" and "Alliance" or "Horde")) or ""
      local al = game.allies and n.x and (game.allies[n.id] or 0) or nil
      if al then who = who .. " · " .. alliesText(al) end
      out[#out + 1] = { n.name .. " " .. ns.Tr("attaquée") .. who, clock(left),
        col, k = "base", short = n.name, time = clock(left), col = col, allies = al, side = n.side, ends = n.ends, id = n.id, atlas = n.atlas, tex = n.tex, y = n.y }
    end
  end
  if on("bgHelperFlags") then
    for _, side in ipairs({ "Alliance", "Horde" }) do
      local since = game.flags[side]
      if since then
        local who = game.carrier[side]
        local what = who and (ns.Tr("porté par") .. " " .. who) or who == false and ns.Tr("au sol") or ns.Tr("hors de sa base")
        out[#out + 1] = { ns.Tr(side == "Alliance" and "Drapeau de l'Alliance" or "Drapeau de la Horde") .. " : " .. what, clock(t - since), SIDE[side], k = "flag" }
      end
    end
  end
  if on("bgHelperScore") and game.score.a then
    local s = game.score
    -- (aperçu sous le score du jeu : il le montre déjà, seule la fin estimée est ajoutée)
    if not overlayOn() then out[#out + 1] = { "Alliance " .. s.a .. (s.max and ("/" .. s.max) or "") .. "  ·  Horde " .. s.h .. (s.max and ("/" .. s.max) or ""), "" } end
    local ea, eh = eta(t)
    if ea or eh then
      local winner, left = (ea and (not eh or ea < eh)) and "Alliance" or "Horde", math.min(ea or math.huge, eh or math.huge)
      -- (22/12/2026, « le temps estimé est souvent pas juste » : il suppose que plus aucune base ne change de main. Sur des
      -- parties simulées, juste plus de 9 fois sur 10 sous une minute, presque pile ou face au-delà de deux : montrée à la fin)
      if left <= SURE then out[#out + 1] = { ns.Tr("À ce rythme :") .. " " .. ns.Tr(winner == "Alliance" and "l'Alliance gagne" or "la Horde gagne"), clock(left), SIDE[winner], k = "eta",
        brief = ns.FrEn("Fin ", "Ends ") .. clock(left) } end
    end
  end
  if on("bgHelperTeams") and game.teams then
    for _, fac in ipairs({ 1, 0 }) do
      local T, side = game.teams[fac], fac == 1 and "Alliance" or "Horde"
      if T.n > 0 then
        -- (soigneurs : seulement si le jeu laisse les reconnaître)
        local healers = T.healKnown and ("  ·  " .. (T.guess and "~" or "") .. ns.N(T.heal, ns.Tr("soigneur"), ns.Tr("soigneurs"))) or ""
        local size = TEAM_SIZE[game.map]
        out[#out + 1] = { side .. " : " .. (size and (T.n .. "/" .. size .. " " .. ns.Tr(size > 1 and "joueurs" or "joueur")) or ns.N(T.n, ns.Tr("joueur"), ns.Tr("joueurs"))) .. healers,
          T.rn > 0 and (ns.Tr("rang") .. " " .. decimal(T.rs / T.rn)) or "", SIDE[side], k = "team", side = side, T = T, short = T.rn > 0 and decimal(T.rs / T.rn) or nil }
        out[#out].healers = healers ~= "" and healers or nil
        out[#out + 1] = { classList(T), "", nil, true, k = "team", side = side, classes = true }
        local tot = ns.N(T.kb, ns.FrEn("coup fatal", "killing blow"), ns.FrEn("coups fatals", "killing blows")) .. " · " .. ns.N(T.deaths, ns.FrEn("mort", "death"), ns.FrEn("morts", "deaths")) .. string.format(ns.FrEn(" · dégâts %s · soins %s", " · damage %s · healing %s"), short(T.dmg), short(T.hp))
        local obj = {}
        for _, e in pairs(T.stats) do obj[#obj + 1] = e end
        table.sort(obj, function(x, y) return x.o < y.o end)
        for _, e in ipairs(obj) do tot = tot .. "  ·  " .. e.name .. " " .. e.v end
        if T.read or #obj > 0 then out[#out + 1] = { tot, "", nil, true, k = "team", side = side } end
      end
    end
  end
  if on("bgHelperThreat") and game.threat then
    local h, k = game.threat.healer, game.threat.killer
    if h then out[#out + 1] = { ns.Tr("Soigneur adverse :") .. " " .. coloredName(h), short(h.hp), { 0.4, 1, 0.4 }, k = "threat" } end
    if k then out[#out + 1] = { ns.Tr("Plus dangereux :") .. " " .. coloredName(k), ns.N(k.kb, ns.Tr("coup fatal"), ns.Tr("coups fatals")), { 1, 0.3, 0.3 }, k = "threat" } end
  end
  if on("bgHelperMe") and game.me then
    local m = game.me
    out[#out + 1] = { m.blind and " " or ns.FrEn("Toi : ", "You: ") .. ns.N(m.kb or 0, ns.FrEn("coup fatal", "killing blow"), ns.FrEn("coups fatals", "killing blows")) .. " · " .. ns.N(m.hk or 0, ns.FrEn("victoire honorable", "honorable kill"), ns.FrEn("victoires honorables", "honorable kills")) .. " · " .. ns.N(m.deaths or 0, ns.FrEn("mort", "death"), ns.FrEn("morts", "deaths")),
      m.honor and m.honor > 0 and ("+" .. ns.BigNum(m.honor)) or "", { 1, 0.82, 0 }, k = "me", blind = m.blind, vals = m.blind or { m.kb or 0, m.hk or 0, m.deaths or 0, m.honor } }
    -- (version courte de l'aperçu : ce qui vaut zéro n'est pas dit)
    local b = {}
    if (m.kb or 0) > 0 then b[#b + 1] = ns.N(m.kb, ns.Tr("coup fatal"), ns.Tr("coups fatals")) end
    if (m.hk or 0) > 0 then b[#b + 1] = ns.N(m.hk, ns.FrEn("victoire honorable", "honorable kill"), ns.FrEn("victoires honorables", "honorable kills")) end
    if (m.deaths or 0) > 0 then b[#b + 1] = ns.N(m.deaths, ns.FrEn("mort", "death"), ns.FrEn("morts", "deaths")) end
    out[#out].brief = table.concat(b, "  ·  ")
    local parts = {}
    if m.dmg and m.dmg > 0 then parts[#parts + 1] = ns.Tr("dégâts") .. " " .. short(m.dmg) .. (m.dmgPlace and (" (" .. ordinal(m.dmgPlace) .. ")") or "") end
    if m.hp and m.hp > 0 then parts[#parts + 1] = ns.Tr("soins") .. " " .. short(m.hp) .. (m.hpPlace and (" (" .. ordinal(m.hpPlace) .. ")") or "") end
    if #parts > 0 then out[#out + 1] = { table.concat(parts, "  ·  ") .. "  " .. ns.Tr("dans ton camp"), "", nil, true, k = "me" } end
  end
  return out
end
local function draw()
  local inside, map, name = inBattleground()
  if not (inside and on()) then
    game, closed = nil, false
    mapTimers(0) -- (plus de partie : les temps quittent la carte)
    if ov then ov:Hide() end
    if win then win:Hide() end
    if tick then tick:Cancel(); tick = nil end
    return
  end
  local t = now()
  if not game or game.map ~= map then
    local uiMap = C_Map and C_Map.GetBestMapForUnit and select(2, pcall(C_Map.GetBestMapForUnit, "player"))
    local dur = num(call(C_PvP and C_PvP.GetActiveMatchDuration))
    game = { map = map, uiMap = UI_MAP[map] or num(uiMap), name = name, nodes = {}, flags = {}, carrier = {}, score = {}, fresh = true, started = (dur and dur > 0) and (t - dur) or t }
    closed = false
  end
  if not game.uiMap and C_Map and C_Map.GetBestMapForUnit then
    local ok, m = pcall(C_Map.GetBestMapForUnit, "player"); game.uiMap = ok and num(m) or nil
  end
  if on("bgHelperBases") then scanNodes(t); mergeSaid() end
  if on("bgHelperFlags") then scanFlags(t) end
  if on("bgHelperScore") then scanScore(t); measureRate(t) end
  if on("bgHelperTeams") or on("bgHelperMe") or on("bgHelperThreat") then
    -- (22/12/2026 : tableau relu toutes les 2 secondes, ou dès que le jeu l'a mis à jour, au lieu de chaque passage)
    if game.stale or not game.teamsAt or t - game.teamsAt >= 2 or t < game.teamsAt then
      game.ranks = game.ranks or {}; game.teamsAt, game.stale = t, nil
      scanTeams(t)
    end
  end
  if not tick then tick = C_Timer.NewTicker(0.5, draw) end
  mapTimers(t)
  local list = lines(t)
  drawOverlay(list)
  -- (avec l'aperçu, la fenêtre ne garde que le reste)
  if overlayOn() then
    local rest = {}
    local one = allInOne()
    for _, x in ipairs(list) do if not QUICK[x.k] and not (one and x.k) then rest[#rest + 1] = x end end
    list = rest
  end
  if closed or #list == 0 then if win then win:Hide() end return end
  win = win or build()
  win:Paint()
  win.title:SetText(game.name or ns.Tr("Champ de bataille"))
  -- Durée de la partie, donnée par le jeu
  local dur = num(call(C_PvP and C_PvP.GetActiveMatchDuration))
  win.right:SetText(dur and dur > 0 and clock(dur) or "")
  -- Largeur faite pour les textes : rien n'est coupé (19/12/2026 : « Horde 15… »)
  -- (largeur du texte sans les ancrages de la fois d'avant : GetUnboundedStringWidth, comme les autres petites fenêtres)
  local function sw(fsx)
    local f = fsx.GetUnboundedStringWidth or fsx.GetStringWidth
    local ok, v = pcall(f, fsx)
    return ok and ns.isNum(v) and v or 0
  end
  local need = math.max(330, sw(win.title) + sw(win.right) + 84)
  for i, x in ipairs(list) do
    local r = row(i)
    -- (lignes qui passent à la ligne, liste des classes : pas mesurées, et jamais repliées ici : le jeu ne les
    -- redécoupe pas si le même texte revient, 19/12/2026 « Paladi… »)
    if not x[4] then
      r.l:SetWordWrap(false); r.l:SetText(x[1]); r.r:SetText(x[2])
      need = math.max(need, sw(r.l) + (x[2] ~= "" and sw(r.r) + 34 or 20))
    end
  end
  win:SetWidth(math.min(520, math.ceil(need)))
  local y = -32
  for i, x in ipairs(list) do
    local r = row(i)
    r.l:ClearAllPoints(); r.r:ClearAllPoints()
    r.l:SetPoint("TOPLEFT", 10, y); r.r:SetPoint("TOPRIGHT", -10, y); r.r:SetJustifyH("RIGHT")
    -- (ligne longue, liste des classes : sur toute la largeur et sur plusieurs lignes)
    -- (ligne repliée : largeur posée, le jeu sait alors où couper même avant d'avoir placé la fenêtre)
    if x[4] then r.l:SetWidth(win:GetWidth() - 20)
    else r.l:SetPoint("RIGHT", win, "RIGHT", x[2] == "" and -10 or -(sw(r.r) + 24), 0) end
    -- (repli changé : texte vidé d'abord, pour que le jeu le redécoupe)
    local wrap = x[4] and true or false
    if r.l:CanWordWrap() ~= wrap then r.l:SetText(""); r.l:SetWordWrap(wrap) end
    r.l:SetText(x[1]); r.r:SetText(x[2])
    local c = x[3] or { 1, 1, 1 }
    r.l:SetTextColor(1, 1, 1); r.r:SetTextColor(c[1], c[2], c[3])
    if x[3] and x[2] == "" then r.l:SetTextColor(c[1], c[2], c[3]) end
    if x[4] then r.l:SetTextColor(0.85, 0.85, 0.85) end
    r.l:Show(); r.r:Show()
    local h = x[4] and r.l:GetStringHeight()
    y = y - math.max(ROW, (ns.isNum(h) and h + 4) or ROW)
  end
  for i = #list + 1, #win.rows do win.rows[i].l:Hide(); win.rows[i].r:Hide() end
  -- (chiffres cachés : un texte à part sur la ligne laissée vide)
  local blind = blindOf(list)
  if blind and not rawget(win, "me") then win.me = ns.ConfortText(win, "regular", 12) end
  if rawget(win, "me") then
    win.me:SetShown(blind and true or false)
    if blind then for i, x in ipairs(list) do if x.blind then win.me:ClearAllPoints(); win.me:SetPoint("TOPLEFT", win.rows[i].l, "TOPLEFT", 0, 0); showMine(win.me, blind) end end end
  end
  win:SetHeight(8 - y)
  win:Show()
end
function ns.BGHelperShown() return (win and win:IsShown()) or (ov and ov:IsShown() and overlayOn()) or false end
ns._BGHelper = { draw = function() draw(); return win end, game = function() return game end, announce = onAnnounce,
  eta = function() local a, h = eta(now()); local v = math.min(a or 1e9, h or 1e9); return v < 1e9 and clock(v) or nil, v == a and "Alliance" or "Horde" end, held = held } -- (tests)

local f = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "AREA_POIS_UPDATED", "UPDATE_UI_WIDGET",
  "CHAT_MSG_BG_SYSTEM_ALLIANCE", "CHAT_MSG_BG_SYSTEM_HORDE", "CHAT_MSG_BG_SYSTEM_NEUTRAL", "UPDATE_BATTLEFIELD_SCORE" }) do pcall(f.RegisterEvent, f, e) end
f:SetScript("OnEvent", function(_, event, msg)
  if event:find("^CHAT_MSG_BG_SYSTEM") then
    if not (on("bgHelperFlags") or on("bgHelperBases")) then return end
    if game and on("bgHelperBases") then scanNodes(now()) end -- (noms des bases à jour avant de lire l'annonce)
    if game and on("bgHelperBases") then onAnnounce(msg, event:find("ALLIANCE") and "Alliance" or event:find("HORDE") and "Horde" or nil); mergeSaid(); draw() return end
    onAnnounce(msg)
  elseif (event == "AREA_POIS_UPDATED" or event == "UPDATE_UI_WIDGET" or event == "UPDATE_BATTLEFIELD_SCORE") and not game then
    return
  elseif tick and game and event == "UPDATE_UI_WIDGET" then return -- (score : relu deux fois par seconde de toute façon)
  elseif tick and game and event == "UPDATE_BATTLEFIELD_SCORE" then game.stale = true return end
  draw()
end)
if ns.ConfortWhen then ns.ConfortWhen({ "bgHelper", "bgHelperOverlay", "bgHelperOne", "bgHelperMore", "bgHelperMap", "bgHelperBases", "bgHelperFlags", "bgHelperScore", "bgHelperTeams", "bgHelperThreat", "bgHelperMe" }, function() draw() end) end
end
