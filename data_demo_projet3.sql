-- Projet n°3 — Chaîne de bibliothèques interconnectées
-- Jeu de données minimal pour tester le schéma et les requêtes

BEGIN;

-- Bibliothèques
INSERT INTO bibliotheque(nom, adresse, ville) VALUES
  ('Bibliothèque Centre', '10 rue Victor Hugo', 'Nice'),
  ('Bibliothèque Nord',   '5 avenue Jean Médecin', 'Nice'),
  ('Bibliothèque Sud',    '2 boulevard Gambetta', 'Cannes');

-- Profils
INSERT INTO profil(libelle, max_prets, duree_pret_jours, duree_reservation_jours, tarif_retard_jour, plafond_retard, delai_blocage_jours) VALUES
  ('ETUDIANT', 5, 21, 7, 0.50, 20.00, 30),
  ('ADULTE',   8, 28, 10, 0.80, 30.00, 20),
  ('SENIOR',   10, 35, 14, 0.30, 15.00, 45);

-- Abonnés
INSERT INTO abonne(nom, prenom, email, statut_compte, id_profil) VALUES
  ('ERRIADI', 'Samy', 'samy@example.com', 'ACTIF',   1),
  ('SKINNER',  'Eliot','eliot@example.com','ACTIF',   2),
  ('BARATLIE',  'Ezedine','ezedine@example.com','ACTIF',1),
  ('MABROUKI',   'Othmane','othmane@example.com','ACTIF',3);

-- Ouvrages
INSERT INTO ouvrage(isbn, titre, auteur, editeur, annee_pub, categorie) VALUES
  ('978-0000000001', 'PostgreSQL pratique', 'A. Martin', 'TechPress', 2022, 'Informatique'),
  ('978-0000000002', 'Conception BD', 'S. Durand', 'TechPress', 2020, 'Informatique'),
  ('978-0000000003', 'Histoire de Nice', 'L. Rossi', 'AzurEdit', 2018, 'Histoire'),
  ('978-0000000004', 'Romans du Sud', 'C. Morel', 'Lettres', 2019, 'Roman'),
  ('978-0000000005', 'Expo & Art', 'P. Klein', 'Culture', 2021, 'Art');

-- Exemplaires (répartis dans les bibliothèques)
INSERT INTO exemplaire(etat_physique, statut, emplacement, date_acquisition, interne, id_bib, isbn) VALUES
  ('BON','DISPONIBLE','R1-A1', '2023-01-10', FALSE, 1, '978-0000000001'),
  ('BON','DISPONIBLE','R1-A2', '2023-02-11', FALSE, 1, '978-0000000002'),
  ('MOYEN','DISPONIBLE','R2-B1','2022-09-05', FALSE, 2, '978-0000000002'),
  ('BON','DISPONIBLE','R2-B2', '2021-05-20', FALSE, 2, '978-0000000003'),
  ('BON','DISPONIBLE','R3-C1', '2020-03-14', FALSE, 3, '978-0000000003'),
  ('BON','DISPONIBLE','R3-C2', '2024-06-01', TRUE,  3, '978-0000000004'), -- interne (non transférable)
  ('BON','DISPONIBLE','R1-A3', '2024-01-15', FALSE, 1, '978-0000000005');

-- Prêts : 1 prêt en cours + 2 historiques retournés
INSERT INTO pret(date_debut, date_retour_prevue, date_retour_effective, statut_pret, id_ab, id_ex) VALUES
  ('2026-01-15','2026-02-05', NULL,        'EN_COURS', 1, 1),
  ('2025-12-01','2025-12-20', '2025-12-18','RETOURNE', 2, 2),
  ('2025-11-01','2025-11-20', '2025-11-28','RETOURNE', 2, 4);

-- Cohérence de démo : marquer l’exemplaire 1 en prêt
UPDATE exemplaire SET statut='EN_PRET' WHERE id_ex = 1;

-- Réservation : Ezedine réserve "Conception BD" (isbn ...0002), en attente, sans exemplaire affecté
INSERT INTO reservation(date_reservation, date_expiration, position_file, statut_reservation, id_ab, isbn, id_ex) VALUES
  ('2026-02-01','2026-02-08', 1, 'EN_ATTENTE', 3, '978-0000000002', NULL);

-- Transferts (reçus) pour statistiques
INSERT INTO transfert(date_envoi, date_reception, statut_transfert, id_ex, id_bib_origine, id_bib_dest) VALUES
  ('2025-12-10','2025-12-13','RECU', 5, 3, 1),
  ('2025-12-20','2025-12-28','RECU', 3, 2, 3);

-- Événements
INSERT INTO evenement(titre_ev, date_ev, type_ev, description, id_bib) VALUES
  ('Conférence SQL', '2026-02-10 18:00', 'conference', 'Bonnes pratiques SQL', 1),
  ('Exposition Art', '2026-03-05 14:00', 'exposition', 'Art moderne', 1),
  ('Conférence Histoire', '2026-02-12 19:00', 'conference', 'Histoire locale', 3);

-- Participations (historique)
INSERT INTO participe(id_ab, id_ev, date_participation, presence) VALUES
  (2, 3, '2025-10-10 19:00', TRUE),
  (1, 3, '2025-10-10 19:00', TRUE),
  (4, 2, '2025-09-01 14:00', TRUE);

-- Pénalité liée au prêt en retard (cible par des champs stables)
INSERT INTO penalite(type_pen, date_pen, motif, statut_pen, montant, id_pret, id_ab)
SELECT
  'RETARD', '2025-11-29', 'Retour tardif', 'DUE', 6.40, p.id_pret, p.id_ab
FROM pret p
WHERE p.id_ab = 2 AND p.id_ex = 4 AND p.date_debut = '2025-11-01'
LIMIT 1;

INSERT INTO pret(date_debut, date_retour_prevue, date_retour_effective, statut_pret, id_ab, id_ex)
VALUES ('2026-01-10','2026-01-30', '2026-01-29','RETOURNE', 3, 2);


COMMIT;
