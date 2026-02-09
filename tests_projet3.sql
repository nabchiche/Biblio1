
-- Projet n°3 — Chaîne de bibliothèques interconnectées
-- Test

DO $$ BEGIN RAISE NOTICE '===== DÉBUT TESTS PROJET 3 ====='; END $$;

-- T1 : UNIQUE email abonné (doit ÉCHOUER sur doublon) -> OK si erreur capturée
DO $$
BEGIN
  INSERT INTO abonne(nom, prenom, email, statut_compte, id_profil)
  VALUES ('TEST','EMAIL','samy@example.com','ACTIF',1);
  RAISE NOTICE 'T1 KO: doublon email accepté (UNIQUE manquant)';
EXCEPTION WHEN unique_violation THEN
  RAISE NOTICE 'T1 OK: doublon email refusé (UNIQUE)';
END $$;

-- T2 : CHECK transfert origine != destination (doit ÉCHOUER) -> OK si erreur capturée
DO $$
BEGIN
  INSERT INTO transfert(date_envoi, statut_transfert, id_ex, id_bib_origine, id_bib_dest)
  VALUES (CURRENT_DATE, 'CREE', 1, 1, 1);
  RAISE NOTICE 'T2 KO: transfert origine=destination accepté (CHECK manquant)';
EXCEPTION WHEN check_violation THEN
  RAISE NOTICE 'T2 OK: transfert origine=destination refusé (CHECK)';
END $$;

-- T3 : CHECK reservation position_file >= 1 (doit ÉCHOUER) -> OK si erreur capturée
DO $$
BEGIN
  INSERT INTO reservation(date_reservation, date_expiration, position_file, statut_reservation, id_ab, isbn, id_ex)
  VALUES (CURRENT_DATE, CURRENT_DATE + 1, 0, 'EN_ATTENTE', 1, '978-0000000002', NULL);
  RAISE NOTICE 'T3 KO: position_file=0 acceptée (CHECK manquant)';
EXCEPTION WHEN check_violation THEN
  RAISE NOTICE 'T3 OK: position_file=0 refusée (CHECK)';
END $$;

-- T4 : CHECK prêt date_retour_prevue >= date_debut (doit ÉCHOUER) -> OK si erreur capturée
DO $$
BEGIN
  INSERT INTO pret(date_debut, date_retour_prevue, statut_pret, id_ab, id_ex)
  VALUES (CURRENT_DATE, CURRENT_DATE - 1, 'EN_COURS', 1, 2);
  RAISE NOTICE 'T4 KO: date_retour_prevue < date_debut acceptée (CHECK manquant)';
EXCEPTION WHEN check_violation THEN
  RAISE NOTICE 'T4 OK: incohérence de dates prêt refusée (CHECK)';
END $$;

-- T5 : CHECK transfert date_reception >= date_envoi (doit ÉCHOUER) -> OK si erreur capturée
DO $$
BEGIN
  INSERT INTO transfert(date_envoi, date_reception, statut_transfert, id_ex, id_bib_origine, id_bib_dest)
  VALUES (CURRENT_DATE, CURRENT_DATE - 1, 'RECU', 2, 1, 2);
  RAISE NOTICE 'T5 KO: date_reception < date_envoi acceptée (CHECK manquant)';
EXCEPTION WHEN check_violation THEN
  RAISE NOTICE 'T5 OK: incohérence de dates transfert refusée (CHECK)';
END $$;

-- T6 : CHECK réservation AFFECTEE => id_ex non NULL (doit ÉCHOUER) -> OK si erreur capturée
DO $$
BEGIN
  INSERT INTO reservation(date_reservation, date_expiration, position_file, statut_reservation, id_ab, isbn, id_ex)
  VALUES (CURRENT_DATE, CURRENT_DATE + 7, 1, 'AFFECTEE', 1, '978-0000000002', NULL);
  RAISE NOTICE 'T6 KO: réservation AFFECTEE sans id_ex acceptée (CHECK manquant)';
EXCEPTION WHEN check_violation THEN
  RAISE NOTICE 'T6 OK: réservation AFFECTEE sans id_ex refusée (CHECK)';
END $$;

-- T7 : 1 seul prêt EN_COURS par exemplaire (index unique partiel) -> doit ÉCHOUER
DO $$
BEGIN
  INSERT INTO pret(date_debut, date_retour_prevue, statut_pret, id_ab, id_ex)
  VALUES (CURRENT_DATE, CURRENT_DATE + 10, 'EN_COURS', 2, 1);
  RAISE NOTICE 'T7 KO: 2 prêts EN_COURS pour le même exemplaire acceptés (index partiel manquant)';
EXCEPTION WHEN unique_violation THEN
  RAISE NOTICE 'T7 OK: 2 prêts EN_COURS refusés (index unique partiel)';
END $$;

-- T8 : Q1 (transférables) doit retourner au moins 1 ligne pour abonné=1, bib_dest=2
DO $$
DECLARE n INT;
BEGIN
  WITH ab AS (
    SELECT a.id_ab, a.statut_compte, p.max_prets
    FROM abonne a JOIN profil p ON p.id_profil=a.id_profil
    WHERE a.id_ab = 1
  ),
  nb_prets AS (
    SELECT id_ab, COUNT(*) AS nb FROM pret
    WHERE id_ab=1 AND statut_pret='EN_COURS' GROUP BY id_ab
  )
  SELECT COUNT(*) INTO n
  FROM exemplaire e
  JOIN ouvrage o ON o.isbn=e.isbn
  JOIN ab ON ab.id_ab=1
  LEFT JOIN nb_prets np ON np.id_ab=ab.id_ab
  WHERE ab.statut_compte='ACTIF'
    AND COALESCE(np.nb,0) < ab.max_prets
    AND e.statut='DISPONIBLE'
    AND e.interne=FALSE
    AND e.id_bib <> 2;

  IF n > 0 THEN
    RAISE NOTICE 'T8 OK: Q1 retourne % lignes (attendu > 0)', n;
  ELSE
    RAISE NOTICE 'T8 KO: Q1 retourne 0 ligne (données de test insuffisantes)';
  END IF;
END $$;

-- T9 : Q3 transferts + délais : doit retourner au moins 1 ligne
DO $$
DECLARE n INT;
BEGIN
  SELECT COUNT(*) INTO n
  FROM (
    SELECT e.isbn
    FROM transfert t
    JOIN exemplaire e ON e.id_ex=t.id_ex
    WHERE t.statut_transfert='RECU' AND t.date_reception IS NOT NULL
    GROUP BY e.isbn
  ) s;

  IF n > 0 THEN
    RAISE NOTICE 'T9 OK: Q3 retourne % ISBN transférés', n;
  ELSE
    RAISE NOTICE 'T9 KO: Q3 retourne 0 (pas de transferts RECU)';
  END IF;
END $$;

-- T10 : Q4 retards : doit retourner au moins 1 abonné en retard
DO $$
DECLARE n INT;
BEGIN
  SELECT COUNT(*) INTO n
  FROM (
    SELECT a.id_ab
    FROM abonne a
    JOIN pret p ON p.id_ab=a.id_ab
    GROUP BY a.id_ab
    HAVING COUNT(*) FILTER (
      WHERE COALESCE(p.date_retour_effective, CURRENT_DATE) > p.date_retour_prevue
        AND p.statut_pret IN ('EN_COURS','RETOURNE')
    ) > 0
  ) s;

  IF n > 0 THEN
    RAISE NOTICE 'T10 OK: Q4 détecte % abonnés en retard', n;
  ELSE
    RAISE NOTICE 'T10 KO: Q4 ne détecte aucun retard (données insuffisantes)';
  END IF;
END $$;

-- T11 : Q5 : événements futurs + abonnés similaires : doit retourner au moins 1 ligne
DO $$
DECLARE n INT;
BEGIN
  WITH prochains AS (
    SELECT id_ev, type_ev FROM evenement
    WHERE id_bib=1 AND date_ev >= NOW()
  ),
  ab_similaires AS (
    SELECT DISTINCT pa.id_ab, e2.type_ev
    FROM participe pa JOIN evenement e2 ON e2.id_ev=pa.id_ev
    WHERE pa.presence=TRUE
  )
  SELECT COUNT(*) INTO n
  FROM prochains pr JOIN ab_similaires s ON s.type_ev=pr.type_ev;

  IF n > 0 THEN
    RAISE NOTICE 'T11 OK: Q5 retourne % associations', n;
  ELSE
    RAISE NOTICE 'T11 KO: Q5 retourne 0 (données insuffisantes)';
  END IF;
END $$;

-- T12 : Q6 popularité par ville (Nice) : doit retourner au moins 1 ligne
DO $$
DECLARE n INT;
BEGIN
  SELECT COUNT(*) INTO n
  FROM (
    SELECT o.isbn
    FROM pret p
    JOIN exemplaire e ON e.id_ex=p.id_ex
    JOIN bibliotheque b ON b.id_bib=e.id_bib
    JOIN ouvrage o ON o.isbn=e.isbn
    WHERE b.ville='Nice' AND p.statut_pret IN ('EN_COURS','RETOURNE')
    GROUP BY o.isbn
  ) s;

  IF n > 0 THEN
    RAISE NOTICE 'T12 OK: Q6 retourne % ISBN pour Nice', n;
  ELSE
    RAISE NOTICE 'T12 KO: Q6 retourne 0 pour Nice (données insuffisantes)';
  END IF;
END $$;

DO $$ BEGIN RAISE NOTICE '===== FIN TESTS PROJET 3 ====='; END $$;
