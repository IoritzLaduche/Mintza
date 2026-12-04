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

