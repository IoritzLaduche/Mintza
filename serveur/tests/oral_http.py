#!/usr/bin/env python3
"""Essais HTTP réels du parcours oral, avec fichiers synthétiques uniquement."""
import argparse
import concurrent.futures
import http.cookiejar
import json
from pathlib import Path
import ssl
import urllib.request
import urllib.error
from urllib.parse import urlencode
import uuid

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--url",default="http://127.0.0.1/api/index.php")
    p.add_argument("--audio",type=Path,required=True)
    p.add_argument("--certificat",type=Path)
    p.add_argument("--session",type=Path,required=True,help="Fichier JSON privé contenant le jeton du compte de test")
    a=p.parse_args()
    jetonCompte=json.loads(a.session.read_text())["jeton"]
    jar=http.cookiejar.CookieJar()
    handlers=[urllib.request.ProxyHandler({}),urllib.request.HTTPCookieProcessor(jar)]
    if a.certificat:
        ctx=ssl.create_default_context(cafile=str(a.certificat))
        ctx.verify_flags|=ssl.VERIFY_X509_PARTIAL_CHAIN
        handlers.append(urllib.request.HTTPSHandler(context=ctx))
    client=urllib.request.build_opener(*handlers)
    controles=0
    def lire(route,params=None,data=None,headers=None):
        headers=dict(headers or {})
        if route=="oral-transcrire":headers["Authorization"]="Bearer "+jetonCompte
        requete=urllib.request.Request(a.url+"?"+urlencode({"route":route,**(params or {})}),data=data,headers=headers or {})
        try:
            with client.open(requete,timeout=45) as r:return r.status,json.load(r)
        except urllib.error.HTTPError as e:return e.code,json.load(e)
    def verifier(condition,message):
        nonlocal controles
        assert condition,message
        controles+=1;print("OK —",message,flush=True)
    statut,lecons=lire("lecons")
    verifier(statut==200 and len(lecons)==30,"Catalogue écrit disponible")
    oraux=[];ecrits=0
    for lecon in lecons:
        statut,exercices=lire("exercices",{"idLecon":lecon["idLecon"]})
        verifier(statut==200 and all(e["typeExo"]!="ecouter_repeter" for e in exercices),"Ancien client compatible : "+str(lecon["idLecon"]))
        ecrits+=len(exercices)
        statut,exercices=lire("oral-exercices",{"idLecon":lecon["idLecon"]})
        attendu=2 if lecon["niveauLecon"] in ["A1","A2","B1"] else 0
        verifier(statut==200 and len(exercices)==attendu,"Oral limité à A1–B1 : "+str(lecon["idLecon"]))
        oraux.extend(exercices)
    verifier(ecrits==204 and len(oraux)==30,"204 exercices écrits et 30 phrases orales distincts")
    verifier(lire("oral-exercices",{"idLecon":"1 OR 1=1"})[0]==400,"Paramètre de leçon invalide refusé")
    verifier(lire("oral-transcrire")[0]==405,"Méthode de transcription contrôlée")
    cafe=next(e for e in oraux if e["cleContenu"]=="mintza-oral-a1-cafe-01")
    autre=next(e for e in oraux if e["cleContenu"]=="mintza-oral-a1-saluer-01")
    statut,defi=lire("oral-session")
    verifier(statut==200 and len(defi["jeton"])==64 and bool(list(jar)),"Session anti-CSRF et cookie reçus")
    def envoyer(exercice,donnees,jeton=defi["jeton"]):
        limite="MintzaTest-"+uuid.uuid4().hex
        nom,mime=("essai.wav","audio/wav") if a.audio.suffix.lower()==".wav" else ("essai.m4a","audio/mp4")
        corps=(f'--{limite}\r\nContent-Disposition: form-data; name="exercice"\r\n\r\n{exercice}\r\n'
               f'--{limite}\r\nContent-Disposition: form-data; name="audio"; filename="{nom}"\r\nContent-Type: {mime}\r\n\r\n').encode()
        corps+=donnees+f"\r\n--{limite}--\r\n".encode()
        return lire("oral-transcrire",data=corps,headers={"Content-Type":"multipart/form-data; boundary="+limite,"X-Mintza-CSRF":jeton})
    verifier(envoyer(cafe["cleContenu"],a.audio.read_bytes(),jeton="invalide")[0]==403,"Envoi sans session valide refusé")
    verifier(envoyer("mintza-oral-inexistant",a.audio.read_bytes())[0]==404,"Exercice inconnu refusé avant inférence")
    statut,resultat=envoyer(cafe["cleContenu"],a.audio.read_bytes())
    verifier(statut==200 and resultat.get("reconnue") is True,"Audio correctement transcrit et phrase reconnue")
    verifier(resultat.get("evaluation")=={"pourcentage":100,"substitutions":0,"omissions":0,"ajouts":0,"motsAttendus":3},
             "Phrase exacte : 100 % et aucune différence")
    print("Transcription de référence :",resultat["transcription"],flush=True)
    statut,resultat=envoyer(autre["cleContenu"],a.audio.read_bytes())
    verifier(statut==200 and resultat.get("reconnue") is False,"Comparaison avec la phrase de l’exercice, pas une réussite automatique")
    note=resultat.get("evaluation",{})
    verifier(0<=note.get("pourcentage",-1)<100 and sum(note.get(k,0) for k in ["substitutions","omissions","ajouts"])>0,
             "Autre phrase : score inférieur à 100 % et différences expliquées")
    verifier(envoyer(cafe["cleContenu"],b"pas un son")[0]==422,"Audio illisible refusé")
    with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
        reponses=list(pool.map(lambda _:envoyer(cafe["cleContenu"],a.audio.read_bytes()),range(2)))
    verifier(sorted(s for s,_ in reponses)==[200,429],"Une seule inférence simultanée, message occupé pour la deuxième")
    print(f"{controles} contrôles HTTP réels réussis.",flush=True)

if __name__=="__main__":main()
