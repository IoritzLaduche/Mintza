<?php
declare(strict_types=1);

// Ici se trouvent les lectures de données. Aucun affichage ni code HTTP.
function catalogueExemple(): array
{
    return json_decode(
        file_get_contents(__DIR__ . '/../donnees_exemple/catalogue.json'),
        true, 512, JSON_THROW_ON_ERROR
    );
}

// Le contrat actuel de l’app ne décode que les sept formats écrits.
// Les brouillons et le futur format oral ne doivent jamais être transmis à ce client.
function exerciceCompatibleAvecClientActuel(array $ligne): bool
{
    return (bool) ($ligne['publie'] ?? true)
        && in_array($ligne['typeExo'] ?? '', [
            'qcm', 'vrai_faux', 'phrase_trou', 'dialogue',
            'association', 'ordre_mots', 'comprehension_ecrite',
        ], true);
}

function chercherLecons(): array
{
    if (modeDonnees() === 'demonstration') {
        $lignes = catalogueExemple()['lecons'];
    } else {
        $lignes = connexionBase()->query(
            'SELECT idLecon, titreLecon, niveauLecon, descriptionLecon, ordreLecon, versionContenu
             FROM Lecon WHERE archivee = FALSE ORDER BY ordreLecon, idLecon'
        )->fetchAll();
    }
    foreach ($lignes as &$ligne) {
        $ligne['idLecon'] = (int) $ligne['idLecon'];
        $ligne['ordreLecon'] = (int) $ligne['ordreLecon'];
        if (isset($ligne['versionContenu'])) { $ligne['versionContenu'] = (int)$ligne['versionContenu']; }
    }
    return $lignes;
}

// null = leçon inexistante ; [] = leçon existante sans exercice.
function chercherExercices(int $identifiantLecon): ?array
{
    if (modeDonnees() === 'demonstration') {
        $donnees = catalogueExemple();
        if (!in_array($identifiantLecon, array_column($donnees['lecons'], 'idLecon'), true)) {
            return null;
        }
        $lignes = array_values(array_filter($donnees['exercices'],
            fn(array $ligne): bool => $ligne['idLecon'] === $identifiantLecon
                && exerciceCompatibleAvecClientActuel($ligne)));
    } else {
        $connexion = connexionBase();
        $verification = $connexion->prepare('SELECT idLecon FROM Lecon WHERE idLecon = ? AND archivee = FALSE');
        $verification->execute([$identifiantLecon]);
        if ($verification->fetch() === false) {
            return null;
        }
        $requete = $connexion->prepare(
            "SELECT * FROM Exercice WHERE idLecon = ?
               AND typeExo IN ('qcm', 'vrai_faux', 'phrase_trou', 'dialogue',
                               'association', 'ordre_mots', 'comprehension_ecrite')
             ORDER BY ordreExo, idExo"
        );
        $requete->execute([$identifiantLecon]);
        $lignes = array_values(array_filter($requete->fetchAll(), 'exerciceCompatibleAvecClientActuel'));
    }
    foreach ($lignes as &$ligne) {
        // Ne pas exposer les clés de contenu ni les autres colonnes internes.
        $ligne = array_intersect_key($ligne, array_flip([
            'idExo', 'idLecon', 'typeExo', 'libelleExo', 'contenuExo',
            'reponseExo', 'explicationExo', 'ordreExo',
        ]));
        foreach (['idExo', 'idLecon', 'ordreExo'] as $cle) {
            $ligne[$cle] = (int) $ligne[$cle];
        }
        // JSON SQL -> objets JSON dans la réponse, sans double encodage.
        foreach (['contenuExo', 'reponseExo'] as $cle) {
            $ligne[$cle] = json_decode($ligne[$cle], false, 512, JSON_THROW_ON_ERROR);
        }
    }
    return $lignes;
}

function chercherCommercesValides(): array
{
    if (modeDonnees() === 'demonstration') {
        $lignes = array_values(array_filter(catalogueExemple()['commerces'],
            fn(array $ligne): bool => $ligne['statut'] === 'valide'));
    } else {
        $lignes = connexionBase()->query(
            "SELECT idCommerce, nomCommerce, categorie, adresse, ville,
                    latitude, longitude, descriptionCommerce, horaires, imageUrl, statut
             FROM Commerce WHERE statut = 'valide' ORDER BY idCommerce"
        )->fetchAll();
    }
    foreach ($lignes as &$ligne) {
        $ligne['idCommerce'] = (int) $ligne['idCommerce'];
        foreach (['latitude', 'longitude'] as $cle) {
            $ligne[$cle] = $ligne[$cle] === null ? null : (float) $ligne[$cle];
        }
    }
    return $lignes;
}
