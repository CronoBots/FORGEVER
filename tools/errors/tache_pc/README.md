# Correction des erreurs sur le PC, à l'ouverture de la session Windows

Modèles à installer **hors du dépôt**, dans `%LOCALAPPDATA%\FORGEVER-correction\` :
- `regles.md` : les règles de la tâche quotidienne d'origine (12/12/2026), seules les étapes 1 et 2 adaptées au PC ;
- `lancer.ps1` : un seul passage à la fois ; s'arrête si FORGEVER.lua n'a pas changé depuis le dernier passage réussi ;
  dépôt sur main et propre, sinon rien ; Claude avec une liste d'autorisations limitée ; résumé dans `resumes\`, journal
  dans `resumes.log`, notification Windows s'il y a du nouveau ou un échec ;
- `tache.xml` : Planificateur de tâches, à l'ouverture de session + 3 min, sans répétition, **créée désactivée**.

À faire avant d'activer : montrer la liste des autorisations à Vincent et attendre son accord ; vérifier la sortie de
veille (le déclencheur d'ouverture de session ne la voit pas : proposer un déclencheur sur l'événement
Power-Troubleshooter n° 1 du journal Système) ; puis désactiver la tâche quotidienne du cloud (12 h 37).
