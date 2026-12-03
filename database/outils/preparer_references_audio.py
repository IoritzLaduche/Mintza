#!/usr/bin/env python3
"""Vérifie les ressources générées, prépare la page d’écoute et leur migration SQL."""
from pathlib import Path
import argparse
import hashlib
import html
import json

RACINE=Path(__file__).resolve().parents[2]

def sql(s):
    return "'" + str(s).replace("'", "''") + "'"

def verifier(repertoire,banque):
    manifest=json.loads((repertoire/"manifest.json").read_text())
    source=json.loads(banque.read_text())
    exercices={e["cleContenu"]:e for e in source["exercices"]}
    audios=manifest["audios"]
    if len(audios)!=30 or set(a["cleContenu"] for a in audios)!=set(exercices):
        raise ValueError("Il faut exactement une ressource par exercice oral.")
    if manifest["banqueSHA256"]!=hashlib.sha256(banque.read_bytes()).hexdigest():
        raise ValueError("La banque a changé depuis la génération.")
    for a in audios:
        cle=a["cleContenu"];p=repertoire/a["fichier"]
        if a["fichier"]!=cle+".mp3" or a["url"]!="audio/references/"+cle+".mp3":
            raise ValueError("Chemin de ressource invalide.")
        if a["niveau"] not in ("A1","A2","B1") or a["phrase"]!=exercices[cle]["contenuExo"]["phrase"]:
            raise ValueError("Phrase ou niveau incohérent.")
        if (a["statut"]!="a_valider" or a["synthetique"] is not True
            or not 0.3<a["dureeSecondes"]<=15 or a["canaux"]!=1):
            raise ValueError("Métadonnées audio invalides.")
        if not p.is_file() or p.stat().st_size!=a["octets"] or hashlib.sha256(p.read_bytes()).hexdigest()!=a["sha256"]:
            raise ValueError("Fichier audio absent ou altéré : "+cle)
    return manifest,exercices

def migration(manifest):
    s=[
        "-- Ressources synthétiques Antton : rattachement aux 30 exercices A1–B1.",
        "-- Après 04_repetition_orale.sql et le déploiement des fichiers audio.",
        "-- Aucun exercice publié, aucun texte déclaré relu, aucun audio déclaré validé.",
        "USE mintza_maquette;",
        "SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;",
        "SET @mode_sql_audio_initial = @@SESSION.sql_mode;",
        "SET SESSION sql_mode = IF(FIND_IN_SET('NO_BACKSLASH_ESCAPES', @mode_sql_audio_initial) > 0, @mode_sql_audio_initial, CONCAT_WS(',', NULLIF(@mode_sql_audio_initial, ''), 'NO_BACKSLASH_ESCAPES'));",
        "DROP TEMPORARY TABLE IF EXISTS mintza_audios_import;",
        """CREATE TEMPORARY TABLE mintza_audios_import (
    cle VARCHAR(100) PRIMARY KEY,
    phrase TEXT NOT NULL,
    url VARCHAR(255) NOT NULL,
    sourceAudio VARCHAR(255) NOT NULL,
    licence VARCHAR(100) NOT NULL,
    sha256 CHAR(64) NOT NULL,
    dureeMs INT UNSIGNED NOT NULL,
    voix VARCHAR(80) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;""",
    ]
    for a in manifest["audios"]:
        valeurs=[a["cleContenu"],a["phrase"],a["url"],a["source"],a["licence"],a["sha256"],
                 round(a["dureeSecondes"]*1000),manifest["voix"]]
        s.append("INSERT INTO mintza_audios_import VALUES ("+",".join(sql(v) for v in valeurs)+");")
    s+=["""DELIMITER //
CREATE OR REPLACE PROCEDURE mintza_importer_audios_v1()
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;
    START TRANSACTION;
    IF EXISTS (
        SELECT 1 FROM mintza_audios_import s LEFT JOIN Exercice e
        ON e.cleContenu COLLATE utf8mb4_unicode_ci = s.cle COLLATE utf8mb4_unicode_ci
        LEFT JOIN Lecon l ON l.idLecon = e.idLecon
        WHERE e.idExo IS NULL OR e.typeExo <> 'ecouter_repeter'
            OR l.niveauLecon NOT IN ('A1','A2','B1') OR l.archivee <> FALSE
            OR BINARY JSON_UNQUOTE(JSON_EXTRACT(e.contenuExo,'$.phrase')) <> BINARY s.phrase
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Exercice absent ou phrase modifiee : rattachement audio annule.';
    END IF;
    IF EXISTS (
        SELECT 1 FROM mintza_audios_import s JOIN Exercice e
        ON e.cleContenu COLLATE utf8mb4_unicode_ci = s.cle COLLATE utf8mb4_unicode_ci
        WHERE JSON_UNQUOTE(JSON_EXTRACT(e.contenuExo,'$.audioReference.statut')) = 'a_valider'
        AND COALESCE(JSON_UNQUOTE(JSON_EXTRACT(e.contenuExo,'$.audioReference.sha256')), '') COLLATE utf8mb4_unicode_ci
            <> s.sha256 COLLATE utf8mb4_unicode_ci
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Une autre ressource audio est deja en attente : aucune ressource remplacee.';
    END IF;
    UPDATE Exercice e JOIN mintza_audios_import s
        ON e.cleContenu COLLATE utf8mb4_unicode_ci = s.cle COLLATE utf8mb4_unicode_ci
    SET e.contenuExo=JSON_SET(e.contenuExo,
        '$.audioReference.url',s.url,
        '$.audioReference.statut','a_valider',
        '$.audioReference.source',s.sourceAudio,
        '$.audioReference.licence',s.licence,
        '$.audioReference.sha256',s.sha256,
        '$.audioReference.dureeMs',s.dureeMs,
        '$.audioReference.voix',s.voix,
        '$.audioReference.synthetique',JSON_EXTRACT('true','$'))
    WHERE e.publie=FALSE
      AND JSON_UNQUOTE(JSON_EXTRACT(e.contenuExo,'$.audioReference.statut')) IN ('a_produire','a_valider');
    COMMIT;
END//
DELIMITER ;
CALL mintza_importer_audios_v1();
DROP PROCEDURE mintza_importer_audios_v1;
DROP TEMPORARY TABLE mintza_audios_import;
SET SESSION sql_mode=@mode_sql_audio_initial;
"""]
    return "\n".join(s)

def page(manifest,exercices):
    esc=html.escape
    sections=[]
    for niveau in ["A1","A2","B1"]:
        cartes=[]
        for a in manifest["audios"]:
            if a["niveau"]!=niveau:continue
            trad=exercices[a["cleContenu"]]["contenuExo"]["traduction"]["fr"]
            cartes.append(f"""<article>
<p class="cle">{esc(a["cleContenu"])}</p>
<p lang="eu" class="phrase">{esc(a["phrase"])}</p>
<p>{esc(trad)}</p>
<audio controls preload="none" aria-label="{esc('Écouter : '+a['phrase'],quote=True)}" src="{esc(a['fichier'],quote=True)}"></audio>
<p class="etat">Référence synthétique · Ahots sintetikoa · {a["dureeSecondes"]:.1f} s</p>
</article>""")
        sections.append(f"<section><h2>{niveau}</h2><div class='grille'>{''.join(cartes)}</div></section>")
    return """<!doctype html>
<html lang="fr"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Mintza — Références orales</title>
<style>
body{font-family:system-ui,sans-serif;background:#f6f5ee;color:#153a2e;margin:0;padding:24px}
main{max-width:1100px;margin:auto}h1{font-size:clamp(1.7rem,5vw,2.7rem)}
.grille{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,290px),1fr));gap:16px}
article{background:white;border:1px solid #d5dfd4;border-radius:18px;padding:18px}
.phrase{font-size:1.15rem;font-weight:650}.cle,.etat{font-size:.8rem;color:#59685e}
audio{width:100%;margin-top:8px}.notice{max-width:75ch;line-height:1.6}
a{color:#00643e}
</style></head><body><main>
<h1>Mintza — Écouter puis répéter</h1>
<p lang="eu">Entzun eta errepikatu</p>
<p class="notice">30 références en basque, voix synthétique Antton.
Les références ont été autorisées pour l’entraînement iOS sur demande de l’utilisateur.
Le contrôle automatique ne certifie pas la prononciation et ne remplace pas une évaluation par un enseignant.</p>
<p><a href="ATTRIBUTION.md">Sources et crédits</a> · <a href="manifest.json">Manifeste technique</a></p>
"""+"".join(sections)+"</main></body></html>\n"

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--references",type=Path,default=RACINE/"serveur/public/audio/references")
    parser.add_argument("--banque",type=Path,default=RACINE/"database/repetition_orale_20261202.json")
    parser.add_argument("--sql",type=Path,default=RACINE/"database/05_audios_reference.sql")
    parser.add_argument("--verifier",action="store_true")
    a=parser.parse_args()
    manifest,exercices=verifier(a.references,a.banque)
    sorties={a.sql:migration(manifest),a.references/"index.html":page(manifest,exercices)}
    if a.verifier:
        for fichier,texte in sorties.items():
            if not fichier.is_file() or fichier.read_text()!=texte:
                raise SystemExit("Fichier à régénérer : "+str(fichier))
        print("30 MP3, manifeste, page d’écoute et migration cohérents.")
    else:
        for fichier,texte in sorties.items():
            fichier.parent.mkdir(parents=True,exist_ok=True)
            fichier.write_text(texte)
        print("Page d’écoute et migration des 30 références préparées.")

if __name__=="__main__":
    main()
