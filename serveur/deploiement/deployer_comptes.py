#!/usr/bin/env python3
"""Déploie les comptes v2. La réinitialisation explicite n’est autorisée qu’à la première installation."""
from pathlib import Path
import argparse,datetime,os,shutil,subprocess
p=argparse.ArgumentParser(description=__doc__)
p.add_argument('--reinitialiser-comptes',action='store_true')
a=p.parse_args()
if os.geteuid()!=0:raise SystemExit('Exécuter sur la VM en root.')
os.umask(0o077)
racine=Path(__file__).resolve().parents[2]
cible=Path('/opt/mintza');marqueur=Path('/etc/mintza/comptes-v2.installe');maintenance=Path('/etc/mintza/maintenance-comptes')
if a.reinitialiser_comptes and marqueur.exists():raise SystemExit('Les comptes v2 sont déjà installés : réinitialisation automatique refusée.')
backup=Path('/root/sauvegardes')/('mintza-comptes-'+datetime.datetime.now().strftime('%Y%m%d-%H%M%S'))
backup.mkdir(parents=True,mode=0o700)
with (backup/'base.sql').open('wb') as f:
 subprocess.run(['mariadb-dump','--single-transaction','--routines','--triggers','--default-character-set=utf8mb4','mintza_maquette'],stdout=f,check=True)
if (backup/'base.sql').stat().st_size<1000:raise SystemExit('Sauvegarde SQL incomplète.')
shutil.copytree(cible/'serveur',backup/'serveur',symlinks=True)
maintenance.write_text('Déploiement des comptes v2\n')
# Les fonctions sont installées avant le routeur ; aucune configuration privée n’est copiée.
fichiers=['serveur/sources/comptes.php','serveur/sources/synchronisation.php','serveur/sources/authentification.php','serveur/sources/vocal.php','serveur/sources/acces_donnees/catalogue.php','serveur/tests/base_comptes.php','serveur/tests/comptes.php','serveur/tests/authentification.php','serveur/tests/oral_http.py','serveur/public/index.php','database/07_comptes_synchronises.sql','serveur/tests/comptes_http.py','serveur/tests/verifier_mysql_comptes.py','serveur/deploiement/deployer_comptes.py','COMPTES_SYNCHRONISATION.md','README.md','ARCHITECTURE_MVVM.md','database/README.md','serveur/LISEZMOI.md','serveur/VOCAL_IOS.md']
for rel in fichiers:
 src=racine/rel
 if src.suffix=='.php':subprocess.run(['php','-l',str(src)],check=True,stdout=subprocess.DEVNULL)
 dst=cible/rel;dst.parent.mkdir(parents=True,exist_ok=True)
 temp=dst.with_suffix(dst.suffix+'.nouveau');shutil.copyfile(src,temp);temp.chmod(0o644);temp.replace(dst)
subprocess.run(['mariadb','--default-character-set=utf8mb4'],input=(racine/'database/07_comptes_synchronises.sql').read_bytes(),check=True)
if a.reinitialiser_comptes:
 # Les leçons, exercices et commerces sont conservés. Leurs anciens propriétaires sont détachés.
 sql='''USE mintza_maquette;
 START TRANSACTION;
 DELETE FROM OperationUtilisateur;
 DELETE FROM EtatUtilisateur;
 DELETE FROM Progression;
 DELETE FROM Favori;
 DELETE FROM SessionConnexion;
 DELETE FROM DefiConnexion;
 DELETE FROM IdentiteConnexion;
 DELETE FROM LimiteCompte;
 UPDATE Commerce SET idProprietaire=NULL WHERE idProprietaire IS NOT NULL;
 DELETE FROM Utilisateur;
 COMMIT;
 SELECT COUNT(*) AS comptes_restants FROM Utilisateur;
 '''
 subprocess.run(['mariadb','--batch','--default-character-set=utf8mb4'],input=sql.encode(),check=True)
marqueur.write_text('Version 2 — '+datetime.datetime.now().isoformat()+'\n')
maintenance.unlink()
print('Comptes v2 déployés. Sauvegarde privée :',backup)
