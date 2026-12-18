local _, ns = ...

-- « À quoi sert cet objet ? » : dans son infobulle, la quête qui le demande (prise, à prendre, ou plus tard), les métiers
-- qui s'en servent et lequel de tes personnages les a, celui qu'il améliorerait, et la caisse qu'il remplit.
-- Données : UsagesData.lua (quêtes), recettes de l'addon, fiches de tes personnages. Rien n'est affirmé quand on ne sait
-- pas : un objet sans usage connu n'a simplement pas de ligne.

ns.ConfortDefine("infobulles", "À quoi sert cet objet", {
  { key = "useQuest", label = "Les quêtes qui le demandent", desc = "Celle de ton journal, sinon celles que tu pourras faire. Les quêtes déjà rendues n'y sont plus.", def = false },
  { key = "useProf", label = "Les métiers qui s'en servent", desc = "En vert, les tiens. Le nom de ton autre personnage quand c'est lui qui a le métier.", def = false },
  { key = "useAlt", label = "Celui de tes personnages qu'il améliore", desc = "Pour un objet qui n'est pas lié, d'après l'équipement vu à leur dernière connexion.", def = false },
}, 15)

local function me() return ns.GuildMe and ns.GuildMe() or ns.charKey end
local function line(tip, left, right) tip:AddDoubleLine("|cffffd100" .. ns.Tr(left) .. "|r", right, 1, 1, 1, 1, 1, 1) end

---------------------------------------------------------------------------
-- Quêtes
---------------------------------------------------------------------------
local readAt = -1e9
-- { { id, état = « on », « open » ou « later », rep }, … } : celle de ton journal d'abord
function ns.ItemQuests(id)
  local raw, lib = (ns.ITEM_QUESTS or {})[id], ns._QuestLib
  if not (raw and lib) then return {} end
  local now = GetTime()
  if now - readAt > 5 or now < readAt then readAt = now; lib.refresh() end -- (le journal, relu au plus toutes les 5 secondes)
  local out = {}
  for q, rep in raw:gmatch("(%d+)(r?)") do
    q = tonumber(q)
    local state
    if lib.log.on[q] then state = "on"
    elseif lib.log.done[q] and rep == "" then state = nil
    else
      local info = lib.questInfo(q)
      if info then
        if lib.available(info, true) then state = "open"
        else local why = lib.whyNot(info); state = (why == "level" or why == "before") and "later" or nil end
        if lib.log.done[q] and state then state = "open" end -- (à refaire autant qu'on veut)
      end
    end
    if state then out[#out + 1] = { id = q, state = state, rep = rep ~= "" } end
  end
  local RANK = { on = 1, open = 2, later = 3 }
  table.sort(out, function(a, b) if a.state ~= b.state then return RANK[a.state] < RANK[b.state] end return a.id < b.id end)
  return out
end
local function questLine(tip, id, head)
  if (ns.QUEST_ITEMS or {})[id] then return end -- (objet de quête : ConfortQuetes.lua donne déjà sa quête et combien il en manque)
  local l = ns.ItemQuests(id)
  local q = l[1]
  if not q then return end
  local name = ns._QuestLib.questName(q.id)
  if not ns.isStr(name) then return end
  head()
  local color = q.state == "on" and "|cff59ff73" or q.state == "open" and "|cffffffff" or "|cff9a9a9a"
  line(tip, q.state == "on" and "Pour ta quête" or q.state == "open" and "Pour une quête à prendre" or "Pour une quête, plus tard", color .. name .. "|r" .. (#l > 1 and " |cff9a9a9a+" .. (#l - 1) .. "|r" or ""))
end

---------------------------------------------------------------------------
-- Métiers : objet → { [métier] = nombre de recettes }, dressé un métier à la fois après la connexion
---------------------------------------------------------------------------
-- (lu dans les lignes de données : le livre des métiers, 4 Mo, n'est fait qu'à l'ouverture de sa page)
local uses, built = {}, 0
local function buildNext()
  built = built + 1
  local l = ns.RECIPE_LINES[built]
  if not l then return end
  local line, reag = l[1], {}
  for _, raw in ipairs((ns.RECIPE_DETAILS or {})[line] or {}) do
    local s, list = raw:match("^(%d+)|.*|([^|]*)$")
    if s then reag[s] = list end
  end
  local fac = UnitFactionGroup and UnitFactionGroup("player")
  fac = fac == "Alliance" and "A" or (fac == "Horde" and "H" or nil)
  for _, raw in ipairs((ns.RECIPES or {})[line] or {}) do
    -- sort | … | rang (8e champ) | … | camp (10e) : ni les rangs de métier, ni les recettes de l'autre camp
    local s, rank, side = raw:match("^(%d+)|[^|]*|[^|]*|[^|]*|[^|]*|[^|]*|[^|]*|([^|]*)|[^|]*|([^|]*)|")
    if s and rank == "" and (side == "" or not fac or side == fac) and reag[s] then
      for id in reag[s]:gmatch("(%d+):%d+") do
        id = tonumber(id)
        local u = uses[id]
        if not u then u = {}; uses[id] = u end
        u[line] = (u[line] or 0) + 1
      end
      reag[s] = nil
    end
  end
  C_Timer.After(0.2, buildNext)
end
ns._ItemUses = uses -- (tests)
ns.ConfortWhen("useProf", function(on) if on and built == 0 then C_Timer.After(4, function() if built == 0 then buildNext() end end) end end)
-- Métiers de tes personnages : [métier] = { toi = vrai, qui = { noms } }
local function mine()
  local t = {}
  for _, p in ipairs(ns:MyProfessions() or {}) do t[p.skillLine] = { you = true, who = {} } end
  for name, rec in pairs(ns:MyChars()) do
    if name ~= me() then
      for _, p in ipairs(type(rec.profs) == "table" and rec.profs or {}) do
        local l = ns.RecipeLineOf(p.n)
        if l then t[l] = t[l] or { who = {} }; table.insert(t[l].who, ns.ShortName(name)) end
      end
    end
  end
  for _, x in pairs(t) do table.sort(x.who) end
  return t
end
-- { { métier, n recettes, you, who }, … } : les tiens, puis ceux de tes personnages, puis les autres
function ns.ItemProfessions(id)
  local u = uses[id]
  if not u then return {} end
  local have, out = mine(), {}
  for l, n in pairs(u) do local h = have[l]; out[#out + 1] = { line = l, n = n, you = h and h.you or false, who = h and h.who or {} } end
  local function rank(x) return x.you and 1 or #x.who > 0 and 2 or 3 end
  table.sort(out, function(a, b) if rank(a) ~= rank(b) then return rank(a) < rank(b) end if a.n ~= b.n then return a.n > b.n end return a.line < b.line end)
  return out
end
local function profLine(tip, id, head)
  local l = ns.ItemProfessions(id)
  if #l == 0 then return end
  local t = {}
  for i, x in ipairs(l) do
    if i > 3 then t[#t] = t[#t] .. " |cff9a9a9a+" .. (#l - 3) .. "|r" break end
    local name = ns.RecipeLineLabel(x.line)
    t[i] = x.you and "|cff59ff73" .. name .. "|r" or #x.who > 0 and "|cffffffff" .. name .. " (" .. x.who[1] .. (#x.who > 1 and " +" .. (#x.who - 1) or "") .. ")|r" or "|cff9a9a9a" .. name .. "|r"
  end
  head()
  line(tip, "Sert en", table.concat(t, ", "))
end

---------------------------------------------------------------------------
-- Tes autres personnages, et ce que tu portes sur toi à remplir
---------------------------------------------------------------------------
function ns.ItemAlts(id)
  local out = {}
  for name, rec in pairs(ns:MyChars()) do
    if name ~= me() then
      local ok, gain = pcall(ns.MemberUpgrade, ns, rec, id)
      if ok and ns.isNum(gain) then out[#out + 1] = { name = name, class = rec.class, gain = gain } end
    end
  end
  table.sort(out, function(a, b) if a.gain ~= b.gain then return a.gain > b.gain end return a.name < b.name end)
  return out
end
local function altLine(tip, id, head, bound)
  if bound then return end
  local t = {}
  for i, x in ipairs(ns.ItemAlts(id)) do
    if i > 2 then break end
    t[i] = string.format("|cff%s%s|r |cff1eff00+%.1f|r", ns.ClassHex(x.class), ns.ShortName(x.name), x.gain)
  end
  if #t > 0 then head(); line(tip, "Améliore aussi", table.concat(t, ", ")) end
end
local function crateLine(tip, id, head)
  if not ns:ConfortOn("crateTip") or not ns.CratesWanting then return end
  local crate, writ = ns.CratesWanting(id)
  if crate then head(); line(tip, "Remplit ta caisse", crate.n .. " × " .. ns.CrateName(crate.crate)) end
  if writ then head(); line(tip, "Pour ta commission d'artisan", writ.n .. " · +" .. writ.rep .. " " .. ns.Tr("de réputation")) end
end

table.insert(ns.TOOLTIP_EXTRA, function(tip, id, _, head, bound)
  if not id then return end
  if ns:ConfortOn("useQuest") then questLine(tip, id, head) end
  if ns:ConfortOn("useProf") then profLine(tip, id, head) end
  if ns:ConfortOn("useAlt") then altLine(tip, id, head, bound) end
  crateLine(tip, id, head)
end)

-- Infobulle d'un grimoire (démoniste), comme What's Training chez le marchand : le sort qu'il enseigne à quel démon,
-- déjà appris, ignoré ou à apprendre
local DEMON_FR = { Imp = "Diablotin", Voidwalker = "Marcheur du Vide", Succubus = "Succube", Incubus = "Incube", Felhunter = "Chasseur corrompu" }
local function notWarlock() local _, c = UnitClass("player"); return c ~= "WARLOCK" end
ns.ConfortDefine("infobulles", "Grimoires du démoniste", {
  { key = "tomeTip", label = "Appris ou non par tes démons", desc = "Dans l'infobulle d'un grimoire, chez le marchand comme dans tes sacs : le sort qu'il enseigne, et si ton démon le connaît déjà.", def = false, hide = notWarlock },
})
table.insert(ns.TOOLTIP_EXTRA, function(tip, id, _, head)
  if not id or notWarlock() or not (ns.ConfortOn and ns:ConfortOn("tomeTip")) then return end
  for _, t in ipairs(ns.TomesOfItem(id) or {}) do
    local spell = t.spell and ns:SpellLabel(t.spell)
    local state = ns.TomeLearned(t) and "|cff40ff40" .. ns.Tr("déjà appris") .. "|r"
      or (ns.TrainerIgnored(t.key) and "|cff808080" .. ns.Tr("ignoré") .. "|r")
      or ((UnitLevel("player") or 0) >= t.lvl and "|cffffd100" .. ns.Tr("à apprendre") .. "|r" or ns.Tr("niveau") .. " " .. t.lvl)
    head()
    tip:AddDoubleLine("|cffffd100" .. ns.Tr(DEMON_FR[t.family] or t.family) .. "|r" .. (spell and (" · " .. spell) or ""), state, 1, 1, 1, 1, 1, 1)
  end
end)
