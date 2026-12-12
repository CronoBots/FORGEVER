-- Composants d'une recette : ceux lus dans la fenêtre du métier remplacent nos données (Forever change parfois une
-- recette) ; livre, plan et liste de courses lisent tous e.reag
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local e = ns:RecipeBySpell(2152) -- Armure légère (cuir) : une recette sans jumelle
check("recette trouvée", e ~= nil)
local before = {}
for i = 1, #e.reag, 2 do before[e.reag[i]] = e.reag[i + 1] end
local first = e.reag[1]
check("nos données ont des composants", first ~= nil)
-- La fenêtre du métier montre une autre recette : un composant de plus, un autre en plus grand nombre
C_TradeSkillUI = C_TradeSkillUI or {}
C_TradeSkillUI.GetRecipeSchematic = function(rid)
  if rid ~= 2152 then return nil end
  return { outputItemID = e.item, quantityMin = 1, quantityMax = 1, reagentSlotSchematics = {
    { reagentType = 1, quantityRequired = (before[first] or 0) + 2, reagents = { { itemID = first } } },
    { reagentType = 1, quantityRequired = 3, reagents = { { itemID = 2320 } } } } }
end
ns:ScanCraftReagents("Travail du cuir", { 2152 }, { "Armure légère" })
local got = {}
for i = 1, #e.reag, 2 do got[e.reag[i]] = e.reag[i + 1] end
check("le nombre du jeu remplace le nôtre", got[first] == (before[first] or 0) + 2, got[first])
check("le composant ajouté par le jeu est là", got[2320] == 3, got[2320])
check("l'ordre de nos données est gardé", e.reag[1] == first)
local n = 0; for _ in pairs(got) do n = n + 1 end
check("rien d'autre", n == 2, n)
check("marquée comme lue dans le jeu", e.fromGame == true)
-- Le coût suit aussi
local c = ns:RecipeMatsCost(2152)
check("coût calculé avec les composants du jeu", c == nil or c.lines == nil or #c.lines == 2, c and c.lines and #c.lines)
-- « Fabriquer N » : tes sacs seulement (le jeu ne prend rien dans la banque) ; « de quoi en faire » : sacs et banque
C_Item = C_Item or {}
C_Item.GetItemCount = function(id, bank) return bank and 100 or 0 end
check("sacs et banque : de quoi en faire", ns:RecipeCraftable(e) > 0, ns:RecipeCraftable(e))
check("bouton Fabriquer : rien dans les sacs, rien à fabriquer", ns:RecipeCraftable(e, true) == 0, ns:RecipeCraftable(e, true))
-- Hôtel des ventes, « Pour » : ni les personnages cachés, ni oubliés, ni ceux de l'autre camp
do
  local realm = tostring(ns.charKey or ""):match("%-(.*)$") or ""
  local chars = ns:MyChars()
  chars["Ami Horde"] = { class = "MAGE", race = "Troll", gear = "x", level = 60 }
  chars["Ami Alliance"] = { class = "MAGE", race = "Human", gear = "x", level = 60 }
  chars["Ami Caché"] = { class = "MAGE", race = "Orc", gear = "x", level = 60 }
  chars["Ami Oublié"] = { class = "MAGE", fac = "Horde", gear = "x", level = 60 }
  ns.HideChar("Ami Caché-" .. realm, "perm")
  ns:ForgetChar("Ami Oublié-" .. realm)
  check("fiche oubliée : retirée", chars["Ami Oublié"] == nil)
  check("camp lu de la race", ns._CharSide(chars["Ami Alliance"]) == "Alliance" and ns._CharSide(chars["Ami Horde"]) == "Horde")
  UnitFactionGroup = function() return "Horde", "Horde" end
  local set = {}
  for _, n in ipairs(ns._AltsWithGear()) do set[n] = true end
  check("Pour : ton camp", set["Ami Horde"] == true)
  check("Pour : pas l'autre camp", not set["Ami Alliance"])
  check("Pour : pas un personnage caché", not set["Ami Caché"])
  check("Pour : pas un personnage oublié", not set["Ami Oublié"])
end
print(fails == 0 and "TOUT OK" or (fails .. " ÉCHEC(S)"))
if fails > 0 then os.exit(1) end
