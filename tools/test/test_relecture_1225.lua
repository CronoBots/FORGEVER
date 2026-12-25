-- Relecture du 25/12/2026 des corrections de l'audit : épaules de la liste JcJ jamais « à poser », prix JcJ d'un
-- consommable gardé, onglet de banque non visible gardé sept jours au plus
dofile("tools/test/wowmock.lua")
local fails = 0
local function check(label, ok, info) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and info ~= nil) and (" · " .. tostring(info)) or "")); if not ok then fails = fails + 1 end end
PLAYER = { class = "WARRIOR", level = 60, faction = "Horde", name = "Test" }
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
ns:InvalidateCaches("profil"); ns._detected, ns._detectedByPoints = "WARRIOR_ARMS", true

-- Épaules, liste JcJ
local function LINK(id, ench) return "|cff0070dd|Hitem:" .. id .. ":" .. (ench or "") .. ":::::::60:::::|h[x]|h|r" end
local function advice(slot)
  ns:InvalidateCaches("equip")
  for _, a in ipairs(ns:EnchantAdvice()) do if a.slot == slot then return a end end
end
ns:SetBisMode("pvp")
EQUIPPED[3] = LINK(12927)
local a = advice(3)
check("JcJ, épaules nues : ni « à poser » ni « mieux possible »", a and a.status == "none", a and a.status)
local miss = false
for _, x in ipairs(ns:EnchantAdvice()) do if x.slot == 3 and (x.status == "missing" or x.status == "better") then miss = true end end
check("JcJ, épaules : absentes du résumé des enchantements manquants", not miss)
EQUIPPED[3] = LINK(12927, "2483")
a = advice(3)
check("JcJ, épaules avec un autre enchantement : gardé, pas « mieux possible »", a and a.status == "proc", a and a.status)
EQUIPPED[3] = LINK(12927, "2488")
a = advice(3)
check("JcJ, épaules avec celui du guide : reconnu", a and a.status == "ok", a and a.status)
EQUIPPED[3] = nil
ns:SetBisMode("pre")

-- Prix JcJ d'un objet déjà dans les sacs : une potion se rachète, une monture non
do
  local realCount, realStack = C_Item.GetItemCount, C_Item.GetItemMaxStackSizeByID
  local have, stack = {}, {}
  C_Item.GetItemCount = function(id) return have[id] or 0 end
  GetItemCount = C_Item.GetItemCount
  C_Item.GetItemMaxStackSizeByID = function(id) return stack[id] or 1 end
  have[111] = 1; stack[111] = 20
  have[222] = 1; stack[222] = 1
  local okOwned = ns.PvPOwned(111) == "have" and ns.PvPOwned(222) == "have"
  if okOwned then
    check("consommable JcJ encore dans les sacs : son prix reste utile", ns.PvPOwnedOnce(111) == false)
    check("objet JcJ unique déjà à toi : son prix ne sert plus", ns.PvPOwnedOnce(222) == true)
  else
    check("PvPOwned lit les sacs", false, tostring(ns.PvPOwned(111)))
  end
  check("objet JcJ absent : pas « déjà à toi »", ns.PvPOwnedOnce(333) == false)
  C_Item.GetItemCount, C_Item.GetItemMaxStackSizeByID = realCount, realStack
end

-- Banque de guilde : un onglet que l'envoyeur ne voit pas (« x ») garde ce qu'on en savait, sept jours au plus
do
  local T = 1800000000
  local realTime = time
  time = function() return T end
  local b = ns:GBank()
  local function known(since)
    b.contents["Banque de guilde"] = { items = {}, money = 0, t = T, mt = nil,
      was = { [1] = { name = "Officiers", slots = { [1] = "2589:20" }, since = since } }, layout = {} }
  end
  known(nil)
  ns:GuildBankTabMessage("Membre", table.concat({ 1, 1, T, "Officiers", 0, "x" }, "^"))
  local L = b.contents["Banque de guilde"].layout[1]
  check("onglet non vu par l'envoyeur : contenu connu gardé, et daté", L and L.kept == true and L.slots[1] == "2589:20" and L.since == T, L and tostring(L.since))
  known(T - 6 * 86400)
  ns:GuildBankTabMessage("Membre", table.concat({ 1, 1, T, "Officiers", 0, "x" }, "^"))
  L = b.contents["Banque de guilde"].layout[1]
  check("… encore gardé au bout de six jours, à sa date d'origine", L and L.kept == true and L.since == T - 6 * 86400)
  known(T - 8 * 86400)
  ns:GuildBankTabMessage("Membre", table.concat({ 1, 1, T, "Officiers", 0, "x" }, "^"))
  L = b.contents["Banque de guilde"].layout[1]
  check("… oublié au bout de huit jours sans renvoi par quelqu'un qui le voit", L and L.hidden == true and not L.kept and next(L.slots) == nil)
  time = realTime
end

if fails > 0 then error(fails .. " échec(s)") end
print("OK relecture du 25/12")
