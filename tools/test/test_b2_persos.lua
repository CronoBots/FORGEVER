-- Lot B2 : page Personnages. Rang de chaque métier, « Zzz » (en repos), recharge prête, liste de souhaits d'un autre
-- personnage (vue et modifiée), « Planifier comme ce personnage » (ses améliorations, sa liste, l'hôtel des ventes pour lui).
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test", surname = "Nom" }
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
function IsResting() return false end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()
local notices = {}
ns.Notice = function(t) notices[#notices + 1] = tostring(t) end
local function find(pred) for _, d in ipairs(WFOHubFrame.list) do if pred(d) then return d end end end

-- Un autre personnage : mage alchimiste, en repos à sa dernière connexion, transmutation prête
local ALT = "Alt Nom-"
ns.db.chars[ALT] = { class = "MAGE", level = 60, spec = "Feu", ilvl = 55, pct = 70, t = time() - 86400 }
ns.db.charMore = ns.db.charMore or {}
ns.db.charMore[ALT] = { level = 60, resting = true, t = time() - 3600, zone = "Orgrimmar", reps = {}, gear = {} }
ns:MyChars()["Alt Nom"] = { class = "MAGE", level = 60, profs = { { n = "Alchimie", r = 300, m = 300 }, { n = "Herboristerie", r = 285, m = 300 } } }
ns.AllCooldowns = function() return { { who = "Alt Nom", mine = true, key = "tr", e = time() - 10, label = "[Transmutation : arcanite]" },
  { who = "Alt Nom", mine = true, key = "mc", e = time() + 3600, label = "[Étoffe lunaire]" } } end
ns:ShowHub("chars")
local hub = WFOHubFrame
local alt = find(function(d) return d.key == "char:" .. ALT end)
check("métiers et leur rang", alt and alt.ch.facts[2][2]:find("Alchimie 300", 1, true) and alt.ch.facts[2][2]:find("Herboristerie 285", 1, true), alt and alt.ch.facts[2][2])
check("Zzz : en repos à sa dernière connexion", alt and alt.ch.foot:find("Zzz", 1, true), alt and alt.ch.foot)
check("recharge prête : la prochaine chose à faire", alt and alt.ch.task.kind == "cd" and alt.ready == 1, alt and alt.ch.task.kind)
local tips = alt and alt.tipLines and table.concat(alt.tipLines, " / ") or ""
check("infobulle : repos et recharge prête (pas celle qui attend)", tips:find("Transmutation : arcanite", 1, true) and tips:find("repos", 1, true) and not tips:find("Étoffe lunaire", 1, true), tips)
local me = find(function(d) return d.key == "char:" .. ns.charKey end)
check("toi, hors auberge : pas de Zzz", me and not me.ch.foot:find("Zzz", 1, true))
ns.db.charMore[ALT].resting = false; ns:ShowHub("chars")
alt = find(function(d) return d.key == "char:" .. ALT end)
check("plus en repos : plus de Zzz", not alt.ch.foot:find("Zzz", 1, true))

-- Sa liste de souhaits : vue et modifiée depuis la page
ns:Wishlist()[19019] = true
ns:Wishlist(ALT)[16914] = true
ns.PlanAs(ALT, "wish")
check("liste de l'autre personnage : ses objets, pas les tiens", find(function(d) return d.id == 16914 end) and not find(function(d) return d.id == 19019 end))
check("titre : sa liste", hub.pageSub:GetText():find("Alt Nom", 1, true), hub.pageSub:GetText())
local row = find(function(d) return d.id == 16914 end)
hub.rows = hub.rows or {}
-- clic droit (comme sur une ligne de la fenêtre) : retiré de SA liste
ns:ToggleWish(16914, ns:PlanForKey())
check("clic droit : retiré de sa liste, la tienne intacte", not ns:Wishlist(ALT)[16914] and ns:Wishlist()[19019] == true)
check("un mot à l'écran avec son nom", notices[#notices] and notices[#notices]:find("Alt Nom", 1, true), notices[#notices])
ns:ToggleWish(16915, ns:PlanForKey())
check("ajout dans sa liste depuis une autre page", ns:Wishlist(ALT)[16915] == true and not ns:Wishlist()[16915])
check("étoiles de la fenêtre : sa liste", ns:HubWishlist()[16915] == true and not ns:HubWishlist()[19019])
-- Revenir à toi
local tb = hub.toolButtons
ns.PlanAs(nil, "wish")
check("retour à toi : ta liste", find(function(d) return d.id == 19019 end) and not find(function(d) return d.id == 16915 end))
check("plus de planification", ns:PlanForKey() == nil and ns:HubWishlist()[19019] == true)

-- Planifier comme ce personnage (menu du clic droit)
ns.PlanAs(ALT, "upgrades")
check("planifier : améliorations de sa classe", hub.page == "upgrades" and hub.topClass == "MAGE", hub.topClass)
ns:ShowHub("chars")
alt = find(function(d) return d.key == "char:" .. ALT end)
check("planifié : marqué dans la liste", alt.ch.foot:find("planifié", 1, true) and alt.planned, alt.ch.foot)
ns.PlanAs(nil, "chars")
check("arrêter : de nouveau pour toi", ns:PlanForKey() == nil and rawget(hub, "topClass") == nil and not hub.ahFor, tostring(ns:PlanForKey()) .. "|" .. tostring(rawget(hub, "topClass")) .. "|" .. tostring(hub.ahFor))
-- Un personnage oublié : plus de planification pour lui
ns.PlanAs(ALT, "wish"); ns.db.chars[ALT] = nil
check("personnage oublié : la fenêtre revient à toi", ns:PlanForKey() == nil)

print(fails == 0 and "PERSOS B2 OK" or (fails .. " échec(s)"))
if fails > 0 then os.exit(1) end
