#!/usr/bin/env bash
# Met à jour le système du serveur (Ubuntu, Docker, noyau) puis le redémarre.
# Coupure de quelques minutes : à lancer la nuit, par exemple programmé avec
#   sudo systemd-run --unit=koino-maj-systeme --on-calendar="AAAA-MM-JJ 02:00:00" /opt/koino-sign/mettre-a-jour-systeme.sh
# (heure du serveur, UTC ; 02:00 UTC = 03:00 à Paris l'hiver, avant la sauvegarde de 03:30 UTC).
# Les conteneurs repartent seuls au redémarrage (restart: unless-stopped).
# Journal : /var/log/koino-maj-systeme.log
set -uo pipefail
exec >>/var/log/koino-maj-systeme.log 2>&1
echo "== $(date -Is) début (noyau $(uname -r))"

cd /opt/koino-sign && ./sauvegarde.sh </dev/null || echo "sauvegarde en échec, on continue"

export DEBIAN_FRONTEND=noninteractive NEEDRESTART_SUSPEND=1
APT=(apt-get -y -o DPkg::Lock::Timeout=900 -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold)
if ! "${APT[@]}" update || ! "${APT[@]}" dist-upgrade; then
  echo "== $(date -Is) mise à jour en échec : pas de redémarrage"
  exit 1
fi
"${APT[@]}" autoremove --purge || true

echo "== $(date -Is) redémarrage"
systemctl reboot
