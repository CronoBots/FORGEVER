-- Le conseil d'enchantement reste le même avant et après la pose (02/01/2027, torse d'un chasseur en PvP : Endurance
-- majeure conseillée, posée, puis « Mieux possible : Caractéristiques supérieures », que personne chez lui ne connaît)
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. ((not ok and v ~= nil) and ("  · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
local function wear(slot, id, ench) EQUIPPED[slot] = LINK(id, ench); ns:InvalidateCaches("equip"); FireEvent("PLAYER_EQUIPMENT_CHANGED"); RunTimers() end
local function adv(slot) for _, x in ipairs(ns:EnchantAdvice()) do if x.slot == slot then return x end end end
ns:SetOverride("HUNTER_BM"); ns:SetBisMode("pvp")

-- Le cas vu en jeu
wear(5, 275708)
local x = adv(5)
check("sans rien : Endurance majeure conseillée", ns:EnchantPick(x).effect == 1892, ns:EnchantPick(x).nameEN)
wear(5, 275708, 1892); x = adv(5)
check("posée : plus rien à faire, le plus rare gardé de côté", x.status == "ok" and x.later and x.later.effect == 1891 and not x.top, x.status)
local b = ns:EnchantBoxInfo(5, EQUIPPED[5], x)
check("au survol : le meilleur pour l'instant, puis le plus rare", b.state == "best" and b.sub:find("pour l'instant", 1, true) and b.sub:find("Plus rare", 1, true) and not b.sub:find("Mieux possible", 1, true), b.sub)
local todo = {}
for _, s in ipairs(ns.Goals.enchTodo()) do todo[s] = true end
check("objectifs : le torse n'y revient pas", not todo[5])
ns:ShowHub("enchants"); RunTimers(); ns:ShowHub("gear"); RunTimers()

-- Le conseil suit l'objectif du moment (demandé le 02/01/2027) : PvP, puis PvE, puis retour, sans rien recharger
local function shown() RunTimers(); local t = WFOHubFrame.armory.slots[5].ench; return t and t:IsShown() and ns:EnchantBoxInfo(5, EQUIPPED[5], adv(5)).state end
for _, m in ipairs({ "pre", "raid" }) do
  ns:SetBisMode(m); ns:ShowHub("gear")
  local y = adv(5)
  check("objectif " .. m .. " : Caractéristiques conseillées, le plus rare cité", y.status == "better" and ns:EnchantPick(y).effect == 928 and y.best.effect == 1891 and shown() == "better", y.status)
  todo = {}
  for _, s in ipairs(ns.Goals.enchTodo()) do todo[s] = true end
  check("objectif " .. m .. " : le torse redevient à faire", todo[5])
end
ns:SetBisMode("pvp"); ns:ShowHub("gear"); x = adv(5)
check("retour au PvP : Endurance majeure redevient la bonne", x.status == "ok" and x.later.effect == 1891 and shown() == "best", x.status)

-- Quelqu'un chez toi apprend la recette : elle redevient un conseil
local r = ns.EnchantRecipe(x.later)
ns.db.crafts = ns.db.crafts or {}
ns.db.crafts["s" .. r.spell] = { by = { ["Autre-"] = true }, r = {}, n = "x", p = "Enchantement" }
x = adv(5)
check("recette apprise par un de tes personnages : conseillée", x.status == "better" and ns:EnchantPick(x).effect == 1891, x.status)
ns.db.crafts["s" .. r.spell] = nil

-- Un enchantement choisi à la main reste visé, même rare
ns:SetEnchantWish(5, 1891); x = adv(5)
check("visé à la main : toujours à faire", x.status == "better" and x.best.effect == 1891 and not x.later, x.status)
ns:SetEnchantWish(5, nil)

-- Un petit enchantement : le survol et la liste disent le même
wear(5, 275708, 24); x = adv(5); b = ns:EnchantBoxInfo(5, EQUIPPED[5], x)
check("petit enchantement : le survol dit le choix de la liste", x.status == "better" and b.sub:find(ns:EnchantName(ns:EnchantPick(x)), 1, true) ~= nil, b.sub)

-- Partout : poser ce qui est conseillé ne fait jamais naître un autre conseil
local ITEM = { [5] = 275708 }
for _, d in ipairs(ns.ITEMS or {}) do
  for _, s in ipairs(ns.SLOTS_BY_LOC and ns.SLOTS_BY_LOC[d.loc] or {}) do ITEM[s] = ITEM[s] or d.id end
end
for s, l in pairs(EQUIPPED) do ITEM[s] = ITEM[s] or ns.GetItemID(l) end
ITEM[8] = ITEM[8] or 17728
local n, bad = 0, {}
for key in pairs(ns.PROFILES) do
  ns:SetOverride(key)
  for _, mode in ipairs({ "pre", "raid", "pvp" }) do
    ns:SetBisMode(mode)
    for s, id in pairs(ITEM) do
      EQUIPPED[s] = LINK(id); ns:InvalidateCaches("equip")
      local a = adv(s)
      local p = a and (a.status == "missing" or a.status == "better") and ns:EnchantPick(a)
      if p then
        n = n + 1
        EQUIPPED[s] = LINK(id, p.effect); ns:InvalidateCaches("equip")
        local after = adv(s)
        if after.status == "missing" or after.status == "better" then
          bad[#bad + 1] = key .. " " .. mode .. " " .. s .. " : " .. tostring(p.nameEN) .. " → " .. tostring(ns:EnchantPick(after).nameEN)
        end
      end
    end
  end
end
check("toutes spés, tous objectifs : le conseil posé reste le bon (" .. n .. " cas)", n > 100 and #bad == 0, #bad .. " : " .. table.concat(bad, " | ", 1, math.min(6, #bad)))
print(fails == 0 and "ENCHANT STABLE OK" or "LUA ERROR " .. fails .. " échec(s)")
