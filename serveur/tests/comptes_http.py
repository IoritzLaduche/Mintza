#!/usr/bin/env python3
"""Essais HTTPS réels sur deux sessions. Ne supprime jamais les comptes des utilisateurs.
Les seuls comptes temporaires créés sont consignés dans un fichier privé pour nettoyage SQL par l’opérateur.
"""
import argparse,concurrent.futures,http.cookiejar,json,secrets,ssl,urllib.request,urllib.error,uuid
from pathlib import Path
p=argparse.ArgumentParser(description=__doc__)
p.add_argument('--url',required=True);p.add_argument('--certificat',type=Path,required=True)
p.add_argument('--registre',type=Path,required=True);p.add_argument('--audio',type=Path)
a=p.parse_args();ctx=ssl.create_default_context(cafile=str(a.certificat));ctx.verify_flags|=ssl.VERIFY_X509_PARTIAL_CHAIN
registre=[];n=0

def verifier(condition,message):
 global n
 assert condition,message;n+=1;print('OK —',message,flush=True)
class Telephone:
 def __init__(self):
  self.jeton=None
  self.client=urllib.request.build_opener(urllib.request.ProxyHandler({}),urllib.request.HTTPSHandler(context=ctx),urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar()))
 def appeler(self,route,corps=None,headers=None,brut=None,auth=True):
  h={'Accept':'application/json',**(headers or {})}
  if self.jeton and auth:h['Authorization']='Bearer '+self.jeton
  if corps is not None:brut=json.dumps(corps,ensure_ascii=False).encode();h['Content-Type']='application/json'
  r=urllib.request.Request(a.url+'?route='+route,data=brut,headers=h)
  try:
   with self.client.open(r,timeout=45) as rep:return rep.status,json.load(rep)
  except urllib.error.HTTPError as e:return e.code,json.load(e)
 def lire(self):
  statut,e=self.appeler('compte-etat');assert statut==200,(statut,e);return e
 def pousser(self,ops):
  statut,e=self.appeler('compte-synchroniser',{'operations':ops});assert statut==200,(statut,e);return e

def nouveau(telephone):
 email='mintza-test-'+uuid.uuid4().hex+'@example.invalid';mot=secrets.token_urlsafe(24)
 statut,s=telephone.appeler('auth-inscription',{'email':email,'motDePasse':mot,'prenom':'Essai','nom':'Automatique','role':'apprenant'})
 assert statut==200,(statut,s)
 telephone.jeton=s['jeton'];registre.append({'id':s['profil']['idUtilisateur'],'email':email})
 a.registre.write_text(json.dumps(registre));a.registre.chmod(0o600)
 return email,mot,s

def op(type,**d):return {'id':str(uuid.uuid4()),'type':type,'baseRevision':0,'jour':'2026-12-14',**d}

A,B,C=Telephone(),Telephone(),Telephone()
verifier(A.appeler('compte-etat')[0]==401,'État privé sans session refusé')
email,mot,s=nouveau(A)
statut,s2=B.appeler('auth-connexion',{'email':email.upper(),'motDePasse':mot});B.jeton=s2.get('jeton')
verifier(statut==200 and s2['profil']['idUtilisateur']==s['profil']['idUtilisateur'],'Deux téléphones connectés au même compte')
verifier('motDePasseHash' not in s['profil'],'Aucune empreinte de mot de passe exposée')
verifier(C.appeler('auth-inscription',{'email':email,'motDePasse':mot,'prenom':'Autre','nom':'Essai'})[0]==409,'Pas de compte supplémentaire pour la même adresse')
statut,lecons=A.appeler('lecons');verifier(statut==200 and all(isinstance(l.get('versionContenu'),int) for l in lecons),'Versions du catalogue correctement typées')
l=next(l for l in lecons if l['niveauLecon']=='A1');statut,ex=A.appeler('exercices&idLecon='+str(l['idLecon']));total=len(ex)
evenement=op('lecon',leconID=l['idLecon'],score=2,total=total,versionContenu=l['versionContenu'])
with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
 reponses=list(pool.map(lambda tel:tel.pousser([evenement]),[A,B]))
e=B.lire();cle=str(l['idLecon'])
verifier(e['progression']['resultatsDistants'][cle]['bonnesReponses']==2,'Le résultat du téléphone A est visible sur B')
verifier(e['revision']==1 and sum(e['progression']['activites'].values())==1,'Deux envois simultanés du même UUID ne comptent qu’une fois')
with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
 futurs=[pool.submit(tel.pousser,[op('lecon',leconID=l['idLecon'],score=score,total=total,versionContenu=l['versionContenu'])]) for tel,score in [(A,total),(B,1)]]
 for f in futurs:f.result()
e=A.lire();verifier(e['progression']['resultatsDistants'][cle]['bonnesReponses']==total,'Écritures concurrentes : meilleur score préservé')
verifier(sum(e['progression']['activites'].values())==3,'Chaque vraie tentative est comptabilisée une fois')
A.pousser([op('profil',baseRevision=e['revision'],prenom='Ane',nom='Iriarte',objectif=3)])
e=B.lire();verifier(e['profil']['prenom']=='Ane' and e['profil']['objectif']==3,'Profil partagé entre téléphones')
r=B.pousser([op('profil',prenom='Ancien',nom='Profil',objectif=1)])
verifier(len(r['refusees'])==1 and r['profil']['prenom']=='Ane','Ancienne version signalée sans écraser le profil')
position={'versionTest':'debutant-v2','date':800000000,'niveauRecommande':'A1','scores':{},'totalQuestions':0,'debutant':True}
A.pousser([op('positionnement',baseRevision=e['revision'],positionnement=position)])
verifier(B.lire()['progression']['positionnement']['niveauRecommande']=='A1','Positionnement visible sur le second appareil')
nouveau(C);verifier(C.lire()['progression']['resultatsDistants']=={},'Autre utilisateur : aucune progression du premier compte')
if a.audio:
 statut,defi=A.appeler('oral-session');assert statut==200
 limite='MintzaCompte-'+uuid.uuid4().hex
 corps=(f'--{limite}\r\nContent-Disposition: form-data; name="exercice"\r\n\r\nmintza-oral-a1-cafe-01\r\n--{limite}\r\nContent-Disposition: form-data; name="audio"; filename="essai.wav"\r\nContent-Type: audio/wav\r\n\r\n').encode()+a.audio.read_bytes()+f'\r\n--{limite}--\r\n'.encode()
 headers={'Content-Type':'multipart/form-data; boundary='+limite,'X-Mintza-CSRF':defi['jeton']}
 verifier(A.appeler('oral-transcrire',headers=headers,brut=corps,auth=False)[0]==401,'Transcription sans compte refusée')
 statut,r=A.appeler('oral-transcrire',headers=headers,brut=corps)
 verifier(statut==200 and r['evaluation']['pourcentage']==100,'Transcription réelle et score oral sauvegardés')
 e=B.lire();verifier(e['progression']['scoresOraux']['mintza-oral-a1-cafe-01']==100,'Score oral visible sur le second appareil')
 activite=sum(e['progression']['activites'].values())
 statut,r=A.appeler('oral-transcrire',headers=headers,brut=corps)
 verifier(statut==200 and sum(B.lire()['progression']['activites'].values())==activite,'Réessai du même audio : pas de double activité')
statut,r=A.appeler('auth-mot-de-passe',{'motDePasse':'nouveau-'+mot,'ancienMotDePasse':mot})
verifier(statut==200,'Changement du mot de passe classique')
verifier(B.appeler('compte-etat')[0]==401,'Anciennes sessions révoquées après changement du mot de passe')
print(str(n)+' contrôles HTTPS sur deux sessions réussis. Comptes temporaires consignés pour nettoyage.',flush=True)
