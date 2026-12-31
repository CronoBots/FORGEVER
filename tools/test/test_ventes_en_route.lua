-- Argent des ventes en route (23/12/2026) : le jeu annonce une vente, l'argent arrive plus tard par courrier
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
ERR_AUCTION_SOLD_S = "Un acheteur a été trouvé pour votre enchère |2 %s."
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. (v ~= nil and (" · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
local T = 1000000; time = function() return T end
ns.AHDepositFor = function() return 100 end
ns.AHCutRate = function() return 0.05 end
local r = ns:MyInventory()
r.sales, r.mailGold = nil, nil
check("rien vendu : rien à dire", ns:SalesPending() == nil)
check("message français : le nom", ns._SaleName("Un acheteur a été trouvé pour votre enchère de Serre cruelle.") == "de Serre cruelle", ns._SaleName("Un acheteur a été trouvé pour votre enchère de Serre cruelle."))
check("autre message : rien", ns._SaleName("Vous recevez un objet.") == nil)
-- Annonce (numéro) et message (nom) de la même vente ; autre vente connue du message seulement ; un lot pareil reste en vente
r.ah = { { 11, 1, T + 9000, 501, 20000, "Serre cruelle" }, { 12, 2, T + 9000, 502, 50000, "Cuir de diablosaure" }, { 12, 2, T + 9000, 503, 60000, "Cuir de diablosaure" } }
FireEvent("CHAT_MSG_SYSTEM", "Un acheteur a été trouvé pour votre enchère de Serre cruelle.")
FireEvent("AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", 4, "Un acheteur a été trouvé pour votre enchère de Serre cruelle.", 501)
FireEvent("CHAT_MSG_SYSTEM", "Un acheteur a été trouvé pour votre enchère de Cuir de diablosaure.")
RunTimers()
local o = ns:SalesPending()
check("deux ventes, chacune une fois", o and #o.list == 2, o and #o.list)
check("montant : prix, moins 5 %, plus le dépôt", o and o.coming == 19000 + 100 + 95000 + 200, o and o.coming)
check("le lot le moins cher est parti, l'autre reste", #r.ah == 1 and r.ah[1][4] == 503)
check("une heure par défaut", o.list[1].eta == T + 3600)
FireEvent("AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", 5, "x", 503); RunTimers()
check("expirée : retirée, pas d'argent", #r.ah == 0 and #ns:SalesPending().list == 2)
-- Boîte ouverte : montant exact et heure ; relue, rien n'est compté deux fois
local BOX = { { "seller_temp_invoice", "Serre cruelle", "A", 20000, 20000, 150, 1000, 60, 21, 40 } }
local GOLD = { 0 }
GetInboxNumItems = function() return #BOX end
GetInboxHeaderInfo = function(i) return nil, nil, "HV", "s", GOLD[i] end
GetInboxInvoiceInfo = function(i) return unpack(BOX[i], 1, 10) end
unpack = unpack or table.unpack
GetGameTime = function() return 21, 10 end
FireEvent("MAIL_INBOX_UPDATE"); check("boîte fermée : rien ne change", ns:SalesPending().coming == 114300)
FireEvent("MAIL_SHOW"); FireEvent("MAIL_INBOX_UPDATE"); FireEvent("MAIL_INBOX_UPDATE")
o = ns:SalesPending()
check("montant exact du courrier", #o.list == 2 and o.coming == 19150 + 95200 and o.list[1].exact, o.coming)
check("heure du courrier", o.list[1].eta == T + 1800, o.list[1].eta - T)
FireEvent("MAIL_CLOSED")
-- Plus tard : arrivé, puis pris
T = T + 4000; o = ns:SalesPending()
check("arrivé : à prendre", #o.list == 0 and o.here == 19150 + 95200, o.here)
BOX, GOLD = { { "seller" }, { "seller" } }, { 19150, 95200 }
FireEvent("MAIL_SHOW"); FireEvent("MAIL_INBOX_UPDATE")
check("dans la boîte : une seule fois", ns:SalesPending().here == 114350, ns:SalesPending().here)
BOX, GOLD = {}, {}
FireEvent("MAIL_INBOX_UPDATE"); check("pris : plus rien", ns:SalesPending() == nil)
FireEvent("MAIL_CLOSED")
-- Vente dont le prix n'a jamais été vu : dite sans montant
FireEvent("CHAT_MSG_SYSTEM", "Un acheteur a été trouvé pour votre enchère de Truc."); RunTimers()
o = ns:SalesPending(); check("prix jamais vu : montant inconnu", o and o.unknown == 1 and o.coming == 0)
-- Liste de tes ventes : une vendue donne le temps avant l'argent
r.sales = nil
C_AuctionHouse = C_AuctionHouse or {}
C_AuctionHouse.GetNumOwnedAuctions = function() return 1 end
C_AuctionHouse.GetOwnedAuctionInfo = function() return { auctionID = 601, itemKey = { itemID = 11 }, itemLink = "|Hitem:11|h[Serre cruelle]|h", status = 1, quantity = 1, timeLeftSeconds = 600, buyoutAmount = 20000 } end
ns:NoteOwnedAuctions(); ns:NoteOwnedAuctions()
o = ns:SalesPending(); check("liste du jeu : vendue, arrive dans 10 min", o and #o.list == 1 and o.list[1].eta == T + 600)
r.sales = nil
FireEvent("CHAT_MSG_SYSTEM", "Un acheteur a été trouvé pour votre enchère de Serre cruelle."); RunTimers(); ns:NoteOwnedAuctions()
o = ns:SalesPending(); check("message puis liste : une seule vente, avec son montant", #o.list == 1 and o.list[1].name == "Serre cruelle" and o.coming == 19100, #o.list .. " / " .. o.coming)
local L = {}; local tt = { AddLine = function(_, a) L[#L + 1] = tostring(a) end, AddDoubleLine = function(_, a, b) L[#L + 1] = a .. " = " .. b end }
ns.SalesTip(tt); check("infobulle : objet, minutes, puis le montant seul à droite", table.concat(L, "\n"):find("Serre cruelle .*10 min|r = 1|T") ~= nil and not table.concat(L, "\n"):find("= .*min"), table.concat(L, " / "))
-- Mise en vente depuis la fenêtre du jeu, hôtel des ventes refermé aussitôt : la vente a son montant
do
  hooksecurefunc = function(t, k, f) local old = t[k]; t[k] = function(...) local x = old(...); f(...); return x end end
  local AH = C_AuctionHouse
  for _, k in ipairs({ "PlaceBid", "StartCommoditiesPurchase", "PostItem", "PostCommodity", "ConfirmPostItem", "ConfirmPostCommodity" }) do AH[k] = function() end end
  AH.GetNumOwnedAuctions = function() return 0 end
  local names = { [7075] = "Essence de terre", [22] = "Bottes du vent" }
  C_Item.GetItemID = function(loc) return loc end
  C_Item.GetItemNameByID = function(id) return names[id] end
  r.sales, r.ah = nil, nil
  FireEvent("AUCTION_HOUSE_SHOW")
  AH.PostCommodity(7075, 3, 2, 30000); FireEvent("AUCTION_HOUSE_AUCTION_CREATED", 801)
  AH.PostItem(22, 1, 1, nil, 80000); FireEvent("AUCTION_HOUSE_AUCTION_CREATED", 802)
  FireEvent("AUCTION_HOUSE_CLOSED")
  check("notées dès le clic, avec leur prix", #r.ah == 2 and r.ah[1][4] == 801 and r.ah[1][5] == 30000 and r.ah[2][3] == T + 7200, #(r.ah or {}))
  FireEvent("CHAT_MSG_SYSTEM", "Un acheteur a été trouvé pour votre enchère d'Essence de terre."); RunTimers()
  o = ns:SalesPending()
  check("vente juste après : son montant", o and #o.list == 1 and o.unknown == 0 and o.coming == 57000 + 200, o and o.coming)
  -- La liste n'est plus là (rechargement, autre session) : le prix de ta dernière mise en vente
  r.sales, r.ah = nil, {}
  FireEvent("CHAT_MSG_SYSTEM", "Un acheteur a été trouvé pour votre enchère d'Essence de terre."); RunTimers()
  o = ns:SalesPending(); check("sans la liste : la dernière mise en vente", o and o.coming == 57200 and o.list[1].name == "Essence de terre", o and o.coming)
end
-- 29/12/2026, captures : « j'aimerais que la somme et les ventes soient affichées sur la lettre du jeu officiel » et
-- « pas besoin d'estimation (le symbole avant) »
do
  r.sales = { { name = "Ichor de non-mort", amount = 611, eta = T + 1300 }, { name = "Houx préservé", n = 10, amount = 913, eta = T + 2400, exact = true } }
  r.mailGold = nil
  local L2 = {}
  local t2 = { AddLine = function(_, a) L2[#L2 + 1] = tostring(a) end, AddDoubleLine = function(_, a, b) L2[#L2 + 1] = a .. " = " .. b end }
  ns.SalesTip(t2)
  local all = table.concat(L2, "\n")
  check("plus de « ≈ » devant les montants", not all:find("≈", 1, true), all)
  check("plusieurs ventes : la somme en dernière ligne", L2[#L2] == "Total = " .. ns.MoneyText(1524), L2[#L2])
  r.sales = { r.sales[1] }
  L2 = {}; ns.SalesTip(t2)
  check("une seule vente : pas de ligne de somme", not table.concat(L2, "\n"):find("Total", 1, true))
  -- La lettre du jeu
  r.sales = { { name = "Ichor de non-mort", amount = 611, eta = T + 1300 }, { name = "Houx préservé", n = 10, amount = 913, eta = T + 2400 } }
  local mail = CreateFrame("Frame")
  local hooks = {}
  mail.HookScript = function(_, ev, f) hooks[#hooks + 1] = { ev, f } end
  MinimapCluster = { IndicatorFrame = { MailFrame = mail } }
  FireEvent("UPDATE_PENDING_MAIL"); FireEvent("UPDATE_PENDING_MAIL")
  check("lettre du jeu : une seule accroche, au survol", #hooks == 1 and hooks[1][1] == "OnEnter", #hooks)
  local lines, shown, owned = {}, 0, true
  local kA, kD, kS, kO, kW = GameTooltip.AddLine, GameTooltip.AddDoubleLine, GameTooltip.Show, GameTooltip.IsOwned, GameTooltip.SetOwner
  GameTooltip.AddLine = function(_, a) lines[#lines + 1] = tostring(a) end
  GameTooltip.AddDoubleLine = function(_, a, b) lines[#lines + 1] = a .. " = " .. b end
  GameTooltip.Show = function() shown = shown + 1 end
  GameTooltip.IsOwned = function() return owned end
  local setOwner = 0
  GameTooltip.SetOwner = function() setOwner = setOwner + 1 end
  check("réglage allumé au départ, pour tout le monde", ns:Confort("mailIconSales") == true)
  hooks[1][2](mail)
  local txt = table.concat(lines, "\n")
  check("survol : tes ventes et la somme à la suite de l'infobulle du jeu", lines[1] == " " and txt:find("Ventes en route", 1, true) and txt:find("Houx préservé ×10", 1, true) and txt:find("Total = ", 1, true) and shown == 1 and setOwner == 0, txt)
  lines, owned = {}, false
  hooks[1][2](mail)
  check("infobulle du jeu absente : la nôtre s'ouvre seule", setOwner == 1 and lines[1] ~= " " and #lines >= 3)
  lines, shown = {}, 0
  ns:SetConfort("mailIconSales", false)
  hooks[1][2](mail)
  check("réglage éteint : rien d'ajouté", #lines == 0 and shown == 0)
  ns:SetConfort("mailIconSales", true)
  r.sales = nil
  hooks[1][2](mail)
  check("aucune vente en route : rien d'ajouté", #lines == 0 and shown == 0)
  -- « les marques des champs de bataille qui m'attendent dans la boîte ? » : d'après l'expéditeur, et ce qui restait
  check("maître de guerre : la marque de son champ de bataille", ns.BattleMailMark("Maître de guerre du bassin d'Arathi") == 20559
    and ns.BattleMailMark("Warsong Gulch Battlemaster") == 20558 and ns.BattleMailMark("Maître de guerre de la vallée d'Alterac") == 20560)
  check("autre expéditeur : rien", ns.BattleMailMark("Hôtel des ventes de la Horde") == nil and ns.BattleMailMark(nil) == nil and ns.BattleMailMark("Arathi") == nil)
  local keepSenders = GetLatestThreeSenders
  GetLatestThreeSenders = function() return "Hôtel des ventes de la Horde", "Maître de guerre du bassin d'Arathi" end
  r.mail = { [2589] = 12, [4306] = 1 }
  lines, shown, owned = {}, 0, true
  hooks[1][2](mail)
  local t3 = table.concat(lines, "\n")
  check("sans vente : les marques du maître de guerre et les objets restés à la boîte", t3:find("Marques à prendre", 1, true) and t3:find("envoyées par le maître de guerre", 1, true)
    and t3:find("Dans la boîte à ta dernière visite", 1, true) and t3:find("×12", 1, true) and not t3:find("Ventes en route", 1, true) and shown == 1, t3)
  r.mail = { [20559] = 3 }
  lines = {}; hooks[1][2](mail)
  check("marque restée à la boîte : une seule ligne, avec son nombre", select(2, table.concat(lines, "\n"):gsub("Dans la boîte", "")) == 0
    and table.concat(lines, "\n"):find("×3", 1, true) and not table.concat(lines, "\n"):find("envoyées par", 1, true), table.concat(lines, " / "))
  -- (29/12/2026, « pas le nombre de marques pour chaque ? ») compté en fin de partie : 3 au vainqueur, 1 au perdant,
  -- moins celles arrivées dans les sacs
  do
    local kI, kW, kF, kC, kC2 = GetInstanceInfo, GetBattlefieldWinner, UnitFactionGroup, GetItemCount, C_Item and C_Item.GetItemCount
    local bag, winner = 30, nil
    GetInstanceInfo = function() return "Bassin d'Arathi", "pvp", 1, "", 15, 0, false, 529 end
    GetBattlefieldWinner = function() return winner end
    UnitFactionGroup = function() return "Horde" end
    GetItemCount = function(id) return id == 20559 and bag or 0 end
    if C_Item then C_Item.GetItemCount = GetItemCount end
    r.mail, r.mailWait = nil, nil
    FireEvent("PLAYER_ENTERING_WORLD")
    FireEvent("UPDATE_BATTLEFIELD_STATUS")
    check("partie en cours : rien de compté", r.mailWait == nil)
    winner = 0
    FireEvent("PVP_MATCH_COMPLETE"); FireEvent("UPDATE_BATTLEFIELD_STATUS")
    ns._MatchClose(); ns._MatchClose()
    check("victoire, sacs au maximum : 3 marques au courrier, comptées une fois", r.mailWait and r.mailWait[20559] == 3, r.mailWait and r.mailWait[20559])
    FireEvent("PLAYER_ENTERING_WORLD"); winner = 1; bag = 30
    FireEvent("PVP_MATCH_COMPLETE")
    GetInstanceInfo = function() return "Kalimdor", "none", 1, "", 0, 0, false, 1 end
    FireEvent("PLAYER_ENTERING_WORLD")
    check("défaite puis sortie avant le délai : 1 de plus", r.mailWait[20559] == 4, r.mailWait[20559])
    GetInstanceInfo = function() return "Bassin d'Arathi", "pvp", 1, "", 15, 0, false, 529 end
    bag = 10; FireEvent("PLAYER_ENTERING_WORLD"); winner = 0; FireEvent("PVP_MATCH_COMPLETE"); bag = 13; ns._MatchClose()
    check("marques arrivées dans les sacs : rien au courrier", r.mailWait[20559] == 4, r.mailWait[20559])
    bag = 29; FireEvent("PLAYER_ENTERING_WORLD"); FireEvent("PVP_MATCH_COMPLETE"); bag = 30; ns._MatchClose()
    check("une seule place dans les sacs : les 2 autres au courrier", r.mailWait[20559] == 6, r.mailWait[20559])
    GetInstanceInfo = function() return "Kalimdor", "none", 1, "", 0, 0, false, 1 end
    FireEvent("PLAYER_ENTERING_WORLD")
    r.mail = { [274895] = 6 }
    lines = {}; hooks[1][2](mail)
    local t4 = table.concat(lines, "\n")
    do -- (29/12/2026, « espace, retour, etc. ? ») une ligne vide entre deux blocs, aucune en tête ni à la fin
      local out = {}
      local t = { AddLine = function(_, a) out[#out + 1] = tostring(a) end, AddDoubleLine = function(_, a) out[#out + 1] = tostring(a) end }
      r.mail = { [274895] = 6, [2589] = 2 }
      local w = ns.SalesTip(t, { list = { { name = "Serre", amount = 100, eta = time() + 600 } }, coming = 100, here = 500, unknown = 0 })
      ns.MailItemsTip(t, w)
      local s = table.concat(out, "|")
      local function before(title) for i, l in ipairs(out) do if l:find(title, 1, true) then return out[i - 1] end end end
      check("blocs séparés d'une ligne vide", w == true and before("Ventes en route") == " " and before("Marques à prendre") == " " and before("Dans la boîte") == " "
        and out[1] ~= " " and out[#out] ~= " ", s)
      out = {}; ns.MailItemsTip(t)
      check("seul dans l'infobulle : pas de ligne vide en tête", out[1] ~= " " and before("Dans la boîte") == " ", table.concat(out, "|"))
      r.mail = { [274895] = 6 }
    end
    check("infobulle : le nombre pour chaque marque", t4:find("×6", 1, true) and select(2, t4:gsub("×6", "")) == 2 and not t4:find("envoyées par", 1, true) and not t4:find("Dans la boîte", 1, true), t4)
    GetInboxNumItems = GetInboxNumItems or function() return 0 end
    ns:ScanMail()
    check("boîte ouverte : le décompte repart de zéro (le vrai contenu est relu)", r.mailWait == nil)
    GetInstanceInfo, GetBattlefieldWinner, UnitFactionGroup, GetItemCount = kI, kW, kF, kC
    if C_Item then C_Item.GetItemCount = kC2 end
  end
  r.mail = { [20559] = 3 }
  local many = {}
  for i = 1, 11 do many[2588 + i] = 1 end
  r.mail = many
  GetLatestThreeSenders = function() return nil end
  lines = {}; hooks[1][2](mail)
  check("boîte bien remplie : huit objets, puis « … et 3 de plus »", table.concat(lines, "\n"):find("et 3 de plus", 1, true) ~= nil, #lines)
  r.mail = nil
  lines, shown = {}, 0; hooks[1][2](mail)
  check("ni vente, ni marque, ni objet : rien d'ajouté", #lines == 0 and shown == 0)
  GetLatestThreeSenders = function() error("absent") end
  check("expéditeurs illisibles : pas d'erreur", pcall(hooks[1][2], mail))
  GetLatestThreeSenders = keepSenders
  -- (29/12/2026, « j'ai lu ma boîte sans ramasser mais la lettre a disparu, il faudrait la laisser avec ce qui est dedans »)
  do
    local kH, unread = HasNewMail, false
    HasNewMail = function() return unread end
    local vis, lay = nil, 0
    rawset(mail, "SetShown", function(_, v) vis = v end)
    MinimapCluster.IndicatorFrame.Layout = function() lay = lay + 1 end
    r.mail = nil; ns._MailIconSync()
    check("courrier lu, boîte vide : la lettre n'est pas touchée", vis == nil)
    r.mail = { [2589] = 4 }; ns._MailIconSync()
    check("courrier lu, objets restés dedans : la lettre est remontrée", vis == true and lay == 1)
    lines, setOwner = {}, 0; hooks[1][2](mail)
    check("son infobulle : « Courrier à ramasser », pas « non lu »", lines[1] == "Courrier à ramasser" and lines[2] == " " and table.concat(lines, "\n"):find("×4", 1, true) and setOwner == 1, table.concat(lines, " / "))
    ns:SetConfort("mailIconKeep", false)
    check("réglage coupé : la lettre recachée", vis == false)
    ns:SetConfort("mailIconKeep", true)
    check("réglage rallumé : de retour", vis == true)
    r.mail = {}; FireEvent("MAIL_INBOX_UPDATE"); RunTimers()
    check("tout ramassé : la lettre repart", vis == false)
    vis = nil; ns._MailIconSync()
    check("… et n'est plus touchée ensuite", vis == nil)
    -- (chaque évènement, seul, aucune minuterie en attente : la lettre suit)
    for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "UPDATE_PENDING_MAIL", "MAIL_INBOX_UPDATE", "MAIL_CLOSED" }) do
      r.mail = {}; for _ = 1, 5 do RunTimers() end; ns._MailIconSync(); for _ = 1, 5 do RunTimers() end
      local gn = GetInboxNumItems
      GetInboxNumItems = function() return nil end -- (boîte pas relue : seul l'évènement compte)
      r.mail = { [2589] = 4 }; vis = nil
      FireEvent(e); RunTimers()
      GetInboxNumItems = gn
      check("évènement seul : " .. e .. " remontre la lettre", vis == true, tostring(vis))
      r.mail = {}
    end
    ns._MailIconSync(); vis = nil
    -- (le réglage du dessus coupé puis rallumé : tout de suite)
    r.mail = { [2589] = 4 }; ns._MailIconSync(); vis = nil
    ns:SetConfort("mailIconSales", false)
    check("« Tes ventes sur la lettre » coupé : la lettre gardée s'en va aussitôt", vis == false)
    vis = nil; ns:SetConfort("mailIconSales", true)
    check("… rallumé : elle revient aussitôt", vis == true)
    r.mail = {}; ns._MailIconSync(); vis = nil
    r.mail = { [2589] = 4 }; unread = true; ns._MailIconSync()
    check("courrier non lu : le jeu s'en occupe", vis == nil)
    -- (30/12/2026, capture : boîte pleine de marques, pas de lettre sur la minicarte carrée) la lettre passe devant la carte
    do
      unread = false
      local box = MinimapCluster.IndicatorFrame
      local lvl, mapLvl = 3, 7
      local kG, kS2, kMG = rawget(box, "GetFrameLevel"), rawget(box, "SetFrameLevel"), rawget(Minimap, "GetFrameLevel")
      rawset(box, "GetFrameLevel", function() return lvl end); rawset(box, "SetFrameLevel", function(_, v) lvl = v end)
      rawset(Minimap, "GetFrameLevel", function() return mapLvl end)
      r.mail = { [20559] = 12 }; ns._MailIconSync()
      check("lettre derrière la carte : son cadre passe devant", lvl == 17 and vis == true, lvl)
      lvl = 40; ns._MailIconSync()
      check("déjà devant : pas touché", lvl == 40)
      local p = ns.db.mailProbe
      check("état réel noté dans la sauvegarde", type(p) == "table" and p.want == true and p.unread == false and p.mapLevel == 7 and p.boxLevel == 40, p and p.boxLevel)
      r.mail = nil; r.mailWait = { [20559] = 3 }; vis = nil; ns._MailIconSync()
      check("marques comptées en fin de partie, boîte pas encore ouverte : la lettre reste", vis == true)
      r.mailWait = nil; ns._MailIconSync()
      check("plus rien : elle repart", vis == false and ns.db.mailProbe.want == false)
      rawset(box, "GetFrameLevel", kG); rawset(box, "SetFrameLevel", kS2); rawset(Minimap, "GetFrameLevel", kMG)
    end
    -- (30/12/2026, deuxième capture : la lettre du jeu est dite montrée mais on ne la voit pas) notre propre lettre
    do
      unread = false
      -- (« exactement la même que celle du jeu officiel », « au même endroit que si c'était la vraie »)
      local kTex = C_Texture
      local atlasSet = {}
      C_Texture = { GetAtlasInfo = function(n) if n == "UI-HUD-Minimap-Mail-Up" or n == "jeu-lettre" then return { width = 19.5, height = 15 } end end }
      -- (en jeu, un cadre sans place rend nil)
      rawset(mail, "GetLeft", function() return nil end); rawset(mail, "GetTop", function() return nil end)
      r.mail = { [20559] = 12 }; ns._MailIconSync()
      local own = ns._MailOwnLetter
      check("place de la lettre du jeu inconnue : rien n'est posé, pas de lettre approchante", own ~= nil and not own:IsShown() and ns.db.mailProbe.ours == "place", ns.db.mailProbe.ours)
      rawset(mail, "GetLeft", function() return 1503 end); rawset(mail, "GetTop", function() return 1043 end)
      rawset(mail, "GetWidth", function() return 24 end); rawset(mail, "GetHeight", function() return 18 end)
      local pt
      local sp = own.SetPoint; rawset(own, "SetPoint", function(self, a2, rel, b2, x, y) pt = { a2, rel, b2, x, y }; return sp(self, a2, rel, b2, x, y) end)
      local size, tsize
      rawset(own, "SetSize", function(_, w, h) size = { w, h } end)
      rawset(own.t, "SetSize", function(_, w, h) tsize = { w, h } end)
      rawset(own.t, "SetAtlas", function(_, n) atlasSet[#atlasSet + 1] = n end)
      ns._MailIconSync()
      check("courrier lu à ramasser : notre lettre est posée", own:IsShown() and ns.db.mailProbe.ours == true)
      check("… dans le cadre même de la lettre du jeu, à sa taille", pt and pt[1] == "TOPLEFT" and pt[2] == mail and pt[3] == "TOPLEFT" and pt[4] == 0 and pt[5] == 0 and size[1] == 24 and size[2] == 18, size and size[1])
      check("… avec l'image officielle de la lettre, à sa taille", atlasSet[#atlasSet] == "UI-HUD-Minimap-Mail-Up" and tsize[1] == 19.5 and tsize[2] == 15, tostring(atlasSet[#atlasSet]))
      -- le dessin de la lettre du jeu est lisible : c'est lui qui est recopié, à sa taille et à sa place dans le cadre
      MiniMapMailIcon = { GetAtlas = function() return "jeu-lettre" end, GetWidth = function() return 21 end, GetHeight = function() return 16 end,
        GetLeft = function() return 1505 end, GetTop = function() return 1042 end, IsVisible = function() return false end, GetAlpha = function() return 1 end }
      local tp
      local tsp = own.t.SetPoint; rawset(own.t, "SetPoint", function(self, a2, rel, b2, x, y) tp = { a2, rel, b2, x, y }; return tsp(self, a2, rel, b2, x, y) end)
      ns._MailIconSync()
      check("dessin du jeu lisible : recopié tel quel, même taille, même place", atlasSet[#atlasSet] == "jeu-lettre" and tsize[1] == 21 and tsize[2] == 16 and tp[4] == 2 and tp[5] == -1, tostring(atlasSet[#atlasSet]))
      MiniMapMailIcon = nil
      C_Texture = { GetAtlasInfo = function() end }; ns._MailIconSync()
      check("image officielle introuvable : rien n'est posé", not own:IsShown() and ns.db.mailProbe.ours == "art", ns.db.mailProbe.ours)
      C_Texture = { GetAtlasInfo = function(n) if n == "UI-HUD-Minimap-Mail-Up" then return { width = 19.5, height = 15 } end end }; ns._MailIconSync()
      lines, setOwner = {}, 0; own._scripts.OnEnter(own)
      check("… avec la même infobulle « Courrier à ramasser »", lines[1] == "Courrier à ramasser" and table.concat(lines, "\n"):find("×12", 1, true) ~= nil, table.concat(lines, " / "))
      r.mail = nil; ns._MailIconSync()
      check("boîte vidée : notre lettre repart", not own:IsShown())
      r.mail = { [20559] = 12 }; ns:SetConfort("mailIconKeep", false)
      check("réglage coupé : pas de lettre", not own:IsShown())
      ns:SetConfort("mailIconKeep", true)
      check("réglage rallumé : de retour", own:IsShown())
      -- courrier non lu : la lettre du jeu suffit, sauf si son dessin n'est pas montré
      unread = true; MiniMapMailIcon = nil; ns._MailIconSync()
      check("non lu, dessin du jeu inconnu : on laisse faire le jeu", not own:IsShown())
      MiniMapMailIcon = { IsVisible = function() return true end, GetAlpha = function() return 1 end }; ns._MailIconSync()
      check("non lu, lettre du jeu bien dessinée : pas la nôtre en plus", not own:IsShown() and ns.db.mailProbe.icon == true)
      MiniMapMailIcon = { IsVisible = function() return true end, GetAlpha = function() return 0 end }; ns._MailIconSync()
      check("non lu, lettre du jeu transparente : la nôtre à sa place", own:IsShown() and own.unread == true and ns.db.mailProbe.icon == false)
      lines = {}; own._scripts.OnEnter(own)
      check("… son infobulle dit le courrier non lu", #lines >= 1 and lines[1] ~= "Courrier à ramasser", lines[1])
      MiniMapMailIcon = nil; unread = false; r.mail = nil; ns._MailIconSync()
      check("plus rien : cachée", not own:IsShown())
      C_Texture = kTex
      for _, k in ipairs({ "GetLeft", "GetTop", "GetWidth", "GetHeight" }) do rawset(mail, k, nil) end
    end
    HasNewMail = kH; r.mail = nil
    rawset(mail, "SetShown", nil); MinimapCluster.IndicatorFrame.Layout = nil
  end
  GameTooltip.AddLine, GameTooltip.AddDoubleLine, GameTooltip.Show, GameTooltip.IsOwned, GameTooltip.SetOwner = kA, kD, kS, kO, kW
  MinimapCluster = nil
end
print(fails == 0 and "VENTES EN ROUTE OK" or fails .. " échec(s)"); os.exit(fails == 0 and 0 or 1)
