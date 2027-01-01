local ADDON, ns = ...
-- Boss vaincus partagés dans le groupe (demandé le 11/12/2026). Tu arrives en cours de route, tu recharges l'interface ou
-- tu étais mort : la fenêtre du donjon coche les boss déjà tombés, dits par les membres du groupe qui ont l'addon.
-- Messages d'addons du jeu, invisibles et rares : une question en entrant, une réponse (un seul membre répond), et un
-- message par boss vaincu. Rien dans la discussion.
-- Partie « Mon personnage » : exécutée au démarrage seulement si le choix d'utilisation la comprend (Modules.lua)
ns.DeferModule("perso", function()

local PREFIX, PROTO = "WFOD", "1"
local PER, MAX_AGE = 14, 12 * 3600 -- boss par message (255 caractères au plus) ; au-delà, une heure reçue est fausse
local LOCKED = Enum and Enum.SendAddonMessageResult and Enum.SendAddonMessageResult.AddOnMessageLockdown or 11
local me = string.format("%06d", math.random(0, 999999)) -- (le jeu renvoie aussi ses propres messages au groupe)

local want, heard, waiting = {}, {}, {} -- à envoyer ; boss déjà dits au groupe ; listes d'un membre pas encore en vue
local token, tries, lastSay, looking = 0, 0, -99, false
local pump

local function here() return ns._DungeonState and ns._DungeonState.parent end
-- (coupé : on ne demande ni ne dit rien ; Réglages › Donjons et raids)
local function channel()
  if not ns:ConfortOn("bossShare") then return nil end
  if not (IsInGroup and IsInGroup()) then return nil end
  if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
  return IsInRaid and IsInRaid() and "RAID" or "PARTY"
end
-- Un seul envoi en préparation à la fois
local function plan(d)
  token = token + 1
  local t = token
  C_Timer.After(d, function() if t == token then pump() end end)
end
-- Rend vrai si c'est réglé, sinon l'attente avant de réessayer (le jeu suspend ces messages pendant un boss)
local function post(text)
  local ok, res = pcall(C_ChatInfo.SendAddonMessage, PREFIX, text, channel())
  if ok and res == LOCKED then return false, 10 end
  if ok and (res == false or (type(res) == "number" and res ~= 0)) and tries < 4 then tries = tries + 1 return false, 3 end
  tries = 0
  return true
end
-- Ce que je sais et que personne n'a encore dit : « numéro:secondes écoulées depuis sa mort » (vide si on ne sait pas quand)
local function news()
  local ids, out = {}, {}
  for npc in pairs(ns._DungeonState.killed) do if not heard[npc] then ids[#ids + 1] = npc end end
  table.sort(ids)
  for i = 1, math.min(PER, #ids) do
    local at = ns.RunBossAt and ns.RunBossAt(ids[i])
    out[i] = ids[i] .. ":" .. (at and string.format("%d", math.max(0, time() - at)) or "")
  end
  return ids, out
end
pump = function()
  local zone = here()
  if not zone or not channel() then want = {} return end
  local ids, list
  if want.ask then list = "Q~" .. me .. "~" .. zone
  elseif want.say then
    local out
    ids, out = news()
    if #out == 0 then want.say = nil return end
    list = "K~" .. me .. "~" .. zone .. "~" .. table.concat(out, ".")
  else return end
  local ok, wait = post(PROTO .. "~" .. list)
  if not ok then plan(wait) return end
  if want.ask then want.ask = nil
  else
    lastSay = GetTime()
    for i = 1, math.min(PER, #ids) do heard[ids[i]] = true end
  end
  if want.ask or want.say then plan(1) end
end
local function say(d) want.say = true; plan(math.max(d, 5 - (GetTime() - lastSay))) end

-- Membres du groupe qui portent ce nom (l'expéditeur : « Prénom Nom-Royaume », « Prénom Nom » ou « Prénom »)
local function unitsOf(sender)
  local name = sender:gsub("%-.*$", "")
  local first, exact, loose = name:match("^(%S+)"), {}, {}
  local raid = IsInRaid and IsInRaid()
  for i = 1, raid and 40 or 4 do
    local u = (raid and "raid" or "party") .. i
    if UnitExists(u) then
      local n, sur = UnitName(u)
      if ns.isStr(n) then
        if n == name or (ns.isStr(sur) and n .. " " .. sur == name) then exact[#exact + 1] = u
        elseif n:match("^(%S+)") == first then loose[#loose + 1] = u end
      end
    end
  end
  return #exact > 0 and exact or loose
end
-- Dans la même copie du donjon que moi ? Le jeu ne le dit pas aux addons, mais il n'affiche que ceux qui y sont
local function inSight(x)
  local list = unitsOf(x.who)
  if #list == 0 then return false end
  for _, u in ipairs(list) do
    local ok, v = pcall(UnitIsVisible, u)
    if ok and not (issecretvalue and issecretvalue(v)) and v == true then return true end
  end
  return false
end
local function accept(x)
  for npc, at in pairs(x.list) do
    heard[npc] = true
    ns.DungeonTold(npc, at or nil)
  end
end
-- Un membre trop loin pour être vu : sa liste attend que tu le rejoignes
local function look()
  looking = false
  if not here() then waiting = {} return end
  for who, x in pairs(waiting) do if inSight(x) then waiting[who] = nil; accept(x) end end
  if next(waiting) then looking = true; C_Timer.After(4, look) end
end

local function receive(text, sender)
  local proto, kind, id, zone, rest = text:match("^(%d+)~(%a)~(%d+)~(%d+)~?([%d:%.]*)$")
  if proto ~= PROTO or id == me or tonumber(zone) ~= here() then return end
  if kind == "Q" then
    heard = {} -- (il vient d'arriver : rien ne lui a encore été dit)
    -- Chacun attend un moment différent, plus long en raid : le premier répond, les autres se taisent
    if next(ns._DungeonState.killed) then say(0.5 + math.random() * (IsInRaid and IsInRaid() and 8 or 3)) end
  elseif kind == "K" then
    local x = { who = sender, list = waiting[sender] and waiting[sender].list or {} }
    for npc, age in rest:gmatch("(%d+):(%d*)") do
      npc, age = tonumber(npc), tonumber(age)
      if not (age and age > MAX_AGE) then x.list[npc] = age and time() - age or false end
    end
    if not next(x.list) then return end
    if inSight(x) then waiting[sender] = nil; accept(x) return end
    waiting[sender] = x
    if not looking then looking = true; C_Timer.After(4, look) end
  end
end

-- Appelés par la fenêtre du donjon : entrée ou retour, boss vaincu, sortie
function ns.GroupBossAsk()
  if not channel() then return end
  want.ask = true
  plan(1 + math.random() * 2)
end
function ns.GroupBossDown() if channel() then say(2 + math.random() * 4) end end
function ns.GroupBossLeave() want, heard, waiting = {}, {}, {}; tries, token = 0, token + 1 end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "CHAT_MSG_ADDON", "GROUP_JOINED" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, e, prefix, text, _, sender)
  if e == "GROUP_JOINED" then if here() then ns.GroupBossAsk() end return end
  if not (ns.isStr(prefix) and prefix == PREFIX) or not here() or not ns:ConfortOn("bossShare") then return end
  if ns.isStr(text) and ns.isStr(sender) then pcall(receive, text, sender) end
end)
if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX) end
end)
