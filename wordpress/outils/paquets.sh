#!/bin/sh
# Fabrique les deux fichiers à envoyer dans l'admin WordPress.
set -e
cd "$(dirname "$0")/.."
sortie=${1:-paquets}
mkdir -p "$sortie"
for p in encre-lorcana encre-et-or; do rm -f "$sortie/$p.zip"; zip -qr -X "$sortie/$p.zip" "$p"; done
ls -l "$sortie"
