
-- Projet n°3 — Chaîne de bibliothèques interconnectées

-- Q2 (intégration) est fournie dans un fichier séparé 02b_q2_integration_psql.sql pour éviter d’insérer à chaque exécution.

\set ON_ERROR_STOP on

-- Paramètres par défaut (peuvent être surchargés)
\if :{?id_ab}
\else
  \set id_ab 1
\endif

\if :{?id_bib_dest}
\else
  \set id_bib_dest 2
\endif

\if :{?id_bib}
\else
  \set id_bib 1
\endif

\if :{?ville}
\else
  -- NOTE psql : pour injecter une chaîne, on met des quotes dans la variable
  \set ville Nice
\endif

-- Affichage plus lisible
\pset pager off
\pset border 2

-- Q1. Ouvrages disponibles dans le réseau et transférables vers une bibliothèque donnée
--     pour un abonné spécifique
-- Paramètres psql : id_ab, id_bib_dest

\echo '--- Q1: Ouvrages transférables vers la bib ' :id_bib_dest ' pour l’abonné ' :id_ab ' ---'
WITH ab AS (
  SELECT a.id_ab, a.statut_compte, p.max_prets
  FROM abonne a
  JOIN profil p ON p.id_profil = a.id_profil
  WHERE a.id_ab = :'id_ab'
),
nb_prets AS (
  SELECT id_ab, COUNT(*) AS nb
  FROM pret
  WHERE id_ab = :'id_ab' AND statut_pret = 'EN_COURS'
  GROUP BY id_ab
)
SELECT
  o.isbn, o.titre, e.id_ex, e.id_bib AS bib_actuelle, e.emplacement
FROM exemplaire e
JOIN ouvrage o ON o.isbn = e.isbn
JOIN ab ON ab.id_ab = :'id_ab'
LEFT JOIN nb_prets np ON np.id_ab = ab.id_ab
WHERE ab.statut_compte = 'ACTIF'
  AND COALESCE(np.nb,0) < ab.max_prets
  AND e.statut = 'DISPONIBLE'
  AND e.interne = FALSE
  AND e.id_bib <> :'id_bib_dest'
ORDER BY o.titre, e.id_ex;

-- Q2. Intégration d’une nouvelle bibliothèque au réseau et attribution des ressources

\echo '--- Q2: voir fichier 02b_q2_integration_psql.sql (transaction d’intégration) ---'


-- Q3. Ouvrages fréquemment transférés entre bibliothèques et délais associés
\echo '--- Q3: Ouvrages fréquemment transférés + délai moyen ---'
SELECT
  e.isbn,
  o.titre,
  COUNT(*) AS nb_transferts,
  ROUND(AVG((t.date_reception - t.date_envoi))::numeric, 2) AS delai_moyen_jours
FROM transfert t
JOIN exemplaire e ON e.id_ex = t.id_ex
JOIN ouvrage o ON o.isbn = e.isbn
WHERE t.statut_transfert = 'RECU'
  AND t.date_reception IS NOT NULL
GROUP BY e.isbn, o.titre
ORDER BY nb_transferts DESC, delai_moyen_jours ASC, o.titre;

-- Q4. Abonnés qui ne respectent pas les délais de prêt + fréquence d’infraction

\echo '--- Q4: Abonnés en retard + fréquence ---'
SELECT
  a.id_ab, a.nom, a.prenom,
  COUNT(*) FILTER (
    WHERE COALESCE(p.date_retour_effective, CURRENT_DATE) > p.date_retour_prevue
      AND p.statut_pret IN ('EN_COURS','RETOURNE')
  ) AS nb_retards,
  COUNT(*) FILTER (WHERE p.statut_pret IN ('EN_COURS','RETOURNE')) AS nb_prets_total,
  ROUND(
    (COUNT(*) FILTER (
      WHERE COALESCE(p.date_retour_effective, CURRENT_DATE) > p.date_retour_prevue
        AND p.statut_pret IN ('EN_COURS','RETOURNE')
    ))::numeric
    / NULLIF(COUNT(*) FILTER (WHERE p.statut_pret IN ('EN_COURS','RETOURNE')),0)
  , 3) AS taux_retard
FROM abonne a
JOIN pret p ON p.id_ab = a.id_ab
GROUP BY a.id_ab, a.nom, a.prenom
HAVING COUNT(*) FILTER (
  WHERE COALESCE(p.date_retour_effective, CURRENT_DATE) > p.date_retour_prevue
    AND p.statut_pret IN ('EN_COURS','RETOURNE')
) > 0
ORDER BY nb_retards DESC, taux_retard DESC, a.nom;


-- Q5. Événements programmés dans une bibliothèque et abonnés ayant participé à des événements similaires

\echo '--- Q5: Evénements à venir bib ' :id_bib ' + abonnés ayant participé à des événements similaires ---'
WITH prochains AS (
  SELECT id_ev, type_ev, date_ev, titre_ev
  FROM evenement
  WHERE id_bib = :'id_bib' AND date_ev >= NOW()
),
ab_similaires AS (
  SELECT DISTINCT pa.id_ab, e2.type_ev
  FROM participe pa
  JOIN evenement e2 ON e2.id_ev = pa.id_ev
  WHERE pa.presence = TRUE
)
SELECT
  pr.id_ev, pr.titre_ev, pr.type_ev, pr.date_ev,
  a.id_ab, a.nom, a.prenom
FROM prochains pr
JOIN ab_similaires s ON s.type_ev = pr.type_ev
JOIN abonne a ON a.id_ab = s.id_ab
ORDER BY pr.date_ev, a.nom;


-- Q6. Ouvrages les plus populaires selon une région spécifique

\echo '--- Q6: Popularité des ouvrages pour la ville ' :ville ' ---'
SELECT
  o.isbn, o.titre,
  COUNT(*) AS nb_prets
FROM pret p
JOIN exemplaire e ON e.id_ex = p.id_ex
JOIN bibliotheque b ON b.id_bib = e.id_bib
JOIN ouvrage o ON o.isbn = e.isbn
WHERE b.ville = :'ville'
  AND p.statut_pret IN ('EN_COURS','RETOURNE')
GROUP BY o.isbn, o.titre
ORDER BY nb_prets DESC, o.titre
LIMIT 20;


-- Q7. Optimiser les transferts d’ouvrages (proxy : flux + délais)
-- (Sans table coût, on sort la matrice de flux et le délai moyen)

\echo '--- Q7: Matrice des flux de transferts (volume + délai moyen) ---'
SELECT
  t.id_bib_origine, bo.nom AS bib_origine,
  t.id_bib_dest,    bd.nom AS bib_dest,
  COUNT(*) AS nb_transferts,
  ROUND(AVG((t.date_reception - t.date_envoi))::numeric, 2) AS delai_moyen_jours
FROM transfert t
JOIN bibliotheque bo ON bo.id_bib = t.id_bib_origine
JOIN bibliotheque bd ON bd.id_bib = t.id_bib_dest
WHERE t.statut_transfert = 'RECU'
  AND t.date_reception IS NOT NULL
GROUP BY t.id_bib_origine, bo.nom, t.id_bib_dest, bd.nom
ORDER BY nb_transferts DESC, delai_moyen_jours DESC, bib_origine, bib_dest;

