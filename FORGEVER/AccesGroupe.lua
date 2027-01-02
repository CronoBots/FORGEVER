local _, ns = ...
-- Accès des joueurs de ton groupe ou de ton raid, même hors de ta guilde (02/01/2027). Le jeu ne le dit pas : on le demande à
-- leur FORGEVER, par les messages d'addons du groupe, invisibles. Rien ne part tant que personne ne regarde : ouvrir la vue
-- « Mon groupe » pose la question, chacun répond une fois, à un moment différent. Rien dans la discussion.
-- Une réponse s'entend de tout le groupe et se garde : ensuite, seuls répondent ceux qui n'ont encore rien dit, ou dont un
-- accès a avancé. Dans un raid de quarante, une question de plus ne coûte donc presque rien.
ns.DeferModule("perso", function()

local PREFIX, PROTO = "WFOA", "1"
local LOCKED = Enum and Enum.SendAddonMessageResult and Enum.SendAddonMessageResult.AddOnMessageLockdown or 11
local ASK_EVERY, SAY_EVERY = 10, 5 -- secondes, au moins, entre deux questions et entre deux réponses
local me = string.format("%06d", math.random(0, 999999)) -- (le jeu renvoie aussi ses propres messages au groupe)
local got = {} -- nom de l'expéditeur -> { att, attStep }
local want, tries, token, askedAt, saidAt = {}, 0, 0, -99, -99
local FRESH = 60 -- secondes : au-delà, on redemande ce qui a changé
local full, said, asked = false, nil, {} -- déjà entendu tout le groupe ; ma dernière réponse ; joueurs présents à la dernière question
local function now() return GetTime and GetTime() or 0 end

local function channel()
  if not ns:ConfortOn("accessShare") or not (IsInGroup and IsInGroup()) then return nil end
  if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
  return IsInRaid and IsInRaid() and "RAID" or "PARTY"
end
-- Temps laissé aux réponses avant de dire « pas de réponse »
local function window() return IsInRaid and IsInRaid() and 11 or 4 end
local redraw
-- Ce que je dis : mes accès, et les étapes faites de chacun (même écriture que la fiche de guilde, Guild.lua)
local function mine()
  local rec = ns:MyChars()[ns.GuildMe() or ns.charKey]
  local auto, steps = ns:DetectAttunements()
  return ns.AttEncode({ attAuto = auto, attStep = steps, attManual = type(rec) == "table" and type(rec.attManual) == "table" and rec.attManual or nil })
end
local pump
local function plan(d)
  token = token + 1
  local t = token
  C_Timer.After(d, function() if t == token then pump() end end)
end
pump = function()
  local ch = channel()
  if not ch then want, tries = {}, 0 return end
  if not (want.ask or want.say) then return end
  -- (un combat : rien à calculer ni à envoyer maintenant)
  if InCombatLockdown and InCombatLockdown() then plan(5) return end
  local text = want.ask and PROTO .. "~Q~" .. me .. "~" .. (full and "0" or "1") or PROTO .. "~A~" .. me .. "~" .. mine()
  if not want.ask and not want.all and text == said then want.say = nil return end -- (ils l'ont déjà)
  local ok, res = pcall(C_ChatInfo.SendAddonMessage, PREFIX, text, ch)
  if ok and res == LOCKED then plan(10) return end -- (le jeu suspend ces messages pendant un boss)
  if ok and (res == false or type(res) == "number" and res ~= 0) and tries < 4 then tries = tries + 1; plan(3) return end
  tries = 0
  if want.ask then
    want.ask, askedAt, full = nil, now(), true
    ns._AccessAskedNow()
    C_Timer.After(window() + 0.2, redraw)
  else want.say, want.all, saidAt, said = nil, nil, now(), text end
  if want.say then plan(1) end
end

-- Les joueurs du groupe, toi compris : { unit, name, class, level, me, att, attStep, from } ; from : « say » (il vient de
-- répondre), « guild » (sa fiche de guilde), nil (rien reçu)
local function nameOf(u)
  local n, sur = UnitName(u)
  if not ns.isStr(n) then return nil end
  return ns.isStr(sur) and sur ~= "" and n .. " " .. sur or n
end
local function pick(t, name, full)
  if t[name] then return t[name] end
  if full then return nil end
  -- (nom de famille inconnu d'un côté : le prénom, s'il n'y en a qu'un)
  local first, found = name:match("^(%S+)"), nil
  for k, v in pairs(t) do if k:match("^([^%s%-]+)") == first then if found then return nil end found = v end end
  return found
end
function ns.GroupAccess()
  local out, raid = {}, IsInRaid and IsInRaid()
  if not (IsInGroup and IsInGroup()) then return out end
  local guild = ns.GuildMembersAndMe and ns.GuildDB and ns:GuildDB() and ns:GuildMembersAndMe() or {}
  local function add(u)
    if not (UnitExists(u) and nameOf(u)) then return end
    local name = nameOf(u)
    local x = { unit = u, name = name, class = select(2, UnitClass(u)), level = UnitLevel(u), me = UnitIsUnit and UnitIsUnit(u, "player") == true or u == "player" }
    local r
    if x.me then
      local rec = ns:MyChars()[ns.GuildMe() or ns.charKey]
      r = { att = {}, attStep = rec and rec.attStep }
      for _, a in ipairs(ns.ATTUNEMENTS) do r.att[a.key] = rec and ns.AttOf(rec, a.key) or false end
      x.from = "say"
    else
      r = pick(got, name, false)
      if r then x.from = "say" else
        r = guild[name] or guild[name .. "-"]
        if r and r.att then x.from = "guild" else r = nil end
      end
    end
    if r then x.att, x.attStep = r.att, r.attStep or {} end
    out[#out + 1] = x
  end
  if raid then for i = 1, 40 do add("raid" .. i) end
  else add("player"); for i = 1, 4 do add("party" .. i) end end
  return out
end
local function present()
  local t, raid = {}, IsInRaid and IsInRaid()
  for i = 1, raid and 40 or 4 do local n = nameOf((raid and "raid" or "party") .. i); if n then t[n] = true end end
  return t
end
function ns._AccessAskedNow() asked = present() end
-- Une réponse peut encore arriver
function ns.GroupAccessWaiting() return want.ask == true or now() - askedAt < window() end
-- La vue s'ouvre (ou le groupe change pendant qu'on la regarde) : la question, s'il y a quelqu'un de nouveau ou si la
-- dernière date d'une minute ; au plus toutes les dix secondes
function ns.GroupAccessAsk()
  if not channel() or want.ask then return end
  local new = now() - askedAt > FRESH
  if not new then for n in pairs(present()) do if not asked[n] then new = true end end end
  if not new then return end
  want.ask = true
  plan(math.max(0.2, ASK_EVERY - (now() - askedAt)))
end

local drawing = false
redraw = function()
  if drawing then return end
  drawing = true
  C_Timer.After(0.5, function() drawing = false; if ns._AccessGroupShown and ns._AccessGroupShown() then ns:ShowHub("attune") end end)
end
local function receive(text, sender)
  local proto, kind, id, rest = text:match("^(%d+)~(%a)~(%d+)~?(.*)$")
  if proto ~= PROTO or id == me then return end
  if kind == "Q" then
    -- Chacun répond à un moment différent, plus étalé en raid
    if rest ~= "0" then
      -- (première question d'un joueur : tout le monde répond, et je l'entends aussi ; la mienne ne servirait à rien de plus)
      want.all = true
      askedAt, full = now(), true; ns._AccessAskedNow()
      if want.ask then want.ask = nil; C_Timer.After(window() + 0.2, redraw) end
    end
    if not want.say then
      want.say = true
      plan(math.max(0.3 + math.random() * (IsInRaid and IsInRaid() and 8 or 2), SAY_EVERY - (now() - saidAt)))
    end
  elseif kind == "A" then
    local bits, steps = rest:match("^([01]+)~([%d,]*)$")
    if not bits then return end
    got[(sender:gsub("%-.*$", ""))] = { att = ns.AttDecode(bits), attStep = ns.AttStepDecode(steps) or {} }
    redraw()
  end
end
ns._GroupAccessGot = function() return got end -- (tests)

local ev = CreateFrame("Frame")
for _, e in ipairs({ "CHAT_MSG_ADDON", "GROUP_ROSTER_UPDATE", "GROUP_LEFT" }) do pcall(ev.RegisterEvent, ev, e) end
local size = -1
ev:SetScript("OnEvent", function(_, e, prefix, text, _, sender)
  if e == "GROUP_LEFT" then got, want, size, full, said, asked, askedAt = {}, {}, -1, false, nil, {}, -99; redraw() return end
  if e == "GROUP_ROSTER_UPDATE" then
    -- (annoncé sans cesse en raid : seul le nombre de joueurs compte, et seulement si on regarde la vue)
    local n = GetNumGroupMembers and GetNumGroupMembers() or 0
    if n == size then return end
    size = n
    if ns._AccessGroupShown and ns._AccessGroupShown() then ns.GroupAccessAsk(); redraw() end
    return
  end
  if not (ns.isStr(prefix) and prefix == PREFIX) or not channel() then return end
  if ns.isStr(text) and ns.isStr(sender) then pcall(receive, text, sender) end
end)
if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX) end
end)
