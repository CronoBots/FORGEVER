-- Recherche de recettes de la guilde : l'effet de l'enchantement (« +9 Agilité ») et le coût des composants
-- (meilleur prix connu de chacun) sur la ligne, le détail des composants dans l'infobulle
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
CLOCK = 1000
function GetTime() return CLOCK end
table.insert(GUILD_ROSTER, { "Orizine-Hurlesang", "Membre", 3, 60, "", "", "", "", true, 0, "MAGE" })
ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

-- Enchantement de brassards (Agilité excellente) de Forever : sort 1248599, +9 Agilité (fichiers du jeu)
local SPELL, ESS, SHARD = 1248599, 16203, 14344
local e = ns.EnchantBySpell(SPELL)
check("enchantement retrouvé par son sort", e ~= nil and e.stats.AGI == 9)
C_Spell = C_Spell or {}
C_Spell.GetSpellName = function(id) if id == SPELL then return "Enchantement de brassards (Agilité excellente)" end end
-- Composants demandés au jeu (fiche de la recette), prix : hôtel des ventes pour l'un, inconnu pour l'autre d'abord
C_TradeSkillUI = C_TradeSkillUI or {}
C_TradeSkillUI.GetRecipeSchematic = function(spell)
  if spell == SPELL then return { reagentSlotSchematics = {
    { reagentType = 1, quantityRequired = 3, reagents = { { itemID = ESS } } },
    { reagentType = 1, quantityRequired = 1, reagents = { { itemID = SHARD } } } } } end
end
local PRICES = { [ESS] = 25000 }
ns.AHPrice = function(_, id) return PRICES[id] end
ns.VendorPrice = function() return nil end

-- Orizine (addon) connaît la recette
local now = time()
local P = "1~P~" .. table.concat({ "Orizine-Hurlesang", "MAGE", "Orc", 60, "Givre", "D", "60.0", "80", "", "000000000",
  string.rep("0", 21), "", now, "3.9.3", "Enchantement:300" }, "^")
ns:OnGuildMessage("WFOG", P, "GUILD", "Orizine-Hurlesang")
CLOCK = CLOCK + 30
ns:OnGuildMessage("WFOG", "1~R~Orizine-Hurlesang^Enchantement^s" .. SPELL, "GUILD", "Orizine-Hurlesang")
CLOCK = CLOCK + 30

ns:ShowHub("guild")
local hub = WFOHubFrame
hub.gtab = "crafts"
hub.query = "agilite"
local function find()
  for _, r in ipairs(ns._GuildTabList("crafts")) do if r.spellID == SPELL then return r end end
end
local r = find()
check("recherche « agilite » : la recette, avec son sort (infobulle du jeu)", r ~= nil)
print("  ligne :", r and r.sub, "|", r and r.right, "|", r and r.right2)
check("ligne : effet « +9 Agilité » et artisan", r and r.sub:find("+9 Agilité", 1, true) ~= nil and r.sub:find("Orizine", 1, true) ~= nil)
check("coût partiel (un prix inconnu) : « 7 po 50 pa + »", r and tostring(r.right):find("^7.*50.* %+$") ~= nil and r.right2 == "1 artisan")
local tip = table.concat(r and r.tipLines or {}, " / ")
print("  infobulle :", tip)
check("infobulle : qui, effet, composants avec prix, coût sans les prix inconnus",
  tip:find("Peut le fabriquer", 1, true) and tip:find("Effet", 1, true) and tip:find("3 × ", 1, true)
  and tip:find("prix inconnu", 1, true) and tip:find("sans les prix inconnus", 1, true))

-- Tous les prix connus : coût complet
PRICES[SHARD] = 40000
r = find()
check("tous les prix connus : 11 po 50 pa", r and tostring(r.right):find("^11.*50") ~= nil and not tostring(r.right):find("+", 1, true))

-- Sans aucun prix : nombre d'artisans à droite, coût « inconnu » expliqué dans l'infobulle
PRICES = {}
r = find()
check("aucun prix : « 1 artisan » à droite", r and r.right == "1 artisan" and r.right2 == nil)
check("infobulle : coût inconnu expliqué", table.concat(r.tipLines, " "):find("Coût inconnu", 1, true) ~= nil)

-- Recettes d'un artisan (liste dépliée) : même effet et même coût, compétence en dessous
PRICES = { [ESS] = 25000, [SHARD] = 40000 }
hub.query = ""
hub.gRecipes = { name = "Orizine-Hurlesang", prof = "Enchantement", list = "s" .. SPELL }
local row
for _, x in ipairs(ns._GuildTabList("crafts")) do if x.spellID == SPELL then row = x end end
print("  artisan :", row and row.sub, "|", row and row.right, "|", row and row.right2)
check("recettes d'un artisan : effet et coût", row and row.sub:find("+9 Agilité", 1, true) and tostring(row.right):find("^11") ~= nil)

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("RECETTES OK") end
