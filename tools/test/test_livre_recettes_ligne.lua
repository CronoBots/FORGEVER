-- Livre de recettes : sur chaque ligne, ta chance de gagner un point, combien tu peux en faire « (n) » et la spécialisation
-- demandée ; filtre « que tu connais, ou ta guilde »
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
CLOCK = 1000
function GetTime() return CLOCK end
table.insert(GUILD_ROSTER, { "Orizine-Hurlesang", "Membre", 3, 60, "", "Orgrimmar", "", "", true, 0, "MAGE" })
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function txt(f) return f and f._text or "" end

-- Couture à 30 ; tu connais le rouleau d'étoffe de lin (jaune de 25 à 50), Orizine connaît une autre recette
ns.MyProfessions = function() return { { name = "Couture", rank = 30, max = 75, skillLine = 197, icon = 1 } } end
ns.MyProfessionRanks = function() return { [197] = 30 } end
local BOLT = 2963
ns.TrainerKnown = function(s) return s == BOLT end
local HAVE = { [2589] = 7 }
function ns:OwnedCount(id) return HAVE[id] or 0 end
local other
for _, x in ipairs(ns:RecipeBook(197)) do if x.spell ~= BOLT and not (x.r and x.r.auto) and x.skill > 50 and not other then other = x end end
CLOCK = CLOCK + 30
ns:OnGuildMessage("WFOG", "1~P~" .. table.concat({ "Orizine-Hurlesang", "MAGE", "Orc", 60, "Givre", "D", "60.0", "80", "", "000000000",
  string.rep("0", 21), "", time(), "3.9.3", "Couture:300:300" }, "^"), "GUILD", "Orizine-Hurlesang")
CLOCK = CLOCK + 30
ns:OnGuildMessage("WFOG", "1~R~Orizine-Hurlesang^Couture^s" .. other.spell, "GUILD", "Orizine-Hurlesang")
CLOCK = CLOCK + 30

-- Filtre : les tiennes ou celles de la guilde
local data = ns._CraftBookRows(197, "mineguild", "skill", "", false)
local mine, guild, others = false, false, 0
for _, x in ipairs(data.rows) do
  if x.e then
    if x.e.spell == BOLT then mine = true elseif x.e.spell == other.spell then guild = true elseif not x.mine and x.who == 0 then others = others + 1 end
  end
end
check("filtre : les tiennes et celles de la guilde, rien d'autre", mine and guild and others == 0, tostring(mine) .. " " .. tostring(guild) .. " " .. others)

-- Lignes : chance, (n), spécialisation
ns:ShowHub("profs")
local hub = WFOHubFrame
hub.profTab = "book"
ns.db.craftBook.perso.filter, ns.db.craftBook.perso.sort, ns.db.craftBook.perso.line = "mine", "skill", 197
ns:ShowHub("profs")
local v = hub.craftView
local row
for _, r in ipairs(v.rows) do if r._shown and r.x and r.x.e and r.x.e.spell == BOLT then row = r end end
check("rouleau de lin à l'écran", row ~= nil)
if row then
  check("(n) : de quoi en faire 3 avec tes sacs", txt(row.name):find("(3)", 1, true), txt(row.name))
  check("chance de gagner un point sur la ligne", txt(row.sub):find("80 %", 1, true), txt(row.sub))
  local realAdd, said = ns.TrAdd, false
  ns.TrAdd = function(tt, l, ...) if tostring(l):find("Chance de gagner un point : 80 %", 1, true) then said = true end return realAdd(tt, l, ...) end
  row._scripts.OnEnter(row)
  ns.TrAdd = realAdd
  check("et dans l'infobulle", said)
end
-- Spécialisation : une recette de travail du cuir tribal
ns.MyProfessions = function() return { { name = "Travail du cuir", rank = 250, max = 300, skillLine = 165, icon = 1 } } end
ns.MyProfessionRanks = function() return { [165] = 250 } end
local spec
for s, id in pairs(ns.SPEC_RECIPES or {}) do
  local e = ns:RecipeBySpell(s)
  if e and e.line == 165 and not spec then spec = e end
end
if spec then
  ns.TrainerKnown = function(s) return s == spec.spell end
  ns.db.craftBook.perso.line = 165
  ns:ShowHub("profs")
  local r
  for _, x in ipairs(v.rows) do if x._shown and x.x and x.x.e and x.x.e.spell == spec.spell then r = x end end
  check("spécialisation sur la ligne", r and txt(r.sub):find(ns:RecipeSpec(spec.spell, spec.prof), 1, true), r and txt(r.sub))
else check("une recette de spécialisation pour essayer", false) end
print(fails == 0 and "OK     livre de recettes, lignes" or ("ÉCHEC  " .. fails))
if fails > 0 then os.exit(1) end
