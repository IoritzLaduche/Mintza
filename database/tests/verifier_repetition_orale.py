#!/usr/bin/env python3
"""Tests MariaDB dans une base jetable. Ne lit ni ne modifie mintza_maquette."""
from pathlib import Path
import argparse
import hashlib
import re
import subprocess
import uuid

RACINE = Path(__file__).resolve().parents[2]

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--client", default="mariadb")
    parser.add_argument("--socket", help="Socket local optionnel ; authentification de l’utilisateur courant.")
    parser.add_argument("--collation", choices=["utf8mb4_uca1400_ai_ci", "utf8mb4_unicode_ci"], default="utf8mb4_uca1400_ai_ci")
    parser.add_argument("--collation-tables", choices=["utf8mb4_uca1400_ai_ci", "utf8mb4_unicode_ci"], default="utf8mb4_uca1400_ai_ci")
    args = parser.parse_args()
    base = "mintza_test_oral_" + uuid.uuid4().hex[:12]
    assert re.fullmatch(r"mintza_test_oral_[0-9a-f]{12}", base)
    commande = [args.client, "--batch", "--skip-column-names", "--default-character-set=utf8mb4"]
    if args.socket:
        commande += ["--socket", args.socket]
    controles = 0

    def requete(sql, refus=False):
        nonlocal controles
        script = "USE " + base + ";\n" + sql.replace("mintza_maquette", base)
        p = subprocess.run(commande, input=script, text=True, capture_output=True)
        if refus:
            assert p.returncode != 0 and ("45000" in p.stderr or "1062" in p.stderr), p.stderr or "Rejet attendu"
            controles += 1
        elif p.returncode:
            raise RuntimeError(p.stderr)
        return p.stdout.strip()

    def verifier(condition, libelle):
        nonlocal controles
        assert condition, libelle
        controles += 1
        print("OK —", libelle, flush=True)

    def migration(nom):
        return requete((RACINE / "database" / nom).read_text())

    def empreinte(table, condition="1"):
        return hashlib.sha256(requete(f"SELECT * FROM {table} WHERE {condition} ORDER BY 1;").encode()).hexdigest()

    subprocess.run(commande, input=f"CREATE DATABASE {base} CHARACTER SET utf8mb4 COLLATE {args.collation};", text=True, check=True)
    try:
        requete((RACINE/"database/01_creer_base.sql").read_text().replace("COLLATE utf8mb4_unicode_ci", "COLLATE " + args.collation_tables))
        verifier("ecouter_repeter" in requete("SHOW COLUMNS FROM Exercice LIKE 'typeExo';"), "Schéma neuf prêt pour le nouveau type")
        requete("""ALTER TABLE Exercice DROP INDEX uq_exercice_cle_contenu,
            DROP COLUMN cleContenu, DROP COLUMN publie,
            MODIFY COLUMN typeExo ENUM('qcm','vrai_faux','phrase_trou','dialogue','association','ordre_mots','comprehension_ecrite') NOT NULL;""")
        migration("exercices_60_a1_c2.sql")
        migration("03_contenus_pedagogiques.sql")
        requete("""INSERT INTO Utilisateur (pseudo,email) VALUES ('Temoin','temoin@example.invalid');
            INSERT INTO Progression (idUtilisateur,idLecon,meilleurScore,terminee)
            SELECT LAST_INSERT_ID(),MIN(idLecon),80,TRUE FROM Lecon;""")
        avant = {t: empreinte(t) for t in ["Utilisateur", "Progression", "Lecon"]}
        anciens = empreinte("Exercice")
        migration("04_repetition_orale.sql")
        verifier(requete("SELECT COUNT(*) FROM Exercice WHERE typeExo='ecouter_repeter';") == "30", "30 exercices oraux")
        verifier(requete("""SELECT GROUP_CONCAT(niveauLecon,':',n ORDER BY niveauLecon)
            FROM (SELECT l.niveauLecon,COUNT(*) n FROM Exercice e JOIN Lecon l USING(idLecon)
            WHERE e.typeExo='ecouter_repeter' GROUP BY l.niveauLecon) t;""") == "A1:10,A2:10,B1:10", "10 exercices par niveau A1/A2/B1, aucun B2–C2")
        verifier(requete("SELECT COUNT(*) FROM Exercice WHERE typeExo='ecouter_repeter' AND publie=FALSE;") == "30", "Brouillons non publiés")
        verifier(requete("SELECT COUNT(*) FROM Exercice WHERE typeExo <> 'ecouter_repeter' AND publie=TRUE;") == "204", "204 exercices écrits toujours publiés")
        texte_anciens = requete("""SELECT idExo,idLecon,typeExo,libelleExo,contenuExo,reponseExo,explicationExo,ordreExo
            FROM Exercice WHERE typeExo <> 'ecouter_repeter' ORDER BY 1;""")
        verifier(hashlib.sha256(texte_anciens.encode()).hexdigest() == anciens, "Exercices historiques inchangés")
        for table, h in avant.items():
            verifier(empreinte(table) == h, table + " préservée")
        cle = "mintza-oral-a1-saluer-01"
        qcle = "'" + cle + "'"
        verifier(bool(requete(f"SELECT idExo FROM Exercice WHERE cleContenu={qcle};")), "Clé stable trouvée indépendamment des identifiants de leçon")
        instantane = empreinte("Exercice")
        migration("04_repetition_orale.sql")
        verifier(empreinte("Exercice") == instantane, "Réimport sans doublon ni modification des identifiants")
        requete(f"UPDATE Exercice SET publie=TRUE WHERE cleContenu={qcle};", refus=True)
        requete(f"UPDATE Exercice SET idLecon=(SELECT MIN(idLecon) FROM Lecon WHERE niveauLecon='B2') WHERE cleContenu={qcle};", refus=True)
        requete(f"UPDATE Lecon SET niveauLecon='C1' WHERE idLecon=(SELECT idLecon FROM Exercice WHERE cleContenu={qcle});", refus=True)
        requete(f"UPDATE Exercice SET contenuExo=JSON_SET(contenuExo,'$.dureeMaxSecondes',60) WHERE cleContenu={qcle};", refus=True)
        requete(f"UPDATE Exercice SET reponseExo=JSON_SET(reponseExo,'$.textesAcceptes',JSON_ARRAY()) WHERE cleContenu={qcle};", refus=True)
        requete(f"UPDATE Exercice SET reponseExo=JSON_SET(reponseExo,'$.textesAcceptes',JSON_ARRAY('autre phrase')) WHERE cleContenu={qcle};", refus=True)
        requete(f"UPDATE Exercice SET reponseExo=JSON_SET(reponseExo,'$.textesAcceptes',JSON_ARRAY(JSON_UNQUOTE(JSON_EXTRACT(contenuExo,'$.phrase')),3)) WHERE cleContenu={qcle};", refus=True)
        requete(f"UPDATE Exercice SET contenuExo=JSON_SET(contenuExo,'$.consigne.eu','') WHERE cleContenu={qcle};", refus=True)
        requete(f"UPDATE Exercice SET contenuExo=JSON_SET(contenuExo,'$.audioReference.statut','valide') WHERE cleContenu={qcle};", refus=True)
        requete(f"UPDATE Exercice SET publie=2 WHERE cleContenu={qcle};", refus=True)
        requete(f"""INSERT INTO Exercice (idLecon,typeExo,cleContenu,libelleExo,contenuExo,reponseExo,ordreExo,publie)
            SELECT (SELECT MIN(idLecon) FROM Lecon WHERE niveauLecon='C2'),typeExo,'test-insertion',libelleExo,
            JSON_SET(contenuExo,'$.audioReference.cle','test-insertion'),reponseExo,1500,FALSE FROM Exercice WHERE cleContenu={qcle};""", refus=True)
        # Métadonnées de test uniquement : aucun audio réel n’est déclaré valide par la migration.
        requete(f"""UPDATE Exercice SET contenuExo=JSON_SET(contenuExo,
            '$.audioReference.statut','valide','$.audioReference.url','/audio/fixture.wav',
            '$.audioReference.source','Fixture de test','$.audioReference.licence','Fixture uniquement',
            '$.validationPedagogique','relue'), publie=TRUE WHERE cleContenu={qcle};""")
        verifier(requete("""SELECT COUNT(*) FROM Exercice WHERE publie=TRUE
            AND typeExo IN ('qcm','vrai_faux','phrase_trou','dialogue','association','ordre_mots','comprehension_ecrite');""") == "204",
            "Requête du client écrit : aucun nouveau type transmis")
        publie = empreinte("Exercice", f"cleContenu={qcle}")
        migration("04_repetition_orale.sql")
        verifier(empreinte("Exercice", f"cleContenu={qcle}") == publie, "Réimport préserve audio validé et relecture")
        migration("03_contenus_pedagogiques.sql")
        verifier(empreinte("Exercice", f"cleContenu={qcle}") == publie, "Réimport des contenus écrits préserve les exercices oraux")
        requete(f"UPDATE Exercice SET contenuExo=JSON_SET(contenuExo,'$.validationPedagogique','a_relire') WHERE cleContenu={qcle};", refus=True)
        requete("DELETE FROM Exercice WHERE typeExo='ecouter_repeter';")
        requete("""INSERT INTO Exercice(idLecon,typeExo,libelleExo,contenuExo,reponseExo,ordreExo)
            SELECT idLecon,'vrai_faux','Exercice tiers',JSON_OBJECT('affirmation','Test'),JSON_OBJECT('valeur',TRUE),1001
            FROM Lecon WHERE cleContenu='mintza-20261119-saluer';""")
        migration_sql = (RACINE/"database/04_repetition_orale.sql").read_text()
        requete(migration_sql, refus=True)
        verifier(requete("SELECT COUNT(*) FROM Exercice WHERE typeExo='ecouter_repeter';") == "0", "Collision : import entier annulé")
        verifier(requete("SELECT COUNT(*) FROM Exercice WHERE libelleExo='Exercice tiers';") == "1", "Exercice tiers préservé")
        requete("DELETE FROM Exercice WHERE libelleExo='Exercice tiers';")
        requete("DELETE FROM Exercice WHERE idLecon=(SELECT idLecon FROM Lecon WHERE cleContenu='mintza-20261119-saluer');")
        requete("DELETE FROM Lecon WHERE cleContenu='mintza-20261119-saluer';")
        requete(migration_sql, refus=True)
        verifier(requete("SELECT COUNT(*) FROM Exercice WHERE typeExo='ecouter_repeter';") == "0", "Leçon manquante : aucun import partiel")
        print(f"{controles} contrôles MariaDB réussis.", flush=True)
    finally:
        subprocess.run(commande, input=f"DROP DATABASE {base};", text=True, check=True)

if __name__ == "__main__":
    main()
