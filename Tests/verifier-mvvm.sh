#!/bin/bash
set -eu
projet="$(cd "$(dirname "$0")/.." && pwd)"
sources="$projet/Mintza/Mintza"
travail="$(mktemp -d "${TMPDIR:-/tmp}/mintza-tests.XXXXXX")"
trap 'rm -rf "$travail"' EXIT
xcrun swiftc -module-cache-path "$travail/cache" -parse-as-library -o "$travail/verifier" \
  "$sources"/Modeles/*.swift "$sources"/Metier/*.swift \
  "$sources/Services/DonneesApercu.swift" "$sources/Services/TrousseauMintza.swift" "$sources/Services/LocalisationMintza.swift" "$sources/Services/DepotEtatJSON.swift" "$sources/Services/ServiceCatalogue.swift" \
  "$sources/ViewModels/QuizViewModel.swift" "$sources/ViewModels/ExercicesViewModel.swift" \
  "$sources/ViewModels/RepetitionOraleViewModel.swift" "$sources/ViewModels/PositionnementViewModel.swift" "$sources/ViewModels/AccueilViewModel.swift" "$sources/ViewModels/ApprentissageViewModel.swift" "$sources/ViewModels/CarteViewModel.swift" "$sources/ViewModels/CatalogueViewModel.swift" \
  "$projet/Tests/VerifierMVVM.swift" "$projet/Tests/VerifierOral.swift"
"$travail/verifier" "$projet"
