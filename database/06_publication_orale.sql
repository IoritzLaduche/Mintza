-- Validation des 30 références sur demande explicite de l’utilisateur.
-- Après 04 (gardes mises à jour) puis 05. Ce n’est pas une relecture d’enseignant.
USE mintza_maquette;
SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE TEMPORARY TABLE mintza_publication_orale (cle VARCHAR(100) PRIMARY KEY, sha256 CHAR(64) NOT NULL) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
INSERT INTO mintza_publication_orale VALUES ('mintza-oral-a1-saluer-01','2558d144c598202b20726fff712d6481119aae90786c578069e733483f789f0e');
INSERT INTO mintza_publication_orale VALUES ('mintza-oral-a1-saluer-02','23ab244921360d903028c5861e8257c7d50742941a591d5415ca4eea2d9e1fcd');
INSERT INTO mintza_publication_orale VALUES ('mintza-oral-a1-cafe-01','cdc211e3c062983a883e4876690cbced3e04bff40b7af8b1af7ba2dee269ac8c');
INSERT INTO mintza_publication_orale VALUES ('mintza-oral-a1-cafe-02','09ebfd4456986c84515f4a6cb2247217b0c8e134b4f6ccca72421faf08415ffe');
INSERT INTO mintza_publication_orale VALUES ('mintza-oral-a1-erosketak-01','12d4ef76952ac64413692d37808742ec6fe93fdb42c6a05dcfa8d70926a83356');
INSERT INTO mintza_publication_orale VALUES ('mintza-oral-a1-erosketak-02','79fbd5e67dfff886cea312f558877c0be25b47482c4c775f93885e8f46dce159');
INSERT INTO mintza_publication_orale VALUES ('mintza-oral-a1-lekuak-01','f8fbad9df5ce12942e6b32051aecb847283b92cd2834b5661c1c7edb80a3f4e0');
INSERT INTO mintza_publication_orale VALUES ('mintza-oral-a1-lekuak-02','dc7b6683507ad1b540b2b3eb14bf6088853d4fef44df7c98746a3be5fecc5c4c');
INSERT INTO mintza_publication_orale VALUES ('mintza-oral-a2-ohiturak-01','9e39346e2a4704da40b67d327e162f33b1881edb0a035d45e28c2e69a608819b');
INSERT INTO mintza_publication_orale VALUES ('mintza-oral-a2-ohiturak-02','54a942e49f75dc697b43bcefa6e85c39a6a5e621b186ea260f840032ef2d7d0a');
INSERT INTO mintza_publication_orale VALUES ('mintza-oral-a2-hitzordua-01','fd6a489ed480f36c7f190e1453cc7492718afdad7dbe62a4f732f40b1adc3d27');
INSERT INTO mintza_publication_orale VALUES ('mintza-oral-a2-hitzordua-02','69907b20f844a58c3f2e85708b786fc40cd0b84e10fb80c6bff53f3d254bd2e5');
INSERT INTO mintza_publication_orale VALUES ('mintza-oral-a2-atzo-01','c12979a8f643e91d2223e9ccd0dd75bba7280188bd38c9bc8bb5a83ba8c22e73');
INSERT INTO mintza_publication_orale VALUES ('mintza-oral-a2-atzo-02','edb2a9d25408de0314603724e1d8af63888d99be5595d87ff1fafb08bfd30ca0');
INSERT INTO mintza_publication_orale VALUES ('mintza-oral-a2-bidea-01','f28a3d60cfb1da729d9efbb0c75051d1609d286f97816c96fc6cf5d199de9305');
INSERT INTO mintza_publication_orale VALUES ('mintza-oral-a2-bidea-02','86f41cb759edce92ff4274cedb5057ab99142017d5874a5ff4fbad088539303c');
INSERT INTO mintza_publication_orale VALUES ('mintza-oral-b1-esperientzia-01','7cb74f5548552859def84a46b5cae06160ae78c4c63d1f2da8f78ff3398502ee');
INSERT INTO mintza_publication_orale VALUES ('mintza-oral-b1-esperientzia-02','b9f5c7d23ef84ca279ff0a759876a16c8b04116de6fa0fcba63aded0df71cd23');
INSERT INTO mintza_publication_orale VALUES ('mintza-oral-b1-iritzia-01','4ab6f5b099b98b095284b843fd4c9b55c6484d46a35681b9bdbe3d757de0d454');
INSERT INTO mintza_publication_orale VALUES ('mintza-oral-b1-iritzia-02','00124f00798eca463a14a7d1489d448866c14dac811befb98f79a4dc4ef0984c');
INSERT INTO mintza_publication_orale VALUES ('mintza-oral-b1-planak-01','4231d72ecab4797b5a2e45cea1ba624ddfbdca008900c6c98aa86e0042c594a8');
INSERT INTO mintza_publication_orale VALUES ('mintza-oral-b1-planak-02','56e76767e829c33984f084ec7a10a36bfb6edc069a28d90c317bde18affdd48d');
INSERT INTO mintza_publication_orale VALUES ('mintza-oral-b1-albistea-01','aa2ed8a3eac66bf45435610bbe694e8e3a3f304ce35c91c8ca4a8fcbb8ca4acd');
INSERT INTO mintza_publication_orale VALUES ('mintza-oral-b1-albistea-02','c1ede09a8d1bc87eb9d2196a6081043b55898709bb46f288f7787bef8789dcb3');
INSERT INTO mintza_publication_orale VALUES ('mintza-oral-a1-historique-a1-01','0b391803c02ada98dc0fcb6a6f984a326f625cb86750cb1bbdfbcdcb11153b6d');
INSERT INTO mintza_publication_orale VALUES ('mintza-oral-a1-historique-a1-02','1b82f9005e4411d7b693a1acb9a6f2300ad8c10d53da885a80007630c1063001');
INSERT INTO mintza_publication_orale VALUES ('mintza-oral-a2-historique-a2-01','2df4c6da1f82e602c8c2a5c88b4a3deffe042e8e278dc707f42e8db33bf47ec5');
INSERT INTO mintza_publication_orale VALUES ('mintza-oral-a2-historique-a2-02','d1cfc197c8703b8b3da193205933d67c15e6f8548232a4454fc6882984a9cd73');
INSERT INTO mintza_publication_orale VALUES ('mintza-oral-b1-historique-b1-01','472aec0aa3f2470ef006ef825671e417d34288ab8859c72275ca8b6de21847f2');
INSERT INTO mintza_publication_orale VALUES ('mintza-oral-b1-historique-b1-02','f07e4f96dd13353e268aff51497e8fede7f1b421e1d9501882ffbf5a134abd04');
DELIMITER //
CREATE OR REPLACE PROCEDURE mintza_publier_oral_v1()
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    START TRANSACTION;
    IF EXISTS (
        SELECT 1 FROM mintza_publication_orale p LEFT JOIN Exercice e
          ON e.cleContenu COLLATE utf8mb4_unicode_ci=p.cle COLLATE utf8mb4_unicode_ci
        LEFT JOIN Lecon l ON l.idLecon=e.idLecon
        WHERE e.idExo IS NULL OR e.typeExo<>'ecouter_repeter'
          OR l.niveauLecon NOT IN ('A1','A2','B1') OR l.archivee=TRUE
          OR COALESCE(JSON_UNQUOTE(JSON_EXTRACT(e.contenuExo,'$.audioReference.sha256')),'') COLLATE utf8mb4_unicode_ci
             <>p.sha256 COLLATE utf8mb4_unicode_ci
          OR COALESCE(JSON_UNQUOTE(JSON_EXTRACT(e.contenuExo,'$.audioReference.url')),'')=''
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='References orales absentes ou modifiees : publication annulee.';
    END IF;
    UPDATE Exercice e JOIN mintza_publication_orale p
      ON e.cleContenu COLLATE utf8mb4_unicode_ci=p.cle COLLATE utf8mb4_unicode_ci
    SET contenuExo=JSON_SET(contenuExo,
        '$.audioReference.statut','valide',
        '$.validationPedagogique',IF(JSON_UNQUOTE(JSON_EXTRACT(contenuExo,'$.validationPedagogique'))='relue','relue','autorisee_utilisateur'),
        '$.validationPublication',JSON_OBJECT('origine','demande_utilisateur','dateUTC',DATE_FORMAT(UTC_TIMESTAMP(),'%Y-%m-%dT%H:%i:%sZ'),
                                             'controleAutomatique','30 phrases reconnues par HiTZ','relectureEnseignant',JSON_EXTRACT('false','$'))),
        publie=TRUE
    WHERE e.publie=FALSE;
    COMMIT;
END//
DELIMITER ;
CALL mintza_publier_oral_v1();
DROP PROCEDURE mintza_publier_oral_v1;
DROP TEMPORARY TABLE mintza_publication_orale;
