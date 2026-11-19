#!/usr/bin/env python3
"""Génère le SQL réexécutable et le catalogue de démonstration à partir des sources JSON."""
from pathlib import Path
import json

RACINE = Path(__file__).resolve().parents[2]
BASE = RACINE / 'database'
NIVEAUX = ['A1', 'A2', 'B1', 'B2', 'C1', 'C2']

def sql(texte):
    return "'" + str(texte).replace("'", "''") + "'"

def compacte(objet):
    return json.dumps(objet, ensure_ascii=False, separators=(',', ':'))

def generer():
    source = json.loads((BASE / 'contenus_20261119.json').read_text())
    initial = json.loads((BASE / 'catalogue_thematique_initial.json').read_text())
    demo_path = RACINE / 'serveur/sources/donnees_exemple/catalogue.json'
    commerces = json.loads(demo_path.read_text())['commerces']
    lignes = [
        '-- Contenus originaux Mintza : 24 leçons, 144 exercices. Réexécutable sans doublon.',
        '-- Archive uniquement les six leçons « Découvrir les exercices » ; aucune progression supprimée.',
        '-- Les DDL sont additifs ; les insertions et l’archivage sont dans une transaction.',
        'USE mintza_maquette;', 'SET NAMES utf8mb4;',
        'ALTER TABLE Lecon ADD COLUMN IF NOT EXISTS archivee BOOLEAN NOT NULL DEFAULT FALSE;',
        'ALTER TABLE Lecon ADD COLUMN IF NOT EXISTS cleContenu VARCHAR(80) NULL;',
        'CREATE UNIQUE INDEX IF NOT EXISTS uq_lecon_cle_contenu ON Lecon(cleContenu);',
        'SET @mode_sql_initial = @@SESSION.sql_mode;',
        "SET SESSION sql_mode = IF(FIND_IN_SET('NO_BACKSLASH_ESCAPES', @mode_sql_initial) > 0, @mode_sql_initial, CONCAT_WS(',', NULLIF(@mode_sql_initial, ''), 'NO_BACKSLASH_ESCAPES'));",
        'START TRANSACTION;',
        'UPDATE Lecon SET archivee = TRUE WHERE ' + ' OR '.join(
            f'(niveauLecon = {sql(niveau)} AND titreLecon = {sql("Découvrir les exercices " + niveau)})' for niveau in NIVEAUX) + ';'
    ]
    lecons = list(initial['lecons'])
    exercices = list(initial['exercices'])
    for i, lecon in enumerate(source['lecons']):
        niveau = lecon['niveauLecon']
        ordre = NIVEAUX.index(niveau) * 100 + i % 4 + 1
        lignes += [
            f'-- {niveau} : {lecon["titreLecon"]}',
            'INSERT INTO Lecon (cleContenu, titreLecon, niveauLecon, descriptionLecon, ordreLecon, archivee) VALUES (' +
            ', '.join([sql(lecon['cleContenu']), sql(lecon['titreLecon']), sql(niveau), sql(lecon['descriptionLecon']), str(ordre), 'FALSE']) +
            ') ON DUPLICATE KEY UPDATE titreLecon = VALUES(titreLecon), niveauLecon = VALUES(niveauLecon), descriptionLecon = VALUES(descriptionLecon), ordreLecon = VALUES(ordreLecon), archivee = FALSE;',
            'SET @id_lecon = (SELECT idLecon FROM Lecon WHERE cleContenu = ' + sql(lecon['cleContenu']) + ');'
        ]
        id_demo = 1001 + i
        lecons.append({'idLecon': id_demo, 'titreLecon': lecon['titreLecon'], 'niveauLecon': niveau,
                       'descriptionLecon': lecon['descriptionLecon'], 'ordreLecon': ordre})
        for j, exercice in enumerate(lecon['exercices'], start=1):
            contenu, reponse = compacte(exercice['contenuExo']), compacte(exercice['reponseExo'])
            lignes.append('INSERT INTO Exercice (idLecon, typeExo, libelleExo, contenuExo, reponseExo, explicationExo, ordreExo) VALUES (' +
                          ', '.join(['@id_lecon', sql(exercice['typeExo']), sql(exercice['libelleExo']), sql(contenu), sql(reponse), sql(exercice['explicationExo']), str(j)]) +
                          ') ON DUPLICATE KEY UPDATE typeExo = VALUES(typeExo), libelleExo = VALUES(libelleExo), contenuExo = VALUES(contenuExo), reponseExo = VALUES(reponseExo), explicationExo = VALUES(explicationExo);')
            exercices.append(dict(exercice, idExo=10001 + i * 10 + j, idLecon=id_demo, ordreExo=j))
    lignes += ['COMMIT;', 'SET SESSION sql_mode = @mode_sql_initial;', '']
    (BASE / '03_contenus_pedagogiques.sql').write_text('\n'.join(lignes))
    # Le fichier de démonstration garde les JSON SQL sous forme de chaînes : le dépôt PHP les décode.
    for exercice in exercices:
        for cle in ['contenuExo', 'reponseExo']:
            if not isinstance(exercice[cle], str): exercice[cle] = compacte(exercice[cle])
    demo_path.write_text(json.dumps({'lecons': sorted(lecons, key=lambda l:(l['ordreLecon'], l['idLecon'])),
                                     'exercices': exercices, 'commerces': commerces}, ensure_ascii=False, indent=2) + '\n')
    apercu = {'lecons': lecons, 'exercices': []}
    for exercice in exercices:
        copie = dict(exercice)
        for cle in ['contenuExo', 'reponseExo']:
            copie[cle] = json.loads(copie[cle])
        apercu['exercices'].append(copie)
    (RACINE / 'Mintza/Mintza/Ressources/catalogue_apercu.json').write_text(json.dumps(apercu, ensure_ascii=False, indent=2) + '\n')
    print(f'{len(lecons)} leçons, {len(exercices)} exercices dans le catalogue complet.')

if __name__ == '__main__':
    generer()
