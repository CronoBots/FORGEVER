-- Enchantement conseillé (page Équipement) : ses composants dans la liste de courses, tous les enchantements manquants
-- d'un coup, et les artisans de la guilde à qui écrire d'un clic (25/12/2026)
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, info) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and info ~= nil) and (" · " .. tostring(info)) or "")); if not ok then fails = fails + 1 end end
ns:ShowHub("home")
local hub = WFOHubFrame

local best = ns.EnchantByEffect(1891) -- Enchantement de plastron (Stats supérieures)
check("enchantement de test trouvé", best ~= nil)
local spell = ns:EnchantRecipeSpell(best)
check("sa recette existe dans le livre des recettes", spell ~= nil and ns:RecipeBySpell(spell) ~= nil, spell)
check("pas d'enchantement : pas de recette", ns:EnchantRecipeSpell(nil) == nil)

-- Liste de courses : tout ce qui manque, d'un coup ; une deuxième fois n'ajoute rien
local realAdvice, realPick = ns.EnchantAdvice, ns.EnchantPick
ns.EnchantAdvice = function() return { { slot = 5, status = "missing", best = best }, { slot = 9, status = "ok", best = best }, { slot = 10, status = "better", best = best } } end
ns.EnchantPick = function(_, x) return x.best end
ns:CraftListClear()
check("tout ajouter : une recette, comptée deux fois (deux pièces)", ns:EnchantsToCraftList() == 1 and ns:CraftListGet(spell) == 2, ns:CraftListGet(spell))
check("tout ajouter encore : rien de plus", ns:EnchantsToCraftList() == 0 and ns:CraftListGet(spell) == 2)
local tot = ns:CraftListTotals()
check("la liste de courses compte ses composants", tot and #(tot.flat or tot.mats or {}) > 0)
ns:CraftListClear()

-- Artisans de la guilde : ceux en ligne d'abord, avec le nom pour leur écrire
local realMembers, realRoster = ns.GuildMembers, ns.GuildRoster
local prof
for p in pairs({ ench = true }) do prof = p end
ns.MemberHasProf = function() return true end
ns.GuildMembers = function()
  local code = "s" .. spell
  return { ["Zed Loin-"] = { recipes = { ench = code } }, ["Alba Lune-"] = { recipes = { ench = code } }, ["Bob Rien-"] = { recipes = { ench = "s1" } } }
end
ns.GuildRoster = function() return { ["Zed Loin-"] = { raw = "Zed Loin", online = true }, ["Alba Lune-"] = { raw = "Alba Lune", online = false } } end
local makers = ns:EnchantMakers(best)
check("deux artisans, celui en ligne d'abord", #makers == 2 and makers[1].name == "Zed Loin" and makers[1].online == true and makers[2].online == false,
  #makers .. " " .. tostring(makers[1] and makers[1].name))
check("nom pour lui écrire", makers[1] and makers[1].raw == "Zed Loin")
check("aucun enchantement : personne", #ns:EnchantMakers(nil) == 0)

-- Message privé prêt
local ask = ns:EnchantAskText(best, {})
check("message : « j'ai les composants »", ask:find("J'ai les composants", 1, true) ~= nil, ask)
ask = ns:EnchantAskText(best, { "4 × Grand éclat brillant", "2 × x", "3 × y", "9 × z" })
check("message : ce qu'il manque, trois au plus", ask:find("Grand éclat brillant", 1, true) and ask:find("3 × y", 1, true) and not ask:find("9 × z", 1, true) and true, ask)

-- Détail de la pièce : lignes d'artisans cliquables, bouton « Ajouter à mes courses », puis « Voir mes courses »
ns.EnchantAdvice = function() return { { slot = 5, status = "missing", best = best } } end
ns.RecipeReagents = function() return { { id = 14344, n = 4 }, { id = 16203, n = 10 } } end
GetItemCount = function() return 0 end
C_Item.GetItemCount = nil
ns:ShowHub("gear")
hub.selKey, hub.planTab = "slot:5", "detail"
ns:ShowHub("gear")
local p = hub.detail
local who = {}
for _, r in ipairs(p.whoRows or {}) do if r:IsShown() then who[#who + 1] = r end end
check("une ligne par artisan", #who == 2, #who)
check("en ligne : point vert et son nom", who[1] and who[1].name:GetText():find("Zed Loin", 1, true) and who[1].name:GetText():find("4dff66", 1, true) and true)
local plain = false
for _, l in ipairs(p.lines) do if l.v:IsShown() and (l.v:GetText() or ""):find("Guilde :", 1, true) then plain = true end end
check("plus de phrase « Guilde : … » en double", not plain)
local trust = false
for _, l in ipairs(p.lines) do if l.v:IsShown() and (l.v:GetText() or ""):find("Fiabilité", 1, true) then trust = true end end
check("plus de ligne « Fiabilité » dans le détail", not trust)
local told
local realW = ns.WhisperReady
ns.WhisperReady = function(to, text) told = { to, text } return true end
if who[1] then who[1]:GetScript("OnClick")(who[1]) end
check("clic : message privé prêt pour lui, avec ce qu'il manque", told and told[1] == "Zed Loin" and told[2]:find("Il me manque", 1, true) and true, told and told[2])
ns.WhisperReady = realW
check("bouton « Ajouter à mes courses »", p.third:IsShown() and p.third.text:GetText():find("Ajouter", 1, true) and true, p.third.text:GetText())
p.third:GetScript("OnClick")(p.third)
check("clic : la recette est dans la liste de courses", ns:CraftListGet(spell) == 1, ns:CraftListGet(spell))
check("le bouton devient « Voir mes courses »", hub.detail.third:IsShown() and hub.detail.third.text:GetText():find("Voir mes courses", 1, true) and true, hub.detail.third.text:GetText())
ns:CraftListClear()
ns.GuildMembers, ns.GuildRoster, ns.EnchantAdvice, ns.EnchantPick = realMembers, realRoster, realAdvice, realPick

if fails > 0 then error(fails .. " échec(s)") end
print("OK enchantement et courses")
