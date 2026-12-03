#!/usr/bin/env python3
"""Teste le rattachement des audios dans une base MariaDB jetable."""
from pathlib import Path
import argparse
import hashlib
import importlib.util
import json
import re
import subprocess
import uuid

RACINE=Path(__file__).resolve().parents[2]

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--client",default="mariadb")
    parser.add_argument("--references",type=Path,default=RACINE/"serveur/public/audio/references")
    a=parser.parse_args()
    spec=importlib.util.spec_from_file_location("references",RACINE/"database/outils/preparer_references_audio.py")
    module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module)
    manifest,_=module.verifier(a.references,RACINE/"database/repetition_orale_20261202.json")
    assert (RACINE/"database/05_audios_reference.sql").read_text()==module.migration(manifest)
    base="mintza_test_audios_"+uuid.uuid4().hex[:12]
    assert re.fullmatch("mintza_test_audios_[0-9a-f]{12}",base)
    client=[a.client,"--batch","--skip-column-names","--default-character-set=utf8mb4"]
    n=0
    def executer(sql,refus=False):
        nonlocal n
        p=subprocess.run(client,input="USE "+base+";\n"+sql.replace("mintza_maquette",base),text=True,capture_output=True)
        if refus:
            assert p.returncode!=0 and "45000" in p.stderr,p.stderr
            n+=1
        elif p.returncode:raise RuntimeError(p.stderr)
        return p.stdout.strip()
    def verifier(condition,texte):
        nonlocal n
        assert condition,texte;n+=1;print("OK —",texte,flush=True)
    def importation(nom):return executer((RACINE/"database"/nom).read_text())
    def empreinte():
        return hashlib.sha256(executer("SELECT * FROM Exercice ORDER BY idExo;").encode()).hexdigest()
    subprocess.run(client,input=f"CREATE DATABASE {base} CHARACTER SET utf8mb4 COLLATE utf8mb4_uca1400_ai_ci;",text=True,check=True)
    try:
        # Reproduire les collations réelles de la VM.
        executer((RACINE/"database/01_creer_base.sql").read_text().replace("COLLATE utf8mb4_unicode_ci","COLLATE utf8mb4_uca1400_ai_ci"))
        for fichier in ["exercices_60_a1_c2.sql","03_contenus_pedagogiques.sql","04_repetition_orale.sql"]:
            importation(fichier)
        avant=executer("SELECT COUNT(*) FROM Exercice WHERE typeExo<>'ecouter_repeter';")
        importation("05_audios_reference.sql")
        verifier(executer("""SELECT COUNT(*) FROM Exercice WHERE typeExo='ecouter_repeter'
            AND JSON_UNQUOTE(JSON_EXTRACT(contenuExo,'$.audioReference.statut'))='a_valider';""")=="30","30 audios rattachés, tous à valider")
        verifier(executer("SELECT COUNT(*) FROM Exercice WHERE typeExo='ecouter_repeter' AND publie=TRUE;")=="0","Aucun exercice oral publié")
        verifier(executer("""SELECT COUNT(*) FROM Exercice WHERE typeExo='ecouter_repeter'
            AND JSON_UNQUOTE(JSON_EXTRACT(contenuExo,'$.validationPedagogique'))='a_relire';""")=="30","Aucune relecture pédagogique inventée")
        verifier(executer("SELECT COUNT(*) FROM Exercice WHERE typeExo<>'ecouter_repeter';")==avant=="204","Exercices écrits préservés")
        etat=empreinte();importation("05_audios_reference.sql")
        verifier(empreinte()==etat,"Réimport sans modification")
        premiere=manifest["audios"][0]
        cle="'"+premiere["cleContenu"]+"'"
        contenu=json.loads(executer(f"SELECT contenuExo FROM Exercice WHERE cleContenu={cle};"))["audioReference"]
        verifier(contenu["sha256"]==premiere["sha256"] and contenu["url"]==premiere["url"] and contenu["synthetique"] is True,
                 "URL, empreinte et provenance synthétique conservées")
        executer(f"UPDATE Exercice SET contenuExo=JSON_SET(contenuExo,'$.audioReference.sha256','{'0'*64}') WHERE cleContenu={cle};")
        etat=empreinte();executer((RACINE/"database/05_audios_reference.sql").read_text(),refus=True)
        verifier(empreinte()==etat,"Autre audio en attente : import refusé sans modification")
        executer(f"UPDATE Exercice SET contenuExo=JSON_SET(contenuExo,'$.audioReference.sha256','{premiere['sha256']}','$.audioReference.statut','valide') WHERE cleContenu={cle};")
        etat=empreinte();importation("05_audios_reference.sql")
        verifier(empreinte()==etat,"Un audio déjà validé reste validé")
        importation("06_publication_orale.sql")
        verifier(executer("SELECT COUNT(*) FROM Exercice WHERE typeExo='ecouter_repeter' AND publie=TRUE;")=="30",
                 "Publication des 30 exercices sur demande utilisateur")
        verifier(executer("""SELECT COUNT(*) FROM Exercice WHERE typeExo='ecouter_repeter'
            AND JSON_UNQUOTE(JSON_EXTRACT(contenuExo,'$.validationPedagogique'))='autorisee_utilisateur'
            AND JSON_EXTRACT(contenuExo,'$.validationPublication.relectureEnseignant')=FALSE;""")=="30",
                 "Autorisation utilisateur tracée, sans relecture enseignante inventée")
        etat=empreinte();importation("06_publication_orale.sql")
        verifier(empreinte()==etat,"Publication réexécutable sans modifier la décision")
        importation("04_repetition_orale.sql");importation("05_audios_reference.sql")
        verifier(empreinte()==etat,"Réimport des banques ne retire pas la publication")
        executer(f"""UPDATE Exercice SET contenuExo=JSON_SET(contenuExo,'$.phrase','Phrase modifiee.'),
            reponseExo=JSON_SET(reponseExo,'$.textesAcceptes',JSON_ARRAY('Phrase modifiee.')) WHERE cleContenu={cle};""")
        etat=empreinte();executer((RACINE/"database/05_audios_reference.sql").read_text(),refus=True)
        verifier(empreinte()==etat,"Texte modifié : rattachement audio refusé")
        print(f"{n} contrôles audios/MariaDB réussis.",flush=True)
    finally:
        subprocess.run(client,input=f"DROP DATABASE {base};",text=True,check=True)

if __name__=="__main__":main()
