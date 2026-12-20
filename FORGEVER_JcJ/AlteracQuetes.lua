local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module JcJ : la table partagée de FORGEVER, Data.lua)

-- Quêtes de la vallée d'Alterac sur la page JcJ (20/12/2026, relecture avant suppression de l'ancien journal des
-- donjons : il avait cette page, FORGEVER ne les avait qu'en repères de carte). Une ligne par suite : l'étape où tu en
-- es ; les suites et quêtes finies sont regroupées en une ligne. Données : AlteracQuestsData.lua.
local function ask(f, ...)
  if not f then return nil end
  local ok, v = pcall(f, ...)
  return ok and v or nil
end
local function done(qid) return ask(C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted, qid) == true end
local function inLog(qid)
  local i = ask(C_QuestLog and C_QuestLog.GetLogIndexForQuestID, qid)
  return ns.isNum(i) and i > 0
end
local function fields(raw)
  local f = {}
  for x in (raw .. "|"):gmatch("([^|]*)|") do f[#f + 1] = x end
  return f
end

-- Ton camp (« A » ou « H ») → { rows = { { qid, name, obj, npc, step, steps, state } }, done = { noms } }
-- state : « log » (dans ton journal), « ok » (à prendre), « low » (niveau trop bas)
function ns.AlteracQuests(fac)
  local en = ns.LANG == "en"
  local lvl = UnitLevel and UnitLevel("player") or 60
  local byId, order = {}, {}
  for _, raw in ipairs(ns.ALTERAC_QUESTS or {}) do
    local f = fields(raw)
    local qid = tonumber(f[1])
    if qid and f[4] == fac then
      local q = { qid = qid, req = tonumber(f[3]) or 0, name = ns.QuestTitle and ns.QuestTitle(qid, en and f[12] ~= "" and f[12] or f[9]) or f[9],
        obj = (en and f[13] ~= "" and f[13]) or f[10], npc = (en and f[14] ~= "" and f[14]) or f[6], chain = {} }
      if q.npc == "" then q.npc = nil end
      if q.obj == "" then q.obj = nil end
      for cid in (f[11] or ""):gmatch("(%d+)~") do q.chain[#q.chain + 1] = tonumber(cid) end
      byId[qid] = q
      order[#order + 1] = q
    end
  end
  local out, finished, seen = {}, {}, {}
  for _, q in ipairs(order) do
    if not seen[q.qid] then
      local chain = #q.chain > 1 and q.chain or { q.qid }
      for _, c in ipairs(chain) do seen[c] = true end
      -- L'étape où tu en es : la première pas encore rendue (dans ton journal d'abord)
      local cur, step
      for i, c in ipairs(chain) do if byId[c] and inLog(c) then cur, step = byId[c], i break end end
      if not cur then for i, c in ipairs(chain) do if byId[c] and not done(c) then cur, step = byId[c], i break end end end
      if cur then
        out[#out + 1] = { qid = cur.qid, name = cur.name, obj = cur.obj, npc = cur.npc, step = #chain > 1 and step or nil,
          steps = #chain > 1 and #chain or nil, state = inLog(cur.qid) and "log" or (cur.req > lvl and "low") or "ok", req = cur.req }
      else
        local last = byId[chain[#chain]] or q
        finished[#finished + 1] = last.name
      end
    end
  end
  local rank = { log = 1, ok = 2, low = 3 }
  for i, r in ipairs(out) do r.i = i end
  table.sort(out, function(a, b) if rank[a.state] ~= rank[b.state] then return rank[a.state] < rank[b.state] end return a.i < b.i end)
  return { rows = out, done = finished }
end
