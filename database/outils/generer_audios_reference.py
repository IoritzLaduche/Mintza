#!/usr/bin/env python3
"""Synthèse ponctuelle des références orales basques. Aucun exercice n’est publié."""
from pathlib import Path
import argparse
import hashlib
from importlib.metadata import version
import json
import os
import shutil
import subprocess
import tempfile
import wave

RACINE = Path(__file__).resolve().parents[2]
VOIX = "eu_ES-antton-medium"
SOURCE = "https://huggingface.co/rhasspy/piper-voices/tree/main/eu/eu_ES/antton/medium"
CREDITS = """# Audios de référence synthétiques Mintza

Ces fichiers ont été générés automatiquement à partir des phrases originales
de Mintza avec Piper et la voix basque eu_ES-antton-medium.

- Moteur : Piper, Open Home Foundation / OHF-Voice.
  https://github.com/OHF-Voice/piper1-gpl
  Le moteur est distribué sous GPL-3.0 ; il n’est pas embarqué dans l’application.
- Voix Piper : Antton, publiée dans rhasspy/piper-voices.
  https://huggingface.co/rhasspy/piper-voices/tree/main/eu/eu_ES/antton/medium
- Jeu de données : Itzune, antton-dataset.
  https://huggingface.co/datasets/itzune/antton-dataset
- Voix d’origine : HiTZ / Aholab, Université du Pays basque UPV/EHU,
  projet ILENIA. https://huggingface.co/HiTZ/TTS-eu_antton
- Licence de la ressource vocale annoncée dans MODEL_CARD : CC BY 4.0.
  https://creativecommons.org/licenses/by/4.0/

Adaptations réalisées : synthèse des phrases Mintza, débit ralenti de 10 %
(length_scale 1.1), volume 0.9 puis encodage MP3 mono à 128 kbit/s.
Les textes, durées, empreintes et versions sont décrits dans manifest.json.
La fiche MODEL_CARD d’origine est conservée à côté de ce document.

Les voix sont synthétiques. Le contrôle technique et une éventuelle comparaison
avec une transcription ASR ne constituent pas une validation pédagogique.
Les exercices et les audios restent à valider avant leur publication.
"""

def empreinte(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()

def generer(banque, modele, sortie, wavs):
    # Imports différés : --help et les validations de source ne nécessitent pas Piper.
    from piper import PiperVoice, SynthesisConfig
    donnees = json.loads(banque.read_text())
    exercices = donnees["exercices"]
    if len(exercices) != 30 or len({e["cleContenu"] for e in exercices}) != 30:
        raise ValueError("Banque inattendue : 30 clés uniques sont requises.")
    for e in exercices:
        if e["typeExo"] != "ecouter_repeter" or e["lecon"]["niveauLecon"] not in ("A1", "A2", "B1"):
            raise ValueError("Le format est réservé aux niveaux A1–B1.")
        cle=e["cleContenu"]
        if not cle or any(c not in "abcdefghijklmnopqrstuvwxyz0123456789-" for c in cle):
            raise ValueError("Clé de fichier invalide.")
        if e["contenuExo"]["phrase"] not in e["reponseExo"]["textesAcceptes"]:
            raise ValueError("Phrase absente des réponses acceptées.")
    sortie.mkdir(parents=True,exist_ok=True)
    wavs.mkdir(parents=True,exist_ok=True)
    for e in exercices:
        if (sortie/(e["cleContenu"]+".mp3")).exists() or (wavs/(e["cleContenu"]+".wav")).exists():
            raise FileExistsError("Un audio existe déjà ; choisir un nouveau dossier de génération.")
    if not modele.is_file() or not modele.with_suffix(".onnx.json").is_file():
        raise FileNotFoundError("Modèle Piper ou configuration manquant.")
    if not (modele.parent/"SOURCE.json").is_file():
        raise FileNotFoundError("SOURCE.json doit indiquer la révision du modèle.")
    carte=modele.parent/"MODEL_CARD"
    if not carte.is_file():
        raise FileNotFoundError("La fiche de licence MODEL_CARD doit être conservée.")
    cfg=json.loads(modele.with_suffix(".onnx.json").read_text())
    if cfg.get("espeak",{}).get("voice") != "eu":
        raise ValueError("Le modèle doit utiliser la langue basque eu.")
    config=SynthesisConfig(length_scale=1.1,volume=0.9)
    voix=PiperVoice.load(str(modele),use_cuda=False)
    resultats=[]
    with tempfile.TemporaryDirectory(prefix="mintza-tts-") as temp:
        temp=Path(temp)
        for i,e in enumerate(exercices,1):
            cle=e["cleContenu"]; texte=e["contenuExo"]["phrase"]
            wav=temp/(cle+".wav"); mp3=temp/(cle+".mp3")
            with wave.open(str(wav),"wb") as f:
                voix.synthesize_wav(texte,f,syn_config=config)
            with wave.open(str(wav),"rb") as f:
                duree=f.getnframes()/f.getframerate()
                if f.getnchannels()!=1 or f.getsampwidth()!=2 or not (0.3<duree<=15):
                    raise ValueError("Audio hors des limites attendues : "+cle)
                frequence=f.getframerate()
            subprocess.run(["ffmpeg","-v","error","-nostdin","-i",str(wav),"-codec:a","libmp3lame",
                            "-b:a","128k","-ac","1","-map_metadata","-1",str(mp3)],check=True)
            # Décodage complet pour détecter les fichiers tronqués ou invalides.
            subprocess.run(["ffmpeg","-v","error","-nostdin","-i",str(mp3),"-f","null","-"],check=True)
            resultats.append({
                "cleContenu":cle,"niveau":e["lecon"]["niveauLecon"],"phrase":texte,
                "url":"audio/references/"+cle+".mp3","fichier":cle+".mp3",
                "statut":"a_valider","source":SOURCE,"licence":"CC BY 4.0",
                "dureeSecondes":round(duree,3),"frequenceHz":frequence,"canaux":1,
                "sha256":empreinte(mp3),"octets":mp3.stat().st_size,"synthetique":True,
            })
            print(f"{i:02}/{len(exercices)} — {cle} : {duree:.2f} s",flush=True)
        for e in exercices:
            cle=e["cleContenu"]
            shutil.copyfile(temp/(cle+".wav"),wavs/(cle+".wav"))
            shutil.copyfile(temp/(cle+".mp3"),sortie/(cle+".mp3"))
    manifeste={
        "version":1,"banqueVersion":donnees["version"],"banqueSHA256":empreinte(banque),
        "voix":VOIX,"moteur":"Piper","versionPiper":version("piper-tts"),
        "origineModele":json.loads((modele.parent/"SOURCE.json").read_text()),
        "modeleSHA256":empreinte(modele),"configurationSHA256":empreinte(modele.with_suffix(".onnx.json")),
        "parametres":{"length_scale":1.1,"volume":0.9,"format":"mp3","debitKbit":128},
        "validation":"a_valider","audios":resultats,
    }
    (sortie/"manifest.json").write_text(json.dumps(manifeste,ensure_ascii=False,indent=2)+"\n")
    (sortie/"ATTRIBUTION.md").write_text(CREDITS)
    shutil.copyfile(carte,sortie/"MODEL_CARD")
    print(f"{len(resultats)} références générées, non publiées.",flush=True)

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--banque",type=Path,default=RACINE/"database/repetition_orale_20261202.json")
    parser.add_argument("--modele",type=Path,required=True)
    parser.add_argument("--sortie",type=Path,required=True)
    parser.add_argument("--wavs",type=Path,required=True)
    a=parser.parse_args()
    generer(a.banque,a.modele,a.sortie,a.wavs)

if __name__=="__main__":
    main()
