local ADDON, ns = ...

-- Gear Score : le nombre que les joueurs connaissent (niveau, qualité et emplacement de chaque pièce portée), pour qu'il
-- soit le même que celui des autres. Formule et nombres (poids des emplacements, tables par qualité, 1,8618, règles du
-- chasseur et des deux armes à deux mains) : module GearScore de TacoTip (licence MIT, kebabstorm, d'après GearScoreLite
-- de Mirrikat45). Réglage « gearScore » (Réglages › Équipement), éteint au départ.
local SLOT_W = {
  INVTYPE_RELIC = 0.3164, INVTYPE_TRINKET = 0.5625, INVTYPE_2HWEAPON = 2, INVTYPE_WEAPONMAINHAND = 1, INVTYPE_WEAPONOFFHAND = 1,
  INVTYPE_RANGED = 0.3164, INVTYPE_THROWN = 0.3164, INVTYPE_RANGEDRIGHT = 0.3164, INVTYPE_SHIELD = 1, INVTYPE_WEAPON = 1,
  INVTYPE_HOLDABLE = 1, INVTYPE_HEAD = 1, INVTYPE_NECK = 0.5625, INVTYPE_SHOULDER = 0.75, INVTYPE_CHEST = 1, INVTYPE_ROBE = 1,
  INVTYPE_WAIST = 0.75, INVTYPE_LEGS = 1, INVTYPE_FEET = 0.75, INVTYPE_WRIST = 0.5625, INVTYPE_HAND = 0.75, INVTYPE_FINGER = 0.5625,
  INVTYPE_CLOAK = 0.5625,
}
-- Par qualité : { A, B }, score = (niveau - A) / B
local GS_HIGH = { [4] = { 91.45, 0.65 }, [3] = { 81.375, 0.8125 }, [2] = { 73, 1 } }
local GS_LOW = { [4] = { 26, 1.2 }, [3] = { 0.75, 1.8 }, [2] = { 8, 2 }, [1] = { 0, 2.25 } }
local GS_EPIC_LOW = { [4] = { 0.25, 1.6275 } }

local function quality(link)
  local i = ns.ItemInfo(link)
  if i and i.db and i.db.q then return i.db.q end
  if C_Item and C_Item.GetItemQualityByID then
    local ok, q = pcall(C_Item.GetItemQualityByID, link)
    if ok and ns.isNum(q) then return q end
  end
end

-- Score d'une pièce ; nil tant que le jeu ne la connaît pas
function ns.GearScoreItem(link)
  if not ns.isStr(link) then return nil end
  local loc, lv, q = ns.GetEquipLoc(link), ns.GetItemLevel(link), quality(link)
  local w = loc and SLOT_W[loc]
  if not w then return 0 end
  if not (ns.isNum(lv) and ns.isNum(q)) then return nil end
  local scale = 1
  if q == 5 then scale, q = 1.3, 4
  elseif q <= 1 then scale, q = 0.005, 2
  elseif q == 7 then q, lv = 3, 187.05 end
  local t
  if lv < 100 and q == 4 then t = GS_EPIC_LOW
  elseif (lv < 168 and q == 4) or (lv < 148 and q == 3) or (lv < 138 and q == 2) or lv <= 120 then t = GS_LOW
  else t = GS_HIGH end
  local f = t[q]
  if not f then return 0 end
  return math.max(0, math.floor((lv - f[1]) / f[2] * w * 1.8618 * scale))
end

-- Gear Score d'un équipement : links[emplacement 1-18] ; class = « HUNTER »… ; nil si une pièce n'est pas encore connue.
-- Chasseur : l'arme à distance compte 5,3224 fois, les armes de mêlée 0,3164 fois. Deux armes à deux mains : la moitié chacune.
function ns.GearScoreOf(links, class)
  local hunter = class == "HUNTER"
  local melee = (hunter and links[18]) and 0.3164 or 1
  local mh, oh = links[16], links[17]
  local half = mh and oh and ns.GetEquipLoc(mh) == "INVTYPE_2HWEAPON" and ns.GetEquipLoc(oh) == "INVTYPE_2HWEAPON" and 0.5 or 1
  local total = 0
  for slot = 1, 18 do
    local l = links[slot]
    if l and slot ~= 4 then
      local s = ns.GearScoreItem(l)
      if s == nil then return nil end
      if slot == 16 or slot == 17 then s = s * half * melee
      elseif slot == 18 and hunter then s = s * 5.3224 end
      total = total + s
    end
  end
  return math.floor(total)
end

-- Ton Gear Score, gardé jusqu'au prochain changement d'équipement
function ns:MyGearScore()
  local e = self:Equipped()
  local c = self._gs
  if c and c.e == e and c.v then return c.v end
  local _, class = UnitClass("player")
  local v = ns.GearScoreOf(e.links or {}, class)
  self._gs = { e = e, v = v }
  return v
end
function ns.GearScoreOn() return ns:ConfortOn("gearScore") end
-- Couleur : gris, vert, bleu, violet, orange par paliers (le chiffre parle de lui-même)
function ns.GearScoreText(v)
  if not ns.isNum(v) then return "" end
  local c = v >= 2400 and "ff8000" or v >= 1900 and "a335ee" or v >= 1400 and "0070dd" or v >= 800 and "1eff00" or "9d9d9d"
  return "GS |cff" .. c .. v .. "|r"
end

-- Niveau d'objet dans l'infobulle (réglage « tipItemLevel », éteint au départ) : pièces d'équipement seulement
local NO_LEVEL = { INVTYPE_BAG = true, INVTYPE_QUIVER = true, INVTYPE_AMMO = true, INVTYPE_BODY = true, INVTYPE_TABARD = true }
table.insert(ns.TOOLTIP_EXTRA, function(tip, _, link, head)
  if not ns:ConfortOn("tipItemLevel") then return end
  local loc = ns.GetEquipLoc(link)
  if not loc or NO_LEVEL[loc] then return end
  local lv = ns.GetItemLevel(link)
  if not (ns.isNum(lv) and lv > 0) then return end
  head()
  tip:AddDoubleLine(ns.Tr("Niveau d'objet"), tostring(math.floor(lv + 0.5)), 1, 0.82, 0, 1, 1, 1)
end)
