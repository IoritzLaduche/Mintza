<?php
// Seul ce dossier public doit être accessible par le serveur web.
declare(strict_types=1);
ini_set('display_errors', '0');
require_once __DIR__ . '/../sources/reponse.php';
require_once __DIR__ . '/../sources/vocal.php';
require_once __DIR__ . '/../sources/authentification.php';
require_once __DIR__ . '/../sources/comptes.php';
require_once __DIR__ . '/../sources/synchronisation.php';
require_once __DIR__ . '/../sources/base_de_donnees.php';
require_once __DIR__ . '/../sources/acces_donnees/catalogue.php';
require_once __DIR__ . '/../sources/controleurs/catalogue.php';

try {
    if (is_file('/etc/mintza/maintenance-comptes')) { repondreEnJson(['erreur'=>'Mise à jour des comptes en cours. Réessayez dans quelques instants.'],503); }
    $route = $_GET['route'] ?? 'sante';
    if (!is_string($route)) {
        repondreEnJson(['erreur' => 'Route invalide.'], 400);
    }
    if (in_array($route,['auth-inscription','auth-connexion','auth-mot-de-passe','compte-etat','compte-synchroniser'],true)) { traiterCompte($route); }
    if (in_array($route, ['oral-exercices', 'oral-session', 'oral-transcrire'], true)) {
        traiterOral($route);
    }
    if (in_array($route, ['auth-defi', 'auth-google', 'auth-associer-google', 'auth-session', 'auth-deconnexion'], true)) {
        traiterAuthentification($route);
    }
    if (!in_array($route, ['sante', 'lecons', 'exercices', 'commerces'], true)) {
        repondreEnJson(['erreur' => 'Route introuvable.'], 404);
    }
    if (($_SERVER['REQUEST_METHOD'] ?? 'GET') !== 'GET') {
        header('Allow: GET');
        repondreEnJson(['erreur' => 'Méthode non autorisée.'], 405);
    }
    // La route sante teste PHP, pas la disponibilité de MariaDB.
    if ($route === 'sante') {
        repondreEnJson(['statut' => 'ok', 'application' => 'Mintza', 'mode' => modeDonnees()]);
    }
    match ($route) {
        'lecons' => listerLecons(),
        'exercices' => listerExercices(),
        'commerces' => listerCommerces(),
    };
} catch (ErreurVocale $erreur) {
    repondreEnJson(['erreur' => $erreur->getMessage()], $erreur->statut);
} catch (ErreurAuthentification $erreur) {
    repondreEnJson(['erreur' => $erreur->getMessage()], $erreur->statut);
} catch (PDOException $erreur) {
    error_log('Mintza : erreur SQL, code ' . $erreur->getCode());
    repondreEnJson(['erreur' => 'Base indisponible ou schéma non importé.'], 503);
} catch (Throwable $erreur) {
    error_log('Mintza : erreur interne de type ' . get_class($erreur));
    repondreEnJson(['erreur' => 'Erreur interne. Vérifier la configuration du serveur.'], 500);
}
