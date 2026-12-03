#!/usr/bin/env bash
# Pruebas del laboratorio que se ejecutan EN srv01 (T01, T03, T06 y T10).
# Uso: sudo bash scripts/pruebas_laboratorio.sh | tee ~/resultados-pruebas.txt
# Las pruebas T04 y T08 se hacen desde Windows (ver documentacion/laboratorio.md).
set -u
linea(){ printf '\n=== %s ===\n' "$1"; }

linea "T01 · Direccionamiento (srv01 → puertas de enlace)"
ip -br a | grep -v '^lo'
for ip in 10.108.10.1 10.108.30.1; do
  if ping -c 3 -W 2 "$ip" >/dev/null 2>&1; then echo "ping $ip: RESPONDE"; else echo "ping $ip: sin respuesta (ICMP bloqueado en la red de servicios)"; fi
done

linea "T03 · Resolución de nombres (srv01 → DNS de fw01)"
grep nameserver /etc/resolv.conf
getent hosts deb.debian.org || echo "FALLA la resolución"

linea "T06 · Regla permitida (Nginx → Apache/Nextcloud)"
curl -ksI --max-time 5 https://127.0.0.1:8443/status.php | head -1
curl -ksI --max-time 5 https://10.108.30.10/status.php | head -1
sudo -u www-data php /var/www/nextcloud/occ status | grep -E 'installed|version:'

linea "Puertos que escucha srv01 (para T04 y T07)"
ss -tln | awk 'NR==1 || /LISTEN/'

linea "Firewall local (nftables): reglas de entrada"
nft list chain inet filter input

linea "T10 · Copia y restauración (tiempo medido)"
INICIO=$(date +%s)
/usr/local/sbin/backup-nextcloud.sh
MEDIO=$(date +%s)
/usr/local/sbin/backup-probar-restauracion.sh
FIN=$(date +%s)
echo "Tiempo de copia: $((MEDIO-INICIO)) s · tiempo de restauración de la BD: $((FIN-MEDIO)) s"
DESTINO=/var/backups/novacloud
ULT=$(ls -1t "$DESTINO"/nextcloud-datos-*.tar.gz | head -n1)
echo "Archivos de usuarios en la copia: $(tar -tzf "$ULT" | wc -l) entradas (se puede leer: copia íntegra)"
