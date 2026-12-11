-- Boss rares et donjon terminé (captures du 11/12/2026 : « Échine-de-pierre boss rare à différencier », puis « fini, les
-- loot encore affichés sont ceux des trash ? »). Étoile sur leur portrait, jamais comptés comme manquants ; une fois le
-- dernier boss vaincu, le butin des monstres et des rares jamais vus s'en va, et le temps s'arrête.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
local NOW, UNITS = 1000000, {}
time = function(t) return t and os.time(t) or NOW end
local realDate = date or os.date
date = function(f, t) return (realDate)(f, t or NOW) end
IsInInstance = function() return true, "party" end
GetRealZoneText = function() return "Stratholme" end
GetInstanceInfo = function() return "Stratholme", "party", 1 end
GetSubZoneText = function() return "" end
InCombatLockdown = function() return false end
UnitGUID = function(u) return UNITS[u] and ("Creature-0-0-0-0-" .. UNITS[u] .. "-0000") or nil end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local clean = function(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|A.-|a", "*")) end

-- La liste elle-même
check("rares : Échine-de-pierre, Chanteloge Forrestin, Johnson le mineur", ns.IsRareBoss(10809) and ns.IsRareBoss(10558) and ns.IsRareBoss(3586))
check("toujours là, malgré leur rang rare : VanCleef, Timmy, Urok", not (ns.IsRareBoss(639) or ns.IsRareBoss(10808) or ns.IsRareBoss(10584)))
check("numéro vide ou inconnu : jamais rare, jamais d'erreur", ns.IsRareBoss(nil) == false and ns.IsRareBoss(0) == false)

-- Un membre du groupe à qui tout sert : les objets des monstres et des boss apparaissent
ns.GroupMembersWithAddon = function() return { { name = "Que Voulez", rec = { class = "PRIEST", level = 60, gear = "" } } } end
ns.MemberUpgrade = function(_, rec, id) return 10 + id / 1e6, 5 end
ns.Notice = function() end
local st = ns._DungeonState
ns:UpdateDungeonWindow(); st.manual, st.wing = true, 2; ns:RefreshDungeonWindow(); RunTimers()
local win = WFODungeonFrame
local function count() return clean(win.count._text) end
local function head(npc) for _, h in ipairs(win.heads) do if h._shown and h.npc == npc then return h end end end
local function has(text) for _, b in ipairs(win.lines) do if b._shown and clean(b.text._text):find(text, 1, true) then return true end end return false end
local ENC = { [10809] = 2800, [10436] = 479, [10437] = 480, [10438] = 481, [10435] = 482, [10439] = 483, [10440] = 484, [11121] = 2795 }
local function dead(npc) FireEvent("ENCOUNTER_END", ENC[npc], "?", 1, 5, 1); RunTimers() end
local function from(npc) local n = 0; for _, b in ipairs(win.lines) do if b._shown and b.npc == npc and b.text._shown ~= false then n = n + 1 end end return n end
local rare = head(10809)
check("Stratholme, côté mort-vivant : sept boss, le rare à part", count() == "Boss 0 / 7", count())
check("l'étoile sur son portrait, pas sur les autres", rare and rare.rare._shown == true and head(10440).rare._shown == false)
local tip = {}
GameTooltip.AddLine = function(_, t) tip[#tip + 1] = t end
rare:GetScript("OnEnter")(rare)
check("son infobulle le dit", table.concat(tip, "\n"):find("Boss rare : il n'est pas toujours là.", 1, true), table.concat(tip, "/"))
check("objets des monstres : leur propre partie", has("Pour le groupe, sur les monstres") and has("Pour le groupe"))

-- Le rare vaincu s'ajoute
dead(10809); ns:RefreshDungeonWindow()
check("vaincu : en plus, les autres restent à faire", count() == "Boss 0 / 7 +1*", count())
st.killed[10809] = nil

-- Tous sauf le dernier : rien ne change ; puis le dernier
for _, n in ipairs({ 10436, 10437, 10438, 10435, 10439, 11121 }) do dead(n) end
NOW = NOW + 600; ns:RefreshDungeonWindow()
check("avant le boss de fin : butin des monstres encore là, temps en route", count() == "Boss 6 / 7" and has("Pour le groupe, sur les monstres") and not select(3, ns.RunText()), count())
dead(10440); ns:RefreshDungeonWindow()
check("boss de fin vaincu : tous les boss, sans le rare", count() == "Boss 7 / 7", count())
check("le temps s'arrête", select(3, ns.RunText()) == true)
local t0 = ns.RunText(); NOW = NOW + 300
check("et ne bouge plus", ns.RunText() == t0, ns.RunText())
check("plus de butin de monstres ni du rare absent", not has("sur les monstres") and from(0) == 0 and from(10809) == 0 and not has("Pour le groupe"))
check("une phrase le dit", has("Donjon terminé : plus rien pour toi ici."))
rare = head(10809)
check("le rare absent : grisé, sans coche", rare and rare.check._shown == false and rare.boss.absent == true)

-- L'autre côté, pas fait : intact
st.wing = 1; ns:RefreshDungeonWindow()
check("côté vivant : ses deux rares à part", count():find("^Boss 0 / %d+$") and head(10558) and head(10558).rare._shown and head(10393) and head(10393).rare._shown and has("sur les monstres"), count())
-- Dernier boss en premier (raccourci) : les boss encore debout gardent leur butin
st.killed = { [10812] = true }; ns:RefreshDungeonWindow()
check("boss sautés : leur butin reste, celui des monstres non", has("Pour le groupe") and not has("sur les monstres"))
local log = 0
for m in pairs(ns.db.errLog or {}) do log = log + 1; print("JOURNAL", m) end
check("aucune erreur notée", log == 0)
if fails > 0 then print("ÉCHEC " .. fails .. " vérification(s)") os.exit(1) else print("OK boss rares et donjon terminé") end
