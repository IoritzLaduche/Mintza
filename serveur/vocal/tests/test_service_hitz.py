import importlib.util
import io
import json
from pathlib import Path
import tempfile
import threading
import unittest
import urllib.request
import urllib.error
import wave

CHEMIN=Path(__file__).resolve().parents[1]/"service_hitz.py"
spec=importlib.util.spec_from_file_location("service_hitz",CHEMIN)
service=importlib.util.module_from_spec(spec);spec.loader.exec_module(service)

def wav(duree=0.5):
    b=io.BytesIO()
    with wave.open(b,"wb") as w:
        w.setnchannels(1);w.setsampwidth(2);w.setframerate(16000)
        w.writeframes(b"\0\0"*int(16000*duree))
    return b.getvalue()

class ServiceTests(unittest.TestCase):
    def setUp(self):
        self.attente=threading.Event();self.entree=threading.Event()
        self.suspendre=False;self.chemin=None
        def transcrire(chemin):
            self.chemin=chemin
            if self.suspendre:
                self.entree.set();self.attente.wait(10)
            return "kaixo egun on"
        self.serveur=service.creer_serveur(("127.0.0.1",0),"a"*64,transcrire)
        self.thread=threading.Thread(target=self.serveur.serve_forever,daemon=True);self.thread.start()
        self.url="http://127.0.0.1:"+str(self.serveur.server_address[1])
    def tearDown(self):
        self.attente.set();self.serveur.shutdown();self.serveur.server_close();self.thread.join()
    def requete(self,path,data=None,jeton="a"*64):
        r=urllib.request.Request(self.url+path,data=data,headers={"X-Mintza-Interne":jeton})
        try:
            with urllib.request.urlopen(r,timeout=15) as rep:return rep.status,json.load(rep)
        except urllib.error.HTTPError as e:return e.code,json.load(e)
    def test_sante_et_secret(self):
        self.assertEqual(self.requete("/sante")[0],200)
        self.assertEqual(self.requete("/sante",jeton="incorrect")[0],403)
        self.assertEqual(self.requete("/transcrire",wav(),jeton="incorrect")[0],403)
    def test_audio_valide_et_suppression(self):
        statut,objet=self.requete("/transcrire",wav())
        self.assertEqual(statut,200);self.assertEqual(objet["transcription"],"kaixo egun on")
        self.assertFalse(self.chemin.exists())
    def test_audio_invalide(self):
        self.assertEqual(self.requete("/transcrire",b"pas un son")[0],422)
        self.assertEqual(self.requete("/transcrire",wav(0.1))[0],422)
    def test_duree_limitee(self):
        self.assertEqual(self.requete("/transcrire",wav(16))[0],422)
    def test_un_traitement_a_la_fois(self):
        self.suspendre=True
        resultats=[]
        premier=threading.Thread(target=lambda:resultats.append(self.requete("/transcrire",wav())))
        premier.start();self.assertTrue(self.entree.wait(10))
        self.assertEqual(self.requete("/transcrire",wav())[0],429)
        self.attente.set();premier.join(10)
        self.assertEqual(resultats[0][0],200)
    def test_aucun_modele_au_mauvais_chemin(self):
        self.assertEqual(self.requete("/inconnu",wav())[0],404)
        self.assertIsNone(self.chemin)

if __name__=="__main__":unittest.main()
