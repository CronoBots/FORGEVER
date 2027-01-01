-- Le plan des réglages (Confort.lua, ns.CONFORT_PLAN, 01/01/2027) : chaque aide a sa place écrite, une seule fois ; les
-- titres suivent l'ordre du plan et une option suit l'aide dont elle dépend. Et les interrupteurs ajoutés ce jour-là
-- (ce qui agissait sans pouvoir se couper) coupent vraiment.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. ((not ok and v ~= nil) and (" · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
local FREE = { cohab = true, menu = true, aide = true, decouvrir = true }

local spot, twice = {}, {}
for cat, groups in pairs(ns.CONFORT_PLAN) do for i, g in ipairs(groups) do for j = 2, #g do
  if spot[g[j]] then twice[#twice + 1] = g[j] end
  spot[g[j]] = { cat = cat, title = g[1], i = i, j = j }
end end end
check("aucune aide deux fois dans le plan", #twice == 0, table.concat(twice, " "))

local lost, wrong, far, back, real = {}, {}, {}, {}, {}
local lastOrder = {}
for _, g in ipairs(ns.CONFORT_ROWS) do
  if not FREE[g.cat] then
    local own, prev, lastJ = {}, nil, 0
    for _, r in ipairs(g.rows) do if r.key then own[r.key] = true end end
    for _, r in ipairs(g.rows) do
      if r.key then
        real[r.key] = true
        local s = spot[r.key]
        if s then
          if s.cat ~= g.cat or s.title ~= g.title then wrong[#wrong + 1] = r.key end
          if s.j < lastJ then back[#back + 1] = r.key end
          lastJ = s.j
          if (lastOrder[g.cat] or 0) > s.i then back[#back + 1] = g.cat .. "/" .. g.title end
          lastOrder[g.cat] = s.i
        elseif not r.parent then lost[#lost + 1] = g.cat .. "." .. r.key
        elseif own[r.parent] then
          -- (l'option vient après son aide, sans autre aide principale entre les deux)
          local seen
          for _, x in ipairs(g.rows) do
            if x.key == r.parent then seen = true elseif x == r then break elseif seen and spot[x.key or ""] then far[#far + 1] = r.key break end
          end
          if not seen then far[#far + 1] = r.key end
        end
      end
    end
  end
end
check("chaque aide principale a sa place dans le plan", #lost == 0, table.concat(lost, " "))
check("chacune sous son titre", #wrong == 0, table.concat(wrong, " "))
check("titres et aides dans l'ordre du plan", #back == 0, table.concat(back, " "))
check("une option juste sous son aide", #far == 0, table.concat(far, " "))
local ghost = {}
for k in pairs(spot) do if not real[k] then ghost[#ghost + 1] = k end end
table.sort(ghost)
check("rien dans le plan qui n'existe plus", #ghost == 0, table.concat(ghost, " "))

-- Ta fiche : chaque partie part ou non, chez toi rien ne bouge
local rec = { guild = "G", recipes = { 1 }, saves = { 1 }, cdStr = "x", runs = { 1 }, pvp = { 1 }, pvpw = { 1 }, ach = 50, profs = { 1 } }
check("fiche : tout part au départ", ns._ShareSendable(rec) == rec)
for k, f in pairs({ shareRecipes = "recipes", shareWeek = "saves", shareRuns = "runs", sharePvp = "pvp", shareAch = "ach" }) do
  ns:SetConfort(k, false)
  local out = ns._ShareSendable(rec)
  check("fiche : " .. k .. " coupé, cette partie reste chez toi", out ~= rec and out[f] == nil and out.profs == rec.profs and rec[f] ~= nil)
  ns:SetConfort(k, true)
end

-- Entrées dans une instance, souhait obtenu, métiers : les mots à l'écran se coupent
local said = {}
ns.Notice = function(t) said[#said + 1] = tostring(t) end
local sent = 0
C_ChatInfo = C_ChatInfo or {}
C_ChatInfo.SendAddonMessage = function(p) if p == "WFOD" then sent = sent + 1 end return 0 end
IsInGroup = function() return true end
IsInInstance = function() return true, "party" end
ns._DungeonState.parent = ns._DungeonState.parent or 2057
ns:SetConfort("bossShare", false)
ns.GroupBossAsk(); RunTimers()
check("boss dits au groupe : coupé, rien n'est envoyé", sent == 0, sent)
ns:SetConfort("bossShare", true)
ns.GroupBossAsk(); RunTimers()
check("… allumé, la question part", sent > 0, sent)
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)"); os.exit(1) end
print("PLAN DES RÉGLAGES OK")
