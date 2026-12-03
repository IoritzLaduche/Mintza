-- Ressources synthétiques Antton : rattachement aux 30 exercices A1–B1.
-- Après 04_repetition_orale.sql et le déploiement des fichiers audio.
-- Aucun exercice publié, aucun texte déclaré relu, aucun audio déclaré validé.
USE mintza_maquette;
SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;
SET @mode_sql_audio_initial = @@SESSION.sql_mode;
SET SESSION sql_mode = IF(FIND_IN_SET('NO_BACKSLASH_ESCAPES', @mode_sql_audio_initial) > 0, @mode_sql_audio_initial, CONCAT_WS(',', NULLIF(@mode_sql_audio_initial, ''), 'NO_BACKSLASH_ESCAPES'));
DROP TEMPORARY TABLE IF EXISTS mintza_audios_import;
CREATE TEMPORARY TABLE mintza_audios_import (
    cle VARCHAR(100) PRIMARY KEY,
    phrase TEXT NOT NULL,
    url VARCHAR(255) NOT NULL,
    sourceAudio VARCHAR(255) NOT NULL,
    licence VARCHAR(100) NOT NULL,
    sha256 CHAR(64) NOT NULL,
    dureeMs INT UNSIGNED NOT NULL,
    voix VARCHAR(80) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
INSERT INTO mintza_audios_import VALUES ('mintza-oral-a1-saluer-01','Kaixo, egun on.','audio/references/mintza-oral-a1-saluer-01.mp3','https://huggingface.co/rhasspy/piper-voices/tree/main/eu/eu_ES/antton/medium','CC BY 4.0','2558d144c598202b20726fff712d6481119aae90786c578069e733483f789f0e','1498','eu_ES-antton-medium');
INSERT INTO mintza_audios_import VALUES ('mintza-oral-a1-saluer-02','Ongi nago, eskerrik asko.','audio/references/mintza-oral-a1-saluer-02.mp3','https://huggingface.co/rhasspy/piper-voices/tree/main/eu/eu_ES/antton/medium','CC BY 4.0','23ab244921360d903028c5861e8257c7d50742941a591d5415ca4eea2d9e1fcd','2136','eu_ES-antton-medium');
INSERT INTO mintza_audios_import VALUES ('mintza-oral-a1-cafe-01','Kafe bat, mesedez.','audio/references/mintza-oral-a1-cafe-01.mp3','https://huggingface.co/rhasspy/piper-voices/tree/main/eu/eu_ES/antton/medium','CC BY 4.0','cdc211e3c062983a883e4876690cbced3e04bff40b7af8b1af7ba2dee269ac8c','1695','eu_ES-antton-medium');
INSERT INTO mintza_audios_import VALUES ('mintza-oral-a1-cafe-02','Kontua, mesedez.','audio/references/mintza-oral-a1-cafe-02.mp3','https://huggingface.co/rhasspy/piper-voices/tree/main/eu/eu_ES/antton/medium','CC BY 4.0','09ebfd4456986c84515f4a6cb2247217b0c8e134b4f6ccca72421faf08415ffe','1509','eu_ES-antton-medium');
INSERT INTO mintza_audios_import VALUES ('mintza-oral-a1-erosketak-01','Bi sagar nahi ditut.','audio/references/mintza-oral-a1-erosketak-01.mp3','https://huggingface.co/rhasspy/piper-voices/tree/main/eu/eu_ES/antton/medium','CC BY 4.0','12d4ef76952ac64413692d37808742ec6fe93fdb42c6a05dcfa8d70926a83356','1602','eu_ES-antton-medium');
INSERT INTO mintza_audios_import VALUES ('mintza-oral-a1-erosketak-02','Zenbat balio du ogiak?','audio/references/mintza-oral-a1-erosketak-02.mp3','https://huggingface.co/rhasspy/piper-voices/tree/main/eu/eu_ES/antton/medium','CC BY 4.0','79fbd5e67dfff886cea312f558877c0be25b47482c4c775f93885e8f46dce159','1695','eu_ES-antton-medium');
INSERT INTO mintza_audios_import VALUES ('mintza-oral-a1-lekuak-01','Non dago liburutegia?','audio/references/mintza-oral-a1-lekuak-01.mp3','https://huggingface.co/rhasspy/piper-voices/tree/main/eu/eu_ES/antton/medium','CC BY 4.0','f8fbad9df5ce12942e6b32051aecb847283b92cd2834b5661c1c7edb80a3f4e0','1741','eu_ES-antton-medium');
INSERT INTO mintza_audios_import VALUES ('mintza-oral-a1-lekuak-02','Autobusa zortzietan dator.','audio/references/mintza-oral-a1-lekuak-02.mp3','https://huggingface.co/rhasspy/piper-voices/tree/main/eu/eu_ES/antton/medium','CC BY 4.0','dc7b6683507ad1b540b2b3eb14bf6088853d4fef44df7c98746a3be5fecc5c4c','2113','eu_ES-antton-medium');
INSERT INTO mintza_audios_import VALUES ('mintza-oral-a2-ohiturak-01','Goizero zazpietan jaikitzen naiz.','audio/references/mintza-oral-a2-ohiturak-01.mp3','https://huggingface.co/rhasspy/piper-voices/tree/main/eu/eu_ES/antton/medium','CC BY 4.0','9e39346e2a4704da40b67d327e162f33b1881edb0a035d45e28c2e69a608819b','2345','eu_ES-antton-medium');
INSERT INTO mintza_audios_import VALUES ('mintza-oral-a2-ohiturak-02','Asteburuetan lagunekin paseatzen dut.','audio/references/mintza-oral-a2-ohiturak-02.mp3','https://huggingface.co/rhasspy/piper-voices/tree/main/eu/eu_ES/antton/medium','CC BY 4.0','54a942e49f75dc697b43bcefa6e85c39a6a5e621b186ea260f840032ef2d7d0a','2798','eu_ES-antton-medium');
INSERT INTO mintza_audios_import VALUES ('mintza-oral-a2-hitzordua-01','Bihar seietan elkartuko gara.','audio/references/mintza-oral-a2-hitzordua-01.mp3','https://huggingface.co/rhasspy/piper-voices/tree/main/eu/eu_ES/antton/medium','CC BY 4.0','fd6a489ed480f36c7f190e1453cc7492718afdad7dbe62a4f732f40b1adc3d27','2171','eu_ES-antton-medium');
INSERT INTO mintza_audios_import VALUES ('mintza-oral-a2-hitzordua-02','Ezin naiz gaur etorri. Bihar etorriko naiz.','audio/references/mintza-oral-a2-hitzordua-02.mp3','https://huggingface.co/rhasspy/piper-voices/tree/main/eu/eu_ES/antton/medium','CC BY 4.0','69907b20f844a58c3f2e85708b786fc40cd0b84e10fb80c6bff53f3d254bd2e5','3402','eu_ES-antton-medium');
INSERT INTO mintza_audios_import VALUES ('mintza-oral-a2-atzo-01','Atzo lagunekin mendira joan nintzen.','audio/references/mintza-oral-a2-atzo-01.mp3','https://huggingface.co/rhasspy/piper-voices/tree/main/eu/eu_ES/antton/medium','CC BY 4.0','c12979a8f643e91d2223e9ccd0dd75bba7280188bd38c9bc8bb5a83ba8c22e73','2438','eu_ES-antton-medium');
INSERT INTO mintza_audios_import VALUES ('mintza-oral-a2-atzo-02','Euria egin zuen, baina ondo pasatu genuen.','audio/references/mintza-oral-a2-atzo-02.mp3','https://huggingface.co/rhasspy/piper-voices/tree/main/eu/eu_ES/antton/medium','CC BY 4.0','edb2a9d25408de0314603724e1d8af63888d99be5595d87ff1fafb08bfd30ca0','2844','eu_ES-antton-medium');
INSERT INTO mintza_audios_import VALUES ('mintza-oral-a2-bidea-01','Zuzen joan eta gero ezkerrera biratu.','audio/references/mintza-oral-a2-bidea-01.mp3','https://huggingface.co/rhasspy/piper-voices/tree/main/eu/eu_ES/antton/medium','CC BY 4.0','f28a3d60cfb1da729d9efbb0c75051d1609d286f97816c96fc6cf5d199de9305','2496','eu_ES-antton-medium');
INSERT INTO mintza_audios_import VALUES ('mintza-oral-a2-bidea-02','Autobusetik jaitsi ondoren, zubia zeharkatu.','audio/references/mintza-oral-a2-bidea-02.mp3','https://huggingface.co/rhasspy/piper-voices/tree/main/eu/eu_ES/antton/medium','CC BY 4.0','86f41cb759edce92ff4274cedb5057ab99142017d5874a5ff4fbad088539303c','3170','eu_ES-antton-medium');
INSERT INTO mintza_audios_import VALUES ('mintza-oral-b1-esperientzia-01','Hasieran zaila iruditu zitzaidan, baina laguntzarekin ikasi nuen.','audio/references/mintza-oral-b1-esperientzia-01.mp3','https://huggingface.co/rhasspy/piper-voices/tree/main/eu/eu_ES/antton/medium','CC BY 4.0','7cb74f5548552859def84a46b5cae06160ae78c4c63d1f2da8f78ff3398502ee','4168','eu_ES-antton-medium');
INSERT INTO mintza_audios_import VALUES ('mintza-oral-b1-esperientzia-02','Trena galdu nuenez, hurrengoaren zain geratu nintzen.','audio/references/mintza-oral-b1-esperientzia-02.mp3','https://huggingface.co/rhasspy/piper-voices/tree/main/eu/eu_ES/antton/medium','CC BY 4.0','b9f5c7d23ef84ca279ff0a759876a16c8b04116de6fa0fcba63aded0df71cd23','3320','eu_ES-antton-medium');
INSERT INTO mintza_audios_import VALUES ('mintza-oral-b1-iritzia-01','Nire ustez, liburutegia beranduago ixtea komeni da.','audio/references/mintza-oral-b1-iritzia-01.mp3','https://huggingface.co/rhasspy/piper-voices/tree/main/eu/eu_ES/antton/medium','CC BY 4.0','4ab6f5b099b98b095284b843fd4c9b55c6484d46a35681b9bdbe3d757de0d454','3657','eu_ES-antton-medium');
INSERT INTO mintza_audios_import VALUES ('mintza-oral-b1-iritzia-02','Proposamena gustatzen zait, jende gehiagok parte hartu ahal izango duelako.','audio/references/mintza-oral-b1-iritzia-02.mp3','https://huggingface.co/rhasspy/piper-voices/tree/main/eu/eu_ES/antton/medium','CC BY 4.0','00124f00798eca463a14a7d1489d448866c14dac811befb98f79a4dc4ef0984c','4830','eu_ES-antton-medium');
INSERT INTO mintza_audios_import VALUES ('mintza-oral-b1-planak-01','Eguraldi ona egiten badu, oinez joango gara.','audio/references/mintza-oral-b1-planak-01.mp3','https://huggingface.co/rhasspy/piper-voices/tree/main/eu/eu_ES/antton/medium','CC BY 4.0','4231d72ecab4797b5a2e45cea1ba624ddfbdca008900c6c98aa86e0042c594a8','2961','eu_ES-antton-medium');
INSERT INTO mintza_audios_import VALUES ('mintza-oral-b1-planak-02','Euria egiten badu, museoa bisitatuko dugu.','audio/references/mintza-oral-b1-planak-02.mp3','https://huggingface.co/rhasspy/piper-voices/tree/main/eu/eu_ES/antton/medium','CC BY 4.0','56e76767e829c33984f084ec7a10a36bfb6edc069a28d90c317bde18affdd48d','3053','eu_ES-antton-medium');
INSERT INTO mintza_audios_import VALUES ('mintza-oral-b1-albistea-01','Anek esan du bilera bihar izango dela.','audio/references/mintza-oral-b1-albistea-01.mp3','https://huggingface.co/rhasspy/piper-voices/tree/main/eu/eu_ES/antton/medium','CC BY 4.0','aa2ed8a3eac66bf45435610bbe694e8e3a3f304ce35c91c8ca4a8fcbb8ca4acd','2415','eu_ES-antton-medium');
INSERT INTO mintza_audios_import VALUES ('mintza-oral-b1-albistea-02','Ez dakit ordutegia aldatu duten; galdetu egingo dut.','audio/references/mintza-oral-b1-albistea-02.mp3','https://huggingface.co/rhasspy/piper-voices/tree/main/eu/eu_ES/antton/medium','CC BY 4.0','c1ede09a8d1bc87eb9d2196a6081043b55898709bb46f288f7787bef8789dcb3','3274','eu_ES-antton-medium');
INSERT INTO mintza_audios_import VALUES ('mintza-oral-a1-historique-a1-01','Egun on, ogi bat nahi dut.','audio/references/mintza-oral-a1-historique-a1-01.mp3','https://huggingface.co/rhasspy/piper-voices/tree/main/eu/eu_ES/antton/medium','CC BY 4.0','0b391803c02ada98dc0fcb6a6f984a326f625cb86750cb1bbdfbcdcb11153b6d','1939','eu_ES-antton-medium');
INSERT INTO mintza_audios_import VALUES ('mintza-oral-a1-historique-a1-02','Eskerrik asko eta agur.','audio/references/mintza-oral-a1-historique-a1-02.mp3','https://huggingface.co/rhasspy/piper-voices/tree/main/eu/eu_ES/antton/medium','CC BY 4.0','1b82f9005e4411d7b693a1acb9a6f2300ad8c10d53da885a80007630c1063001','1811','eu_ES-antton-medium');
INSERT INTO mintza_audios_import VALUES ('mintza-oral-a2-historique-a2-01','Arratsaldean dendara joango naiz ogia erostera.','audio/references/mintza-oral-a2-historique-a2-01.mp3','https://huggingface.co/rhasspy/piper-voices/tree/main/eu/eu_ES/antton/medium','CC BY 4.0','2df4c6da1f82e602c8c2a5c88b4a3deffe042e8e278dc707f42e8db33bf47ec5','2984','eu_ES-antton-medium');
INSERT INTO mintza_audios_import VALUES ('mintza-oral-a2-historique-a2-02','Atzo itxita zegoenez, gaur itzuliko naiz.','audio/references/mintza-oral-a2-historique-a2-02.mp3','https://huggingface.co/rhasspy/piper-voices/tree/main/eu/eu_ES/antton/medium','CC BY 4.0','d1cfc197c8703b8b3da193205933d67c15e6f8548232a4454fc6882984a9cd73','3077','eu_ES-antton-medium');
INSERT INTO mintza_audios_import VALUES ('mintza-oral-b1-historique-b1-01','Dendan esan didate eskaera ostiralean iritsiko dela.','audio/references/mintza-oral-b1-historique-b1-01.mp3','https://huggingface.co/rhasspy/piper-voices/tree/main/eu/eu_ES/antton/medium','CC BY 4.0','472aec0aa3f2470ef006ef825671e417d34288ab8859c72275ca8b6de21847f2','3332','eu_ES-antton-medium');
INSERT INTO mintza_audios_import VALUES ('mintza-oral-b1-historique-b1-02','Berandu iristen banaiz, deituko dizut abisatzeko.','audio/references/mintza-oral-b1-historique-b1-02.mp3','https://huggingface.co/rhasspy/piper-voices/tree/main/eu/eu_ES/antton/medium','CC BY 4.0','f07e4f96dd13353e268aff51497e8fede7f1b421e1d9501882ffbf5a134abd04','3495','eu_ES-antton-medium');
DELIMITER //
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
