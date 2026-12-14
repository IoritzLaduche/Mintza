<?php
declare(strict_types=1);

function etatCompteVide(): array {
    return ['scores'=>[], 'resultatsDistants'=>[], 'activites'=>[], 'scoresOraux'=>[], 'positionnement'=>null];
}
function canoniqueCompte(mixed $v): mixed {
    if(!is_array($v))return $v;
    if(!array_is_list($v))ksort($v);
    foreach($v as &$x)$x=canoniqueCompte($x);unset($x);return $v;
}
function entierOperation(array $o,string $cle,int $min,int $max): int {
    $v=$o[$cle]??null;
    if(!is_int($v)||$v<$min||$v>$max)throw new ErreurAuthentification('Résultat de progression invalide.',422);
    return $v;
}
function appliquerOperationCompte(PDO $bdd,int $id,array $o,array &$etat,int $revision,int &$revisionProfil,int &$revisionPositionnement,bool $interne): void {
    $type=$o['type']??'';
    if($type==='profil'){
        $base=entierOperation($o,'baseRevision',0,$revision);
        if($base<$revisionProfil)throw new ErreurAuthentification('Le profil a été modifié sur un autre appareil. Vérifiez les informations avant de renvoyer vos modifications.',409);
        $prenom=texteCompte($o['prenom']??null);$nom=texteCompte($o['nom']??null);$objectif=entierOperation($o,'objectif',1,5);
        $bdd->prepare('UPDATE Utilisateur SET prenom=?,nom=?,pseudo=?,objectif=? WHERE idUtilisateur=?')->execute([$prenom,$nom,$prenom,$objectif,$id]);
        $revisionProfil=$revision+1;return;
    }
    if($type==='positionnement'){
        $base=entierOperation($o,'baseRevision',0,$revision);
        if($base<$revisionPositionnement)throw new ErreurAuthentification('Un autre positionnement a été enregistré. Vérifiez le résultat avant de renvoyer le vôtre.',409);
        $p=$o['positionnement']??null;
        if(!is_array($p)||!in_array($p['niveauRecommande']??'', ['A1','A2','B1','B2','C1','C2'],true)
           ||!is_int($p['totalQuestions']??null)||$p['totalQuestions']<0||$p['totalQuestions']>48
           ||!is_string($p['versionTest']??null)||strlen($p['versionTest'])>100
           ||!is_numeric($p['date']??null)||!is_bool($p['debutant']??null)||!is_array($p['scores']??null)
           ||($p['debutant'] ? ($p['totalQuestions']!==0 || $p['niveauRecommande']!=='A1') : $p['totalQuestions']<4)) {
            throw new ErreurAuthentification('Résultat de positionnement invalide.',422);
        }
        foreach($p['scores'] as $niveau=>$score)if(!in_array($niveau,['A1','A2','B1','B2','C1','C2'],true)||!is_int($score)||$score<0||$score>8)throw new ErreurAuthentification('Résultat de positionnement invalide.',422);
        $etat['positionnement']=$p;$revisionPositionnement=$revision+1;
        $bdd->prepare('UPDATE Utilisateur SET niveauUtilisateur=? WHERE idUtilisateur=?')->execute([$p['niveauRecommande'],$id]);return;
    }
    if(!in_array($type,['lecon','locale','oral'],true))throw new ErreurAuthentification('Opération de progression inconnue.',422);
    $jour=$o['jour']??'';
    if(!is_string($jour)||!preg_match('/^\d{4}-\d{2}-\d{2}$/D',$jour)||!DateTimeImmutable::createFromFormat('!Y-m-d',$jour)
       ||DateTimeImmutable::createFromFormat('!Y-m-d',$jour)->format('Y-m-d')!==$jour)throw new ErreurAuthentification('Date de progression invalide.',422);
    if($type==='oral'){
        if(!$interne)throw new ErreurAuthentification('Le score oral doit provenir du service de transcription.',422);
        $cle=$o['cleOrale']??'';$score=entierOperation($o,'score',0,100);
        if(!is_string($cle)||!preg_match('/^mintza-oral-[a-z0-9-]{1,85}$/D',$cle))throw new ErreurAuthentification('Exercice oral introuvable.',422);
        $etat['scoresOraux'][$cle]=max($etat['scoresOraux'][$cle]??0,$score);
    }elseif($type==='locale'){
        $cle=$o['leconLocale']??'';
        if(!in_array($cle,['salutations','presentation','cafe'],true))throw new ErreurAuthentification('Leçon locale inconnue.',422);
        $score=entierOperation($o,'score',0,5);$etat['scores'][$cle]=max($etat['scores'][$cle]??0,$score);
    }else{
        $lecon=entierOperation($o,'leconID',1,4294967295);$total=entierOperation($o,'total',1,1000);$score=entierOperation($o,'score',0,$total);
        $version=entierOperation($o,'versionContenu',1,PHP_INT_MAX);
        $q=$bdd->prepare('SELECT versionContenu FROM Lecon WHERE idLecon=? AND archivee=0');$q->execute([$lecon]);$actuelle=$q->fetchColumn();
        $q=$bdd->prepare("SELECT COUNT(*) FROM Exercice WHERE idLecon=? AND publie=1 AND typeExo<>'ecouter_repeter'");$q->execute([$lecon]);
        if($actuelle===false || (int)$actuelle!==$version || (int)$q->fetchColumn()!==$total)throw new ErreurAuthentification('La leçon a changé. Rechargez-la avant de refaire cet exercice.',422);
        $ancien=$etat['resultatsDistants'][(string)$lecon]??null;
        if(!$ancien || ($ancien['versionContenu']??1)!==$version || $ancien['total']!==$total || $score>$ancien['bonnesReponses']){
            $etat['resultatsDistants'][(string)$lecon]=['bonnesReponses'=>$score,'total'=>$total,'versionContenu'=>$version];
        }
        $meilleur=$etat['resultatsDistants'][(string)$lecon]['bonnesReponses'];
        $q=$bdd->prepare('SELECT 1 FROM Progression WHERE idUtilisateur=? AND idLecon=?');$q->execute([$id,$lecon]);
        if($q->fetchColumn()===false)$bdd->prepare('INSERT INTO Progression (idUtilisateur,idLecon,meilleurScore,terminee) VALUES (?,?,?,1)')->execute([$id,$lecon,(int)round(100*$meilleur/$total)]);
        else $bdd->prepare('UPDATE Progression SET meilleurScore=?,terminee=1 WHERE idUtilisateur=? AND idLecon=?')->execute([(int)round(100*$meilleur/$total),$id,$lecon]);
    }
    $etat['activites'][$jour]=($etat['activites'][$jour]??0)+1;
}
function synchroniserCompte(PDO $bdd,int $id,array $operations,bool $interne=false): array {
    $bdd->beginTransaction();
    try{
        $suffixe=$bdd->getAttribute(PDO::ATTR_DRIVER_NAME)==='mysql'?' FOR UPDATE':'';
        $q=$bdd->prepare('SELECT idUtilisateur FROM Utilisateur WHERE idUtilisateur=?'.$suffixe);$q->execute([$id]);
        if($q->fetchColumn()===false)throw new ErreurAuthentification('Compte introuvable.');
        $q=$bdd->prepare('SELECT * FROM EtatUtilisateur WHERE idUtilisateur=?');$q->execute([$id]);$ligne=$q->fetch();
        if(!$ligne){$bdd->prepare('INSERT INTO EtatUtilisateur (idUtilisateur,donnees) VALUES (?,?)')->execute([$id,json_encode(etatCompteVide(),JSON_THROW_ON_ERROR)]);$ligne=['revision'=>0,'revisionProfil'=>0,'revisionPositionnement'=>0,'donnees'=>json_encode(etatCompteVide())];}
        $etat=json_decode($ligne['donnees'],true,512,JSON_THROW_ON_ERROR);$revision=(int)$ligne['revision'];$rp=(int)$ligne['revisionProfil'];$rt=(int)$ligne['revisionPositionnement'];$acceptees=[];$refusees=[];
        foreach($operations as $o){
            $uuid=$o['id']??null;
            if(!is_array($o)||!is_string($uuid)||!preg_match('/^[a-fA-F0-9]{8}(?:-[a-fA-F0-9]{4}){3}-[a-fA-F0-9]{12}$/D',$uuid))throw new ErreurAuthentification('Identifiant de tentative invalide.',422);
            $uuid=strtolower($uuid);$empreinte=hash('sha256',json_encode(canoniqueCompte($o),JSON_THROW_ON_ERROR));
            $q=$bdd->prepare('SELECT empreinte FROM OperationUtilisateur WHERE idUtilisateur=? AND identifiant=?');$q->execute([$id,$uuid]);$connue=$q->fetchColumn();
            if($connue!==false){
                if(!$interne && !hash_equals($connue,$empreinte))throw new ErreurAuthentification('Identifiant de tentative réutilisé avec un autre résultat.',422);
                $acceptees[]=$uuid;continue;
            }
            try{appliquerOperationCompte($bdd,$id,$o,$etat,$revision,$rp,$rt,$interne);}
            catch(ErreurAuthentification $e){$refusees[]=['id'=>$uuid,'message'=>$e->getMessage(),'statut'=>$e->statut];continue;}
            $bdd->prepare('INSERT INTO OperationUtilisateur (idUtilisateur,identifiant,empreinte,creation) VALUES (?,?,?,?)')->execute([$id,$uuid,$empreinte,time()]);$revision++;$acceptees[]=$uuid;
        }
        $bdd->prepare('UPDATE EtatUtilisateur SET revision=?,revisionProfil=?,revisionPositionnement=?,donnees=? WHERE idUtilisateur=?')->execute([$revision,$rp,$rt,json_encode($etat,JSON_THROW_ON_ERROR),$id]);
        $xp=10*(array_sum($etat['scores'])+array_sum(array_column($etat['resultatsDistants'],'bonnesReponses')));
        $bdd->prepare('UPDATE Utilisateur SET xp=? WHERE idUtilisateur=?')->execute([$xp,$id]);
        $profil=profilConnexion($bdd,$id);$bdd->commit();
        foreach(['scores','resultatsDistants','activites','scoresOraux'] as $k)$etat[$k]=(object)$etat[$k];
        if(is_array($etat['positionnement'])){
            $etat['positionnement']['scores']=(object)$etat['positionnement']['scores'];
            if(isset($etat['positionnement']['questionsParNiveau']))$etat['positionnement']['questionsParNiveau']=(object)$etat['positionnement']['questionsParNiveau'];
        }
        return ['revision'=>$revision,'profil'=>$profil,'progression'=>$etat,'acceptees'=>$acceptees,'refusees'=>$refusees];
    }catch(Throwable $e){if($bdd->inTransaction())$bdd->rollBack();throw $e;}
}
