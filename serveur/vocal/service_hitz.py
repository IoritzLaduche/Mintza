#!/usr/bin/env python3
"""Service ASR privé : un modèle CPU, une inférence à la fois, aucun audio conservé."""
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import hmac
import json
import logging
import os
from pathlib import Path
import subprocess
import tempfile
import threading
import time

MAX_BYTES=2*1024*1024
MAX_SECONDS=15.5

class AudioInvalide(Exception):
    pass

def decoder_audio(contenu: bytes, dossier: Path) -> Path:
    if not contenu or len(contenu)>MAX_BYTES:
        raise AudioInvalide("taille")
    entree=dossier/"entree.bin";sortie=dossier/"entree.wav"
    entree.write_bytes(contenu)
    try:
        p=subprocess.run(["/usr/bin/ffprobe","-v","error","-protocol_whitelist","file,pipe",
            "-show_entries","format=format_name:stream=codec_type","-of","json",str(entree)],
            capture_output=True,timeout=5,check=True)
        info=json.loads(p.stdout)
        formats=set(info.get("format",{}).get("format_name","").split(","))
        if not formats.intersection({"wav","mp3","ogg","matroska","webm","mov","mp4","m4a","flac","aac"}):
            raise AudioInvalide("format")
        streams=info.get("streams",[])
        if not streams or any(s.get("codec_type")!="audio" for s in streams):
            raise AudioInvalide("piste")
        subprocess.run(["/usr/bin/ffmpeg","-v","error","-nostdin","-protocol_whitelist","file,pipe",
            "-i",str(entree),"-t","16","-ac","1","-ar","16000","-c:a","pcm_s16le",str(sortie)],
            capture_output=True,timeout=12,check=True)
        import wave
        with wave.open(str(sortie),"rb") as wav:
            duree=wav.getnframes()/wav.getframerate()
        if duree<0.25 or duree>MAX_SECONDS:
            raise AudioInvalide("duree")
        return sortie
    except (subprocess.SubprocessError, ValueError, OSError) as exc:
        raise AudioInvalide("decodage") from exc

def charger_transcripteur(chemin):
    os.environ.setdefault("OMP_NUM_THREADS","1")
    os.environ.setdefault("MKL_NUM_THREADS","1")
    import torch
    torch.set_num_threads(1)
    torch.set_num_interop_threads(1)
    import nemo.collections.asr as asr
    from nemo.utils import logging as nemo_logging
    from omegaconf import open_dict
    nemo_logging.set_verbosity(logging.ERROR)
    modele=asr.models.ASRModel.restore_from(chemin,map_location=torch.device("cpu"))
    modele=modele.cpu().eval()
    cfg=modele.cfg.decoding
    with open_dict(cfg): cfg.strategy="greedy"
    modele.change_decoding_strategy(cfg)
    def transcrire(wav):
        with torch.inference_mode():
            sorties=modele.transcribe(audio=[str(wav)],batch_size=1,num_workers=0,
                                      return_hypotheses=True,verbose=False)
        if isinstance(sorties,tuple):sorties=sorties[0]
        texte=sorties[0] if isinstance(sorties[0],str) else sorties[0].text
        return str(texte).strip()[:2000]
    return transcrire

def creer_serveur(adresse, jeton, transcrire):
    verrou=threading.BoundedSemaphore(1)
    class Requete(BaseHTTPRequestHandler):
        server_version="MintzaVocal/1"
        def log_message(self,*args):pass  # Ne pas journaliser les enregistrements ni les transcriptions.
        def repondre(self,statut,objet):
            corps=json.dumps(objet,ensure_ascii=False).encode()
            self.send_response(statut)
            self.send_header("Content-Type","application/json; charset=utf-8")
            self.send_header("Content-Length",str(len(corps)))
            self.send_header("Cache-Control","no-store")
            self.send_header("Connection","close")
            self.end_headers()
            self.close_connection=True
            try:self.wfile.write(corps)
            except (BrokenPipeError,ConnectionResetError):pass
        def autorise(self):
            return hmac.compare_digest(self.headers.get("X-Mintza-Interne",""),jeton)
        def do_GET(self):
            if not self.autorise():return self.repondre(403,{"erreur":"Interdit."})
            if self.path!="/sante":return self.repondre(404,{"erreur":"Route inconnue."})
            self.repondre(200,{"statut":"pret"})
        def do_POST(self):
            if not self.autorise():return self.repondre(403,{"erreur":"Interdit."})
            if self.path!="/transcrire":return self.repondre(404,{"erreur":"Route inconnue."})
            longueur=self.headers.get("Content-Length","")
            if not longueur.isdecimal() or not 1<=int(longueur)<=MAX_BYTES:
                return self.repondre(413,{"erreur":"Fichier trop volumineux."})
            if not verrou.acquire(blocking=False):
                return self.repondre(429,{"erreur":"Le service vocal est occupé. Réessayez dans quelques secondes."})
            try:
                self.connection.settimeout(10)
                contenu=self.rfile.read(int(longueur))
                if len(contenu)!=int(longueur):raise AudioInvalide("incomplet")
                debut=time.monotonic()
                with tempfile.TemporaryDirectory(prefix="mintza-audio-") as temp:
                    wav=decoder_audio(contenu,Path(temp))
                    texte=transcrire(wav)
                self.repondre(200,{"transcription":texte,"dureeTraitement":round(time.monotonic()-debut,3)})
            except AudioInvalide:
                self.repondre(422,{"erreur":"Envoyez un enregistrement audio lisible de 15 secondes maximum."})
            except Exception:
                logging.exception("Échec du traitement vocal")
                self.repondre(503,{"erreur":"Le service vocal est momentanément indisponible."})
            finally:verrou.release()
    class Serveur(ThreadingHTTPServer):
        daemon_threads=True
        allow_reuse_address=True
    return Serveur(adresse,Requete)

def main():
    jeton=os.environ.get("MINTZA_VOCAL_JETON","")
    modele=os.environ.get("MINTZA_VOCAL_MODELE","")
    if len(jeton)<32 or not Path(modele).is_file():
        raise SystemExit("Configuration vocale absente.")
    import gc
    import shutil
    temp_root=Path(os.environ.get("TMPDIR","/tmp"))
    temp_root.mkdir(parents=True,exist_ok=True)
    for ancien in temp_root.glob("mintza-audio-*"):
        if ancien.is_dir() and not ancien.is_symlink():shutil.rmtree(ancien)
    transcrire=charger_transcripteur(modele)
    gc.collect()
    try:
        import ctypes
        ctypes.CDLL("libc.so.6").malloc_trim(0)
    except (OSError,AttributeError):pass
    serveur=creer_serveur(("127.0.0.1",8765),jeton,transcrire)
    print("Modèle HiTZ prêt sur 127.0.0.1:8765.",flush=True)
    serveur.serve_forever()

if __name__=="__main__":main()
