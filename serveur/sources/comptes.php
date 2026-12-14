<?php
declare(strict_types=1);

function emailCompte(string $email): string {
    $email = mb_strtolower(trim($email), 'UTF-8');
    if (strlen($email) > 150 || !filter_var($email, FILTER_VALIDATE_EMAIL)) {
        throw new ErreurAuthentification('Adresse e-mail invalide.', 400);
    }
    return $email;
}
function verifierMotDePasseCompte(string $mot): void {
    if (mb_strlen($mot) < 8 || strlen($mot) > 256) {
        throw new ErreurAuthentification('Le mot de passe doit contenir entre 8 et 256 caractères.', 400);
    }
}
function hacherMotDePasseCompte(string $mot): string {
    if (!defined('PASSWORD_ARGON2ID')) { throw new ErreurAuthentification('Le service de connexion est momentanément indisponible.',503); }
    return password_hash($mot,PASSWORD_ARGON2ID,['memory_cost'=>19456,'time_cost'=>2,'threads'=>1]);
}
function texteCompte(mixed $texte, int $maximum = 100): string {
    if (!is_string($texte) || mb_strlen(trim($texte)) > $maximum || trim($texte) === '') {
        throw new ErreurAuthentification('Renseignez votre nom et votre prénom.', 400);
    }
    return trim($texte);
}
function creerSessionMintza(PDO $bdd, int $id, string $methode = 'classique'): array {
    $jeton = bin2hex(random_bytes(32)); $expiration = time() + 86400;
    $bdd->prepare('DELETE FROM SessionConnexion WHERE expiration <= ?')->execute([time()]);
    $bdd->prepare('INSERT INTO SessionConnexion (empreinte,idUtilisateur,expiration,creation,methode) VALUES (?,?,?,?,?)')
        ->execute([hash('sha256',$jeton),$id,$expiration,time(),$methode]);
    return ['jeton'=>$jeton,'expiration'=>$expiration,'profil'=>profilConnexion($bdd,$id)];
}
function compteDepuisSession(PDO $bdd): int {
    return utilisateurSessionConnexion($bdd, jetonSessionDepuisEntetes($_SERVER,
        function_exists('getallheaders') ? getallheaders() : []));
}
function limiterComptes(PDO $bdd, string $cle, int $maximum = 20): void {
    $empreinte = hash('sha256',$cle); $maintenant=time();
    $bdd->prepare('DELETE FROM LimiteCompte WHERE creation < ?')->execute([$maintenant-300]);
    $q=$bdd->prepare('SELECT COUNT(*) FROM LimiteCompte WHERE empreinte=? AND creation>?');
    $q->execute([$empreinte,$maintenant-300]);
    if ((int)$q->fetchColumn() >= $maximum) {
        throw new ErreurAuthentification('Trop de tentatives. Réessayez dans quelques minutes.',429);
    }
    $bdd->prepare('INSERT INTO LimiteCompte (empreinte,creation) VALUES (?,?)')->execute([$empreinte,$maintenant]);
}
function inscrireCompte(PDO $bdd, array $d): array {
    $email=emailCompte(is_string($d['email']??null)?$d['email']:'');
    $mot=is_string($d['motDePasse']??null)?$d['motDePasse']:''; verifierMotDePasseCompte($mot);
    $prenom=texteCompte($d['prenom']??null);$nom=texteCompte($d['nom']??null);
    $role=$d['role']??'apprenant';
    if (!in_array($role,['apprenant','commercant'],true)) { throw new ErreurAuthentification('Rôle invalide.',400); }
    $bdd->beginTransaction();
    try {
        $q=$bdd->prepare('SELECT idUtilisateur FROM Utilisateur WHERE emailNormalise=?');$q->execute([$email]);
        if ($q->fetchColumn()!==false) { throw new ErreurAuthentification('Un compte Mintza existe déjà. Connectez-vous pour ajouter une autre méthode de connexion.',409); }
        $bdd->prepare('INSERT INTO Utilisateur (pseudo,email,emailNormalise,motDePasseHash,prenom,nom,roleUtilisateur) VALUES (?,?,?,?,?,?,?)')
            ->execute([$prenom,$email,$email,hacherMotDePasseCompte($mot),$prenom,$nom,$role]);
        $s=creerSessionMintza($bdd,(int)$bdd->lastInsertId());$bdd->commit();return $s;
    } catch (Throwable $e) { if($bdd->inTransaction())$bdd->rollBack();
        if($e instanceof PDOException && in_array((string)$e->getCode(),['23000','23505'],true)) {
            throw new ErreurAuthentification('Un compte Mintza existe déjà avec cette adresse.',409);
        } throw $e;
    }
}
function connecterCompte(PDO $bdd, array $d): array {
    $email=emailCompte(is_string($d['email']??null)?$d['email']:'');
    $mot=is_string($d['motDePasse']??null)?$d['motDePasse']:'';
    if(strlen($mot)>256)throw new ErreurAuthentification('Adresse e-mail ou mot de passe incorrect.');
    limiterComptes($bdd,'email:'.$email,10);
    $q=$bdd->prepare('SELECT idUtilisateur,motDePasseHash FROM Utilisateur WHERE emailNormalise=?');$q->execute([$email]);$c=$q->fetch();
    // Même vérification coûteuse si le compte ne possède pas de mot de passe.
    $hash=$c['motDePasseHash']??'$argon2id$v=19$m=19456,t=2,p=1$Yno0cGtVUzJQVW1zTUpsdQ$14eaGF5Fic7mBVfFmnohZcqnIDWV3jFa8+ujVKiMKf4';
    $valide=password_verify($mot,$hash);
    if(!$c || !$valide || !$c['motDePasseHash'])throw new ErreurAuthentification('Adresse e-mail ou mot de passe incorrect.');
    return creerSessionMintza($bdd,(int)$c['idUtilisateur']);
}
function changerMotDePasseCompte(PDO $bdd,int $id,array $d): void {
    $mot=is_string($d['motDePasse']??null)?$d['motDePasse']:'';verifierMotDePasseCompte($mot);
    $bdd->beginTransaction();
    try {
        $suffixe=$bdd->getAttribute(PDO::ATTR_DRIVER_NAME)==='mysql'?' FOR UPDATE':'';
        $q=$bdd->prepare('SELECT motDePasseHash FROM Utilisateur WHERE idUtilisateur=?'.$suffixe);$q->execute([$id]);$ancien=$q->fetchColumn();
        if($ancien===false)throw new ErreurAuthentification('Compte introuvable.');
        $courant=jetonSessionDepuisEntetes($_SERVER,function_exists('getallheaders')?getallheaders():[]);
        $q=$bdd->prepare('SELECT creation,methode FROM SessionConnexion WHERE empreinte=? AND idUtilisateur=? AND expiration>?');
        $q->execute([hash('sha256',$courant),$id,time()]);$s=$q->fetch();
        $googleRecent=$s && $s['methode']==='google' && (int)$s['creation']>=time()-300;
        if(($d['avecGoogle']??'')==='oui'){
            if(!$googleRecent)throw new ErreurAuthentification('Reconnectez-vous avec Google pour réinitialiser le mot de passe.');
        }elseif(is_string($ancien) && $ancien!==''){
            if(!password_verify(is_string($d['ancienMotDePasse']??null)?$d['ancienMotDePasse']:'',$ancien))throw new ErreurAuthentification('Mot de passe actuel incorrect.');
        }elseif(!$googleRecent){throw new ErreurAuthentification('Reconnectez-vous avec Google pour créer un mot de passe.');}
        $bdd->prepare('UPDATE Utilisateur SET motDePasseHash=? WHERE idUtilisateur=?')->execute([hacherMotDePasseCompte($mot),$id]);
        // Révoquer les autres appareils après changement du mot de passe.
        $courant=jetonSessionDepuisEntetes($_SERVER,function_exists('getallheaders')?getallheaders():[]);
        $bdd->prepare('DELETE FROM SessionConnexion WHERE idUtilisateur=? AND empreinte<>?')->execute([$id,hash('sha256',$courant)]);
        $bdd->commit();
    } catch(Throwable $e){if($bdd->inTransaction())$bdd->rollBack();throw $e;}
}
function traiterCompte(string $route): never {
    header('Cache-Control: no-store');
    if(($_SERVER['HTTPS']??'')!=='on' && (int)($_SERVER['SERVER_PORT']??0)!==443)throw new ErreurAuthentification('La connexion nécessite HTTPS.',426);
    $attendu=$route==='compte-etat'?'GET':'POST';
    if(($_SERVER['REQUEST_METHOD']??'GET')!==$attendu)throw new ErreurAuthentification('Méthode non autorisée.',405);
    if(modeDonnees()!=='bdd')throw new ErreurAuthentification('La connexion nécessite la base utilisateurs.',503);
    $d=[];
    if($attendu==='POST'){
        if(!str_starts_with(strtolower($_SERVER['CONTENT_TYPE']??''),'application/json'))throw new ErreurAuthentification('Format JSON requis.',415);
        $texte=file_get_contents('php://input',false,null,0,131073);
        if($texte===false || strlen($texte)>131072)throw new ErreurAuthentification('Requête trop volumineuse.',413);
        $d=json_decode($texte,true);
        if(!is_array($d))throw new ErreurAuthentification('Requête invalide.',400);
    }
    $bdd=connexionBase();
    if(in_array($route,['auth-inscription','auth-connexion'],true)){
        limiterComptes($bdd,'ip:'.($_SERVER['REMOTE_ADDR']??''));
        repondreEnJson($route==='auth-inscription'?inscrireCompte($bdd,$d):connecterCompte($bdd,$d));
    }
    $id=compteDepuisSession($bdd);
    if($route==='auth-mot-de-passe'){limiterComptes($bdd,'mdp:'.$id,10);changerMotDePasseCompte($bdd,$id,$d);repondreEnJson(profilConnexion($bdd,$id));}
    if($route==='compte-etat')repondreEnJson(synchroniserCompte($bdd,$id,[]));
    if($route==='compte-synchroniser'){
        $ops=$d['operations']??null;
        if(!is_array($ops)||!array_is_list($ops)||count($ops)>100)throw new ErreurAuthentification('Synchronisation invalide.',400);
        repondreEnJson(synchroniserCompte($bdd,$id,$ops));
    }
    throw new ErreurAuthentification('Route introuvable.',404);
}
