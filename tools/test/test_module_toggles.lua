-- Tout se désactive : modules « Mon personnage » et « Guilde » (Réglages › Modules), onglet de l'hôtel des ventes,
-- partage de la banque de guilde, partage de ta fiche (retirée chez les autres), messages de spé
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local function clean(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function sentKinds()
  local k = {}
  for _, m in ipairs(SENT) do local kind = m[2]:match("^%d+~M~%d+~1~%d+~(%a)~") or m[2]:match("^%d+~(%a)~"); if kind then k[kind] = (k[kind] or 0) + 1 end end
  return k
end

-- 1) Nouveaux réglages : activés par défaut, chacun dans sa partie
for _, k in ipairs({ "ahTab", "guildBankShare", "recordShare", "specMessages" }) do
  check("« " .. k .. " » activé par défaut", ns.opts[k] == true)
end
ns:ShowHub("settings")
local function shown()
  local heads, keys = {}, {}
  for _, r in ipairs(WFOHubFrame.rows) do
    if r._shown and r.isHead then heads[#heads + 1] = clean(r.head._text) end
    if r._shown and not r.isHead and r.data and r.data.key then keys[r.data.key] = r.data end
  end
  return table.concat(heads, " / "), keys
end
local heads, keys = shown()
print("  perso :", heads)
check("section « Modules » en tête, à la place de « Utilisation de l'addon »", heads:find("^Modules") ~= nil and not heads:find("Utilisation", 1, true))
check("deux modules activés : Mon personnage et Guilde", keys["module:perso"] and keys["module:perso"].toggle and keys["module:guild"] and keys["module:guild"].toggle)
check("côté personnage : onglet de l'HV et messages de spé", keys["opt:ahTab"] and keys["opt:specMessages"] and not keys["opt:recordShare"])
ns:ShowHub("settings:guild")
heads, keys = shown()
check("côté guilde : partage de la fiche et de la banque", keys["opt:recordShare"] and keys["opt:guildBankShare"] and not keys["opt:ahTab"])

-- 2) Modules : couper « Guilde » → « Mon personnage » seulement (au rechargement) ; jamais les deux coupés
ns:ShowHub("settings")
heads, keys = shown()
keys["module:guild"].onClick()
check("Guilde coupée : choix « Mon personnage »", ns.db.usageMode == "gear")
heads, keys = shown()
check("affiché coupé, appliqué au rechargement", keys["module:guild"].toggle == false and clean(keys["module:guild"].sub):find("rechargement", 1, true) ~= nil)
local printed = {}
local realPrint = ns.Print
ns.Print = function(m) printed[#printed + 1] = m end
keys["module:perso"].onClick()
ns.Print = realPrint
check("dernier module : refusé, avec un message", ns.db.usageMode == "gear" and #printed == 1 and printed[1]:find("au moins un module", 1, true) ~= nil)
heads, keys = shown()
keys["module:guild"].onClick()
check("Guilde réactivée : « Tout »", ns.db.usageMode == "all")
heads, keys = shown()
keys["module:perso"].onClick()
check("Mon personnage coupé : « Guilde seulement »", ns.db.usageMode == "guild")
heads, keys = shown()
keys["module:perso"].onClick()
check("de nouveau « Tout »", ns.db.usageMode == "all")

-- 3) Onglet de l'hôtel des ventes : caché quand le réglage est coupé, remontré ensuite
AuctionHouseFrame = MockFrame.new("AuctionHouseFrame"); AuctionHouseFrame._shown = true
ns:AttachAHTab()
check("onglet créé", WFOAuctionTab ~= nil)
ns.opts.ahTab = false; ns.OptionsChanged()
check("réglage coupé : onglet caché", WFOAuctionTab._shown == false)
ns.opts.ahTab = true; ns.OptionsChanged()
check("réglage rétabli : onglet remontré", WFOAuctionTab._shown == true)

-- 4) Banque de guilde : rien n'est envoyé si le partage est coupé
local b = ns:GBank()
b.contents["Banque de guilde"] = { items = { [2589] = 3 }, money = 7, t = time() }
local sent = {}
local realSend = ns._guildSend
ns._guildSend = function(k, p) sent[#sent + 1] = k end
ns.opts.guildBankShare = false
ns:GuildBankResend()
check("banque : rien envoyé, partage coupé", #sent == 0)
ns.opts.guildBankShare = true
ns:GuildBankResend()
check("banque : envoyée, partage activé", #sent >= 1 and sent[1] == "K")
ns._guildSend = realSend

-- 5) Ta fiche : coupée, plus de « P » ni de recettes, mais un retrait « U » ; rétablie, la fiche repart
for i = #SENT, 1, -1 do SENT[i] = nil end
ns:UpdateMyRecord(); ns:GuildBroadcastMe(0); RunTimers()
local k = sentKinds()
check("partage activé : ta fiche part (P)", (k.P or 0) >= 1 and not k.U)
local body -- une vraie fiche, pour fabriquer celles d'autres membres
-- (une fiche dépasse 250 caractères : elle part en morceaux « M », remis bout à bout)
local parts = {}
for _, m in ipairs(SENT) do
  local i, chunk = m[2]:match("^%d+~M~%d+~(%d+)~%d+~(.*)$")
  if i then parts[tonumber(i)] = chunk end
end
body = table.concat(parts):match("^P~(.*)$")
for i = #SENT, 1, -1 do SENT[i] = nil end
ns.opts.recordShare = false; ns.OptionsChanged(); RunTimers()
k = sentKinds()
check("partage coupé : retrait (U), aucune fiche ni recette", (k.U or 0) >= 1 and not k.P and not k.R)
local u
for _, m in ipairs(SENT) do if m[2]:find("~U~", 1, true) then u = m[2] end end
print("  retrait :", u)
check("retrait : heure et ton personnage", u and u:find("~U~%d+%^Drakotan") ~= nil)
for i = #SENT, 1, -1 do SENT[i] = nil end
ns:GuildBroadcastMe(0); RunTimers()
k = sentKinds()
check("partage coupé, équipement changé : rien ne part (ni fiche ni nouveau retrait)", not k.U and not k.P and not k.R)
for i = #SENT, 1, -1 do SENT[i] = nil end
ns:OnGuildMessage("WFOG", "1~Q~2^0^0", "GUILD", "Thrallia-Hurlesang"); RunTimers()
k = sentKinds()
check("partage coupé, un membre arrive : retrait renvoyé, pas de fiche", (k.U or 0) >= 1 and not k.P)
for i = #SENT, 1, -1 do SENT[i] = nil end
ns.opts.recordShare = true; ns.OptionsChanged(); RunTimers()
k = sentKinds()
check("partage rétabli : ta fiche repart", (k.P or 0) >= 1 and not k.U)

-- 6) Réception d'un retrait : ses fiches effacées, une ancienne copie transmise refusée, sa nouvelle fiche acceptée
local d = ns:GuildDB()
local function recordOf(name, t)
  local f = { strsplit("^", body) }
  f[1], f[2], f[9], f[13] = name, "MAGE", "", tostring(t)
  return table.concat(f, "^")
end
local tU = time()
d.members["Sansaddon-Hurlesang"] = { class = "MAGE", t = tU - 500, by = "Sansaddon-Hurlesang", seen = tU }
d.members["Petithrall-Hurlesang"] = { class = "WARRIOR", t = tU - 500, by = "Sansaddon-Hurlesang", main = "Sansaddon-Hurlesang", seen = tU }
d.members["Thrallia-Hurlesang"] = { class = "PRIEST", t = tU - 500, by = "Thrallia-Hurlesang", seen = tU }
ns:OnGuildMessage("WFOG", "1~U~" .. tU .. "^Sansaddon-Hurlesang,Petithrall-Hurlesang,Thrallia-Hurlesang", "GUILD", "Sansaddon-Hurlesang")
check("retrait reçu : ses fiches effacées (lui et son reroll)", d.members["Sansaddon-Hurlesang"] == nil and d.members["Petithrall-Hurlesang"] == nil)
check("retrait : jamais la fiche d'un autre joueur", d.members["Thrallia-Hurlesang"] ~= nil)
check("retrait noté", d.retracted and d.retracted["Sansaddon-Hurlesang"] == tU)
ns:OnGuildMessage("WFOG", "1~U~" .. (tU + 99999) .. "^Thrallia-Hurlesang", "GUILD", "Thrallia-Hurlesang")
check("retrait daté dans le futur : ignoré", d.members["Thrallia-Hurlesang"] ~= nil)
-- Copie transmise par un autre membre (le joueur est hors ligne) : plus ancienne que le retrait, refusée
ns:OnGuildMessage("WFOG", "1~V~Sansaddon-Hurlesang^" .. recordOf("Sansaddon-Hurlesang", tU - 100), "GUILD", "Thrallia-Hurlesang")
check("ancienne copie transmise : refusée", d.members["Sansaddon-Hurlesang"] == nil)
ns:OnGuildMessage("WFOG", "1~V~Sansaddon-Hurlesang^" .. recordOf("Sansaddon-Hurlesang", tU + 60), "GUILD", "Thrallia-Hurlesang")
check("fiche publiée après le retrait (transmise) : acceptée", d.members["Sansaddon-Hurlesang"] ~= nil)
d.members["Sansaddon-Hurlesang"] = nil
ns:OnGuildMessage("WFOG", "1~P~" .. recordOf("Sansaddon-Hurlesang", tU + 120), "GUILD", "Sansaddon-Hurlesang")
check("le joueur republie sa fiche : acceptée, retrait oublié", d.members["Sansaddon-Hurlesang"] ~= nil and d.retracted["Sansaddon-Hurlesang"] == nil)

-- 7) Messages de spé : coupés, aucun message automatique
local said = {}
ns.Print = function(m) said[#said + 1] = m end
ns.opts.specMessages = false
ns.db.specHint = {}
pcall(ns.SpecVariantHint, ns)
check("messages de spé coupés : rien dans la discussion", #said == 0)
ns.Print = realPrint
ns.opts.specMessages = true

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") else print("OK modules désactivables") end
