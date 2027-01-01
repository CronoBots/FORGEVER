-- FORGEVER — Guilde : le rappel avant une sortie (30/12/2026 : « fais tout cela, mais vraiment pro »).
-- Un quart d'heure avant une sortie où tu es inscrit (présent ou peut-être) : un mot à l'écran et un son, une
-- seule fois par sortie. Si tu te connectes dans le dernier quart d'heure, il arrive à ce moment-là, avec le temps
-- qui reste. Une sortie déplacée par un officier est rappelée de nouveau à sa nouvelle heure.
-- Rien n'est écrit dans la discussion ; coupé au départ (Réglages › Guilde › Chez toi).
local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Guilde : la table partagée de FORGEVER, Data.lua)
local KEY, LEAD, EVERY = "guildEventRemind", 15 * 60, 20

ns.ConfortDefine("guilde", "Chez toi", {
  { key = KEY, label = "Rappel avant une sortie",
    desc = "Un mot à l'écran, un quart d'heure avant une sortie de guilde où tu es inscrit (présent ou peut-être).", def = false },
  { key = "guildEventSound", parent = KEY, label = "Avec un son", desc = "Joué en même temps que le rappel.", def = true },
}, 20)

-- Sorties déjà rappelées à ce personnage : { [sortie] = son heure }
local function told()
  local c = ns.ConfortChar()
  if type(c.eventTold) ~= "table" then c.eventTold = {} end
  return c.eventTold
end
-- Les sorties à rappeler maintenant, la plus proche d'abord : { e, left (secondes), maybe }
local function due(now)
  local out = {}
  local d = ns.GuildDB and ns:GuildDB()
  local me = ns.GuildMe and ns.GuildMe()
  if not (type(d) == "table" and type(d.events) == "table" and me) then return out end
  local seen = told()
  for id, e in pairs(d.events) do
    local s = type(e) == "table" and type(e.signups) == "table" and e.signups[me]
    local left = type(e) == "table" and ns.isNum(e.date) and e.date - now or nil
    if s and (s.st == "Y" or s.st == "M") and not e.cancel and left and left > 0 and left <= LEAD and seen[id] ~= e.date then
      out[#out + 1] = { e = e, left = left, maybe = s.st == "M" }
    end
  end
  table.sort(out, function(a, b) if a.left ~= b.left then return a.left < b.left end return tostring(a.e.id) < tostring(b.e.id) end)
  return out
end
local function text(x)
  local name = ns.isStr(x.e.raid) and x.e.raid ~= "" and x.e.raid or ns.FrEn("Sortie de guilde", "Guild event")
  local mins = math.floor(x.left / 60 + 0.5)
  local s
  if mins < 2 then s = ns.FrEn(name .. " : c'est l'heure.", name .. ": it is time.")
  else s = ns.FrEn(name .. " : départ dans " .. mins .. " min.", name .. ": starting in " .. mins .. " min.") end
  if x.maybe then s = s .. " " .. ns.FrEn("Tu as répondu « Peut-être ».", "You answered \"Maybe\".") end
  return s
end
local function check()
  if not ns:ConfortOn(KEY) then return 0 end
  local now = time()
  local seen = told()
  for id, at in pairs(seen) do if not ns.isNum(at) or at < now - 86400 then seen[id] = nil end end -- (les vieilles s'oublient)
  local list = due(now)
  for _, x in ipairs(list) do
    seen[x.e.id] = x.e.date
    ns.Notice(text(x))
  end
  if #list > 0 and ns:ConfortOn("guildEventSound") and PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then pcall(PlaySound, SOUNDKIT.RAID_WARNING) end
  return #list
end

-- Un coup d'œil toutes les vingt secondes, tant que le réglage est allumé (rien ne tourne sinon)
local gen = 0
local function loop(mine)
  if mine ~= gen or not ns:ConfortOn(KEY) then return end
  local ok, err = pcall(check)
  if not ok and ns.LogError then pcall(ns.LogError, ns, err) end
  C_Timer.After(EVERY, function() loop(mine) end)
end
local function start()
  gen = gen + 1
  if not ns:ConfortOn(KEY) then return end
  local mine = gen
  C_Timer.After(5, function() loop(mine) end) -- (à la connexion : le temps que les sorties de la guilde arrivent)
end
ns.ConfortEvent(KEY, "PLAYER_ENTERING_WORLD", start)
ns.ConfortWhen(KEY, start)
ns._EventRemind = { check = check, due = due, text = text } -- (tests)
