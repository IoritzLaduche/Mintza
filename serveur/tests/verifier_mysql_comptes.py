#!/usr/bin/env python3
"""Exécute le jeu comptes/synchronisation sur une base MariaDB jetable (authentification locale root)."""
from pathlib import Path
import subprocess,uuid,re
r=Path(__file__).resolve().parents[2]
base='mintza_test_comptes_'+uuid.uuid4().hex[:12]
assert re.fullmatch('mintza_test_comptes_[0-9a-f]{12}',base)
def sql(s):
 return subprocess.check_output(['mariadb','--batch','--skip-column-names','--default-character-set=utf8mb4'],input=s.encode()).decode().strip()
try:
 for f in ['01_creer_base.sql','02_authentification.sql','07_comptes_synchronises.sql','07_comptes_synchronises.sql']:
  sql((r/'database'/f).read_text().replace('mintza_maquette',base))
 sql('USE '+base+";INSERT INTO Lecon(idLecon,titreLecon,niveauLecon) VALUES(1001,'Test','A1');")
 for i in [1,2,3]:
  sql('USE '+base+";INSERT INTO Exercice(idExo,idLecon,typeExo,libelleExo,contenuExo,reponseExo,ordreExo) VALUES("+str(i)+",1001,'qcm','Test','{}','{}',"+str(i)+");")
 code="function baseTestComptes(): PDO {return new PDO('mysql:host=localhost;dbname="+base+";charset=utf8mb4','root',null,[PDO::ATTR_ERRMODE=>PDO::ERRMODE_EXCEPTION,PDO::ATTR_DEFAULT_FETCH_MODE=>PDO::FETCH_ASSOC,PDO::ATTR_EMULATE_PREPARES=>false]);} require '"+str(r/'serveur/tests/comptes.php')+"';"
 subprocess.run(['php','-r',code],check=True)
 print('Migration rejouable et scénarios exécutés sur MariaDB dans une base isolée.')
finally:sql('DROP DATABASE IF EXISTS '+base+';')
