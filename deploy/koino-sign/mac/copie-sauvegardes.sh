#!/bin/bash
# KOINO SIGN : copie hors du serveur des sauvegardes nocturnes (base PostgreSQL, documents signés compris).
# Lancé chaque jour sur le Mac de Maxence par launchd (fr.koino.copie-koino-sign, voir le .plist à côté) :
# rapatrie dans iCloud Drive les sauvegardes du VPS qui manquent, vérifie qu'elles sont lisibles,
# garde 90 jours et prévient (notification macOS) si la dernière sauvegarde du serveur a plus de 2 jours.
# Le VPS ne garde que 14 jours : quelques jours de Mac éteint sont rattrapés au lancement suivant.
set -u
SERVEUR="ubuntu@57.131.166.126"
CLE="$HOME/.ssh/koino-sign-vps"
SOURCE="/opt/koino-sign/sauvegardes"
DEST="$HOME/Library/Mobile Documents/com~apple~CloudDocs/Koino/05 Administratif et juridique/Sauvegardes KOINO SIGN"
GARDER_JOURS=90
SSH_OPTS=(-i "$CLE" -o BatchMode=yes -o ConnectTimeout=20)

note() { echo "$(date '+%Y-%m-%d %H:%M:%S') $*"; }
alerte() {
  note "ALERTE $*"
  /usr/bin/osascript -e "display notification \"$*\" with title \"KOINO SIGN : sauvegardes\"" >/dev/null 2>&1 || true
}

mkdir -p "$DEST" || { alerte "dossier iCloud inaccessible"; exit 1; }

LISTE="$(ssh "${SSH_OPTS[@]}" "$SERVEUR" "ls $SOURCE" 2>/dev/null | grep -E '^koino-sign-[0-9-]+\.sql\.gz$')" \
  || { alerte "serveur injoignable ou aucune sauvegarde"; exit 1; }

COPIES=0
while IFS= read -r f; do
  [ -s "$DEST/$f" ] && continue
  if scp -q -p "${SSH_OPTS[@]}" "$SERVEUR:$SOURCE/$f" "$DEST/$f.part" && gzip -t "$DEST/$f.part"; then
    mv "$DEST/$f.part" "$DEST/$f"
    COPIES=$((COPIES + 1))
  else
    rm -f "$DEST/$f.part"
    alerte "copie de $f en échec"
  fi
done <<<"$LISTE"

# Fraîcheur : la dernière sauvegarde du serveur (nom koino-sign-AAAA-MM-JJ-HHMM.sql.gz) doit avoir moins de 2 jours.
DERNIERE="$(echo "$LISTE" | sort | tail -1)"
JOUR="$(echo "$DERNIERE" | sed -E 's/^koino-sign-([0-9]{4}-[0-9]{2}-[0-9]{2}).*/\1/')"
if [ "$JOUR" \< "$(date -v-2d +%Y-%m-%d)" ]; then
  alerte "dernière sauvegarde du serveur : $JOUR"
fi

find "$DEST" -name 'koino-sign-*.sql.gz' -mtime +"$GARDER_JOURS" -delete
note "$COPIES copiée(s), dernière sur le serveur : $DERNIERE, $(ls "$DEST" | grep -c '\.sql\.gz$') dans iCloud"
