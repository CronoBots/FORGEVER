local ADDON, ns = "FORGEVER", FORGEVER_NS

-- Confort, « Butin et marchands » : place à faire quand un butin ne rentre plus dans les sacs, objets de quête oubliés.
-- Comportement étudié dans OneForAll (GPL-3), écrit pour FORGEVER. Rien n'est jamais jeté tout seul : un clic par objet,
-- deux pour un objet qui n'est pas gris, et la case est relue juste avant (même objet, même nombre).

ns.ConfortDefine("sacs", "Sacs pleins", {
  { key = "bagsFull", label = "Faire de la place quand les sacs sont pleins", desc = "Un butin, une récompense ou un courrier ne rentre pas : d'abord ce qui libère une place sans rien perdre, puis tes objets les moins chers. Tu choisis.", def = false, ofa = "bagsFull" },
  { key = "bagsLowOnly", parent = "bagsFull", label = "Seulement les objets gris et blancs", desc = "Les objets verts et mieux ne sont jamais proposés.", def = true, ofa = "bagsLowOnly" },
  { key = "bagsAH", parent = "bagsFull", label = "Au prix de l'hôtel des ventes", desc = "Un objet qui s'y vend cher n'est pas pris pour un objet de peu de valeur.", def = true, ofa = "bagsAH", ofaDef = true },
  { key = "bagsUse", parent = "bagsFull", label = "Proposer d'abord d'apprendre ou d'équiper", desc = "Une recette que tu peux apprendre, un objet qui lance une quête, une pièce pour un emplacement vide : un clic et la case est libre.", def = true },
  { key = "bagsWorth", parent = "bagsFull", label = "Seulement quand l'échange en vaut la peine", desc = "Devant un butin, la fenêtre reste fermée s'il vaut moins que tout ce que tu pourrais jeter.", def = false },
  { key = "bagsSound", parent = "bagsFull", label = "Un son quand la fenêtre s'ouvre", desc = "Pour ne pas manquer un butin resté par terre.", def = false },
  { key = "bagsNoOpen", parent = "bagsFull", kind = "action", button = "Liste…", label = "Ne s'ouvre jamais pour", desc = "Un butin de cette liste n'ouvre pas la fenêtre. Par exemple les fragments d'âme.",
    run = function() ns:ShowConfortList("noOpen") end },
  { key = "roomShop", label = "Faire de la place chez le marchand", desc = "Quand la place manque, la liste de ce que tu peux vendre s'ouvre à côté du marchand, le moins cher d'abord. Tout reste rachetable.", def = false },
  { key = "roomShopAt", parent = "roomShop", kind = "choice", label = "S'ouvre quand il reste", desc = "Le nombre de places libres à partir duquel la liste s'ouvre toute seule.", def = 2,
    options = { { 0, "Aucune place" }, { 1, "1 place" }, { 2, "2 places" }, { 3, "3 places" }, { 5, "5 places" }, { 10, "10 places" }, { 999, "Toujours" } } },
  { key = "roomShopBtn", parent = "roomShop", label = "Un bouton sur la fenêtre du marchand", desc = "Il dit combien de places il te reste et ouvre la liste d'un clic.", def = true },
  { key = "roomAsk", parent = "roomShop", label = "Confirmer avant de vendre plusieurs objets", desc = "Le bouton qui vend plusieurs objets demande un second clic.", def = false },
  -- Le plan (24/12/2026) : trois niveaux. « En premier » : les objets gris, ce que tu as marqué « à vendre », et ce
  -- que ces deux règles ajoutent ; « si besoin » : le reste, le moins cher d'abord ; « jamais » : ce que tu as marqué
  -- « à garder », et tout ce qui te sert encore.
  { key = "planNoUse", label = "En premier : ce qui n'a aucun usage trouvé", desc = "Dans les listes « faire de la place », ces objets passent devant, avec les objets gris et ceux que tu as marqués « à vendre ».", def = false },
  { key = "planGear", label = "En premier : l'équipement lié qui ne te sert pas", desc = "Les pièces liées, vertes ou bleues, que tu ne peux pas porter ou qui ne t'améliorent pas. Jamais une pièce d'un de tes ensembles, ni une pièce épique.", def = false },
  { key = "planLast", label = "En dernier recours : ce qui sert à ton métier", desc = "Quand il ne reste rien d'autre, les composants de ton métier sont proposés tout à la fin, avec leur usage. Jamais un objet de quête.", def = false },
  { key = "roomNow", kind = "action", button = "Ouvrir…", label = "Faire de la place maintenant", desc = "La même liste, où que tu sois : regrouper, ranger, puis ce qui vaut le moins.", run = function() ns:ShowMakeRoom() end },
  { key = "questLeft", kind = "action", button = "Voir…", label = "Objets de quête oubliés", desc = "Ceux de tes sacs dont les quêtes sont terminées ou abandonnées. Tu choisis lesquels jeter.", run = function() ns:ShowQuestLeftovers() end },
})

local function str(v) return ns.isStr(v) and v ~= "" and v or nil end
local function num(v) return ns.isNum(v) and v or nil end
local function now() return GetTime and GetTime() or 0 end
local function itemID(link) local l = str(link); return l and tonumber(l:match("item:(%d+)")) or nil end

---------------------------------------------------------------------------
-- Ce qu'on a le droit de proposer
---------------------------------------------------------------------------
-- Outils et objets de peu de valeur dont on ne se sépare pas : couteau à dépecer, pioche, marteau, clé plate, micro-
-- ajusteur, briquets, bâtonnets d'enchantement (bruts et runiques), cannes à pêche, pierre de foyer, outils de voleur
local TOOLS = {}
for _, id in ipairs({ 7005, 2901, 5956, 6219, 10498, 9149, 4471, 5060, 6948, 6218, 6339, 11130, 11145, 16207, 6217, 6338, 11128, 11144, 16206,
  6256, 6365, 6366, 6367, 12225, 19022, 19970 }) do TOOLS[id] = true end
local QUEST, RECIPE, KEY, WEAPON, FISHING, AMMO = 12, 9, 13, 2, 20, 6
-- Jamais proposés non plus (24/12/2026) : les munitions où qu'elles soient, ce qui s'ouvre (coffret, huître…), une
-- pièce enchantée, un achat encore remboursable
local function enchanted(link) local e = str(link) and tonumber(link:match("item:%d+:(%d+)")); return e ~= nil and e > 0 end
-- Un jouet : la ligne « Jouet » de son infobulle (retenu par objet)
local toys = {}
local function toy(id, bag, slot)
  if toys[id] ~= nil then return toys[id] end
  local word, found = rawget(_G, "TOY"), false
  local ok, data = pcall(function() return C_TooltipInfo.GetBagItem(bag, slot) end)
  if ok and type(data) == "table" and str(word) then
    for _, l in ipairs(type(data.lines) == "table" and data.lines or {}) do
      if type(l) == "table" and l.leftText == word then found = true; break end
    end
    toys[id] = found
  end
  return found
end
local function refundable(bag, slot)
  local f = C_Container and C_Container.GetContainerItemPurchaseInfo
  local ok, p = pcall(f or function() end, bag, slot, false)
  return ok and type(p) == "table" and num(p.refundSeconds) ~= nil and p.refundSeconds > 0
end

local function details(link)
  local f = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local ok, name, _, quality, _, _, _, _, _, loc, icon, sell, class, sub, _, _, set = pcall(f or function() end, link)
  if not (ok and str(name) and num(class)) then return nil end -- (pas encore connu du jeu : jamais proposé)
  return { name = name, quality = num(quality) or 1, icon = icon, sell = num(sell) or 0, class = class, sub = num(sub), set = num(set), loc = str(loc) }
end
local function isQuest(bag, slot, id, class)
  local f = C_Container and C_Container.GetContainerItemQuestInfo
  local ok, q = pcall(f or function() end, bag, slot)
  if ok and type(q) == "table" and (q.isQuestItem or q.questID) then return true, q.questID end
  return class == QUEST or (ns.QUEST_ITEMS or {})[id] ~= nil
end
-- Valeur d'un objet : prix du marchand, ou de l'hôtel des ventes s'il peut y être vendu et rapporte plus
local function worth(id, d, bound, link)
  local ah = ns:Confort("bagsAH") and not bound and d.quality > 0 and num(ns:AHPrice(id, link)) or 0
  if ah > d.sell then return ah, true end
  return d.sell, false
end
-- Le plan : pourquoi un objet part « en premier » (nil : seulement « si besoin »)
local ARMOR = 4
local function gearIdle(i, bag, slot, d)
  if not (ns:ConfortOn("planGear") and (d.class == WEAPON or d.class == ARMOR) and i.isBound == true and d.quality >= 2 and d.quality <= 3) then return nil end
  if d.class == WEAPON and d.sub == FISHING then return nil end
  local link = str(i.hyperlink)
  if not link then return nil end
  local okU, can = pcall(ns.CanUseBagItem, ns, bag, slot, link)
  if okU and can == false then return ns.FrEn("tu ne peux pas le porter", "you cannot wear it") end
  local okG, up = pcall(ns.IsUpgrade, ns, link)
  local okO, other = pcall(function() return ns.OtherSetGain and ns:OtherSetGain(link) end)
  if okU and okG and okO and not up and not other then return ns.FrEn("ne t'améliore pas", "no upgrade for you") end
  return nil
end
local function firstWhy(id, d, idle, noMark)
  if not noMark and ns.ConfortIsJunk and ns.ConfortIsJunk(id) then return ns.FrEn("marqué « à vendre »", "marked “sell”") end
  if d.quality == 0 then return ns.FrEn("objet gris", "grey item") end
  if idle then return idle end
  if ns:ConfortOn("planNoUse") and ns.ItemNoUse and ns.ItemNoUse(id) == true then return ns.FrEn("aucun usage trouvé", "no use found") end
  -- (un repas ou une potion devenus trop faibles pour toi : même règle)
  if ns:ConfortOn("planNoUse") and ns.ItemOutgrown and ns.ItemOutgrown(id) == true then return ns.FrEn("dépassé pour toi", "outgrown") end
  return nil
end
local counterOpen
-- Tes métiers sont encore en cours de lecture (sans métier, il n'y a rien à attendre)
local function usesPending() return ns.ItemUsesReady ~= nil and not ns.ItemUsesReady() and #(ns:MyProfessions() or {}) > 0 end
-- kept (facultatif) : table remplie avec ce qui n'est jamais proposé et pourquoi, objet → raison (la page du plan)
local function candidates(kept)
  local out, sets, wish, special = {}, ns:EquipmentSetItemIDs(), ns:Wishlist() or {}, {}
  local function no(id, fr, en) if kept and id and not kept[id] then kept[id] = ns.FrEn(fr, en) end end
  local reasons = {} -- (les raisons d'un objet, cherchées une fois même s'il tient dix cases)
  local top = ns:Confort("bagsLowOnly") and 1 or 3
  local shop = counterOpen() == "MerchantFrame"
  local lastOn = ns:ConfortOn("planLast")
  -- (métiers pas encore tous lus après la connexion : on ne sait pas encore si l'objet sert à l'un des tiens)
  local reading = usesPending()
  ns.ConfortEachBagSlot(function(i, bag, slot)
    if special[bag] == nil then
      -- (carquois, sac de métier : s'y défaire d'un objet ne fait pas de place pour le reste)
      local _, family = C_Container.GetContainerNumFreeSlots(bag)
      special[bag] = num(family) and family ~= 0 or false
    end
    local id = num(i.itemID) or itemID(i.hyperlink)
    if not id or i.isLocked then return end
    if special[bag] then return no(id, "dans un sac spécial", "in a special bag") end
    if sets[id] then return no(id, "dans un de tes ensembles", "in one of your gear sets") end
    -- Ce que tu as marqué « à vendre » est toujours dans la liste (relecture du 24/12/2026 : un objet bleu ou sans
    -- prix marqué n'y était pas) ; il garde les protections qui évitent une perte sûre (quête, ensemble, remboursable…)
    local junk = (ns.ConfortIsJunk and ns.ConfortIsJunk(id)) and true or false
    if not junk and TOOLS[id] then return no(id, id == 6948 and "ta pierre de foyer" or "un outil", id == 6948 and "your hearthstone" or "a tool") end
    if not junk and wish[id] then return no(id, "dans ta liste de souhaits", "on your wish list") end
    local d = details(i.hyperlink or id)
    if not d then return end
    -- Sans prix : le marchand n'en veut pas ; ailleurs, c'est ce qui coûte le moins à jeter — seulement un objet gris,
    -- marqué « à vendre » ou sans aucun usage trouvé
    local free = d.sell <= 0 or i.hasNoValue == true
    if free and (shop or not (junk or d.quality == 0 or (ns.ItemNoUse and ns.ItemNoUse(id) == true))) then
      return no(id, shop and "le marchand n'en veut pas" or "sans prix, mais il peut servir", shop and "the merchant will not buy it" or "no price, but it may be useful")
    end
    -- (la règle « équipement lié qui ne te sert pas » fait entrer des pièces vertes et bleues, au choix du joueur)
    local idle = gearIdle(i, bag, slot, d)
    if not junk then
      if not idle and (d.quality > top or (d.quality >= 3 and i.isBound ~= false)) then return no(id, "trop précieux", "too valuable") end
      if d.class == RECIPE then return no(id, "une recette", "a recipe") end
      if d.class == KEY then return no(id, "une clé", "a key") end
      if d.class == WEAPON and d.sub == FISHING then return no(id, "ta canne à pêche", "your fishing pole") end
    end
    if d.set and d.set > 0 then return no(id, "pièce d'un ensemble", "part of a set") end
    if d.class == AMMO then return no(id, "des munitions", "ammunition") end
    if i.hasLoot then return no(id, "à ouvrir d'abord", "open it first") end
    if enchanted(i.hyperlink) then return no(id, "enchanté", "enchanted") end
    if refundable(bag, slot) then return no(id, "encore remboursable", "still refundable") end
    if toy(id, bag, slot) then return no(id, "un jouet", "a toy") end
    if isQuest(bag, slot, id, d.class) then return no(id, "objet de quête", "quest item") end
    local keptWhy = ns.KeptItem(id)
    if keptWhy then
      return no(id, keptWhy == "garder" and "marqué « à garder »" or keptWhy == "ensemble" and "dans un de tes ensembles" or keptWhy == "quest" and "une quête le demande" or "à garder",
        keptWhy == "garder" and "marked “keep”" or keptWhy == "ensemble" and "in one of your gear sets" or keptWhy == "quest" and "a quest needs it" or "kept")
    end
    if reading and not junk and d.quality > 0 then return no(id, "métiers en cours de lecture", "professions still loading") end
    -- Encore utile (composant de tes sorts, ta caisse, une quête…) : jamais proposé ; un usage plus lointain (métier
    -- d'un autre personnage, familier) est dit sur la ligne. Ce qui ne sert qu'à ton métier peut venir « en dernier
    -- recours », tout à la fin, si tu l'as choisi.
    local why = reasons[id]
    if not why then why = ns.ItemReasons and ns.ItemReasons(id) or {}; reasons[id] = why end
    local last
    if not junk then
      for _, r in ipairs(why) do
        if r[2] then
          if not (lastOn and r[3] == "prof") then if kept and not kept[id] then kept[id] = r[1] end return end
          last = r[1]
        end
      end
    end
    local one, ah = worth(id, d, i.isBound, str(i.hyperlink))
    if free then one, ah = 0, false end
    local n = num(i.stackCount) or 1
    local first, text = not last and firstWhy(id, d, idle) or nil, last or (why[1] and why[1][1])
    -- Sans marchand, l'objet est détruit : ta marque « à vendre » ne fait plus passer un objet de valeur devant les autres
    -- (25/12/2026) ; il garde sa place selon son prix
    if first and junk and not shop and d.quality > 0 and one > 0 then
      local other = firstWhy(id, d, idle, true)
      if not other then first, text = nil, first else first = other end
    end
    out[#out + 1] = { id = id, bag = bag, slot = slot, n = n, value = one * n, ah = ah, d = d, link = str(i.hyperlink), why = text,
      first = first, last = last and true or nil, free = free or nil }
  end)
  -- (« en premier » d'abord, puis « si besoin », puis « en dernier recours » ; dans chaque niveau, le moins cher d'abord)
  table.sort(out, function(a, b)
    if (a.last ~= nil) ~= (b.last ~= nil) then return b.last ~= nil end
    if (a.first ~= nil) ~= (b.first ~= nil) then return a.first ~= nil end
    if a.value ~= b.value then return a.value < b.value end
    if a.bag ~= b.bag then return a.bag < b.bag end
    return a.slot < b.slot
  end)
  return out
end
ns._BagCandidates = candidates -- (tests)
-- Le plan en entier (page « Tes objets », vue « plan ») : ce qui partirait, dans l'ordre, et ce qui n'est jamais proposé.
-- { go = { { id, n, value, level = 1 en premier · 2 si besoin · 3 en dernier recours, why } }, kept = { [objet] = raison } }
function ns.BagPlan()
  local kept, go, at = {}, {}, {}
  local ok, list = pcall(candidates, kept)
  for _, x in ipairs(ok and list or {}) do
    local g = at[x.id]
    if not g then
      g = { id = x.id, n = 0, value = 0, level = x.last and 3 or x.first and 1 or 2, why = x.first or x.why, free = x.free }
      at[x.id] = g; go[#go + 1] = g
    end
    g.n, g.value = g.n + x.n, g.value + x.value
  end
  for id in pairs(at) do kept[id] = nil end -- (une pile proposée, une autre non : il est dans le plan)
  return { go = go, kept = kept }
end

-- Places libres dans les sacs ordinaires (un carquois ou un sac de métier ne prend pas n'importe quoi)
local function normalFree()
  local n = 0
  for bag = 0, (NUM_BAG_SLOTS or 4) do
    local ok, free, family = pcall(C_Container.GetContainerNumFreeSlots, bag)
    if ok and num(free) and (not num(family) or family == 0) then n = n + free end
  end
  return n
end
ns._BagNormalFree = normalFree -- (tests)
-- Faire de la place sans rien perdre (24/12/2026) : deux piles entamées du même objet à regrouper, ou un objet d'un
-- sac ordinaire qui a sa place libre dans ton carquois ou ton sac de métier. { kind = « merge » ou « move », … }
local function lossless()
  local out, special, room, by, order = {}, {}, {}, {}, {}
  for bag = 0, (NUM_BAG_SLOTS or 4) do
    local ok, free, family = pcall(C_Container.GetContainerNumFreeSlots, bag)
    special[bag] = ok and num(family) and family ~= 0 and family or false
    if special[bag] and num(free) and free > 0 then room[#room + 1] = { bag = bag, family = family } end
  end
  ns.ConfortEachBagSlot(function(i, bag, slot)
    local id = num(i.itemID) or itemID(i.hyperlink)
    if not id or i.isLocked then return end
    if not by[id] then by[id] = {}; order[#order + 1] = id end
    table.insert(by[id], { id = id, bag = bag, slot = slot, n = num(i.stackCount) or 1, special = special[bag] and true or false, link = str(i.hyperlink) })
  end)
  table.sort(order)
  local band = type(bit) == "table" and bit.band
  for _, id in ipairs(order) do
    local t = by[id]
    -- Regrouper : il faut que le compte y soit (moins de piles après qu'avant) et qu'une pile entamée soit dans un sac ordinaire
    local okM, max = pcall(function() return C_Item.GetItemMaxStackSizeByID(id) end)
    max = okM and num(max) or 1
    local part, total = {}, 0
    for _, s in ipairs(t) do if s.n < max then part[#part + 1] = s; total = total + s.n end end
    if max > 1 and #part >= 2 and #part > math.ceil(total / max) then
      table.sort(part, function(a, b) if a.n ~= b.n then return a.n < b.n end if a.bag ~= b.bag then return a.bag < b.bag end return a.slot < b.slot end)
      local src
      for _, s in ipairs(part) do if not s.special then src = s; break end end
      local dst
      for k = #part, 1, -1 do local s = part[k]; if s ~= src and (not dst or (dst.n + (src and src.n or 0) > max and s.n + (src and src.n or 0) <= max)) then dst = s end end
      if src and dst then
        local d = details(src.link or id)
        -- (more : aucune paire ne tient en une pile, un premier clic en remplit une et le suivant libère la case)
        if d then out[#out + 1] = { kind = "merge", id = id, bag = src.bag, slot = src.slot, n = src.n, to = { bag = dst.bag, slot = dst.slot }, d = d, link = src.link, more = dst.n + src.n > max or nil } end
      end
    end
    -- Ranger dans le sac fait pour lui
    if band and #room > 0 then
      local okF, fam = pcall(function() return C_Item.GetItemFamily(id) end)
      fam = okF and num(fam) or 0
      if fam ~= 0 then
        for _, r in ipairs(room) do
          if band(fam, r.family) ~= 0 then
            for _, s in ipairs(t) do
              if not s.special then
                local d = details(s.link or id)
                -- (un sac ou un carquois de rechange n'entre pas dans un autre : jamais proposé à ranger)
                if d and d.class ~= 1 and d.class ~= 11 then out[#out + 1] = { kind = "move", id = id, bag = s.bag, slot = s.slot, n = s.n, toBag = r.bag, d = d, link = s.link } end
                break
              end
            end
            break
          end
        end
      end
    end
  end
  return out
end
ns._BagLossless = lossless -- (tests)

-- Un guichet est ouvert (marchand, banque, courrier, échange, hôtel des ventes) : un clic sur un objet y ferait autre
-- chose que l'utiliser
function counterOpen()
  for _, n in ipairs({ "MerchantFrame", "BankFrame", "GuildBankFrame", "MailFrame", "TradeFrame", "AuctionHouseFrame", "AuctionFrame" }) do
    local f = rawget(_G, n)
    if type(f) == "table" and f.IsShown and f:IsShown() then return n end
  end
end
-- Libérer une case en se servant de l'objet (24/12/2026) : une recette que tu peux apprendre maintenant, un objet qui
-- lance une quête que tu n'as pas, une pièce déjà liée pour un emplacement vide. { kind = « use », verb, … } ; un seul
-- exemplaire dans sa case (le reste d'une pile resterait là), jamais en combat ni devant un guichet.
local function usable()
  local out = {}
  if not ns:ConfortOn("bagsUse") or ns.Restricted() or counterOpen() then return out end
  local ranks
  ns.ConfortEachBagSlot(function(i, bag, slot)
    local id = num(i.itemID) or itemID(i.hyperlink)
    if not id or i.isLocked or (num(i.stackCount) or 1) ~= 1 then return end
    -- (ce que tu as marqué « à garder » — une recette pour un autre personnage — n'est pas proposé à utiliser)
    if ns.ConfortIsKept and ns.ConfortIsKept(id) then return end
    local d = details(i.hyperlink or id)
    if not d then return end
    local verb, why
    if d.class == RECIPE and ns.RecipeTaughtBy then
      local okS, spell = pcall(ns.RecipeTaughtBy, id)
      local okE, e = pcall(function() return okS and spell and ns:RecipeBySpell(spell) end)
      if okE and e then
        ranks = ranks or ns:MyProfessionRanks() or {}
        local rank = ranks[e.line]
        if rank and rank >= (e.skill or 0) and not ns:RecipeKnown(e, ranks) then
          verb, why = ns.FrEn("Apprendre", "Learn"), ns.FrEn("tu peux l'apprendre", "you can learn it")
        end
      end
    else
      local okQ, q = pcall(C_Container.GetContainerItemQuestInfo, bag, slot)
      local qid = okQ and type(q) == "table" and num(q.questID)
      if qid and qid > 0 and not q.isActive then
        local okD, done = pcall(function() return C_QuestLog.IsQuestFlaggedCompleted(qid) end)
        if not (okD and done) then verb, why = ns.FrEn("Commencer", "Start"), ns.FrEn("lance une quête", "starts a quest") end
      end
    end
    -- Un parchemin ou un élixir seul dans sa case, dont l'effet dure au moins une demi-heure : s'en servir vaut mieux
    -- que le détruire (jamais un repas : il faut s'asseoir, et son bonus ne se cumule pas)
    if not verb and d.class == 0 and ns.ItemConso then
      local okC, code, _, minutes = pcall(ns.ItemConso, id)
      if okC and code == "S" and num(minutes) and minutes >= 30 then
        local okU, can = pcall(function() return C_Item.IsUsableItem(id) end)
        if not okU or can ~= false then
          verb, why = ns.FrEn("Utiliser", "Use"), string.format(ns.FrEn("son effet dure %d min", "its effect lasts %d min"), minutes)
        end
      end
    end
    if not verb and i.isBound and d.loc and ns.LOC_SLOTS and ns.LOC_SLOTS[d.loc] then
      local okU, can = pcall(function() return C_Item.IsUsableItem(id) end)
      if not okU or can ~= false then
        for _, s in ipairs(ns.LOC_SLOTS[d.loc]) do
          -- (main gauche vide sous une arme à deux mains : l'équiper ôterait l'arme, aucune case gagnée)
          local twoHands = false
          if s == 17 then
            local main = GetInventoryItemID("player", 16)
            local okL, _, _, _, loc = pcall(function() return main and C_Item.GetItemInfoInstant(main) end)
            twoHands = okL and loc == "INVTYPE_2HWEAPON"
          end
          if not twoHands and not GetInventoryItemID("player", s) then verb, why = ns.FrEn("Équiper", "Equip"), ns.FrEn("emplacement vide", "empty slot"); break end
        end
      end
    end
    if verb then out[#out + 1] = { kind = "use", verb = verb, why = why, id = id, bag = bag, slot = slot, n = 1, d = d, link = str(i.hyperlink) } end
  end)
  return out
end
ns._BagUsable = usable -- (tests)

-- Butin resté dans la fenêtre : { slot, id, n, value, name }, le plus cher d'abord
-- Butins qui n'ouvrent jamais la fenêtre (Réglages › Sacs pleins › Ne s'ouvre jamais pour)
local function noOpen() local c = ns.ConfortChar(); c.bagsNoOpen = c.bagsNoOpen or {}; return c.bagsNoOpen end
ns.CONFORT_LISTS = ns.CONFORT_LISTS or {}
ns.CONFORT_LISTS.noOpen = { title = "Ne s'ouvre jamais pour", hint = "Ces butins n'ouvrent pas la fenêtre « Tes sacs sont pleins ».",
  empty = "Aucun objet. Dépose ici un objet de tes sacs, par exemple un fragment d'âme.",
  ids = function() return noOpen() end, add = function(id) noOpen()[id] = true end, remove = function(id) noOpen()[id] = nil end }
-- Butins que tu as choisi de laisser pendant cette fouille (« case:objet ») : ils ne sont plus pesés ni repris
local left = {}
-- Un butin de quête : la classe de l'objet, ce que le jeu dit de la case, ou une quête de ton journal qui le demande
-- (relecture du 24/12/2026 : une étoffe demandée par une quête était proposée « à laisser »)
local function questLoot(id, d, flag, qid)
  if (d and d.class == QUEST) or flag == true or (num(qid) or 0) > 0 or (ns.QUEST_ITEMS or {})[id] ~= nil then return true end
  local ok, on = pcall(function() local q = ns.ItemQuests and ns.ItemQuests(id)[1]; return q ~= nil and q.state == "on" end)
  return ok and on == true
end
local function waiting()
  local out, skip = {}, noOpen()
  for i = 1, num(GetNumLootItems and GetNumLootItems()) or 0 do
    local link = GetLootSlotLink and str(GetLootSlotLink(i))
    local id = itemID(link)
    if id and not skip[id] and not left[i .. ":" .. id] then
      local _, name, n, _, _, _, flag, qid = GetLootSlotInfo(i)
      local d = details(link)
      n = num(n) or 1
      out[#out + 1] = { slot = i, id = id, n = n, name = d and d.name or str(name) or "?", value = d and worth(id, d, false) * n or 0, quest = questLoot(id, d, flag, qid) }
    end
  end
  table.sort(out, function(a, b) return a.value > b.value end)
  return out
end

---------------------------------------------------------------------------
-- Jeter un objet : seulement depuis un clic
---------------------------------------------------------------------------
-- Objet cliqué une première fois : la même ligne redemande (« Sûr ? »). Retenu par sa case et son contenu, pas par
-- la ligne (elle est refaite à chaque mouvement des sacs) ; un double-clic ne vaut pas confirmation : le second clic
-- compte à partir d'une demi-seconde (relecture du 24/12/2026 : un double-clic jetait l'objet tout de suite).
local sure = {}
local function sureKey(x) return x.bag .. ":" .. x.slot .. ":" .. x.id .. ":" .. x.n end
local function isSure(x) return sure.key ~= nil and sure.key == sureKey(x) and now() - sure.at < 5 end
local function askTwice(x, redraw)
  local key = sureKey(x)
  if sure.key == key and now() - sure.at < 5 then
    if now() - sure.at < 0.5 then return false end
    sure.key = nil
    return true
  end
  sure.key, sure.at = key, now()
  redraw()
  C_Timer.After(5.1, function() if sure.key == key and now() - sure.at >= 5 then sure.key = nil; redraw() end end)
  return false
end
local function throwAway(x)
  if ns.Restricted() then ns.Notice("Attends la fin du combat.") return false end
  local i = C_Container.GetContainerItemInfo(x.bag, x.slot)
  if not i or i.isLocked or (num(i.itemID) or itemID(i.hyperlink)) ~= x.id or (num(i.stackCount) or 1) ~= x.n then return false end
  if GetCursorInfo() then ClearCursor() end
  C_Container.PickupContainerItem(x.bag, x.slot)
  local kind, id = GetCursorInfo()
  if kind ~= "item" or id ~= x.id then ClearCursor() return false end
  DeleteCursorItem()
  return true
end

-- Regrouper ou ranger : la pile est prise puis posée, case relue juste avant comme pour jeter. Rien n'est perdu.
-- Devant un marchand, l'objet se vend au lieu d'être détruit : il reste rachetable
local function sellIt(x)
  local i = C_Container.GetContainerItemInfo(x.bag, x.slot)
  if not i or i.isLocked or (num(i.itemID) or itemID(i.hyperlink)) ~= x.id or (num(i.stackCount) or 1) ~= x.n then return false end
  if GetCursorInfo() then ClearCursor() end
  C_Container.UseContainerItem(x.bag, x.slot)
  return true
end
-- Le bouton du jeu qui se sert de l'objet : c'est ton clic qui l'utilise. Un seul, posé sur la première ligne.
-- Posé en coordonnées d'écran, jamais attaché à la ligne : un cadre du jeu attaché à la fenêtre la rendrait impossible à
-- déplacer en combat.
local useBtn
local function armUse(row, x)
  if InCombatLockdown and InCombatLockdown() then return false end
  if not useBtn then
    useBtn = CreateFrame("Button", "FORGEVERBagsFullUse", UIParent, "SecureActionButtonTemplate,UIPanelButtonTemplate")
    useBtn:SetFrameStrata("TOOLTIP"); useBtn:RegisterForClicks("LeftButtonUp"); useBtn:SetAttribute("useOnKeyDown", false)
    useBtn:SetAttribute("type1", "item")
  end
  if not row then useBtn:Hide(); useBtn.x = false return true end
  local b = row.btn
  local left, top, w, h = num(b:GetLeft()), num(b:GetTop()), num(b:GetWidth()), num(b:GetHeight())
  if not (left and top and w and h) then useBtn:Hide(); useBtn.x = false return true end
  local s = (num(b:GetEffectiveScale()) or 1) / (num(UIParent:GetEffectiveScale()) or 1)
  useBtn.x = x
  useBtn:SetAttribute("item", "item:" .. x.id)
  useBtn:ClearAllPoints(); useBtn:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left * s, top * s); useBtn:SetSize(w * s, h * s)
  if useBtn.SetText then useBtn:SetText(x.verb) end
  useBtn:Show()
  return true
end
ns._BagUseButton = function() return useBtn end -- (tests)
local function carry(x)
  if ns.Restricted() then ns.Notice("Attends la fin du combat.") return false end
  local i = C_Container.GetContainerItemInfo(x.bag, x.slot)
  if not i or i.isLocked or (num(i.itemID) or itemID(i.hyperlink)) ~= x.id or (num(i.stackCount) or 1) ~= x.n then return false end
  local to = x.to
  if not to then
    local okF, free = pcall(C_Container.GetContainerFreeSlots, x.toBag)
    if not (okF and type(free) == "table" and num(free[1])) then return false end
    to = { bag = x.toBag, slot = free[1] }
  else
    local t = C_Container.GetContainerItemInfo(to.bag, to.slot)
    if not t or t.isLocked or (num(t.itemID) or itemID(t.hyperlink)) ~= x.id then return false end
  end
  if GetCursorInfo() then ClearCursor() end
  C_Container.PickupContainerItem(x.bag, x.slot)
  local kind, id = GetCursorInfo()
  if kind ~= "item" or id ~= x.id then ClearCursor() return false end
  C_Container.PickupContainerItem(to.bag, to.slot)
  if GetCursorInfo() then ClearCursor() end
  return true
end

---------------------------------------------------------------------------
-- Sacs pleins
---------------------------------------------------------------------------
local win, drawFull, items
local again = false -- un objet vient d'être jeté : le butin est repris dès que la place est libre
local outside = false -- ouverte sans fenêtre de butin : récompense de quête, courrier, banque, achat…
local room = false -- ouverte par toi ou chez le marchand, pour faire de la place (24/12/2026) : rien à ramasser
local quiet = false -- fermée par toi devant un butin : elle ne revient pas pour ce butin-là
local mine = false -- (c'est nous qui la fermons, pas toi)
local function hide() if win then mine = true; win:Hide(); mine = false end end
-- Ce que tu étais en train de prendre hors butin : { id, n, src, need (cases), at }. Noté au moment du geste ; le
-- message « sacs pleins » qui suit dans les deux secondes dit alors de quel objet il s'agit.
local taking, what
local SRC = { mail = { "courrier", "mail" }, quest = { "récompense de quête", "quest reward" }, buy = { "achat", "purchase" },
  back = { "rachat", "buyback" }, bank = { "banque", "bank" }, roll = { "jet gagné", "roll won" } }
local function took(src, id, n, need)
  if num(id) then taking = { id = id, n = num(n) or 1, src = src, need = math.max(1, num(need) or 1), at = now() } end
end
local function fresh() return taking ~= nil and now() - taking.at < (taking.src == "roll" and 6 or 2) and now() >= taking.at end
ns._BagTook = took -- (tests)
-- (les gestes du jeu qui font entrer un objet dans les sacs ; suivis sans rien changer à ce qu'ils font)
local H = {}
function H.TakeInboxItem(i, a)
  local _, id, _, n = GetInboxItem(i, a or 1)
  took("mail", id, n)
end
-- (tout un courrier d'un coup : les pièces jointes entrent une à une ; celle qui reste au moment du message est
-- celle qui n'est pas entrée — relue à ce moment-là, voir stillInMail)
local function firstInMail(i)
  for a = 1, 16 do
    local _, id, _, n = GetInboxItem(i, a)
    if num(id) then return id, n end
  end
end
function H.AutoLootMailItem(i)
  local id, n = firstInMail(i)
  took("mail", id, n)
  if taking and taking.id == id then taking.mail = i end
end
local function stillInMail(t)
  if not (t and t.mail) then return end
  local ok, id, n = pcall(firstInMail, t.mail)
  if ok and num(id) then t.id, t.n = id, num(n) or 1 end
end
function H.GetQuestReward(choice)
  choice = num(choice) or 0
  local link = choice > 0 and GetQuestItemLink("choice", choice) or GetQuestItemLink("reward", 1)
  took("quest", itemID(link), 1, (num(GetNumQuestRewards()) or 0) + (choice > 0 and 1 or 0))
end
function H.BuyMerchantItem(i, n) took("buy", itemID(GetMerchantItemLink(i)), n) end
function H.BuybackItem(i) took("back", itemID(GetBuybackItemLink(i)), 1) end
function H.UseContainerItem(bag, slot)
  local bank = rawget(_G, "BankFrame")
  if not (type(bank) == "table" and bank:IsShown()) or not num(bag) or (bag >= 0 and bag <= 5) then return end
  local i = C_Container.GetContainerItemInfo(bag, slot)
  if i then took("bank", num(i.itemID) or itemID(i.hyperlink), i.stackCount) end
end
ns._BagTaking = H -- (tests)
if hooksecurefunc then
  for name, fn in pairs(H) do
    if name == "UseContainerItem" then
      if type(C_Container) == "table" and C_Container.UseContainerItem then pcall(hooksecurefunc, C_Container, name, function(...) pcall(fn, ...) end) end
    elseif type(rawget(_G, name)) == "function" then pcall(hooksecurefunc, name, function(...) pcall(fn, ...) end) end
  end
end
-- (cases qu'il faut pour ce qui n'est pas entré : une récompense de quête peut en demander plusieurs)
local function needSlots() return outside and not room and what and what.need or 1 end
local SELL_MAX = 12 -- (ce que le marchand garde à racheter : jamais plus d'objets vendus d'un coup)
-- Ce qui part sans regret : gris, ou sans aucun usage trouvé ; jamais ce que tu as dû confirmer
local function easy(x)
  if x.kind or x.why then return false end
  if x.d.quality == 0 or (ns.ItemNoUse and ns.ItemNoUse(x.id) == true and x.d.quality <= 1 and not x.ah) then return true end
  -- (le plan : ce qui part « en premier » ; ce qui se vend mieux à l'HV n'y part que si tu l'as marqué « à vendre »)
  return x.first ~= nil and (not x.ah or (ns.ConfortIsJunk and ns.ConfortIsJunk(x.id)) == true)
end
local selling, sellAllBtn = false, nil
-- Lignes cochées chez le marchand (« sac:case:objet:nombre ») ; cochées, elles partent ensemble ; sinon le bouton
-- vend ce qui part sans regret. 12 au plus : tout reste rachetable.
local picked, bulkAt = {}, nil
local function bulkList()
  local list, sel = {}, false
  for _, x in ipairs(items or {}) do
    if not x.kind and picked[sureKey(x)] then sel = true; if #list < SELL_MAX then list[#list + 1] = x end end
  end
  if sel then return list, true end
  for _, x in ipairs(items or {}) do if easy(x) and #list < SELL_MAX then list[#list + 1] = x end end
  return list, false
end
local function sellEasy()
  if selling or counterOpen() ~= "MerchantFrame" then return 0 end
  local list = bulkList()
  if #list == 0 then return 0 end
  selling = true
  local k, sold = 0, 0
  local function step()
    k = k + 1
    local x = list[k]
    if not x or counterOpen() ~= "MerchantFrame" then
      selling = false; picked = {}
      -- (arrêtée en route — marchand fermé, objet déplacé : le compte est dit)
      if sold < #list then ns.Notice(string.format(ns.FrEn("Vendu : %d sur %d.", "Sold: %d of %d."), sold, #list)) end
      if win and win:IsShown() then drawFull() end
      return
    end
    if sellIt(x) then sold = sold + 1 end
    C_Timer.After(0.2, step)
  end
  step()
  return #list
end
ns._BagSellEasy = sellEasy -- (tests)
ns._BagSellButton = function() return sellAllBtn end -- (tests)
local leaveBtn
ns._BagLeaveButton = function() return leaveBtn end -- (tests)
function drawFull()
  if not win then return end
  local loot = waiting()
  items = {}
  -- (une seule ligne « apprendre, commencer, équiper » : le bouton du jeu est posé sur la première ligne)
  local use = usable()[1]
  if use then items[1] = use end
  for _, x in ipairs(lossless()) do items[#items + 1] = x end
  local first = #items
  for _, x in ipairs(candidates()) do items[#items + 1] = x end
  local hint = loot[1] and ns.FrEn("À ramasser : ", "To pick up: ") .. loot[1].name .. (loot[1].n > 1 and " x" .. loot[1].n or "")
    .. (loot[1].value > 0 and " (" .. ns.MoneyShort(loot[1].value) .. ")" or "")
    .. (#loot > 1 and string.format(ns.FrEn(" et %d de plus", " and %d more"), #loot - 1) or "") .. "." or ""
  local cheap = items[first + 1]
  local shop = counterOpen() == "MerchantFrame"
  local armed, useRow, useX = false, nil, nil
  -- Ce que l'échange donne, en une phrase : le butin pesé est le premier, le plus cher
  if loot[1] then
    if loot[1].quest then hint = hint .. ns.FrEn(" Une quête le demande : fais-lui une place.", " A quest needs it: make room for it.")
    elseif first > 0 then hint = hint .. ns.FrEn(" Tu peux le prendre sans rien perdre.", " You can take it without losing anything.")
    elseif cheap and loot[1].value > cheap.value then
      hint = hint .. string.format(ns.FrEn(" Il vaut %s de plus que le premier objet de la liste.", " It is worth %s more than the first item in the list."), ns.MoneyShort(loot[1].value - cheap.value))
    elseif cheap then hint = hint .. ns.FrEn(" Il vaut moins que tes objets : tu peux le laisser.", " It is worth less than your items: you can leave it.") end
  end
  -- « Laisser le butin » (24/12/2026) : quand rien ne se range sans perte et que le butin ne vaut pas mieux que ce
  -- que tu jetterais (ou qu'il n'y a rien à jeter) ; jamais pour un objet de quête. S'il en reste d'autres par
  -- terre, seul celui-ci est laissé : le suivant est pesé à son tour.
  local leave = loot[1] ~= nil and not loot[1].quest and first == 0 and (not cheap or loot[1].value <= cheap.value)
  if room and not loot[1] then
    hint = shop and ns.FrEn("Ce qui part en premier, puis le moins cher d'abord. Coche des lignes pour les vendre ensemble. Tout reste rachetable.", "What goes first, then cheapest first. Tick rows to sell them together. Everything can be bought back.")
      or ns.FrEn("Ce qui libère une case sans rien perdre, ce qui part en premier, puis ce qui vaut le moins. Un clic sur une ligne la fait clignoter dans tes sacs.", "What frees a slot without losing anything, what goes first, then what is worth least. Click a row to make it flash in your bags.")
  elseif outside and not loot[1] then
    local free, need = normalFree(), needSlots()
    local d = what and details("item:" .. what.id)
    if d then
      -- (l'objet qui n'est pas entré, par son nom, et d'où il venait)
      local c = (ns.QTEXT or {})[d.quality] or { 1, 1, 1 }
      local name = string.format("|cff%02x%02x%02x", math.floor(c[1] * 255), math.floor(c[2] * 255), math.floor(c[3] * 255)) .. d.name .. "|r" .. (what.n > 1 and " x" .. what.n or "")
      local src = SRC[what.src] and " (" .. ns.FrEn(SRC[what.src][1], SRC[what.src][2]) .. ")" or ""
      if free >= need then hint = string.format(ns.FrEn("Place faite : tu peux reprendre %s.", "Room made: you can take %s again."), name)
      else
        hint = string.format(ns.FrEn("N'est pas entré : %s%s.", "Did not fit: %s%s."), name, src)
          .. (need - free > 1 and string.format(ns.FrEn(" Il te faut %d cases.", " You need %d slots."), need - free) or "")
          .. ns.FrEn(" Fais de la place, puis reprends-le.", " Make room, then take it again.")
      end
    else
      hint = free >= need and ns.FrEn("Place faite : tu peux reprendre ton objet.", "Room made: you can take your item again.")
        or ns.FrEn("Un objet n'a pas pu entrer dans tes sacs. Fais de la place, puis reprends-le.", "An item did not fit in your bags. Make room, then take it again.")
    end
  end
  win.hint:SetText(hint)
  local E = ns.HubEnv
  win:List(items, function(r, x)
    if x.kind == "use" then
      r:Fill(x, { icon = x.d.icon, name = x.d.name, color = E.QCOLOR[x.d.quality], link = x.link or "item:" .. x.id,
        info = "|cff59ff73" .. x.why .. "|r", button = x.verb, act = function() end })
      if r == win.rows[1] then useRow, useX = r, x end
      return
    end
    if x.kind then
      r:Fill(x, { icon = x.d.icon, name = x.d.name .. (x.n > 1 and " x" .. x.n or ""), color = E.QCOLOR[x.d.quality], link = x.link or "item:" .. x.id,
        info = "|cff59ff73" .. (x.more and ns.FrEn("en plusieurs clics, rien n'est perdu", "takes several clicks, nothing lost") or x.kind == "merge" and ns.FrEn("deux piles en une, rien n'est perdu", "two stacks into one, nothing lost")
          or ns.FrEn("a sa place dans ton sac spécial", "fits in your special bag")) .. "|r",
        button = x.kind == "merge" and ns.FrEn("Regrouper", "Combine") or ns.FrEn("Ranger", "Move"),
        act = function() if carry(x) then again = not x.more else drawFull() end end })
      return
    end
    local key = sureKey(x)
    local tick = room and shop
    local ticked = nil
    if tick then ticked = picked[key] and true or false end
    r:Fill(x, { icon = x.d.icon, name = x.d.name .. (x.n > 1 and " x" .. x.n or ""), color = E.QCOLOR[x.d.quality], link = x.link or "item:" .. x.id,
      info = (x.free and ns.FrEn("sans valeur", "no value") or ns.MoneyShort(x.value) .. (x.ah and " HV" or "")) .. (x.first and " · |cffffd100" .. x.first .. "|r" or "")
        .. (x.why and " · " .. (x.last and "|cffff9933" or "|cff9a9a9a") .. x.why .. "|r" or ""),
      button = shop and ns.FrEn("Vendre", "Sell") or (isSure(x) and "Sûr ?" or "Jeter"),
      -- (chez le marchand, un clic sur la ligne la coche ; ailleurs, il montre l'objet dans tes sacs)
      check = ticked,
      click = tick and function() picked[key] = not picked[key] or nil; bulkAt = nil; drawFull() end
        or function() if ns.BagShowItem then ns.BagShowItem(x.id) end end,
      act = function()
        -- (marchand parti depuis l'affichage : le bouton disait « Vendre », il ne doit rien jeter)
        if shop then if counterOpen() == "MerchantFrame" and sellIt(x) then again = true else drawFull() end return end
        if (x.d.quality > 0 or x.last) and not askTwice(x, function() if win:IsShown() then r.btn.text:SetText(isSure(x) and "Sûr ?" or "Jeter") end end) then return end
        if throwAway(x) then again = true else drawFull() end
      end,
      drop = function() ns.ConfortMark(x.id, "keep"); drawFull() end, dropTip = "Le garder, ne plus le proposer" })
  end, usesPending() and ns.FrEn("Tes métiers sont en cours de lecture : la liste se complète dans quelques secondes.", "Your professions are still loading: the list fills in a few seconds.")
    or "Rien à proposer : tes objets sont précieux, liés à une quête ou sans prix.", ((room and shop) or leave) and 34 or 0)
  if leave and not leaveBtn then
    leaveBtn = E.makeButton(win, "", 200, 24, function()
      local w = waiting()
      if w[2] then left[w[1].slot .. ":" .. w[1].id] = true; drawFull() return end
      quiet = true
      if CloseLoot then pcall(CloseLoot) end
      hide()
    end)
    leaveBtn:SetPoint("BOTTOM", 0, 8)
  end
  if leaveBtn then
    leaveBtn:SetShown(leave)
    if leave then
      leaveBtn.text:SetText(#loot > 1 and ns.FrEn("Laisser ce butin", "Leave this loot") or ns.FrEn("Laisser le butin", "Leave the loot"))
      leaveBtn:Restyle()
    end
  end
  -- (posé une fois la hauteur de la fenêtre fixée : centrée, elle déplace ses lignes en changeant de hauteur)
  if useRow then armed = armUse(useRow, useX) end
  if not armed then armUse(nil) end
  -- Chez le marchand : tout ce qui part sans regret, d'un clic (12 au plus : tout reste rachetable)
  local list, sel = {}, false
  if room and shop then list, sel = bulkList() end
  local n = #list
  if n > 0 and not sellAllBtn then
    sellAllBtn = E.makeButton(win, "", 340, 24, function()
      -- (option : un second clic, au moins une demi-seconde après le premier)
      if ns:ConfortOn("roomAsk") then
        if not bulkAt or now() - bulkAt >= 5 then
          bulkAt = now(); drawFull()
          C_Timer.After(5.1, function() if bulkAt and now() - bulkAt >= 5 then bulkAt = nil; if win and win:IsShown() then drawFull() end end end)
          return
        end
        if now() - bulkAt < 0.5 then return end
        bulkAt = nil
      end
      sellEasy()
    end)
    sellAllBtn:SetPoint("BOTTOM", 0, 8)
  end
  if sellAllBtn then
    sellAllBtn:SetShown(n > 0)
    if n > 0 then
      -- (ce que le marchand en donne : son prix à lui, pas celui de l'hôtel des ventes)
      local total = 0
      for _, x in ipairs(list) do total = total + x.d.sell * x.n end
      sellAllBtn.text:SetText(((bulkAt and now() - bulkAt < 5) and "Sûr ? " or "")
        .. string.format(sel and ns.FrEn("Vendre la sélection (%d)", "Sell the selection (%d)") or ns.FrEn("Vendre ce qui ne sert à rien (%d)", "Sell what has no use (%d)"), n)
        .. " · " .. ns.MoneyShort(total))
      sellAllBtn:Restyle()
    end
  end
end
-- La fenêtre suit tes sacs tant qu'elle est ouverte, quelle que soit l'option qui l'a ouverte (« Faire de la place
-- maintenant » et le marchand marchent avec « Sacs pleins » éteint). Les mouvements qui se suivent de près sont
-- regroupés, et une vente groupée n'est redessinée qu'à la fin.
local drawnAt, drawLate = -1e9, false
local function redraw(wait)
  if selling or drawLate then return end
  local t = now()
  if not wait and (t - drawnAt >= 0.15 or t < drawnAt) then drawnAt = t; drawFull() return end
  drawLate = true
  C_Timer.After(0.15, function() drawLate = false; drawnAt = now(); if win and win:IsShown() and not selling then drawFull() end end)
end
local function bagsMoved()
  if room then again = false; redraw() return end
  if outside then
    -- (rien à reprendre pour toi : la fenêtre dit que la place est faite, puis se range)
    again = false; redraw()
    if normalFree() >= needSlots() then C_Timer.After(6, function() if win:IsShown() and outside and not room and normalFree() >= needSlots() then hide() end end) end
    return
  end
  if again then
    again = false
    -- Le plus cher d'abord ; ce qui ne rentre toujours pas refait le message du jeu, et la fenêtre revient
    for _, l in ipairs(waiting()) do LootSlot(l.slot) end
    C_Timer.After(0.4, function() if win:IsShown() then if #waiting() == 0 then hide() else drawFull() end end end)
  else redraw() end
end
local function follow(_, event)
  if not (win and win:IsShown()) then return end
  if event == "BAG_UPDATE_DELAYED" then bagsMoved()
  -- Le bouton du jeu ne se touche pas en combat : rangé juste avant, reposé au retour au calme
  elseif event == "PLAYER_REGEN_DISABLED" then if useBtn then pcall(useBtn.Hide, useBtn) end
  elseif event == "PLAYER_REGEN_ENABLED" then if useBtn then drawFull() end
  -- (marchand ouvert ou parti : « Vendre » et « Jeter » changent, une fois sa fenêtre en place)
  else redraw(true) end
end
-- Tes métiers viennent d'être tous lus (ConfortUsages.lua) : la liste ouverte se complète
function ns.RefreshMakeRoom() if win and win:IsShown() and not selling then drawFull() end end
local FOLLOW = { "BAG_UPDATE_DELAYED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "MERCHANT_SHOW", "MERCHANT_CLOSED" }
local function showFull(asked)
  local looting = (num(GetNumLootItems and GetNumLootItems()) or 0) > 0
  if asked then outside, room = true, true
  elseif looting then
    local w = waiting()
    if #w == 0 or quiet then return end
    -- (option : seulement si l'échange en vaut la peine — un butin de quête, une place sans perte, ou un butin
    -- qui vaut plus que le moins cher de tes objets)
    if ns:ConfortOn("bagsWorth") and not (win and win:IsShown()) then
      local good = usable()[1] ~= nil or lossless()[1] ~= nil
      for _, l in ipairs(w) do if l.quest then good = true end end
      if not good then local c = candidates()[1]; good = c ~= nil and w[1].value > c.value end
      if not good then return end
    end
    outside, room = false, false
  else
    -- Hors butin (24/12/2026) : jamais en combat (un sort qui crée un objet, comme le fragment d'âme, la rouvrirait
    -- à chaque fois), et seulement si les sacs ordinaires n'ont pas la place qu'il faut
    local t = fresh() and taking or nil
    stillInMail(t)
    if (InCombatLockdown and InCombatLockdown()) or normalFree() >= (t and t.need or 1) then return end
    outside, room, what = true, false, t
  end
  if win then win.title:SetText(room and ns.FrEn("Faire de la place", "Make room") or ns.Tr("Tes sacs sont pleins")) end
  if not win then
    win = ns.ToolWindow("FORGEVERBagsFull", "Tes sacs sont pleins", 420, 78, 5, function() drawFull() end)
    -- (posée ailleurs par le joueur : elle y revient les fois suivantes, d'une séance à l'autre)
    local c = ns.ConfortChar()
    local at = type(c.bagsFullAt) == "table" and c.bagsFullAt or nil
    win.moved = at ~= nil
    if at and num(at[1]) and num(at[2]) then win:ClearAllPoints(); win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", at[1], at[2]) end
    -- (le bouton du jeu n'est pas attaché à la fenêtre : rangé pendant qu'elle bouge, reposé après)
    local function calm() return not (InCombatLockdown and InCombatLockdown()) end
    win:HookScript("OnDragStart", function(self) self.moved = true; if useBtn and calm() then useBtn:Hide() end end)
    win:HookScript("OnMouseDown", function(self) if self.moving and useBtn and calm() then useBtn:Hide() end end)
    win:HookScript("OnDragStop", function(self) if useBtn and useBtn.x and calm() and self:IsShown() then drawFull() end end)
    win:HookScript("OnMouseUp", function(self) if useBtn and useBtn.x and calm() and self:IsShown() then drawFull() end end)
    local function keep(self)
      local x, y = num(self:GetLeft()), num(self:GetTop())
      if self.moved and x and y then ns.ConfortChar().bagsFullAt = { math.floor(x), math.floor(y) } end
    end
    win:HookScript("OnDragStop", keep); win:HookScript("OnMouseUp", keep)
    local ears = CreateFrame("Frame")
    ears:SetScript("OnEvent", follow)
    win:HookScript("OnShow", function() for _, e in ipairs(FOLLOW) do ears:RegisterEvent(e) end end)
    win:HookScript("OnHide", function() for _, e in ipairs(FOLLOW) do ears:UnregisterEvent(e) end end)
    win:HookScript("OnHide", function() if useBtn and not (InCombatLockdown and InCombatLockdown()) then useBtn:Hide() end end)
    -- (fermée par toi devant un butin : elle ne revient pas tant que cette fouille dure)
    win:HookScript("OnHide", function()
      if not mine and not outside and not room and (num(GetNumLootItems and GetNumLootItems()) or 0) > 0 then quiet = true end
    end)
  end
  if not win:IsShown() and ns:ConfortOn("bagsSound") and PlaySound then pcall(PlaySound, type(SOUNDKIT) == "table" and SOUNDKIT.TELL_MESSAGE or 3081, "Master") end
  -- À côté du butin, tant que le joueur ne l'a pas posée ailleurs
  if not win.moved and type(LootFrame) == "table" and LootFrame:IsShown() then
    win:ClearAllPoints(); win:SetPoint("TOPLEFT", LootFrame, "TOPRIGHT", 12, 0)
  end
  win.title:SetText(room and ns.FrEn("Faire de la place", "Make room") or ns.Tr("Tes sacs sont pleins"))
  win:Show(); drawFull()
end
ns._BagsFull = function() return win, items end -- (tests)
function ns:ShowMakeRoom()
  if InCombatLockdown and InCombatLockdown() then ns.Notice("Attends la fin du combat.") return end
  if ns.ItemUsesWarm then ns.ItemUsesWarm() end
  showFull(true)
end
-- Chez le marchand, quand la place manque
local function openAtShop()
  if InCombatLockdown and InCombatLockdown() then ns.Notice("Attends la fin du combat.") return end
  if counterOpen() ~= "MerchantFrame" then return end
  if ns.ItemUsesWarm then ns.ItemUsesWarm() end
  picked, bulkAt = {}, nil
  showFull(true)
  if win and not win.moved and type(MerchantFrame) == "table" then win:ClearAllPoints(); win:SetPoint("TOPLEFT", MerchantFrame, "TOPRIGHT", 12, 0) end
end
-- Le bouton posé sur la fenêtre du marchand : les places qu'il te reste, et la liste d'un clic
local shopBtn
local function shopButton()
  local mf = rawget(_G, "MerchantFrame")
  if type(mf) ~= "table" then return end
  local want = ns:ConfortOn("roomShop") and ns:ConfortOn("roomShopBtn")
  if not shopBtn then
    if not want then return end
    shopBtn = CreateFrame("Button", "FORGEVERRoomButton", mf, "UIPanelButtonTemplate")
    shopBtn:SetSize(120, 22); shopBtn:SetPoint("BOTTOMRIGHT", mf, "TOPRIGHT", -30, 1)
    shopBtn:SetScript("OnClick", function() openAtShop() end)
    shopBtn:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(ns.FrEn("Faire de la place", "Make room"))
      GameTooltip:AddLine(ns.FrEn("Ce que tu peux vendre, le moins cher d'abord.", "What you can sell, cheapest first."), 0.8, 0.8, 0.8, true)
      GameTooltip:Show()
    end)
    shopBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  shopBtn:SetShown(want)
  if want then
    shopBtn.free = normalFree()
    shopBtn:SetText(string.format(ns.FrEn("Places : %d", "Free slots: %d"), shopBtn.free))
  end
end
ns._RoomShopButton = function() return shopBtn end -- (tests)
ns.ConfortEvent("roomShop", "MERCHANT_SHOW", function()
  shopButton()
  if InCombatLockdown and InCombatLockdown() then return end
  local at = num(ns:Confort("roomShopAt")) or 2
  -- (la vente automatique des objets gris passe d'abord : les places sont comptées après elle)
  C_Timer.After(ns:ConfortOn("sellJunk") and 0.8 or 0.1, function()
    if counterOpen() ~= "MerchantFrame" or normalFree() > at or (InCombatLockdown and InCombatLockdown()) then return end
    openAtShop()
  end)
end)
ns.ConfortEvent("roomShop", "BAG_UPDATE_DELAYED", function() if shopBtn and shopBtn:IsShown() then shopButton() end end)
ns.ConfortWhen({ "roomShop", "roomShopBtn" }, function() shopButton() end)
ns.ConfortEvent("roomShop", "MERCHANT_CLOSED", function() if win and room then hide() end end)

-- Les messages du jeu qui disent « plus de place ». Celui des quêtes porte le nom de la quête : comparé par sa forme.
-- « Ce sac est plein » vient aussi d'un objet que tu déplaces toi-même : compté seulement juste après une prise.
local questFull
local function fullMessage(m)
  if m == rawget(_G, "ERR_INV_FULL") or m == rawget(_G, "ERR_LOOT_NO_SPACE") or m == rawget(_G, "ERR_TRADE_BAG_FULL") then return true end
  if m == rawget(_G, "ERR_BAG_FULL") then return fresh() end
  local q = str(rawget(_G, "ERR_QUEST_FAILED_BAG_FULL"))
  if not q then return false end
  if m == q then return true end
  if questFull == nil then
    questFull = q:find("%%s") and ("^" .. q:gsub("[%^%$%(%)%.%[%]%*%+%-%?]", "%%%0"):gsub("%%s", ".+") .. "$") or false
  end
  return questFull and m:find(questFull) ~= nil or false
end
ns._BagFullMessage = fullMessage -- (tests)
ns.ConfortEvent("bagsFull", "LOOT_ITEM_ROLL_WON", function(_, link, n) took("roll", itemID(link), n) end)
local pending = false
ns.ConfortEvent("bagsFull", "UI_ERROR_MESSAGE", function(_, a, b)
  local m = str(b) or str(a)
  if not m or pending then return end
  if not fullMessage(m) then return end
  pending = true
  C_Timer.After(0.1, function() pending = false; showFull() end)
end)
-- (sacs, combat et marchand : suivis par la fenêtre elle-même tant qu'elle est ouverte, voir follow)
ns.ConfortEvent("bagsFull", "LOOT_CLOSED", function() again, quiet, left = false, false, {}; if win and not outside then hide() end end)
ns.ConfortWhen("bagsFull", function(on)
  if on and ns.ItemUsesWarm then ns.ItemUsesWarm() end
  quiet, left = false, {}
  if not on and win then hide() end
end)

---------------------------------------------------------------------------
-- Objets de quête oubliés : toutes les quêtes qui les demandent sont rendues ou abandonnées, aucune n'est dans le journal
---------------------------------------------------------------------------
-- Quêtes abandonnées de ce personnage, retenues tant que l'option de l'infobulle est allumée : une quête qui quitte le
-- journal sans être rendue (QUEST_REMOVED sans QUEST_TURNED_IN, et pas notée faite par le jeu un instant après).
-- Reprise : elle sort de la liste (QUEST_ACCEPTED).
local function abandoned() local c = ns.ConfortChar(); c.abandoned = c.abandoned or {}; return c.abandoned end
local turned = {}
local function questDone(q)
  local Q = C_QuestLog
  local ok, v = pcall(Q and Q.IsQuestFlaggedCompleted or function() end, q)
  return ok and v == true
end
local function onQuest(q)
  local Q = C_QuestLog
  local ok, v = pcall(Q and Q.IsOnQuest or function() end, q)
  return ok and v == true
end
ns.ConfortEvent({ "questLeftTip" }, { "QUEST_TURNED_IN", "QUEST_REMOVED", "QUEST_ACCEPTED" }, function(event, a, b)
  -- (QUEST_ACCEPTED : le numéro de la quête, seul ou après sa place dans le journal selon le client)
  local q = event == "QUEST_ACCEPTED" and (num(b) or num(a)) or num(a)
  if not q then return end
  if event == "QUEST_TURNED_IN" then turned[q] = true
  elseif event == "QUEST_ACCEPTED" then abandoned()[q] = nil; turned[q] = nil
  else
    C_Timer.After(2, function()
      if turned[q] or questDone(q) or onQuest(q) then turned[q] = nil return end
      abandoned()[q] = true
    end)
  end
end)
local function leftover(id)
  local quests = (ns.QUEST_ITEMS or {})[id]
  local Q = C_QuestLog
  if not (quests and Q and Q.IsQuestFlaggedCompleted) then return false end
  local gave = abandoned()
  for q in quests:gmatch("%d+") do
    q = tonumber(q)
    if not (questDone(q) or gave[q]) then return false end
    if onQuest(q) then return false end
  end
  -- (il sert encore ailleurs : composant d'une recette, autre quête, paiement chez un marchand, caisse)
  if (ns.ITEM_QUESTS or {})[id] or (ns.IsReagent and ns.IsReagent(id)) or (ns.ItemIsCurrency and ns.ItemIsCurrency(id)) or (ns.CrateGood and ns.CrateGood(id)) then return false end
  return true
end
-- Objet de quête à jeter : ses quêtes sont finies ou abandonnées (ligne de l'infobulle, ConfortInfobulles.lua)
function ns.QuestLeftover(id) return id ~= nil and leftover(id) end
-- Où en est un objet de quête (28/12/2026, infobulle) : "now", quête (une de ses quêtes est dans ton journal), "later",
-- quête (pas encore prise ni rendue) ; rien si l'objet n'est lié à aucune quête connue ou si tout est fini (QuestLeftover)
function ns.QuestItemState(id)
  local quests = id and (ns.QUEST_ITEMS or {})[id]
  if not quests then return nil end
  local later
  for q in quests:gmatch("%d+") do
    q = tonumber(q)
    if onQuest(q) then return "now", q end
    if not later and not questDone(q) and not abandoned()[q] then later = q end
  end
  if later then return "later", later end
  return nil
end
local function leftovers()
  local out = {}
  ns.ConfortEachBagSlot(function(i, bag, slot)
    local id = num(i.itemID) or itemID(i.hyperlink)
    if not id or i.isLocked or ns.ConfortIsKept(id) or not leftover(id) then return end
    local d = details(i.hyperlink or id)
    if not d then return end
    -- Objet vendu ou échangé librement : il peut servir à autre chose. Objet qui donne une quête : gardé
    local quest, starts = isQuest(bag, slot, id, d.class)
    if starts or not (quest and (d.class == QUEST or d.sell == 0)) then return end
    out[#out + 1] = { id = id, bag = bag, slot = slot, n = num(i.stackCount) or 1, d = d, link = str(i.hyperlink) }
  end)
  table.sort(out, function(a, b) return a.d.name < b.d.name end)
  return out
end
ns._QuestLeftovers = leftovers -- (tests)
local left, drawLeft
function drawLeft()
  left:List(leftovers(), function(r, x)
    r:Fill(x, { icon = x.d.icon, name = x.d.name .. (x.n > 1 and " x" .. x.n or ""), link = x.link or "item:" .. x.id, button = "Jeter",
      act = function()
        if not askTwice(x, function() if left:IsShown() then r.btn.text:SetText(isSure(x) and "Sûr ?" or "Jeter") end end) then return end
        throwAway(x)
        C_Timer.After(0.5, function() if left:IsShown() then drawLeft() end end)
      end,
      drop = function() ns.ConfortMark(x.id, "keep"); drawLeft() end, dropTip = "Le garder, ne plus le proposer" })
  end, "Aucun objet de quête oublié dans tes sacs.")
end
function ns:ShowQuestLeftovers()
  if left and left:IsShown() then left:Hide() return end
  if not left then
    left = ns.ToolWindow("FORGEVERQuestLeftovers", "Objets de quête oubliés", 420, 74, 8, function() drawLeft() end)
    left.hint:SetText("Leurs quêtes sont terminées ou abandonnées. Un objet jeté est perdu : garde-le en cas de doute.")
  end
  left:Show(); drawLeft()
end
