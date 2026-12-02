#!/usr/bin/env python3
"""Génère la migration orale réexécutable, sans modifier les catalogues publiés."""
from pathlib import Path
import argparse
import json

RACINE = Path(__file__).resolve().parents[2]
BASE = RACINE / "database"
TYPES = ["qcm", "vrai_faux", "phrase_trou", "dialogue", "association", "ordre_mots", "comprehension_ecrite", "ecouter_repeter"]
CIBLE = BASE / "04_repetition_orale.sql"

def sql(valeur):
    if valeur is None:
        return "NULL"
    return "'" + str(valeur).replace("'", "''") + "'"

def compacte(valeur):
    return json.dumps(valeur, ensure_ascii=False, separators=(",", ":"))

def charger():
    exercices = json.loads((BASE / "repetition_orale_20261202.json").read_text())["exercices"]
    if len(exercices) != 30 or len({e["cleContenu"] for e in exercices}) != 30:
        raise ValueError("Il faut 30 clés uniques.")
    groupes = {}
    for e in exercices:
        lecon = e["lecon"]
        if lecon["niveauLecon"] not in ("A1", "A2", "B1") or e["typeExo"] != "ecouter_repeter" or e["publie"] is not False:
            raise ValueError("Exercice oral hors périmètre ou publié prématurément.")
        c, r = e["contenuExo"], e["reponseExo"]
        if not (c["version"] == 1 and c["langueAudio"] == "eu" and 1 <= c["dureeMaxSecondes"] <= 15
                and c["phrase"].strip() and c["traduction"]["fr"].strip()
                and all(c["consigne"][l].strip() and c["explication"][l].strip() for l in ("fr", "eu"))
                and c["phrase"] in r["textesAcceptes"] and r["mode"] == "repetition_guidee"
                and c["audioReference"]["cle"] == e["cleContenu"]
                and c["audioReference"]["url"] is None and c["audioReference"]["statut"] == "a_produire"
                and c["validationPedagogique"] == "a_relire"):
            raise ValueError("Contenu incomplet : " + e["cleContenu"])
        k = (lecon["niveauLecon"], lecon["titreLecon"])
        groupes.setdefault(k, []).append(e)
    if len(groupes) != 15 or any(sorted(e["ordreExo"] for e in es) != [1001, 1002] for es in groupes.values()):
        raise ValueError("Deux exercices par leçon sont requis.")
    return exercices

def champ(chemin, objet="contenuExo"):
    return f"JSON_UNQUOTE(JSON_EXTRACT(NEW.{objet}, '$.{chemin}'))"

def chaine_vide(chemin):
    return (f"(COALESCE(JSON_TYPE(JSON_EXTRACT(NEW.contenuExo, '$.{chemin}')), '') <> 'STRING'"
            f" OR CHAR_LENGTH(TRIM(COALESCE({champ(chemin)}, ''))) = 0)")

def produire():
    exercices = charger()
    corps = """
    DECLARE niveau VARCHAR(2);
    DECLARE indice INT DEFAULT 0;
    IF NEW.publie NOT IN (0, 1) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'publie doit valoir 0 ou 1.';
    END IF;
    IF NEW.typeExo = 'ecouter_repeter' THEN
        SELECT niveauLecon INTO niveau FROM Lecon WHERE idLecon = NEW.idLecon;
        IF niveau IS NULL OR niveau NOT IN ('A1', 'A2', 'B1') THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La repetition orale est reservee aux niveaux A1, A2 et B1.';
        END IF;
        IF NEW.cleContenu IS NULL OR CHAR_LENGTH(TRIM(NEW.cleContenu)) = 0
            OR COALESCE(JSON_TYPE(JSON_EXTRACT(NEW.contenuExo, '$.version')), '') <> 'INTEGER'
            OR COALESCE(JSON_EXTRACT(NEW.contenuExo, '$.version'), 0) <> 1
            OR COALESCE(JSON_UNQUOTE(JSON_EXTRACT(NEW.contenuExo, '$.langueAudio')), '') <> 'eu'
            OR COALESCE(JSON_TYPE(JSON_EXTRACT(NEW.contenuExo, '$.dureeMaxSecondes')), '') <> 'INTEGER'
            OR COALESCE(JSON_EXTRACT(NEW.contenuExo, '$.dureeMaxSecondes'), 0) NOT BETWEEN 1 AND 15
            OR COALESCE(JSON_UNQUOTE(JSON_EXTRACT(NEW.contenuExo, '$.audioReference.cle')), '') COLLATE utf8mb4_unicode_ci <> NEW.cleContenu COLLATE utf8mb4_unicode_ci
            OR COALESCE(JSON_UNQUOTE(JSON_EXTRACT(NEW.contenuExo, '$.audioReference.statut')), '') NOT IN ('a_produire', 'a_valider', 'valide')
            OR COALESCE(JSON_UNQUOTE(JSON_EXTRACT(NEW.contenuExo, '$.validationPedagogique')), '') NOT IN ('a_relire', 'relue', 'autorisee_utilisateur')
            OR COALESCE(JSON_UNQUOTE(JSON_EXTRACT(NEW.reponseExo, '$.mode')), '') <> 'repetition_guidee'
            OR COALESCE(JSON_TYPE(JSON_EXTRACT(NEW.reponseExo, '$.textesAcceptes')), '') <> 'ARRAY'
            OR COALESCE(JSON_LENGTH(JSON_EXTRACT(NEW.reponseExo, '$.textesAcceptes')), 0) = 0
            OR COALESCE(JSON_CONTAINS(NEW.reponseExo, JSON_EXTRACT(NEW.contenuExo, '$.phrase'), '$.textesAcceptes'), 0) <> 1
            OR @CHAINES@
        THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Contenu de repetition orale incomplet ou invalide.';
        END IF;
        WHILE indice < JSON_LENGTH(JSON_EXTRACT(NEW.reponseExo, '$.textesAcceptes')) DO
            IF COALESCE(JSON_TYPE(JSON_EXTRACT(NEW.reponseExo, CONCAT('$.textesAcceptes[', indice, ']'))), '') <> 'STRING'
                OR CHAR_LENGTH(TRIM(JSON_UNQUOTE(JSON_EXTRACT(NEW.reponseExo, CONCAT('$.textesAcceptes[', indice, ']'))))) = 0 THEN
                SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Chaque transcription acceptee doit etre un texte non vide.';
            END IF;
            SET indice = indice + 1;
        END WHILE;
        IF JSON_UNQUOTE(JSON_EXTRACT(NEW.contenuExo, '$.audioReference.statut')) = 'valide'
            AND (@AUDIO@) THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Un audio valide exige une URL, une source et une licence.';
        END IF;
        IF NEW.publie = TRUE AND (
            JSON_UNQUOTE(JSON_EXTRACT(NEW.contenuExo, '$.audioReference.statut')) <> 'valide'
            OR JSON_UNQUOTE(JSON_EXTRACT(NEW.contenuExo, '$.validationPedagogique')) NOT IN ('relue', 'autorisee_utilisateur')
        ) THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Publication orale interdite avant validation du texte et de audio.';
        END IF;
    END IF;
""".replace("@CHAINES@", "\n            OR ".join(chaine_vide(p) for p in
           ["phrase", "traduction.fr", "consigne.fr", "consigne.eu", "explication.fr", "explication.eu"]))
    corps = corps.replace("@AUDIO@", " OR ".join(chaine_vide("audioReference." + p) for p in ["url", "source", "licence"]))
    lignes = [
        "-- Mintza : écouter puis répéter, A1/A2/B1 uniquement.",
        "-- Ajouter après 03_contenus_pedagogiques.sql. MariaDB 11.8.",
        "-- 30 brouillons, aucun audio fictif, aucune réponse utilisateur conservée.",
        "-- DDL auto-validé ; import des données transactionnel. Ne pas utiliser --force.",
        "USE mintza_maquette;", "SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;",
        "SET @mode_sql_oral_initial = @@SESSION.sql_mode;",
        "SET SESSION sql_mode = IF(FIND_IN_SET('NO_BACKSLASH_ESCAPES', @mode_sql_oral_initial) > 0, @mode_sql_oral_initial, CONCAT_WS(',', NULLIF(@mode_sql_oral_initial, ''), 'NO_BACKSLASH_ESCAPES'));",
        "ALTER TABLE Exercice MODIFY COLUMN typeExo ENUM(" + ",".join(sql(t) for t in TYPES) + ") NOT NULL;",
        "ALTER TABLE Exercice ADD COLUMN IF NOT EXISTS cleContenu VARCHAR(100) NULL;",
        "ALTER TABLE Exercice ADD COLUMN IF NOT EXISTS publie BOOLEAN NOT NULL DEFAULT TRUE;",
        "CREATE UNIQUE INDEX IF NOT EXISTS uq_exercice_cle_contenu ON Exercice(cleContenu);",
        "DELIMITER //",
    ]
    for action in ["INSERT", "UPDATE"]:
        lignes.append(f"CREATE OR REPLACE TRIGGER mintza_oral_exercice_{action.lower()}\nBEFORE {action} ON Exercice FOR EACH ROW\nBEGIN{corps}END//")
    lignes += [
        """CREATE OR REPLACE TRIGGER mintza_oral_niveau_lecon
BEFORE UPDATE ON Lecon FOR EACH ROW
BEGIN
    IF NEW.niveauLecon NOT IN ('A1', 'A2', 'B1') AND EXISTS (
        SELECT 1 FROM Exercice WHERE idLecon = OLD.idLecon AND typeExo = 'ecouter_repeter'
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Une lecon contenant de la repetition orale doit rester en A1, A2 ou B1.';
    END IF;
END//""",
        "DELIMITER ;",
        "DROP TEMPORARY TABLE IF EXISTS mintza_oral_import;",
        """CREATE TEMPORARY TABLE mintza_oral_import (
    cleExo VARCHAR(100) PRIMARY KEY,
    cleLecon VARCHAR(80) NULL,
    titreLecon VARCHAR(150) NOT NULL,
    niveau VARCHAR(2) NOT NULL,
    idLecon INT UNSIGNED NULL,
    ordreExo INT UNSIGNED NOT NULL,
    libelleExo TEXT NOT NULL,
    contenuExo JSON NOT NULL,
    reponseExo JSON NOT NULL,
    explicationExo TEXT NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;""",
    ]
    for e in exercices:
        l = e["lecon"]
        valeurs = [e["cleContenu"], l["cleContenu"], l["titreLecon"], l["niveauLecon"], e["ordreExo"],
                   e["libelleExo"], compacte(e["contenuExo"]), compacte(e["reponseExo"]), e["explicationExo"]]
        lignes += ["INSERT INTO mintza_oral_import (cleExo, cleLecon, titreLecon, niveau, ordreExo, libelleExo, contenuExo, reponseExo, explicationExo) VALUES (" +
                   ", ".join(sql(v) for v in valeurs) + ");"]
    jointure = """((s.cleLecon IS NOT NULL AND l.cleContenu COLLATE utf8mb4_unicode_ci = s.cleLecon COLLATE utf8mb4_unicode_ci)
            OR (s.cleLecon IS NULL AND l.titreLecon COLLATE utf8mb4_unicode_ci = s.titreLecon COLLATE utf8mb4_unicode_ci AND l.niveauLecon COLLATE utf8mb4_unicode_ci = s.niveau COLLATE utf8mb4_unicode_ci))"""
    lignes += [
        "DELIMITER //",
        """CREATE OR REPLACE PROCEDURE mintza_importer_repetition_v1()
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;
    START TRANSACTION;
    IF EXISTS (
        SELECT s.cleExo FROM mintza_oral_import s LEFT JOIN Lecon l ON """ + jointure + """
        GROUP BY s.cleExo HAVING COUNT(l.idLecon) <> 1
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Lecon orale absente ou ambigue : importer les contenus precedents sans doublon.';
    END IF;
    UPDATE mintza_oral_import s JOIN Lecon l ON """ + jointure + """ SET s.idLecon = l.idLecon;
    IF EXISTS (
        SELECT 1 FROM mintza_oral_import s JOIN Lecon l ON l.idLecon = s.idLecon
        WHERE l.niveauLecon COLLATE utf8mb4_unicode_ci <> s.niveau COLLATE utf8mb4_unicode_ci OR l.archivee <> FALSE
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Niveau ou publication de la lecon incompatible avec la banque orale.';
    END IF;
    IF EXISTS (
        SELECT 1 FROM mintza_oral_import s JOIN Exercice e ON e.idLecon = s.idLecon AND e.ordreExo = s.ordreExo
        WHERE e.cleContenu IS NULL OR e.cleContenu COLLATE utf8mb4_unicode_ci <> s.cleExo COLLATE utf8mb4_unicode_ci
    ) OR EXISTS (
        SELECT 1 FROM mintza_oral_import s JOIN Exercice e ON e.cleContenu COLLATE utf8mb4_unicode_ci = s.cleExo COLLATE utf8mb4_unicode_ci
        WHERE e.idLecon <> s.idLecon OR e.ordreExo <> s.ordreExo OR e.typeExo <> 'ecouter_repeter'
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Collision de cle ou ordre oral : aucun exercice existant ne sera remplace.';
    END IF;
    INSERT INTO Exercice (cleContenu, idLecon, typeExo, libelleExo, contenuExo, reponseExo, explicationExo, ordreExo, publie)
    SELECT cleExo, idLecon, 'ecouter_repeter', libelleExo, contenuExo, reponseExo, explicationExo, ordreExo, FALSE
    FROM mintza_oral_import
    ON DUPLICATE KEY UPDATE idExo = Exercice.idExo;
    COMMIT;
END//
DELIMITER ;
CALL mintza_importer_repetition_v1();
DROP PROCEDURE mintza_importer_repetition_v1;
DROP TEMPORARY TABLE mintza_oral_import;
SET SESSION sql_mode = @mode_sql_oral_initial;
""",
    ]
    return "\n".join(lignes)

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--verifier", action="store_true", help="Vérifie que le SQL correspond à la source sans l’écrire.")
    args = parser.parse_args()
    resultat = produire()
    if args.verifier:
        if not CIBLE.exists() or CIBLE.read_text() != resultat:
            raise SystemExit("04_repetition_orale.sql n’est pas à jour.")
        print("Banque orale et SQL cohérents : 30 brouillons pour 15 leçons A1–B1.")
    else:
        CIBLE.write_text(resultat)
        print("Migration orale générée.")

if __name__ == "__main__":
    main()
