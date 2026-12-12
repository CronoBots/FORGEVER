-- Notes des quêtes de donjon (où trouver l'objet, par où commencer…) → FORGEVER/InstNotesData.lua
--
-- Source : addon OneForAll - Forever (GPL-3.0-or-later), Data/Dungeons/*.lua (champ note de chaque quête) et
-- Locales/frFR.lua (leur traduction). Les notes françaises sont ensuite tournées à « tu » dans tools/i18n/notes_tu.txt
-- (une ligne « anglais => français ») quand la traduction de OneForAll vouvoie.
--
-- Usage, depuis la racine du dépôt : lua tools/gen_dungeon_notes.lua <OneForAll>
local OFA = assert(arg[1], "usage : lua tools/gen_dungeon_notes.lua <OneForAll>")
local FLT = { LOCALES = {}, DUNGEON_REGISTRY = {} }
assert(loadfile(OFA .. "/Locales/frFR.lua"))("OneForAll", FLT)
local FR = FLT.LOCALES.frFR()
-- Fichiers des donjons : la liste de l'addon (son .toc)
local toc = assert(io.open(OFA .. "/OneForAll.toc", "rb")):read("*a")
for path in toc:gmatch("(Data[\\/]Dungeons[\\/][^\r\n]+%.lua)") do
  assert(loadfile(OFA .. "/" .. path:gsub("\\", "/")))("OneForAll", FLT)
end
-- Nos tournures à « tu » (prioritaires sur la traduction de OneForAll)
local TU = {}
local f = io.open("tools/i18n/notes_tu.txt", "rb")
if f then
  for l in f:read("*a"):gmatch("[^\r\n]+") do
    local en, fr = l:match("^(.-) => (.+)$")
    if en then TU[en] = fr end
  end
  f:close()
end
local notes, n, miss = {}, 0, {}
for _, d in pairs(FLT.DUNGEON_REGISTRY) do
  for _, q in ipairs(d.quests or {}) do
    if q.id and type(q.note) == "string" and q.note ~= "" and not notes[q.id] then
      local fr = TU[q.note] or FR[q.note]
      if not fr then miss[#miss + 1] = q.note; fr = "" end
      notes[q.id] = { fr, q.note }
      n = n + 1
    end
  end
end
local ids = {}
for id in pairs(notes) do ids[#ids + 1] = id end
table.sort(ids)
local out = {}
for _, id in ipairs(ids) do out[#out + 1] = string.format("  [%d] = { %q, %q },", id, notes[id][1], notes[id][2]) end
local o = assert(io.open("FORGEVER/InstNotesData.lua", "wb"))
o:write("local ADDON, ns = ...\n\n",
  "-- Notes des quêtes de donjon : par où la commencer, où trouver ce qu'elle demande. { français, anglais }\n",
  "-- Source : addon OneForAll - Forever (GPL-3.0-or-later), Data/Dungeons et sa traduction française.\n",
  "-- Généré par tools/gen_dungeon_notes.lua. Ne pas modifier à la main.\n",
  "ns.INST_NOTES = {\n", table.concat(out, "\n"), "\n}\n")
o:close()
for _, m in ipairs(miss) do print("sans traduction : " .. m) end
print(n .. " notes")
