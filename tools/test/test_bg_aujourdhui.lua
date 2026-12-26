-- Place prête : « Aujourd'hui » dit de quel champ de bataille il parle (26/12/2026, « je perds tout et ça met
-- victoire ? » : « 3 victoires sur 4 » comptait tous les champs de bataille, sous « Tes parties ici » du Goulet)
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, info) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and info ~= nil) and (" · " .. tostring(info)) or "")); if not ok then fails = fails + 1 end end
ns:SetConfort("bgStats", true)
local day = date("%Y-%m-%d")
ns.db.bgStats = ns.db.bgStats or {}
local function set(s) ns.db.bgStats[ns.charKey] = s end

-- Aucune partie aujourd'hui
set({ maps = {}, last = {}, days = {} })
local all, here = ns.BGToday(489)
check("aucune partie aujourd'hui : rien", all == nil and here == nil)

-- Le cas du joueur : trois victoires ailleurs, une défaite au Goulet (489) ; parties d'avant le compte par champ de bataille
set({ maps = {}, days = { [day] = { n = 4, w = 3, honor = 0 } }, last = {
  { map = 489, t = time(), won = false }, { map = 2997, t = time(), won = true }, { map = 2997, t = time(), won = true }, { map = 529, t = time(), won = true },
  { map = 489, t = time() - 3 * 86400, won = true } } })
all, here = ns.BGToday(489)
check("partout : 3 victoires sur 4", all and all.w == 3 and all.n == 4, all and (all.w .. "/" .. all.n))
check("au Goulet : 0 victoire sur 1 (la victoire d'il y a trois jours ne compte pas)", here and here.w == 0 and here.n == 1, here and (here.w .. "/" .. here.n))
local _, isl = ns.BGToday(2997)
check("aux Îles : 2 sur 2", isl and isl.w == 2 and isl.n == 2)
local _, none = ns.BGToday(30)
check("champ de bataille pas joué aujourd'hui : rien pour lui", none == nil)
local a2, h2 = ns.BGToday(nil)
check("sans champ de bataille : le total seul", a2 and a2.n == 4 and h2 == nil)

-- Le compte par champ de bataille, tenu à chaque partie finie, passe devant les dernières parties (qui n'en gardent que 20)
set({ maps = {}, last = {}, days = { [day] = { n = 5, w = 2, honor = 0, m = { [489] = { n = 3, w = 0 }, [529] = { n = 2, w = 2 } } } } })
all, here = ns.BGToday(489)
check("compte du jour par champ de bataille : 0 sur 3 au Goulet", here and here.n == 3 and here.w == 0 and all.n == 5)
-- (compte incomplet : parties du matin notées avant la mise à jour ; on relit les dernières parties)
set({ maps = {}, days = { [day] = { n = 3, w = 2, honor = 0, m = { [489] = { n = 1, w = 0 } } } },
  last = { { map = 489, t = time(), won = false }, { map = 529, t = time(), won = true }, { map = 529, t = time(), won = true } } })
_, here = ns.BGToday(529)
check("compte incomplet : les dernières parties le complètent", here and here.n == 2 and here.w == 2)

-- Une partie qui finit remplit le compte par champ de bataille
set({ maps = {}, last = {}, days = {} })
local IN, WIN = true, nil
local T = 1000
GetTime = function() return T end
IsInInstance = function() return IN, IN and "pvp" or "none" end
GetInstanceInfo = function() if IN then return "Goulet des Chanteguerres", "pvp", 0, "", 10, 0, false, 489 end return "Orgrimmar", "none", 0, "", 5, 0, false, 1 end
GetBattlefieldWinner = function() return WIN end
ns._BGLook()
T = T + 600; WIN = 1 -- (l'Alliance gagne : Drakotan, de la Horde, perd)
ns._BGOver()
IN = false; T = T + 30
ns._BGLook()
all, here = ns.BGToday(489)
local d = ns.db.bgStats[ns.charKey].days[day]
check("partie perdue notée : 0 victoire sur 1 ici, compte par champ de bataille tenu", all and all.n == 1 and all.w == 0 and here and here.n == 1 and here.w == 0 and d.m and d.m[489] and d.m[489].n == 1,
  all and (all.w .. "/" .. all.n))

-- Le bandeau sous la fenêtre du jeu : deux lignes qui disent chacune de quoi elles parlent
set({ maps = { [489] = { n = 9, w = 1, sec = 5400, honor = 0, hn = 0, pts = 0, pn = 0, name = "Goulet des Chanteguerres" } },
  days = { [day] = { n = 4, w = 3, honor = 0 } }, last = { { map = 489, t = time(), won = false }, { map = 2997, t = time(), won = true },
  { map = 2997, t = time(), won = true }, { map = 529, t = time(), won = true } } })
GetMaxBattlefieldID = function() return 1 end
GetBattlefieldStatus = function() return "confirm", "Goulet des Chanteguerres" end
GetBattlefieldPortExpiration = function() return 68 end
ns:SetConfort("bgLive", true); ns:SetConfort("bgReadyDialog", true)
local dlg = MockFrame.new("PVPReadyDialog"); dlg._shown = true
dlg.GetWidth = function() return 340 end
dlg.HookScript = function() end
PVPReadyDialog = dlg
ns._BGLive()
local strip = ns._BGReadyStrip()
local rows = {}
for _, l in ipairs(strip and strip.lines or {}) do if l:IsShown() then rows[l:GetText()] = l.v:GetText() end end
check("bandeau : « Aujourd'hui ici » dit 0 victoire sur 1", rows["Aujourd'hui ici"] == "0 victoire sur 1", rows["Aujourd'hui ici"])
check("bandeau : « Aujourd'hui, partout » dit 3 victoires sur 4", rows["Aujourd'hui, partout"] == "3 victoires sur 4", rows["Aujourd'hui, partout"])
check("bandeau : plus de « Aujourd'hui » tout court", rows["Aujourd'hui"] == nil)
-- (tout joué ici : une seule ligne)
set({ maps = { [489] = { n = 9, w = 1, sec = 5400, honor = 0, hn = 0, pts = 0, pn = 0, name = "Goulet des Chanteguerres" } },
  days = { [day] = { n = 1, w = 0, honor = 0 } }, last = { { map = 489, t = time(), won = false } } })
ns._BGLive()
rows = {}
for _, l in ipairs(strip.lines) do if l:IsShown() then rows[l:GetText()] = l.v:GetText() end end
check("tout joué ici : une seule ligne, « Aujourd'hui ici »", rows["Aujourd'hui ici"] == "0 victoire sur 1" and rows["Aujourd'hui, partout"] == nil)

if fails > 0 then print("ÉCHEC " .. fails .. " vérification(s)") os.exit(1) else print("OK aujourd'hui par champ de bataille") end
