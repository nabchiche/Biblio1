# Projet 3 — Chaîne de bibliothèques (PostgreSQL)

Ce projet fournit des scripts SQL reproductibles (sans dump) pour créer la base, charger des données de démo, exécuter des tests et lancer les requêtes Q1→Q7.

## Exécution complète (reset + vérification)
Dans un terminal, depuis le dossier contenant les fichiers :

dropdb projet3; createdb projet3
psql -d projet3 -f creation_base_projet3.sql
psql -d projet3 -f data_demo_projet3.sql
psql -d projet3 -f tests_projet3.sql
psql -d projet3 -f queries_projet3.sql

## Q2 — Intégration (script séparé)
Le script `q2_integration.sql` exécute la transaction d’intégration d’une nouvelle bibliothèque et l’attribution de ressources (INSERT). À lancer seulement si besoin :

psql -d projet3 -f q2_integration.sql

À la fin :
- `tests_projet3.sql` affiche des messages OK/KO.
- `queries_projet3.sql` affiche les résultats des requêtes.
Pré-requis : serveur PostgreSQL démarré et commande `psql` disponible.
