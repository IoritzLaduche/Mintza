from pathlib import Path
import grp
import json
import os
import pwd
import secrets
import shutil
import subprocess
import sys

source=Path(__file__).resolve().parents[2]
cible=Path("/opt/mintza/vocal-service")
cible.mkdir(exist_ok=True,mode=0o755)
try: compte=pwd.getpwnam("mintza-vocal")
except KeyError:
    subprocess.run(["useradd","--system","--home-dir","/var/lib/mintza-vocal","--create-home","--shell","/usr/sbin/nologin","mintza-vocal"],check=True)
    compte=pwd.getpwnam("mintza-vocal")
origine=Path(subprocess.check_output(["/opt/mintza/vocal-hitz/venv/bin/python","-c","import sys,pathlib;print(pathlib.Path(sys.base_prefix).resolve())"],text=True).strip())
if not (cible/"python/bin/python3.11").exists():
    print("Copie de l’interpréteur Python isolé…",flush=True)
    shutil.copytree(origine,cible/"python",symlinks=False)
if not (cible/"venv/bin/python").exists():
    subprocess.run([str(cible/"python/bin/python3.11"),"-m","venv","--without-pip",str(cible/"venv")],check=True)
site=cible/"venv/lib/python3.11/site-packages"
temoin=cible/"dependances-installees"
if not temoin.exists():
    print("Copie des dépendances testées, sans modifier l’environnement d’essai…",flush=True)
    shutil.copytree("/opt/mintza/vocal-hitz/venv/lib/python3.11/site-packages",site,dirs_exist_ok=True,symlinks=False)
    temoin.write_text("Environnement HiTZ copié le 2026-12-02.\n")
modeles=cible/"modeles";modeles.mkdir(exist_ok=True)
modele=modeles/"stt_eu_conformer_transducer_large_v2.nemo"
if not modele.exists():
    originaux=list(Path("/root/.cache/huggingface/hub/models--HiTZ--stt_eu_conformer_transducer_large_v2/snapshots").glob("*/stt_eu_conformer_transducer_large_v2.nemo"))
    if not originaux:raise SystemExit("Modèle HiTZ testé introuvable.")
    shutil.copyfile(originaux[0],modele);os.chmod(modele,0o644)
etat=Path("/var/lib/mintza-vocal");etat.mkdir(exist_ok=True);os.chown(etat,compte.pw_uid,compte.pw_gid);os.chmod(etat,0o700)
cache=Path("/var/cache/mintza/vocal");cache.mkdir(parents=True,exist_ok=True)
www=pwd.getpwnam("www-data");os.chown(cache,www.pw_uid,www.pw_gid);os.chmod(cache,0o700)
env=Path("/etc/mintza/vocal.env");conf=Path("/etc/mintza/vocal.php")
if not env.exists():
    jeton=secrets.token_hex(32)
    env.write_text("MINTZA_VOCAL_JETON="+jeton+"\nMINTZA_VOCAL_MODELE="+str(modele)+"\n")
    os.chmod(env,0o600)
    conf.write_text("<?php\nreturn ['jeton' => '"+jeton+"', 'cacheLimites' => '/var/cache/mintza/vocal'];\n")
    os.chown(conf,0,www.pw_gid);os.chmod(conf,0o640)
elif not conf.exists():
    raise SystemExit("Configuration vocale partielle : arrêt sans remplacer le secret existant.")
code=Path("/opt/mintza/serveur/vocal");code.mkdir(exist_ok=True)
shutil.copy2(source/"serveur/vocal/service_hitz.py",code/"service_hitz.py")
shutil.copy2(source/"serveur/deploiement/mintza-vocal.service","/etc/systemd/system/mintza-vocal.service")
subprocess.run(["systemctl","daemon-reload"],check=True)
subprocess.run(["systemctl","enable","--now","mintza-vocal.service"],check=True)
print("Service démarré ; chargement du modèle en cours.",flush=True)
