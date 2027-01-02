-- Accès dits au groupe (02/01/2027) : un raid simulé, quarante joueurs qui ont chacun l'addon, sur une même horloge. Chacun
-- ouvre la vue, certains plusieurs fois ; un joueur arrive en cours de route ; un boss suspend les messages. À la fin,
-- chacun connaît tout le monde, et le nombre de messages reste petit.
math.randomseed(7)
local NOW, Q, seq, C, CUR, SENT, LOCK = 0, {}, 0, {}, nil, 0, false
local function after(d, f) local who = CUR; seq = seq + 1; Q[#Q + 1] = { NOW + math.max(0, d), seq, function() CUR = who; f() end } end
C_Timer = { After = after }
function GetTime() return NOW end
Enum = nil
local N = 0
function IsInGroup(cat) return cat == nil end
function IsInRaid() return true end
function GetNumGroupMembers() return N end
local function at(u) if u == "player" then return CUR end local i = tonumber((u:match("^raid(%d+)$"))); return C[i or 0] end
function UnitExists(u) local c = at(u); return c ~= nil and c.here end
function UnitName(u) local c = at(u); if c and c.here then return c.name, c.sur end end
function UnitClass() return "Mage", "MAGE" end
function UnitLevel() return 60 end
function UnitIsUnit(a, b) return at(a) == at(b) end
function CreateFrame() local f = { RegisterEvent = function() end, SetScript = function(s, _, fn) s.fn = fn end }; CUR.frame = f; return f end
C_ChatInfo = { RegisterAddonMessagePrefix = function() return true end, SendAddonMessage = function(p, t, ch)
  if LOCK then return 11 end
  assert(#t < 255 and ch == "RAID"); SENT = SENT + 1
  local from = CUR.name .. " " .. CUR.sur .. "-"
  for _, c in ipairs(C) do if c.here then seq = seq + 1; Q[#Q + 1] = { NOW + 0.05, seq, function() CUR = c; c.frame.fn(c.frame, "CHAT_MSG_ADDON", p, t, ch, from) end } end end
  return 0 end }
local function run(till)
  while true do
    local b; for i, e in ipairs(Q) do if not b or e[1] < Q[b][1] or e[1] == Q[b][1] and e[2] < Q[b][2] then b = i end end
    if not b or Q[b][1] > till then NOW = till return end
    local e = table.remove(Q, b); NOW = e[1]; e[3]()
  end
end
local serial = 0
local function join(slot)
  serial = serial + 1
  local i = serial
  local c = { name = "Joueur" .. i, sur = "Nom" .. i, here = true, step = i % 14 }
  C[slot or #C + 1], N, CUR = c, N + 1, c
  local ns = { DeferModule = function(_, f) f() end, ConfortOn = function() return true end, MyChars = function() return {} end, GuildMe = function() return c.name end, charKey = "x",
    DetectAttunements = function() return { a = i % 2 == 0 }, { a = c.step } end, AttEncode = function(r) return (r.attAuto.a and "1" or "0") .. "~" .. r.attStep.a end,
    AttDecode = function(b) return { a = b == "1" } end, AttStepDecode = function(s) return { a = tonumber(s) } end, isStr = function(s) return type(s) == "string" end, ATTUNEMENTS = {}, ShowHub = function() end }
  c.ns = ns; assert(loadfile("FORGEVER/AccesGroupe.lua"))("FORGEVER", ns)
  for _, o in ipairs(C) do CUR = o; o.frame.fn(o.frame, "GROUP_ROSTER_UPDATE") end
  return c
end
local function look(c) CUR = c; c.ns.GroupAccessAsk() end
local fails = 0
local function check(l, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. l .. " · " .. tostring(why)); if not ok then fails = fails + 1 end end
local function known(c) CUR = c; local n = 0; for _, x in ipairs(c.ns.GroupAccess()) do local o; for _, p in ipairs(C) do if p.name .. " " .. p.sur == x.name then o = p end end; if x.me or x.att and x.attStep.a == o.step then n = n + 1 end end return n end
for _ = 1, 40 do join() end
run(5); check("personne ne regarde : aucun message", SENT == 0, SENT)
look(C[1]); run(30); check("un joueur regarde : une question, quarante réponses au plus, tous connus", SENT <= 41 and known(C[1]) == 40, SENT .. " messages, " .. known(C[1]) .. " connus")
SENT = 0; for i = 2, 40 do look(C[i]); run(NOW + 1) end; run(NOW + 30)
local all = true; for _, c in ipairs(C) do if known(c) ~= 40 then all = false end end
check("les trente-neuf autres regardent : presque rien de plus", SENT <= 10 and all, SENT .. " messages")
SENT = 0; C[5].step = 13; run(NOW + 70); look(C[9]); run(NOW + 30)
check("un accès avance : une question, une réponse", SENT == 2 and known(C[9]) == 40, SENT)
C[40].here = false; N = 39
SENT = 0; local new = join(40); look(C[1]); run(NOW + 30)
check("un joueur arrive pendant qu'on regarde : lui seul répond", SENT == 2 and known(C[1]) == 40, SENT)
SENT = 0; look(new); run(NOW + 70); look(new); run(NOW + 30)
check("il regarde à son tour : il connaît tout le monde", known(new) == 40 and SENT <= 42, SENT .. " messages, " .. known(new))
SENT, LOCK = 0, true; run(NOW + 70); C[3].step = 11; look(C[2]); run(NOW + 60); local held = SENT; LOCK = false; run(NOW + 40)
check("messages suspendus par un boss : repris après", held == 0 and SENT == 2 and known(C[2]) == 40, SENT)
run(NOW + 600); check("et rien ne tourne ensuite", #Q == 0, #Q)
if fails > 0 then error(fails .. " échec(s)") end
