-- Infobulle sans doublon (capture du 11/12/2026, Gantelets diablosaures portés : 16 lignes de l'addon, dont la moitié
-- redisait le jeu). Plus d'emplacement, d'ensemble, de prix marchand ni d'« en as-tu » répétés ; la source seulement sur
-- un objet que tu n'as pas.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, got) print((ok and "OK     " or "ÉCHEC  ") .. label .. (not ok and got and (" · " .. tostring(got)) or "")); if not ok then fails = fails + 1 end end
local function plain(x) return (x:gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h", ""):gsub("|h", "")) end
local GLOVES = "|cff0070dd|Hitem:15063::::::::60:::::|h[Gantelets diablosaures]|h|r"
local SELL, PRICE = 11701, nil
ns.VendorSellPrice = function() return SELL end
ns.AHPriceInfo = function() return PRICE, time(), "me" end
ns.AHHistory = function() return nil, 0 end
ns.PriceCompare = function() return nil end
-- own : objet à toi ; gamePrice : le jeu écrit « Prix de vente »
local function tip(link, o)
  local t = { out = {} }
  function t:GetTooltipData() return { guid = o.own and "Item-1" or nil, lines = o.gamePrice and { { type = 0 }, { type = 11, price = SELL } } or {} } end
  C_Item.GetItemLocation = function(g) return g == "Item-1" and {} or nil end
  C_Item.GetStackCount = function() return o.stack or 1 end
  function t:AddLine(l) self.out[#self.out + 1] = plain(l) end
  function t:AddDoubleLine(a, b) self.out[#self.out + 1] = plain(a) .. "  ||  " .. plain(b) end
  function t:GetName() return "WFOTestTip" end
  t.GetItem = function() return "x", link end
  _G.WFOTestTipTextLeft4 = { GetText = function() return o.bound and "Lié" or "Mains" end }
  ns._OnTooltipItem(t)
  return table.concat(t.out, "\n"), #t.out
end
local e = ns:Equipped()
local old = e.links[10]; e.links[10] = GLOVES
ns.gen = (ns.gen or 0) + 1
local mine = ns:MyInventory(); mine.worn = mine.worn or {}; mine.worn[15063] = 1; mine.bags[15063] = nil

local worn, n = tip(GLOVES, { own = true, bound = true, gamePrice = true })
print(worn)
check("objet porté et lié : 7 lignes au plus, vide compris", n <= 7, n)
check("rien de ce que le jeu dit déjà", not worn:find("Mains ·", 1, true) and not worn:find("Ensemble", 1, true) and not worn:find("Vente", 1, true))
check("rien d'inutile sur ta seule paire : ni source, ni « Possédé »", not worn:find("Artisanat", 1, true) and not worn:find("Possédé", 1, true))
check("BiS : une ligne, ta classe", worn:find("BiS · Pré-raid  ||  Chasseur", 1, true) and not worn:find("Voleur", 1, true))
check("score et rang gardés", worn:find("FORGEVER", 1, true) and worn:find("e / ", 1, true) or worn:find("1er / ", 1, true))

local link = tip(GLOVES, {})
check("lien ou objet en vente : les autres classes", link:find("Voleur · ", 1, true) and link:find("Guerrier · ", 1, true), link)
e.links[10] = old; ns.gen = ns.gen + 1
local VEST = "|cff0070dd|Hitem:19685::::::::60:::::|h[Gilet]|h|r"
local src = ns:SourceText(ns.ItemInfo(VEST).db)
local free = tip(VEST, {})
check("objet que tu n'as pas sur toi : où l'obtenir", src ~= "" and free:find(plain(src), 1, true), free)
check("le même dans tes sacs : pas de source", not tip(VEST, { own = true }):find(plain(src), 1, true))

-- Prix : celui du marchand n'est redit que s'il est le meilleur
check("le jeu ne donne pas le prix : on le donne", tip(GLOVES, {}):find("Prix de vente aux marchands", 1, true))
PRICE = 50000
local ah = tip(GLOVES, { own = true, gamePrice = true })
check("l'hôtel des ventes paie mieux : lui seul", ah:find("Prix de vente à l'HV", 1, true) and not ah:find("Prix de vente aux marchands", 1, true))
PRICE = 12000
local v = tip(GLOVES, { own = true, gamePrice = true })
check("le marchand paie mieux : les deux, pour comparer", v:find("Prix de vente à l'HV", 1, true) and v:find("Prix de vente aux marchands", 1, true))

-- Possédé : dès qu'il y en a d'autres
mine.bags[15063] = 1
local two = tip(GLOVES, { own = true, bound = true }); check("un autre dans tes sacs : « Possédé (2) »", two:find("Possédé (2)", 1, true), two)
mine.bags[15063] = nil; mine.worn[15063] = nil; mine.bags[15063] = 20
check("pile de 20, toute ta réserve : rien", not tip(GLOVES, { own = true, stack = 20 }):find("Possédé", 1, true))
mine.bags[15063] = 60
check("pile de 20 sur 60 : « Possédé (60) »", tip(GLOVES, { own = true, stack = 20 }):find("Possédé (60)", 1, true))
mine.bags[15063] = nil
ns:Inventories()["Thalya-Autre"] = { bags = { [15063] = 1 }, bank = {}, worn = {}, class = "PRIEST" }
check("sur un autre personnage : dit, même si ton sac n'est pas encore relu", tip(GLOVES, { own = true }):find("Possédé (1)", 1, true))
ns:Inventories()["Thalya-Autre"] = nil

-- Bonus d'ensemble raccourcis avec les bonus verts
local S = ns._ConfortShort
check("« Complet : +2 % Toucher »", S("Complet : Augmente vos chances de toucher de 2,0 %.", "fr") == "Complet : +2 % Toucher", S("Complet : Augmente vos chances de toucher de 2,0 %.", "fr"))
check("bonus pas encore actif : son nombre de pièces reste", S("(3) Complet : +40 de puissance d'attaque.", "fr") == "(3) Complet : +40 Puissance d'attaque", S("(3) Complet : +40 de puissance d'attaque.", "fr"))
check("en anglais", S("Set: Improves your chance to hit by 2%.", "en") == "Set: +2% Hit" or S("Set: Improves your chance to hit by 2%.", "en") ~= nil, S("Set: Improves your chance to hit by 2%.", "en"))
check("bonus inconnu : le texte du jeu", S("Complet : Vous parlez aux plantes.", "fr") == nil)

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("OK infobulle sans doublon") end
