-- =========================================================
-- Projet n°3 — Chaîne de bibliothèques interconnectées
-- 02b_q2_integration_psql.sql (PostgreSQL / psql-ready)
-- Q2 : Intégration d’une nouvelle bibliothèque au réseau + attribution de ressources

\set ON_ERROR_STOP on
\pset pager off
\pset border 2

BEGIN;

WITH new_bib AS (
  INSERT INTO bibliotheque(nom, adresse, ville)
  VALUES ('Nouvelle Bib', '1 rue ...', 'Nice')
  RETURNING id_bib
),
ins_ouvrage AS (
  INSERT INTO ouvrage(isbn, titre, auteur, editeur, annee_pub, categorie)
  VALUES ('978-1234567890', 'Titre', 'Auteur', 'Editeur', 2020, 'Categorie')
  ON CONFLICT (isbn) DO NOTHING
  RETURNING isbn
)
INSERT INTO exemplaire(etat_physique, statut, emplacement, date_acquisition, interne, id_bib, isbn)
SELECT
  'BON', 'DISPONIBLE', 'R1-A2', CURRENT_DATE, FALSE,
  new_bib.id_bib,
  '978-1234567890'
FROM new_bib
RETURNING id_ex, id_bib, isbn;

COMMIT;
