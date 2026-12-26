-- Module de FORGEVER : sa table à lui renvoie à celle de FORGEVER (FORGEVER_NS, Data.lua). Un fichier qui commence par
-- « local _, ns = ... » (fichiers de données régénérés par tools/) lit et écrit donc dans la table de FORGEVER.
local _, own = ...
if type(own) == "table" and FORGEVER_NS then setmetatable(own, { __index = FORGEVER_NS, __newindex = FORGEVER_NS }) end
