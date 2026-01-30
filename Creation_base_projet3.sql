-- Projet BDR - SI3
-- Création des tables (DDL) - PostgreSQL
-- Groupe : Samy / Eliot / Ezedine / Othmane

BEGIN;


-- ---------- Bibliothèques --------
CREATE TABLE bibliotheque (
  id_bib   BIGSERIAL PRIMARY KEY,
  nom      TEXT NOT NULL,
  adresse  TEXT NOT NULL,
  ville    TEXT NOT NULL
);

-- ---------- Profils (règles métier paramétrables) ----------
CREATE TABLE profil (
  id_profil               BIGSERIAL PRIMARY KEY,
  libelle                 TEXT NOT NULL UNIQUE,
  max_prets               INT  NOT NULL CHECK (max_prets >= 0),
  duree_pret_jours        INT  NOT NULL CHECK (duree_pret_jours >= 0),
  duree_reservation_jours INT  NOT NULL CHECK (duree_reservation_jours >= 0),
  tarif_retard_jour       NUMERIC(10,2) NOT NULL CHECK (tarif_retard_jour >= 0),
  plafond_retard          NUMERIC(10,2) NOT NULL CHECK (plafond_retard >= 0),
  delai_blocage_jours     INT  NOT NULL CHECK (delai_blocage_jours >= 0)
);

-- ---------- Abonnés ----------
CREATE TABLE abonne (
  id_ab         BIGSERIAL PRIMARY KEY,
  nom           TEXT NOT NULL,
  prenom        TEXT NOT NULL,
  email         TEXT NOT NULL UNIQUE,
  date_adhesion DATE NOT NULL DEFAULT CURRENT_DATE,
  statut_compte TEXT NOT NULL CHECK (statut_compte IN ('ACTIF','BLOQUE','SUSPENDU')),
  id_profil     BIGINT NOT NULL REFERENCES profil(id_profil)
);

-- ---------- Ouvrages (référence bibliographique) ----------
CREATE TABLE ouvrage (
  isbn       VARCHAR(17) PRIMARY KEY,        -- ex: ISBN-13 avec tirets
  titre      TEXT NOT NULL,
  auteur     TEXT NOT NULL,
  editeur    TEXT,
  annee_pub  INT CHECK (annee_pub BETWEEN 1400 AND 3000),
  categorie  TEXT
);

-- ---------- Exemplaires (copie physique) ----------
CREATE TABLE exemplaire (
  id_ex            BIGSERIAL PRIMARY KEY,
  etat_physique    TEXT NOT NULL,
  statut           TEXT NOT NULL CHECK (statut IN ('DISPONIBLE','EN_PRET','RESERVE','EN_TRANSFERT','INDISPONIBLE')),
  emplacement      TEXT NOT NULL,             -- ex: "R1-A2"
  date_acquisition DATE,
  interne          BOOLEAN NOT NULL DEFAULT FALSE, -- ex: non transférable si TRUE
  id_bib           BIGINT NOT NULL REFERENCES bibliotheque(id_bib),
  isbn             VARCHAR(17) NOT NULL REFERENCES ouvrage(isbn)
);

-- ---------- Prêts ----------
CREATE TABLE pret (
  id_pret               BIGSERIAL PRIMARY KEY,
  date_debut            DATE NOT NULL DEFAULT CURRENT_DATE,
  date_retour_prevue    DATE NOT NULL,
  date_retour_effective DATE,
  statut_pret           TEXT NOT NULL CHECK (statut_pret IN ('EN_COURS','RETOURNE','PERDU','ANNULE')),
  id_ab                 BIGINT NOT NULL REFERENCES abonne(id_ab),
  id_ex                 BIGINT NOT NULL REFERENCES exemplaire(id_ex),
  CHECK (date_retour_prevue >= date_debut),
  CHECK (date_retour_effective IS NULL OR date_retour_effective >= date_debut)
);

-- ---------- Réservations (file d’attente par ouvrage) ----------
CREATE TABLE reservation (
  id_res             BIGSERIAL PRIMARY KEY,
  date_reservation   DATE NOT NULL DEFAULT CURRENT_DATE,
  date_expiration    DATE NOT NULL,
  position_file      INT  NOT NULL CHECK (position_file >= 1),
  statut_reservation TEXT NOT NULL CHECK (statut_reservation IN ('EN_ATTENTE','AFFECTEE','EXPIREE','ANNULEE','HONOREE')),
  id_ab              BIGINT NOT NULL REFERENCES abonne(id_ab),
  isbn               VARCHAR(17) NOT NULL REFERENCES ouvrage(isbn),
  id_ex              BIGINT REFERENCES exemplaire(id_ex), -- affectation (0,1)
  CHECK (date_expiration >= date_reservation),
  -- Bonus : si AFFECTEE/HONOREE => id_ex obligatoire
  CHECK (
    (statut_reservation IN ('EN_ATTENTE','EXPIREE','ANNULEE') AND id_ex IS NULL)
    OR
    (statut_reservation IN ('AFFECTEE','HONOREE') AND id_ex IS NOT NULL)
  )
);

-- ---------- Transferts ----------
CREATE TABLE transfert (
  id_trans         BIGSERIAL PRIMARY KEY,
  date_envoi       DATE NOT NULL DEFAULT CURRENT_DATE,
  date_reception   DATE,
  statut_transfert TEXT NOT NULL CHECK (statut_transfert IN ('CREE','EN_COURS','RECU','ANNULE')),
  id_ex            BIGINT NOT NULL REFERENCES exemplaire(id_ex),
  id_bib_origine   BIGINT NOT NULL REFERENCES bibliotheque(id_bib),
  id_bib_dest      BIGINT NOT NULL REFERENCES bibliotheque(id_bib),
  CHECK (id_bib_origine <> id_bib_dest),
  CHECK (date_reception IS NULL OR date_reception >= date_envoi)
);

-- ---------- Événements ----------
CREATE TABLE evenement (
  id_ev       BIGSERIAL PRIMARY KEY,
  titre_ev    TEXT NOT NULL,
  date_ev     TIMESTAMP NOT NULL,
  type_ev     TEXT NOT NULL,     -- ex: "conférence", "exposition"
  description TEXT,
  id_bib      BIGINT NOT NULL REFERENCES bibliotheque(id_bib)
);

-- ---------- Participation (N-N Abonné/Événement) ----------
CREATE TABLE participe (
  id_ab              BIGINT NOT NULL REFERENCES abonne(id_ab),
  id_ev              BIGINT NOT NULL REFERENCES evenement(id_ev),
  date_participation TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  presence           BOOLEAN NOT NULL DEFAULT TRUE,
  PRIMARY KEY (id_ab, id_ev)
);

-- ---------- Pénalités ----------
CREATE TABLE penalite (
  id_pen     BIGSERIAL PRIMARY KEY,
  type_pen   TEXT NOT NULL,  -- ex: 'RETARD'
  date_pen   DATE NOT NULL DEFAULT CURRENT_DATE,
  motif      TEXT,
  statut_pen TEXT NOT NULL CHECK (statut_pen IN ('DUE','PAYEE','ANNULEE')),
  montant    NUMERIC(10,2) NOT NULL CHECK (montant >= 0),
  id_pret    BIGINT NOT NULL REFERENCES pret(id_pret),
  id_ab      BIGINT NOT NULL REFERENCES abonne(id_ab)
);

-- ---------- Index (performance requêtes) ----------
CREATE INDEX idx_exemplaire_isbn_statut ON exemplaire(isbn, statut);
CREATE INDEX idx_exemplaire_bib_statut  ON exemplaire(id_bib, statut);

CREATE INDEX idx_pret_ab_statut         ON pret(id_ab, statut_pret);
CREATE INDEX idx_pret_ex_statut         ON pret(id_ex, statut_pret);

CREATE INDEX idx_resa_isbn_statut_pos   ON reservation(isbn, statut_reservation, position_file);
CREATE INDEX idx_transfert_ex           ON transfert(id_ex);
CREATE INDEX idx_transfert_flux         ON transfert(id_bib_origine, id_bib_dest, statut_transfert);

CREATE INDEX idx_event_bib_date         ON evenement(id_bib, date_ev);
CREATE INDEX idx_participe_ev           ON participe(id_ev);

-- ---------- Bonus PostgreSQL : empêcher plusieurs prêts EN_COURS sur un même exemplaire ----------
CREATE UNIQUE INDEX ux_pret_ex_unique_actif
ON pret(id_ex)
WHERE statut_pret = 'EN_COURS';

COMMIT;
