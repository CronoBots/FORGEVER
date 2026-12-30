local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Quêtes : la table partagée de FORGEVER, Data.lua)

-- Quêtes du groupe au survol d'un monstre (30/12/2026). L'infobulle d'un monstre dit quelles quêtes le demandent, où tu
-- en es, et où en sont les membres du groupe qui ont FORGEVER.
--
-- Ce que le jeu écrit déjà, et qui n'est pas répété : tes objectifs « à tuer », et ceux des membres qu'il cite sous leur
-- nom (lignes QuestPlayer). Ce qui s'ajoute : tes objets à ramasser sur ce monstre (dropTip de ConfortQuetes.lua, le
-- même calcul), et pour chaque membre ce que le jeu n'a pas écrit.
--
-- Échange : un message d'addon invisible au groupe (jamais en raid), même préfixe que les quêtes déjà faites :
--   « 1~P~d~quête:k1.3.8;i782.2.8,quête:… »  d : 0 début d'un état, 1 sa suite, 2 début d'un état qui demande le tien
--   k1.3.8 : 1er objectif « à tuer » de la quête, 3 sur 8 ; i782.2.8 : objet 782, 2 sur 8
-- Rare : à l'arrivée d'un membre, puis quand ta progression change et seulement si quelqu'un écoute ; jamais en combat
-- ni pendant un boss (envoyé après), dix secondes au moins entre deux envois. Rien n'est gardé : ce que les autres ont
-- dit reste en mémoire le temps du groupe, jamais dans les sauvegardes.
-- Le monstre visé vient de son identifiant, que le jeu cache en donjon : l'aide vaut dehors.
local Q = ns._QuestLib
if not Q then return end
local KEY = "questGroupTip"
local GAP, SOON, MAX_ROWS, MAX_BODY = 10, 3, 60, 240
local function str(v) return ns.isStr(v) and v or nil end
local function num(v) return ns.isNum(v) and v or nil end
local function ask(f, ...)
  if not f then return nil end
  local ok, v = pcall(f, ...)
  if ok then return v end
  return nil
end

---------------------------------------------------------------------------
-- Données : quels monstres pour quel objectif
---------------------------------------------------------------------------
-- Objectifs « à tuer » d'une quête : { { [monstre] = true }, … } ; false si la base n'en sait rien de sûr
local killMemo = {}
local function killsOf(q)
  local v = killMemo[q]
  if v == nil then
    local raw = ns.QUEST_KILLS and ns.QUEST_KILLS[q]
    v = false
    if str(raw) and raw:sub(1, 1) ~= "?" then
      v = {}
      for part in raw:gmatch("[^;]+") do
        local set = {}
        for id in part:gmatch("%d+") do set[tonumber(id)] = true end
        v[#v + 1] = set
      end
    end
    killMemo[q] = v
  end
  return v or nil
end
-- Objets d'une quête portés par des monstres : { [objet] = { { de, à }, … } }, et leur liste rangée
local dropMemo = {}
local function dropsOf(q)
  local v = dropMemo[q]
  if v == nil then
    local raw = ns.CONFORT_QUEST_DROPS and ns.CONFORT_QUEST_DROPS[q]
    v = false
    if str(raw) then
      v = { items = {} }
      for item, list in raw:gmatch("(%d+):([%d,%-]+)") do
        item = tonumber(item)
        local ranges = {}
        for a, b in (list .. ","):gmatch("(%d+)%-?(%d*),") do ranges[#ranges + 1] = { tonumber(a), tonumber(b) or tonumber(a) } end
        v[item] = ranges
        v.items[#v.items + 1] = item
      end
      table.sort(v.items)
    end
    dropMemo[q] = v
  end
  return v or nil
end
local function carries(ranges, npc)
  for _, r in ipairs(ranges or {}) do if npc >= r[1] and npc <= r[2] then return true end end
  return false
end

---------------------------------------------------------------------------
-- Ce que tu dis au groupe
---------------------------------------------------------------------------
-- Où tu en es pour cet objet : l'objectif qui porte son nom ; sans nom connu, le seul objectif « objet » d'une quête qui
-- n'a qu'un objet porté par des monstres. Rien de sûr : rien.
local function itemCount(objs, item, alone)
  local name = str(ask(C_Item and C_Item.GetItemNameByID, item))
  local only, many
  for _, o in ipairs(objs) do
    local text = str(o.text)
    if o.type == "item" and text then
      if name and text:find(name, 1, true) then return num(o.numFulfilled), num(o.numRequired) end
      if only then many = true end
      only = o
    end
  end
  if not name and alone and only and not many then return num(only.numFulfilled), num(only.numRequired) end
end
-- Ton état : une ligne par quête en cours qui demande des monstres, « quête:k1.3.8;i782.2.8 »
local function myState()
  local log = Q.readLog()
  local out = {}
  for _, id in ipairs(log.list) do
    local objs = not log.complete[id] and ask(C_QuestLog and C_QuestLog.GetQuestObjectives, id)
    if type(objs) == "table" then
      local parts = {}
      local kills = killsOf(id)
      if kills then
        local mons = {}
        for _, o in ipairs(objs) do if type(o) == "table" and o.type == "monster" then mons[#mons + 1] = o end end
        -- (autant d'objectifs « à tuer » en jeu que dans la base : sinon leur rang n'est pas sûr)
        if #mons == #kills then
          for rank, o in ipairs(mons) do
            local have, need = num(o.numFulfilled), num(o.numRequired)
            if have and need and need > 0 then parts[#parts + 1] = "k" .. rank .. "." .. have .. "." .. need end
          end
        end
      end
      local drops = dropsOf(id)
      if drops then
        for _, item in ipairs(drops.items) do
          local have, need = itemCount(objs, item, #drops.items == 1)
          if have and need and need > 0 then parts[#parts + 1] = "i" .. item .. "." .. have .. "." .. need end
        end
      end
      local line = #parts > 0 and (id .. ":" .. table.concat(parts, ";"))
      if line and #line <= MAX_BODY then out[#out + 1] = line end
    end
  end
  return out
end
ns._QuestGroupState = myState -- (tests)

local peers, roster = {}, {} -- [nom du membre] = { list = { { quête, sorte, clé, fait, demandé } } } ; membres vus
local state = { lastAt = -999 } -- last : dernier état dit ; force : à redire même inchangé ; hello : demande le leur
local function send(list, hello)
  local ch = Q.groupChannel()
  if not (ch and C_ChatInfo and C_ChatInfo.SendAddonMessage) then return false end
  local head, body, sent = hello and 2 or 0, "", 0
  local function flush()
    if sent >= 4 then return end -- (quatre messages au plus : un journal entier tient en deux)
    pcall(C_ChatInfo.SendAddonMessage, Q.SYNC, "1~P~" .. head .. "~" .. body, ch)
    head, body, sent = 1, "", sent + 1
  end
  for _, s in ipairs(list) do
    if body ~= "" and #body + #s + 1 > MAX_BODY then flush() end
    body = body == "" and s or body .. "," .. s
  end
  if body ~= "" or sent == 0 then flush() end -- (état vide : un message quand même, les autres oublient le tien)
  return true
end
local function busy()
  if state.boss or (InCombatLockdown and InCombatLockdown()) then return true end
  return ask(C_InstanceEncounter and C_InstanceEncounter.IsEncounterInProgress) == true
end
local soon
local function sync()
  state.timer = false
  if not ns:ConfortOn(KEY) then return end
  if not Q.groupChannel() or #Q.members() == 0 then return end
  if busy() then state.wait = true; return end
  local now = GetTime and GetTime() or 0
  if now - state.lastAt < GAP then soon(GAP - (now - state.lastAt) + 0.1); return end
  local list = myState()
  local sig = table.concat(list, ",")
  if not state.force and sig == state.last then return end
  if send(list, state.hello) then state.force, state.hello, state.last, state.lastAt = false, false, sig, now end
end
function soon(delay)
  if state.timer then return end
  state.timer = true
  C_Timer.After(delay or SOON, function()
    local ok, err = pcall(sync)
    if not ok then state.timer = false; if ns.LogError then pcall(ns.LogError, ns, err) end end
  end)
end

-- Le groupe a changé : un nouveau membre reçoit ton état ; ceux qui sont partis sont oubliés, et tout le monde en
-- quittant le groupe (ou en passant en raid)
local function rosterChanged()
  local seen, added, count = {}, false, 0
  for _, m in ipairs(Q.members()) do
    seen[m.name], count = true, count + 1
    if not roster[m.name] then added = true end
  end
  for name in pairs(peers) do if not seen[name] then peers[name] = nil end end
  roster = seen
  if count == 0 then wipe(peers); state.last, state.force, state.wait = nil, false, false; return end
  if added then state.force = true; soon() end
end

---------------------------------------------------------------------------
-- Ce que le groupe te dit
---------------------------------------------------------------------------
local function heard(text, sender)
  local part, body = text:match("^1~P~([012])~(.*)$")
  if not part then return false end
  local who = str(sender) and sender:gsub("%-.*$", "")
  if not who or who == str((UnitName("player"))) then return false end
  local m
  for _, x in ipairs(Q.members()) do if x.first == who or x.name == who then m = x; break end end
  if not m then return false end
  local p = peers[m.name]
  if part ~= "1" or not p then p = { list = {} }; peers[m.name] = p end
  for qs in body:gmatch("[^,]+") do
    local q, rest = qs:match("^(%d+):(.+)$")
    q = tonumber(q)
    if q then
      for kind, key, have, need in rest:gmatch("([ki])(%d+)%.(%d+)%.(%d+)") do
        if #p.list < MAX_ROWS then p.list[#p.list + 1] = { q, kind, tonumber(key), tonumber(have), tonumber(need) } end
      end
    end
  end
  -- (il vient d'allumer l'aide ou de recharger : il n'a pas ton état)
  if part == "2" then state.force = true; soon() end
  return true
end
ns._QuestGroupHeard = heard -- (tests)
ns._QuestGroupPeers = function() return peers end -- (tests)

---------------------------------------------------------------------------
-- L'infobulle du monstre
---------------------------------------------------------------------------
-- Ce que le jeu a déjà écrit pour les autres : [nom du joueur] = { textes de ses objectifs }
local function gameSays(data)
  local says = {}
  local T = Enum and Enum.TooltipDataLineType
  if type(data) ~= "table" or type(data.lines) ~= "table" or not T then return says end
  local who
  for _, line in ipairs(data.lines) do
    local text, kind = type(line) == "table" and str(line.leftText), type(line) == "table" and num(line.type)
    if kind and kind == T.QuestTitle then who = nil
    elseif kind and kind == T.QuestPlayer then who = text
    elseif kind and kind == T.QuestObjective and who and text then
      says[who] = says[who] or {}
      table.insert(says[who], text)
    end
  end
  return says
end
local function shown(tip, title)
  local base = str(ask(tip.GetName, tip))
  for i = 1, base and num(ask(tip.NumLines, tip)) or 0 do
    local line = _G[base .. "TextLeft" .. i]
    local text = line and str(ask(line.GetText, line))
    if text and text:find(title, 1, true) then return true end
  end
  return false
end
local function groupTip(tip, data)
  if not ns:ConfortOn(KEY) or not tip or not tip.AddLine then return end
  local guid = type(data) == "table" and str(data.guid)
  if not guid and tip.GetUnit then
    local ok, _, unit = pcall(tip.GetUnit, tip)
    guid = ok and ns.SafeGUID(unit) or nil
  end
  local npc = Q.creature(guid)
  if not npc then return end
  -- Tes objets à ramasser sur lui (tes objectifs « à tuer », le jeu les écrit) ; l'aide « Objets de quête dans les
  -- infobulles » allumée les a déjà mis
  if not ns:ConfortOn("questDropTip") and ns._ConfortDropTip then ns._ConfortDropTip(tip, data, true) end
  if not next(peers) then return end
  local says = gameSays(data)
  local rows, order = {}, {}
  for _, m in ipairs(Q.members()) do
    local p = peers[m.name]
    local told = says[m.first] or says[m.name]
    for _, e in ipairs(p and p.list or {}) do
      local q, kind, key = e[1], e[2], e[3]
      local show, label = false, nil
      if kind == "k" then
        local kills = killsOf(q)
        -- (le jeu cite ce joueur sous ce monstre : ses objectifs « à tuer » y sont déjà)
        show = kills and kills[key] and kills[key][npc] and not told
      else
        local drops = dropsOf(q)
        if drops and carries(drops[key], npc) then
          label = str(ask(C_Item and C_Item.GetItemNameByID, key))
          show = true
          for _, t in ipairs(label and told or {}) do if t:find(label, 1, true) then show = false end end
        end
      end
      if show then
        if not rows[q] then rows[q] = {}; order[#order + 1] = q end
        table.insert(rows[q], { m = m, have = e[4], need = e[5], label = label })
      end
    end
  end
  if #order == 0 then return end
  for _, q in ipairs(order) do
    local title = str(Q.questName(q)) or ns.FrEn("Quête", "Quest")
    -- (une seule quête, que l'infobulle nomme déjà : les membres viennent sous elle)
    if not (#order == 1 and shown(tip, title)) then tip:AddLine(title, 1, 0.82, 0) end
    for _, r in ipairs(rows[q]) do
      local okc, _, token = pcall(UnitClass, r.m.unit)
      local class = okc and str(token) or nil
      local value = r.have >= r.need and ("|cff9d9d9d" .. ns.FrEn("terminé", "done") .. "|r") or (r.have .. "/" .. r.need)
      tip:AddLine("  |cff" .. ns.ClassHex(class) .. r.m.first .. "|r" .. ns.FrEn(" : ", ": ") .. (r.label and r.label .. " " or "") .. value, 1, 1, 1)
    end
  end
  if tip.Show then tip:Show() end
end
ns._QuestGroupTip = groupTip -- (tests)

---------------------------------------------------------------------------
-- Branchements
---------------------------------------------------------------------------
-- (le réglage est défini avec les autres repères, ConfortQuetes.lua)
ns.ConfortEvent(KEY, { "QUEST_LOG_UPDATE", "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED",
  "ENCOUNTER_START", "ENCOUNTER_END", "CHAT_MSG_ADDON" }, function(event, a, b, _, sender)
  if event == "CHAT_MSG_ADDON" then
    if a == Q.SYNC and str(b) then heard(b, sender) end
  elseif event == "QUEST_LOG_UPDATE" then
    if next(peers) then soon() end -- (personne n'écoute : rien à redire)
  elseif event == "GROUP_ROSTER_UPDATE" then rosterChanged()
  elseif event == "PLAYER_ENTERING_WORLD" then
    -- (connexion ou rechargement dans un groupe : ce que les autres avaient dit est perdu, on le redemande)
    rosterChanged()
    if next(roster) then state.hello, state.force = true, true; soon() end
  elseif event == "ENCOUNTER_START" then state.boss = true
  else
    if event == "ENCOUNTER_END" then state.boss = false end
    if state.wait and not busy() then state.wait = false; soon(1) end
  end
end)
local hooked = false
ns.ConfortWhen(KEY, function(on)
  if not on then
    -- Aide coupée : le groupe oublie ton état, et toi le sien
    if Q.groupChannel() and #Q.members() > 0 and not busy() then send({}) end
    wipe(peers); roster = {}
    state.last, state.force, state.hello, state.wait = nil, false, false, false
    return
  end
  if not hooked and TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit then
    hooked = true
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tip, data)
      local ok, err = pcall(groupTip, tip, data)
      if not ok and ns.LogError then pcall(ns.LogError, ns, err) end
    end)
  end
  rosterChanged()
  if next(roster) then state.hello, state.force = true, true; soon() end
end)
if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, Q.SYNC) end
