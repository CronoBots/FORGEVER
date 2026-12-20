local _, ns = ...

-- Améliorer ton set de donjon : la longue suite de quêtes de Deliana (Forgefer) ou de Mokvar (Orgrimmar), étape par étape,
-- avec ce qu'il faut apporter et ce que tu as déjà. Page « Harmonisations », en dessous des accès : à part de
-- ns.ATTUNEMENTS, dont l'ordre sert dans les messages de guilde.
--   * quêtes, ordre, classes et personnages : base de quêtes de WoW Forever (QuestieDB, GPL-3) ;
--   * quantités, or et lieux : guides WoW Forever de Warcraft Tavern et de Method, d'accord entre eux (11/12/2026) ;
--     la « Cendre d'Asharell » est propre à Forever (objet 279415 du client).
local CLASSES = { "DRUID", "HUNTER", "MAGE", "PALADIN", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR" }
local BY_CLASS = {
  bracers = { Alliance = { 8905, 8906, 8907, 8908, 8909, 8910, 0, 8911, 8912 }, Horde = { 8913, 8914, 8915, 0, 8916, 8917, 8918, 8919, 8920 } },
  belt = { Alliance = { 8926, 8931, 8932, 8933, 8934, 8935, 0, 8936, 8937 }, Horde = { 8927, 8938, 8939, 0, 8940, 8941, 8942, 8943, 8944 } },
  boots = { Alliance = { 8951, 8952, 8953, 8954, 8955, 8956, 0, 8958, 8959 }, Horde = { 9016, 9017, 9018, 0, 9019, 9020, 8957, 9021, 9022 } },
  chest = { Alliance = { 8999, 9000, 9001, 9002, 9003, 9004, 0, 9005, 9006 }, Horde = { 9007, 9008, 9014, 0, 9009, 9010, 9011, 9012, 9013 } },
}
-- Numéros que Forever donne à ces quêtes (forever.warcraftdb.com, 20/12/2026 : mêmes noms, objets et donneurs) ; le
-- paladin de la Horde et le chaman de l'Alliance n'ont que ceux-là. Une étape compte faite avec l'un ou l'autre numéro.
local FOREVER_IDS = {
  bracers = { Alliance = { 84147, 84148, 84149, 84150, 84151, 84152, 97447, 84153, 84154 }, Horde = { 84155, 84156, 84157, 97411, 84158, 84159, 84160, 84161, 84162 } },
  belt = { Alliance = { 84163, 84164, 84165, 84166, 84167, 84168, 97448, 84169, 84170 }, Horde = { 84171, 84172, 84173, 97412, 84174, 84175, 84176, 84177, 84178 } },
  boots = { Alliance = { 84179, 84180, 84181, 84182, 84183, 84184, 97449, 84185, 84186 }, Horde = { 84187, 84188, 84189, 97413, 84190, 84191, 84192, 84193, 84194 } },
  chest = { Alliance = { 84195, 84196, 84197, 84198, 84199, 84200, 97450, 84201, 84202 }, Horde = { 84203, 84204, 84205, 97414, 84206, 84207, 84208, 84209, 84210 } },
}
ns._SetDonjonForeverIDs = FOREVER_IDS -- (tests)
-- Objectif des huit quêtes sans ancien numéro (infobulles françaises de Wowhead Forever, forever.warcraftdb.com) ;
-- niveaux, donneur et lieu : ceux de la même étape pour une autre classe du même camp
local NEW_TEXT = {
  [97411] = { "Procurez-vous 15 échantillons de venin de Silithus et 20 pièces d'or, et apportez-les avec une paire de brassards de Sancteforge à Mokvar, à Orgrimmar.", "Acquire 15 Silithus Venom Samples and 20 gold and bring them along with a set of Lightforge Bracers to Mokvar in Orgrimmar." },
  [97412] = { "Apportez une ceinture de Sancteforge et une paire de gantelets de Sancteforge à Mokvar à Orgrimmar.", "Bring a Lightforge Belt and a set of Lightforge Gauntlets to Mokvar in Orgrimmar." },
  [97413] = { "Retournez voir Mokvar à Orgrimmar avec des bottes de Sancteforge, des cuissards de Sancteforge et des spallières de Sancteforge.", "Return to Mokvar in Orgrimmar with a set of Lightforge Boots, Lightforge Legplates and Lightforge Spaulders." },
  [97414] = { "Donnez votre casque de Sancteforge et votre cuirasse de Sancteforge à Mokvar.", "Give Mokvar your Lightforge Helm and Lightforge Breastplate." },
  [97447] = { "Procurez-vous 15 échantillons de sang du Berceau-de-l'Hiver et 20 pièces d'or, et apportez-les avec une paire de manchettes des éléments à Deliana, à Forgefer.", "Acquire 15 Winterspring Blood Samples and 20 gold and bring them along with a set of Bindings of the Elements to Deliana in Ironforge." },
  [97448] = { "Apportez une corde des éléments et une paire de gantelets des éléments à Deliana, à Forgefer.", "Bring a Cord of the Elements and a set of Gauntlets of the Elements to Deliana in Ironforge." },
  [97449] = { "Retournez voir Deliana à Forgefer avec des bottes des éléments, un kilt des éléments et des espauliers des éléments.", "Return to Deliana in Ironforge with a set of Boots of Elements, Kilt of Elements and Pauldrons of Elements." },
  [97450] = { "Donnez votre coiffe des éléments et votre haubergeon des éléments à Deliana.", "Give Deliana your Coif of Elements and Vest of Elements." },
}
-- Fiches (ns.ATTUNE_QUESTS) des numéros de Forever, prises sur l'ancien numéro de la même classe ; une fois
local filled
local function fillForeverIDs()
  local A = ns.ATTUNE_QUESTS
  if filled or not A then return end
  filled = true
  for part, byFaction in pairs(FOREVER_IDS) do
    for faction, ids in pairs(byFaction) do
      local any
      for i, old in ipairs(BY_CLASS[part][faction]) do if old > 0 and A[old] then any = any or A[old]; A[ids[i]] = A[ids[i]] or A[old] end end
      for i, old in ipairs(BY_CLASS[part][faction]) do
        local new, t = ids[i], NEW_TEXT[ids[i]]
        if old == 0 and any and t and not A[new] then A[new] = { any[1], any[2], any[3], any[4], t[1], t[2] } end
      end
    end
  end
end
ns._SetDonjonFill = fillForeverIDs -- (tests)
-- Les quatre boss à appeler : { objet à rapporter, où, quête de l'objet (gauche, droite), quête de l'amulette (gauche, droite), boss, donjon }
local SUMMON = {
  grayhoof = { 22226, "Silithus, Ruche'Regal", 8962, 8986, 8966, 8989, "Mor Grayhoof", "Pic Rochenoire inférieur, salle du maître de guerre Voone" },
  isalien = { 22227, "Berceau-de-l'Hiver, Gorge du Blanc murmure", 8963, 8985, 8967, 8990, "Isalien", "Hache-tripes est, salle d'Alzzin" },
  jarien = { 22228, "Maleterres de l'est, Main de Tyr", 8964, 8987, 8968, 8991, "Jarien et Sothos", "Stratholme, salle de Balnazzar" },
  kormok = { 22229, "Contreforts de Hautebrande, île de la purification", 8965, 8988, 8969, 8992, "Kormok", "Scholomance, salle de Ras Murmegivre" },
}
local LEFT = { DRUID = "isalien", WARLOCK = "isalien", HUNTER = "jarien", ROGUE = "jarien", MAGE = "grayhoof", WARRIOR = "grayhoof", PALADIN = "kormok", PRIEST = "kormok", SHAMAN = "kormok" }
local RIGHT = { DRUID = "grayhoof", PALADIN = "grayhoof", SHAMAN = "grayhoof", HUNTER = "kormok", WARLOCK = "kormok", MAGE = "jarien", PRIEST = "jarien", ROGUE = "isalien", WARRIOR = "isalien" }
-- À acheter ou à fabriquer d'avance (les autres objets se ramassent au fil des étapes)
local BUY = { [16006] = true, [16203] = true, [13423] = true, [22338] = true, [11371] = true, [12810] = true, [14342] = true, [15407] = true, [20520] = true, [14344] = true, [13512] = true }

local function chain(faction, class)
  local H = faction == "Horde"
  local function own(part)
    local q = {}
    for i, c in ipairs(CLASSES) do
      if c == class or not class then
        local id = BY_CLASS[part][faction][i]
        if id > 0 then q[#q + 1] = id end
        q[#q + 1] = FOREVER_IDS[part][faction][i]
      end
    end
    if #q == 0 then for _, id in ipairs(BY_CLASS[part][faction]) do if id > 0 then q[#q + 1] = id end end end
    return q
  end
  local boss = H and "Orgrimmar, fort Grommash" or "Forgefer, le Trône"
  local home = H and { 1454, 34.9, 38.3 } or { 1455, 43.5, 52.6 }
  local MUX, WHERE = { 1446, 52.5, 27.2 }, "Tanaris, Gadgetzan"
  local l, r = SUMMON[LEFT[class] or "isalien"], SUMMON[RIGHT[class] or "grayhoof"]
  return {
    { q = own("bracers"), t = "Une proposition sérieuse", z = boss, go = home, po = 20, give = "Brassards",
      bring = { { H and 22381 or 21928, 15 } }, how = H and "Échantillons : bêtes venimeuses de Silithus." or "Échantillons : ours et sabres-d'hiver du Berceau-de-l'Hiver." },
    { q = { H and 8923 or 8922 }, t = "Un objet surnaturel", z = WHERE, go = MUX, how = "Porte le paquet à Mux Manascrambler." },
    { q = { 8921 }, t = "L'alambic ectoplasmique", z = WHERE, go = MUX, po = 40, bring = { { 16006, 1 }, { 16203, 4 }, { 13423, 10 }, { 22338, 25 } },
      how = "Cendres volcaniques : dans les Steppes ardentes." },
    { q = { 8924 }, t = "La chasse aux ectoplasmes", z = "Silithus, Berceau-de-l'Hiver, Maleterres de l'est", bring = { { 21937, 12 }, { 21936, 12 }, { 21935, 12 } },
      how = "Pose l'alambic, puis tue des morts-vivants tout près." },
    { q = { 8925 }, t = "Une source d'énergie portable", z = "Steppes ardentes", go = { 1428, 36.8, 56.8 }, bring = { { 21938, 1 } }, how = "Tue le seigneur du magma Bokk, puis retourne voir Mux." },
    { q = { 8928 }, t = "Un marchand à éclipses", z = "Berceau-de-l'Hiver, Gorge du Sombre murmure", go = { 1452, 58.9, 78.4 }, po = 40, bring = { { 21939, 1 } }, how = "Achète le bâtonnet à Vi'el, puis retourne voir Mux." },
    { q = { H and 8978 or 8977 }, t = H and "Retourner voir Mokvar" or "Retourner voir Deliana", z = boss, go = home },
    { q = own("belt"), t = "Une juste compensation", z = boss, go = home, give = "Ceinture et gants" },
    { q = { H and 8930 or 8929 }, t = "À la recherche d'Anthion", z = "Stratholme, devant l'entrée", go = { 1423, 26.1, 11.3 }, how = "Utilise le révélateur de fantômes pour le voir." },
    { q = { 8945 }, t = "La supplique du mort", z = "Stratholme, côté mort-vivant", how = "Le baron Vaillefendre doit tomber en 45 minutes : viens avec un groupe." },
    { q = { 8946 }, t = "Une preuve de vie", z = "Stratholme, devant l'entrée", go = { 1423, 26.1, 11.3 } },
    { q = { 8947 }, t = "L'étonnante requête d'Anthion", z = "Stratholme, devant l'entrée", go = { 1423, 26.1, 11.3 }, bring = { { 11371, 3 }, { 12810, 20 }, { 14342, 3 }, { 15407, 4 } } },
    { q = { 8948 }, t = "Le vieil ami d'Anthion", z = "Hache-tripes, la bibliothèque", how = "Porte la bannière à Falrin." },
    { q = { 8949 }, t = "La vendetta de Falrin", z = "Hache-tripes nord ou Pic Rochenoire", bring = { { 21982, 25 } }, how = "Sur les ogres." },
    { q = { 8950 }, t = "L'enchantement du provocateur", z = "Hache-tripes ouest", bring = { { 22224, 1 }, { 20520, 4 }, { 14344, 8 } }, how = "Essence : sur les fantômes de l'aile ouest." },
    { q = { 9015 }, t = "Le défi", z = "Profondeurs de Rochenoire, l'arène", bring = { { 22047, 1 } }, how = "Pose la bannière au centre de l'arène et bats Theldren et ses gladiateurs." },
    { q = own("boots"), t = "Les adieux d'Anthion", z = boss, go = home, give = "Bottes, jambières et épaulières" },
    { q = { H and 9032 or 8960 }, t = "Le triste destin de Bodley", z = "Mont Rochenoire, devant le Pic", go = { 1428, 32.3, 25.8 }, how = "Encore le révélateur de fantômes." },
    { q = { 8961 }, t = "Les trois rois des flammes", z = "Profondeurs, Pic Rochenoire supérieur, Steppes ardentes", po = 120, bring = { { 21987, 1 }, { 21988, 1 }, { 279415, 1 }, { 22014, 1 } },
      go = { 1428, 72.6, 68.8 }, how = "Incendius, le prophète ardent et Asharell (Steppes ardentes, en groupe). Le brasero s'achète à l'Aube d'argent." },
    { q = { l[3] }, t = "Des composants importants", z = l[2], bring = { { l[1], 1 } } },
    { q = { l[5] }, t = "Le morceau gauche de l'amulette du seigneur Valthalak", z = l[8], bring = { { 21984, 1 } }, how = ns.FrEn("Appelle " .. l[7] .. " avec le brasero.", "Summon " .. l[7]:gsub(" et ", " and ") .. " with the brazier.") },
    { q = { 8970 }, t = "Votre avenir passe par l'île d'Alcaz", z = "Marécage d'Âprefange, île d'Alcaz", go = { 1445, 76, 20 }, bring = { { 22094, 20 } }, how = "Nagas d'élite : viens accompagné." },
    { q = { r[4] }, t = "D'autres composants importants", z = r[2], bring = { { r[1], 1 } } },
    { q = { r[6] }, t = "Le morceau droit de l'amulette du seigneur Valthalak", z = r[8], bring = { { 22046, 1 } }, how = ns.FrEn("Appelle " .. r[7] .. " avec le brasero.", "Summon " .. r[7]:gsub(" et ", " and ") .. " with the brazier.") },
    { q = { 8994 }, t = "Derniers préparatifs", z = "Pic Rochenoire", bring = { { 22138, 40 }, { 13512, 1 } }, how = "Brassards : sur les orcs d'élite du Pic." },
    { q = { 8995 }, t = "Mea culpa, seigneur Valthalak", z = "Pic Rochenoire supérieur, salle de la Bête", how = "Après le combat, utilise l'amulette sur son corps et parle à son esprit avant de sortir." },
    { q = { 8996 }, t = "Retourner voir Bodley", z = "Mont Rochenoire, devant le Pic", go = { 1428, 32.3, 25.8 } },
    { q = { H and 8998 or 8997 }, t = "Retour au commencement", z = boss, go = home },
    { q = own("chest"), t = "Garder le meilleur pour la fin", z = boss, go = home, give = "Torse et casque" },
  }
end

local made
-- La chaîne de ton personnage, au format des accès (voir ns:AttuneProgress)
function ns.DungeonSet()
  fillForeverIDs()
  local faction = UnitFactionGroup and UnitFactionGroup("player") == "Horde" and "Horde" or "Alliance"
  local _, class = UnitClass("player")
  if not made or made.faction ~= faction or made.class ~= class then
    made = { key = "set05", set = true, name = "Améliorer ton set de donjon", faction = faction, class = class, steps = chain(faction, class) }
  end
  return made
end

local function have(id)
  local f = (C_Item and C_Item.GetItemCount) or GetItemCount
  if not f then return 0 end
  local ok, n = pcall(f, id, true) -- (banque comprise)
  return ok and ns.isNum(n) and n or 0
end
local function itemName(id)
  local n = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
  if ns.isStr(n) and n ~= "" then return n end
  if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
  return ns.CraftItemName(id)
end
-- « 7/15 Échantillon de sang · 20 po », en vert ce que tu as déjà
function ns.SetStepNeeds(st)
  local t = {}
  for _, b in ipairs(st.bring or {}) do
    local n = math.min(have(b[1]), b[2])
    t[#t + 1] = (n >= b[2] and "|cff4dff66" or "|cffffd100") .. n .. "/" .. b[2] .. "|r " .. itemName(b[1])
  end
  if st.po then t[#t + 1] = ns.MoneyText(st.po * 10000) end
  return #t > 0 and table.concat(t, " · ") or nil
end
-- Ce qu'il reste à acheter pour toute la suite : { { id, manquants } }, or des quêtes, prix à l'hôtel des ventes (nil : pas tous connus)
function ns:SetShopping(p)
  local list, gold, cost, all = {}, 0, 0, true
  for i, x in ipairs(p.steps) do
    if x.state ~= "done" and i >= (p.next or 1) then
      gold = gold + (x.step.po or 0) * 10000
      for _, b in ipairs(x.step.bring or {}) do
        local miss = BUY[b[1]] and b[2] - have(b[1]) or 0
        if miss > 0 then
          list[#list + 1] = { b[1], miss }
          local each = self:VendorPrice(b[1]) or self:AHPrice(b[1])
          if each then cost = cost + each * miss else all = false end
        end
      end
    end
  end
  return list, gold, cost > 0 and cost or nil, all
end
function ns.SetShoppingLines(list)
  local t = {}
  for _, b in ipairs(list) do t[#t + 1] = b[2] .. " × " .. itemName(b[1]) end
  return t
end
