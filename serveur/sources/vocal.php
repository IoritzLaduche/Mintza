<?php
declare(strict_types=1);

final class ErreurVocale extends RuntimeException
{
    public function __construct(string $message, public readonly int $statut = 400) { parent::__construct($message); }
}

function configurationVocale(): array
{
    $chemin = getenv('MINTZA_CONFIGURATION_VOCALE') ?: '/etc/mintza/vocal.php';
    if (!is_readable($chemin)) { throw new ErreurVocale('Le service vocal est momentanément indisponible.', 503); }
    $c = require $chemin;
    if (!is_array($c) || !is_string($c['jeton'] ?? null) || strlen($c['jeton']) < 32
        || !is_string($c['cacheLimites'] ?? null)) {
        throw new ErreurVocale('Le service vocal est momentanément indisponible.', 503);
    }
    return $c;
}

function normaliserParole(string $texte): string
{
    if (class_exists('Normalizer')) { $texte = Normalizer::normalize($texte, Normalizer::FORM_KC) ?: $texte; }
    $texte = mb_strtolower($texte, 'UTF-8');
    return trim(preg_replace('/[^\p{L}\p{N}]+/u', ' ', $texte) ?? '');
}

/** Distance minimale entre suites de mots : remplacement, omission et ajout coûtent chacun 1.
 * Score = 100 × max(0, 1 − distance / nombre de mots attendus), arrondi.
 * La meilleure variante autorisée est retenue. 100 reste réservé à une correspondance exacte.
 * Ce score compare une transcription, il ne mesure pas directement les phonèmes.
 */
function evaluerRepetitionOrale(string $transcription, array $references): array
{
    $texte = normaliserParole($transcription);
    $entendus = $texte === '' ? [] : explode(' ', $texte);
    $meilleur = null;
    foreach ($references as $reference) {
        if (!is_string($reference)) { continue; }
        $reference = normaliserParole($reference);
        if ($reference === '') { continue; }
        $attendus = explode(' ', $reference);
        $n = count($attendus); $m = count($entendus);
        // Une cellule contient [distance, substitutions, omissions, ajouts].
        $ligne = [];
        for ($j = 0; $j <= $m; $j++) { $ligne[] = [$j, 0, 0, $j]; }
        for ($i = 1; $i <= $n; $i++) {
            $suivante = [[$i, 0, $i, 0]];
            for ($j = 1; $j <= $m; $j++) {
                $diagonale = $ligne[$j - 1];
                if ($attendus[$i - 1] !== $entendus[$j - 1]) { $diagonale[0]++; $diagonale[1]++; }
                $omission = $ligne[$j]; $omission[0]++; $omission[2]++;
                $ajout = $suivante[$j - 1]; $ajout[0]++; $ajout[3]++;
                // En cas d’égalité, priorité diagonale, puis omission, puis ajout.
                $choix = $diagonale;
                if ($omission[0] < $choix[0]) { $choix = $omission; }
                if ($ajout[0] < $choix[0]) { $choix = $ajout; }
                $suivante[] = $choix;
            }
            $ligne = $suivante;
        }
        [$distance, $substitutions, $omissions, $ajouts] = $ligne[$m];
        $taux = $distance / $n;
        if ($meilleur === null || $taux < $meilleur['taux']) {
            $meilleur = ['taux' => $taux, 'pourcentage' => min($distance === 0 ? 100 : 99,
                max(0, (int) round(100 * (1 - $taux)))), 'substitutions' => $substitutions,
                'omissions' => $omissions, 'ajouts' => $ajouts, 'motsAttendus' => $n];
        }
    }
    if ($meilleur === null) { throw new RuntimeException('Référence orale invalide.'); }
    unset($meilleur['taux']);
    return $meilleur;
}

function exercicesOraux(int $idLecon): array
{
    $bdd = connexionBase();
    $q = $bdd->prepare("SELECT e.idExo, e.idLecon, e.cleContenu, e.contenuExo, l.niveauLecon
        FROM Exercice e JOIN Lecon l USING(idLecon)
        WHERE e.idLecon=? AND e.typeExo='ecouter_repeter' AND e.publie=TRUE
          AND l.archivee=FALSE AND l.niveauLecon IN ('A1','A2','B1') ORDER BY e.ordreExo,e.idExo");
    $q->execute([$idLecon]);
    $resultat = [];
    foreach ($q->fetchAll() as $ligne) {
        $c = json_decode($ligne['contenuExo'], true, 512, JSON_THROW_ON_ERROR);
        if (($c['audioReference']['statut'] ?? '') !== 'valide') { continue; }
        $resultat[] = [
            'idExo' => (int) $ligne['idExo'], 'idLecon' => (int) $ligne['idLecon'],
            'cleContenu' => $ligne['cleContenu'], 'niveau' => $ligne['niveauLecon'],
            'phrase' => $c['phrase'], 'traduction' => $c['traduction']['fr'],
            'consigneFR' => $c['consigne']['fr'], 'consigneEU' => $c['consigne']['eu'],
            'audioURL' => $c['audioReference']['url'], 'dureeMaxSecondes' => (int) $c['dureeMaxSecondes'],
        ];
    }
    return $resultat;
}

function verifierCleOrale(string $cle): array
{
    if (!preg_match('/^mintza-oral-[a-z0-9-]{1,85}$/D', $cle)) { throw new ErreurVocale('Exercice oral introuvable.', 404); }
    $q = connexionBase()->prepare("SELECT e.contenuExo,e.reponseExo FROM Exercice e JOIN Lecon l USING(idLecon)
        WHERE e.cleContenu=? AND e.typeExo='ecouter_repeter' AND e.publie=TRUE
        AND l.archivee=FALSE AND l.niveauLecon IN ('A1','A2','B1')");
    $q->execute([$cle]);
    $ligne = $q->fetch();
    if (!$ligne) { throw new ErreurVocale('Exercice oral introuvable.', 404); }
    $contenu = json_decode($ligne['contenuExo'], true, 512, JSON_THROW_ON_ERROR);
    if (($contenu['audioReference']['statut'] ?? '') !== 'valide') { throw new ErreurVocale('Exercice oral introuvable.', 404); }
    return json_decode($ligne['reponseExo'], true, 512, JSON_THROW_ON_ERROR);
}

function demarrerSessionOrale(): void
{
    session_name('MINTZA_ORAL');
    session_set_cookie_params([
        'lifetime' => 0, 'path' => rtrim(dirname($_SERVER['SCRIPT_NAME'] ?? '/index.php'), '/') . '/',
        'secure' => isset($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off',
        'httponly' => true, 'samesite' => 'Lax',
    ]);
    if (!session_start(['use_strict_mode' => 1])) { throw new ErreurVocale('La session vocale est indisponible.', 503); }
}

function verifierLimiteVocale(array $c, string $adresse): void
{
    $cle = hash_hmac('sha256', $adresse, $c['jeton']);
    $f = fopen($c['cacheLimites'] . '/' . $cle . '.json', 'c+');
    if ($f === false || !flock($f, LOCK_EX)) { throw new ErreurVocale('Le service vocal est momentanément indisponible.', 503); }
    try {
        $dates = json_decode(stream_get_contents($f) ?: '[]', true);
        $dates = is_array($dates) ? array_values(array_filter($dates, fn($d) => is_int($d) && $d > time() - 60)) : [];
        if (count($dates) >= 20) { throw new ErreurVocale('Trop de tentatives vocales. Réessayez dans une minute.', 429); }
        $dates[] = time(); rewind($f); ftruncate($f, 0); fwrite($f, json_encode($dates));
    } finally { flock($f, LOCK_UN); fclose($f); }
}

function transcrireAudioInterne(string $donnees, array $c): array
{
    $curl = curl_init('http://127.0.0.1:8765/transcrire');
    curl_setopt_array($curl, [
        CURLOPT_POST => true, CURLOPT_POSTFIELDS => $donnees,
        CURLOPT_HTTPHEADER => ['Content-Type: application/octet-stream', 'X-Mintza-Interne: ' . $c['jeton']],
        CURLOPT_RETURNTRANSFER => true, CURLOPT_CONNECTTIMEOUT => 3, CURLOPT_TIMEOUT => 35,
        CURLOPT_PROXY => '', CURLOPT_NOPROXY => '*', CURLOPT_FOLLOWLOCATION => false,
        CURLOPT_PROTOCOLS => CURLPROTO_HTTP,
    ]);
    $corps = curl_exec($curl); $statut = curl_getinfo($curl, CURLINFO_RESPONSE_CODE); curl_close($curl);
    if (!is_string($corps) || strlen($corps) > 32768 || $statut === 0) {
        throw new ErreurVocale('Le service vocal est momentanément indisponible.', 503);
    }
    $resultat = json_decode($corps, true);
    if ($statut !== 200) {
        $message = match ($statut) {
            429 => 'Le service vocal est occupé. Réessayez dans quelques secondes.',
            413 => 'Le fichier audio est trop volumineux.',
            422 => 'Envoyez un enregistrement audio lisible de 15 secondes maximum.',
            default => 'Le service vocal est momentanément indisponible.',
        };
        throw new ErreurVocale($message, in_array($statut, [413,422,429], true) ? $statut : 503);
    }
    if (!is_string($resultat['transcription'] ?? null)) { throw new ErreurVocale('Le service vocal est momentanément indisponible.', 503); }
    return $resultat;
}

function traiterOral(string $route): never
{
    header('Cache-Control: no-store');
    $methode = $_SERVER['REQUEST_METHOD'] ?? 'GET';
    if ($route === 'oral-exercices') {
        if ($methode !== 'GET') { throw new ErreurVocale('Méthode non autorisée.', 405); }
        $id = $_GET['idLecon'] ?? null;
        if (!is_string($id) || !preg_match('/^[1-9][0-9]{0,9}$/D', $id) || (float)$id > 4294967295) {
            throw new ErreurVocale('Leçon invalide.', 400);
        }
        repondreEnJson(exercicesOraux((int)$id));
    }
    if ($route === 'oral-session') {
        if ($methode !== 'GET') { throw new ErreurVocale('Méthode non autorisée.', 405); }
        demarrerSessionOrale();
        if (!is_string($_SESSION['csrf'] ?? null) || ($_SESSION['expiration'] ?? 0) < time()) {
            $_SESSION['csrf'] = bin2hex(random_bytes(32)); $_SESSION['expiration'] = time() + 7200;
        }
        $jeton = $_SESSION['csrf']; session_write_close();
        repondreEnJson(['jeton' => $jeton]);
    }
    if ($route !== 'oral-transcrire') { throw new ErreurVocale('Route introuvable.', 404); }
    if ($methode !== 'POST') { throw new ErreurVocale('Méthode non autorisée.', 405); }
    if ((int)($_SERVER['CONTENT_LENGTH'] ?? 0) > 2200000) { throw new ErreurVocale('Le fichier audio est trop volumineux.', 413); }
    if (($_SERVER['HTTPS'] ?? '') !== 'on' && (int)($_SERVER['SERVER_PORT'] ?? 0) !== 443) {
        throw new ErreurVocale('La connexion nécessite HTTPS.',426);
    }
    $idUtilisateur = compteDepuisSession(connexionBase());
    demarrerSessionOrale();
    $jeton = $_SERVER['HTTP_X_MINTZA_CSRF'] ?? '';
    $valide = is_string($jeton) && isset($_SESSION['csrf']) && hash_equals($_SESSION['csrf'], $jeton)
        && ($_SESSION['expiration'] ?? 0) >= time();
    session_write_close();
    if (!$valide) { throw new ErreurVocale('La session vocale a expiré. Réessayez.', 403); }
    $cle = $_POST['exercice'] ?? null;
    if (!is_string($cle)) { throw new ErreurVocale('Exercice oral introuvable.', 404); }
    $correction = verifierCleOrale($cle);
    $f = $_FILES['audio'] ?? null;
    if (!is_array($f) || !is_int($f['error'] ?? null) || $f['error'] !== UPLOAD_ERR_OK) {
        throw new ErreurVocale('Le fichier audio est absent ou trop volumineux.', 400);
    }
    if (!is_int($f['size'] ?? null) || $f['size'] < 1 || $f['size'] > 2097152
        || !is_string($f['tmp_name'] ?? null) || !is_uploaded_file($f['tmp_name'])) {
        throw new ErreurVocale('Le fichier audio est trop volumineux.', 413);
    }
    $c = configurationVocale();
    verifierLimiteVocale($c, $_SERVER['REMOTE_ADDR'] ?? '');
    $donnees = file_get_contents($f['tmp_name']);
    if (!is_string($donnees)) { throw new ErreurVocale('Le fichier audio est illisible.', 422); }
    set_time_limit(45);
    $r = transcrireAudioInterne($donnees, $c);
    $texte = $r['transcription'];
    $evaluation = evaluerRepetitionOrale($texte, $correction['textesAcceptes']);
    $accepte = $evaluation['substitutions'] + $evaluation['omissions'] + $evaluation['ajouts'] === 0;
    $b=substr(hash('sha256',$idUtilisateur.':'.$cle.':'.hash('sha256',$donnees)),0,32);$uuid=substr($b,0,8).'-'.substr($b,8,4).'-'.substr($b,12,4).'-'.substr($b,16,4).'-'.substr($b,20);
    synchroniserCompte(connexionBase(),$idUtilisateur,[['id'=>$uuid,'type'=>'oral','cleOrale'=>$cle,'score'=>$evaluation['pourcentage'],
        'jour'=>(new DateTimeImmutable('now',new DateTimeZone('Europe/Paris')))->format('Y-m-d')]],true);
    repondreEnJson(['transcription' => $texte, 'reconnue' => $accepte, 'evaluation' => $evaluation,
        'dureeTraitement' => (float)($r['dureeTraitement'] ?? 0)]);
}
