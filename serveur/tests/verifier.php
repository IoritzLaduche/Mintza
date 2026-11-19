<?php
declare(strict_types=1);
// Contrôles en processus séparés : aucun serveur ni base nécessaires.
$pointEntree = realpath(__DIR__ . '/../public/index.php');
$programme = <<<'CODE'
parse_str($argv[1], $_GET);
$_SERVER['REQUEST_METHOD'] = $argv[2];
register_shutdown_function(function () { fwrite(STDERR, (string) (http_response_code() ?: 200)); });
require $argv[3];
CODE;
function envoyerRequete(string $requete, string $methode = 'GET', string $mode = 'demonstration'): array
{
    global $programme, $pointEntree;
    $processus = proc_open([PHP_BINARY, '-r', $programme, $requete, $methode, $pointEntree],
        [1 => ['pipe', 'w'], 2 => ['pipe', 'w']], $flux, null,
        array_merge(getenv(), ['MINTZA_MODE' => $mode]));
    $corps = stream_get_contents($flux[1]);
    $erreur = stream_get_contents($flux[2]);
    fclose($flux[1]); fclose($flux[2]);
    $codeSortie = proc_close($processus);
    if ($codeSortie !== 0) { throw new RuntimeException($erreur); }
    preg_match('/(\d{3})$/', $erreur, $correspondance);
    return [(int) ($correspondance[1] ?? 0), json_decode($corps, true, 512, JSON_THROW_ON_ERROR)];
}
function verifier(bool $valeur, string $libelle): void
{
    if (!$valeur) { throw new RuntimeException('ÉCHEC : ' . $libelle); }
    echo 'OK — ' . $libelle . PHP_EOL;
}
[$statut, $corps] = envoyerRequete('route=sante');
verifier($statut === 200 && $corps['mode'] === 'demonstration', 'PHP disponible sans base');
[$statut, $lecons] = envoyerRequete('route=lecons');
verifier($statut === 200 && count($lecons) === 30 && is_int($lecons[0]['idLecon']), '30 leçons et identifiants numériques');
$parNiveau = array_count_values(array_column($lecons, 'niveauLecon'));
foreach (['A1', 'A2', 'B1', 'B2', 'C1', 'C2'] as $niveau) {
    verifier(($parNiveau[$niveau] ?? 0) >= 4, 'au moins 4 leçons en ' . $niveau);
}
verifier(!array_filter($lecons, fn($lecon) => str_starts_with($lecon['titreLecon'], 'Découvrir les exercices')), 'leçons de découverte retirées');
$nombre = 0; $types = [];
foreach ($lecons as $lecon) {
    [$statut, $corps] = envoyerRequete('route=exercices&idLecon=' . $lecon['idLecon']);
    verifier($statut === 200 && count($corps) >= 6, 'au moins 6 exercices pour la leçon ' . $lecon['idLecon']);
    foreach ($corps as $exercice) {
        verifier(is_array($exercice['contenuExo']) && is_array($exercice['reponseExo']), 'JSON décodé pour ' . $exercice['idExo']);
        $nombre++; $types[$exercice['typeExo']] = true;
    }
}
verifier($nombre === 204 && count($types) === 7, '204 exercices couvrant 7 types');
verifier(envoyerRequete('route=exercices&idLecon=1')[0] === 404, 'ancienne leçon de découverte masquée');
[$statut, $corps] = envoyerRequete('route=commerces');
verifier($statut === 200 && count($corps) === 4 && !in_array(5, array_column($corps, 'idCommerce')), 'commerce en attente masqué');
verifier(is_float($corps[0]['latitude']), 'coordonnées numériques pour Swift');
foreach (['', '&idLecon=-1', '&idLecon=1 OR 1=1', '&idLecon[]=1', '&idLecon=4294967296'] as $suffixe) {
    verifier(envoyerRequete('route=exercices' . $suffixe)[0] === 400, 'paramètre refusé : ' . $suffixe);
}
verifier(envoyerRequete('route=exercices&idLecon=999')[0] === 404, 'leçon absente');
verifier(envoyerRequete('route=inconnue')[0] === 404, 'route absente');
verifier(envoyerRequete('route[]=sante')[0] === 400, 'route de mauvais type');
verifier(envoyerRequete('route=lecons', 'POST')[0] === 405, 'méthode refusée');
verifier(envoyerRequete('route=sante', 'GET', 'invalide')[0] === 500, 'configuration invalide');
// Le contrat écrit reste compatible avant et après la migration orale.
require_once __DIR__ . '/../sources/acces_donnees/catalogue.php';
verifier(exerciceCompatibleAvecClientActuel(['typeExo' => 'qcm']), 'ancien exercice sans indicateur de publication accepté');
verifier(exerciceCompatibleAvecClientActuel(['typeExo' => 'qcm', 'publie' => 1]), 'exercice écrit publié accepté');
verifier(!exerciceCompatibleAvecClientActuel(['typeExo' => 'qcm', 'publie' => 0]), 'exercice écrit non publié masqué');
verifier(!exerciceCompatibleAvecClientActuel(['typeExo' => 'ecouter_repeter', 'publie' => 0]), 'brouillon oral masqué au client actuel');
verifier(!exerciceCompatibleAvecClientActuel(['typeExo' => 'ecouter_repeter', 'publie' => 1]), 'oral même publié réservé au futur client compatible');
verifier(!exerciceCompatibleAvecClientActuel(['typeExo' => 'inconnu', 'publie' => 1]), 'format inconnu masqué');
echo "Tests terminés. Mode MariaDB non testé ici.\n";
