-- Taux de butin (demandé le 10/12/2026 : « mettre le taux de drop des item » dans la fenêtre du donjon, et retirer la
-- ligne des boss sans amélioration). Relevé de Wowhead Forever (DropRatesData.lua) : chance de chaque objet sur son
-- boss, affichée à côté du gain ; la chance d'une amélioration par boss dans l'infobulle du boss.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local clean = function(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

-- Données : chaque ligne lisible, chaque objet connu de l'addon, jamais plus de butins que de victoires
local n, bad = 0, {}
local tokens = {}; for _, t in pairs(ns.TOKEN_ITEMS) do tokens[t] = true end
for npc, raw in pairs(ns.DROP_RATES or {}) do
  n = n + 1
  local k, list = raw:match("^(%d+)|(.+)$")
  if not k then bad[#bad + 1] = npc
  else
    for id, c in list:gmatch("(%d+):(%d+)") do
      -- (jeton de palier 1 : pas un équipement, il donne sa chance aux pièces contre lesquelles il s'échange)
      if tonumber(c) > tonumber(k) or not (ns.DBItem(tonumber(id)) or tokens[tonumber(id)]) then bad[#bad + 1] = npc .. ":" .. id end
    end
  end
end
check("relevé chargé (" .. n .. " boss), lignes valides" .. (#bad > 0 and (" — " .. table.concat(bad, " ", 1, math.min(5, #bad))) or ""), n >= 300 and #bad == 0)
local p, kills = ns.DropChance(10363, 13142)
print(string.format("  Général Drakkisath, Ceinture de Brigam : %s sur %s victoires", tostring(p), tostring(kills)))
check("Général Drakkisath, Ceinture de Brigam : environ 23 % (Wowhead Forever)", p and p > 15 and p < 30 and kills > 1000)
check("objet que ce boss ne fait pas tomber : pas de chance", ns.DropChance(10363, 2589) == nil)
check("monstres ordinaires : pas de chance", ns.DropChance(0, 13142) == nil and ns.DropChance(nil, 13142) == nil)
ns.DROP_RATES[999999] = "5|13142:2"
check("moins de 20 victoires relevées : rien d'affiché", ns.DropChance(999999, 13142) == nil)
ns.DROP_RATES[999999] = nil
check("textes : 23 %, 4,5 %, < 0,1 %, 10 271", ns.ChanceText(23.4) == "23 %" and ns.ChanceText(4.46) == "4,5 %"
  and ns.ChanceText(0.01) == "< 0,1 %" and ns.BigNum(10271) == "10 271" and ns.BigNum(980) == "980")
local p1, p2 = ns.DropChance(10363, 13142), ns.DropChance(10363, 13141)
local any = ns.UpgradeChance(10363, { { d = { id = 13142 } }, { d = { id = 13141 } }, { d = { id = 2589 } } })
check("chance d'au moins un objet sur deux", p1 and p2 and any and math.abs(any - 100 * (1 - (1 - p1 / 100) * (1 - p2 / 100))) < 1e-6)
check("aucun objet relevé : pas de chance de boss", ns.UpgradeChance(10363, { { d = { id = 2589 } } }) == nil)
local src = ns:SourceText(ns.DBItem(13142))
check("source d'un objet de boss : sa chance (« " .. src .. " »)", src:find("Drakkisath", 1, true) ~= nil and src:find("%d %% de chance") ~= nil)

-- Fenêtre du donjon : Pic Rochenoire supérieur (groupe de 10), chasseur sans équipement
INSIDE, ZONE, INAME, GROUP = false, "Steppes ardentes", "", 10
IsInInstance = function() return INSIDE, INSIDE and "raid" or "none" end
GetRealZoneText = function() return ZONE end
GetInstanceInfo = function() return INAME, "raid", 1 end
GetSubZoneText = function() return "" end
GetNumGroupMembers = function() return GROUP end
ns:UpdateDungeonWindow()
INSIDE, ZONE, INAME = true, "Pic Rochenoire", "Pic Rochenoire"
ns:UpdateDungeonWindow()
local f = WFODungeonFrame
check("fenêtre ouverte, partie supérieure", f and f._shown and clean(f.title._text):find("supérieur", 1, true) ~= nil)
check("titre sans l'abréviation : « " .. clean(f.title._text) .. " »", not clean(f.title._text):find("(", 1, true))
local rows, nothing, withChance, withoutGainPct, fromBoss = {}, false, 0, true, true
for _, b in ipairs(f.lines) do
  if b._shown then
    local t, r = clean(b.text._text), clean(b.right._text)
    rows[#rows + 1] = t .. "  |  " .. r
    if t:find("sans amélioration", 1, true) then nothing = true end
    if b.drop and b.sub._shown then
      withChance = withChance + 1
      if r ~= string.format("+%.1f", rawget(b, "entry").gain) or clean(b.side._text) ~= ns.ChanceText(b.drop) then withoutGainPct = false end
      if clean(b.sub._text):find(ns.NpcName(b.npc), 1, true) ~= 1 then fromBoss = false end
    end
  end
end
for k = 1, math.min(8, #rows) do print("  " .. rows[k]) end
check("plus de ligne « boss sans amélioration pour toi »", not nothing)
check("sous l'objet : le boss qui le donne", fromBoss)
check("objets de boss : gain, et dessous la chance de butin (" .. withChance .. " lignes)", withChance > 0 and withoutGainPct)
-- Infobulles : la chance sur l'objet, et la chance d'une amélioration sur le boss
local tips = {}
GameTooltip.AddLine = function(_, t) tips[#tips + 1] = clean(t) end
local okItem, okBoss = false, false
for _, b in ipairs(f.lines) do
  if b._shown and b.drop and not okItem then
    tips = {}; b:GetScript("OnEnter")(b)
    for _, t in ipairs(tips) do if t:find("^Chance de butin : .- %(Wowhead Forever, [%d ]+ victoires relevées%)$") then okItem = true end end
  end
end
for _, h in ipairs(f.heads) do
  if h._shown then okBoss = okBoss or (h.tip[1] or ""):find("au moins une de tes améliorations : [%d.<]") ~= nil end
end
check("infobulle d'un objet : chance de butin et nombre de victoires", okItem)
check("infobulle d'un boss : chance d'au moins une amélioration", okBoss)
WFODungeonFrame:Hide()

if fails > 0 then print("ÉCHEC " .. fails .. " vérification(s)") os.exit(1) else print("OK taux de butin") end
