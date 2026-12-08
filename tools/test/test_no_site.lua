-- Site compagnon fermé (3.9.3) : plus d'export à coller, plus de code de guilde, plus rien écrit pour le
-- synchroniseur ; la sauvegarde d'une version d'avant est nettoyée. Les prix des marchands restent (l'addon s'en sert).
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
-- Sauvegarde d'une version d'avant : exports pour le synchroniseur, code de guilde, prix des marchands
WFO_DB = {
  syncChars = { ["Drakotan Hurlesang"] = "WFO2|HUNTER|ancien" },
  syncGuild = "WFOG2|ancien", syncGuildKey = "WFOK1|ancien", syncBank = "WFOB1|ancien",
  syncAH = "WFOA1|ancien", syncInv = "WFOI1", syncAt = 1, syncItems = { [13404] = "Masque~58~0" }, syncItemsN = 1,
  syncScanV = 1,
  syncVendor = { [2321] = "100~~" },
  guild = { ["Les Forever@Hurlesang"] = { members = {}, events = {}, officerRank = 1, gkey = { t = 1, m = "abcdefghij", hist = {} } } },
  optsV = 8,
}
ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local db = ns.db

-- 1) Sauvegarde nettoyée, sauf les prix des marchands
local left = {}
for _, k in ipairs({ "syncChars", "syncGuild", "syncGuildKey", "syncBank", "syncAH", "syncInv", "syncAt", "syncItems",
    "syncItemsN", "syncScanV" }) do if db[k] ~= nil then left[#left + 1] = k end end
check("exports pour le synchroniseur effacés" .. (#left > 0 and (" (encore : " .. table.concat(left, ", ") .. ")") or ""), #left == 0)
check("code de guilde effacé, fiches de guilde gardées", db.guild["Les Forever@Hurlesang"].gkey == nil
  and db.guild["Les Forever@Hurlesang"].members ~= nil)
check("prix des marchands gardés (fabrication)", db.syncVendor[2321] == "100~~" and ns:VendorPrice(2321) == 100)

-- 2) Plus aucun code pour le site
check("plus d'export à coller ni d'écriture pour le synchroniseur", ns.ShowExport == nil and ns.BuildExportString == nil
  and ns.WriteSync == nil and ns.NoteItem == nil and ns.StartItemNameScan == nil and ns.SyncAHString == nil
  and ns.SyncInvString == nil and ns.GuildExport == nil and ns.GuildBankExport == nil)
check("plus de code de guilde", ns.GuildKeyLine == nil and ns.GuildKeyInit == nil and ns.GuildKeyMessage == nil
  and ns.GuildKeyResend == nil)
check("fenêtre de texte à copier gardée (Pawn, liens)", type(ns.ShowText) == "function" and type(ns.ShowItemLinks) == "function"
  and type(ns.ScanMerchant) == "function")
FireEvent("PLAYER_LOGOUT")
check("déconnexion : rien d'écrit pour le site", db.syncChars == nil and db.syncGuild == nil and db.syncAH == nil)

-- 3) Interface : plus de bouton ni de commande « Exporter »
ns:ShowHub("home")
local labels = {}
for _, b in ipairs(WFOHubFrame.footerButtons) do labels[#labels + 1] = b.text and b.text._text or "?" end
print("  pied de fenêtre :", table.concat(labels, " · "))
check("pied de fenêtre : plus de bouton « Exporter »", not table.concat(labels, "|"):find("Exporter", 1, true) and #labels == 3)
CHAT = {}
local ok = pcall(SlashCmdList.WFOPTIMIZER, "export")
check("/wfo export : pas d'erreur, pas de fenêtre d'export", ok and not (WFOExportFrame and WFOExportFrame:IsShown()))
local help = {}
CHAT = {}
pcall(SlashCmdList.WFOPTIMIZER, "aide")
for _, l in ipairs(CHAT) do help[#help + 1] = tostring(l) end
check("aide : plus de /wfo export", #help > 5 and not table.concat(help, "\n"):find("wfo export", 1, true))
local files = {}
for _, f in ipairs({ "WowForeverOptimizer/Main.lua", "WowForeverOptimizer/Hub.lua", "WowForeverOptimizer/Export.lua",
    "WowForeverOptimizer/GuildBank.lua", "WowForeverOptimizer_Perso/UI.lua", "WowForeverOptimizer_Perso/AHTab.lua",
    "WowForeverOptimizer_Perso/Tooltip.lua" }) do
  local src = io.open(f, "r"):read("a")
  for _, p in ipairs({ "sur le site", "vers le site", "au site", "pour le site", "synchroniseur" }) do
    if src:find(p, 1, true) then files[#files + 1] = f .. " (" .. p .. ")" end
  end
end
check("textes : plus de renvoi au site" .. (#files > 0 and (" : " .. table.concat(files, ", ")) or ""), #files == 0)

-- 4) Message « code de guilde » d'une version précédente : ignoré sans erreur
local okY = pcall(ns.OnGuildMessage, ns, "WFOG", "1~Y~" .. os.time() .. "^abcdefghij", "GUILD", "Garrosh-Hurlesang")
local okZ = pcall(ns.OnGuildMessage, ns, "WFOG", "1~Z~" .. os.time() .. "^abcdefghij", "OFFICER", "Garrosh-Hurlesang")
check("ancien code de guilde reçu : ignoré", okY and okZ and db.guild["Les Forever@Hurlesang"].gkey == nil)

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("SITE RETIRÉ OK") end
