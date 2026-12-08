<?php
declare(strict_types=1);
require __DIR__ . '/../sources/vocal.php';
function controle(bool $condition, string $message): void {
    if (!$condition) { throw new RuntimeException($message); }
    echo "OK — $message\n";
}
controle(normaliserParole("KAIXO,  egun on!") === 'kaixo egun on', 'Casse et ponctuation normalisées');
controle(normaliserParole("  Ez  dakit. ") === 'ez dakit', 'Espaces normalisés');
controle(normaliserParole("Ñ") === 'ñ', 'Lettres Unicode conservées');
controle(normaliserParole("...?") === '', 'Silence ou ponctuation seuls non validables');

$reference = ['Kafe bat, mesedez.'];
function score(string $texte): array { global $reference; return evaluerRepetitionOrale($texte, $reference); }
controle(score('KAFE bat mesedez !') === ['pourcentage'=>100,'substitutions'=>0,'omissions'=>0,'ajouts'=>0,'motsAttendus'=>3], 'Identique hors casse et ponctuation : 100 %');
controle(score('Kafe mesedez')['pourcentage'] === 67 && score('Kafe mesedez')['omissions'] === 1, 'Un mot oublié sur trois : 67 %');
controle(score('Te bat mesedez')['pourcentage'] === 67 && score('Te bat mesedez')['substitutions'] === 1, 'Un mot remplacé sur trois : 67 %');
controle(score('Kafe bat bat mesedez')['pourcentage'] === 67 && score('Kafe bat bat mesedez')['ajouts'] === 1, 'Répétition supplémentaire pénalisée : 67 %');
controle(score('Kafe bat mesedez bai')['pourcentage'] === 67, 'Mot ajouté en fin de phrase pénalisé');
controle(score('Mesedez bat kafe')['pourcentage'] === 33, 'Ordre des mots pris en compte');
controle(score('beste hitz batzuk')['pourcentage'] === 0, 'Phrase entièrement différente : 0 %');
controle(score('...')['pourcentage'] === 0 && score('')['omissions'] === 3, 'Silence : 0 % et trois omissions');
controle(score('a b c d e f g h')['pourcentage'] === 0, 'Nombreuses différences : score limité à 0 %');
controle(evaluerRepetitionOrale('Ñ', ['ñ'])['pourcentage'] === 100, 'Comparaison de mots Unicode');
controle(evaluerRepetitionOrale('n', ['ñ'])['pourcentage'] === 0, 'Lettres distinctes conservées');
controle(evaluerRepetitionOrale('Kontua mesedez', ['Kafe bat mesedez', 'Kontua, mesedez.'])['pourcentage'] === 100, 'Meilleure variante autorisée retenue');
controle(evaluerRepetitionOrale('a x c y', ['a b c']) === ['pourcentage'=>33,'substitutions'=>1,'omissions'=>0,'ajouts'=>1,'motsAttendus'=>3], 'Substitution et ajout combinés');
try { evaluerRepetitionOrale('kaixo', ['', '...']); throw new LogicException('Référence vide acceptée'); }
catch (RuntimeException $e) { controle($e->getMessage() === 'Référence orale invalide.', 'Aucune référence vide validée'); }
$longue = implode(' ', array_fill(0, 300, 'kaixo'));
controle(evaluerRepetitionOrale($longue . ' bai', [$longue])['pourcentage'] === 99, 'Arrondi ne donne jamais 100 % si une différence subsiste');
echo "19 contrôles de normalisation et de score réussis.\n";
