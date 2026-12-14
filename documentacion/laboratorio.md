# Prototipo de laboratorio (fw01 + srv01)

Variante del proyecto para un portátil con VirtualBox. No sustituye a la arquitectura de
`arquitectura.md`: es la versión reducida con la que se prueba el diseño. Todo lo que aparece aquí se ha
desplegado y probado; lo que falta está en el último apartado.

## Máquinas y redes

| Máquina | Recursos | Función |
|---|---|---|
| fw01 | 1 vCPU, 1 GB, 16 GB | OPNsense (se administra a mano desde el panel web) |
| srv01 | 2 vCPU, 2 GB, 80 GB | Debian 13: Ansible, Nginx, Nextcloud, PostgreSQL, Prometheus, Grafana |

| Red | Rango | fw01 | srv01 |
|---|---|---|---|
| Servicios | 10.108.30.0/24 | 10.108.30.1 | 10.108.30.10 (enp0s3) |
| Gestión | 10.108.10.0/24 | 10.108.10.1 | 10.108.10.10 (enp0s8) |
| Usuarios (solo anfitrión) | 10.108.60.0/24 | 10.108.60.1 | el Windows es 10.108.60.2 |
| WAN (NAT de VirtualBox) | 10.0.2.0/24 | 10.0.2.15 | — |

## Cómo queda la publicación
Navegador → Nginx (443, certificado autofirmado de laboratorio) → Apache + PHP 8.4 en
`127.0.0.1:8443` → PostgreSQL en local. Grafana (`127.0.0.1:3000`) se publica por el mismo Nginx en `/grafana/`.
Apache, PostgreSQL y Grafana no escuchan hacia la red.

## Seguridad aplicada
- **Firewall de red (fw01):** bloquea por defecto. Desde la red de usuarios solo se permite al Windows administrar
  el firewall y llegar a srv01 por SSH (22) y HTTPS (443). En la red de servicios solo sale HTTPS, HTTP, DNS (a fw01) y NTP.
- **DNS:** Unbound en fw01 reenvía a los DNS del sistema (9.9.9.9 y 1.1.1.1); resolver desde cero no funcionaba en la red virtual.
- **Firewall local de srv01 (nftables):** SSH solo desde el Windows y la red de gestión; web solo desde la red de usuarios;
  PostgreSQL, Prometheus y node-exporter no son accesibles desde fuera.
- **SSH:** solo con clave, sin root y solo para el grupo `ssh-admins`. La clave se instaló y se probó antes de endurecerlo.
- **Contraseñas:** las de `sysadmin`, `root` de OPNsense y la base de datos se cambiaron tras la instalación. Ninguna está en el repositorio.

## Cómo se aplica (desde srv01)
```
git clone -b laboratorio https://github.com/AngelIESconselleria/proyecto-novacloud.git
cd proyecto-novacloud
```
Cada parte tiene su etiqueta. Las contraseñas se piden sin escribirlas en el historial y se pasan con `-e`:

| Etiqueta | Qué hace | Contraseña necesaria |
|---|---|---|
| `base`, `bd`, `nextcloud`, `web`, `monitorizacion` | Instalación inicial (solo la primera vez) | `vault_db_nextcloud_password`, `vault_nextcloud_admin_password` |
| `grafana` | Grafana, origen de datos y panel | `vault_grafana_admin_password` |
| `copias` | Copia diaria de Nextcloud y prueba de restauración | ninguna |
| `firewall` | Firewall local nftables | ninguna |
| `seguridad` | SSH solo con clave (hay que haber instalado antes la clave) | `lab_ssh_clave_publica` en JSON |

```
read -rs -p "Contraseña de Grafana: " GFPASS; echo
ansible-playbook -i inventario/laboratorio.yml playbooks/laboratorio.yml -K --tags grafana \
  -e "vault_grafana_admin_password=$GFPASS"; unset GFPASS
```

**Importante tras la instalación:** la contraseña de la base de datos `nextcloud_app` se cambió por una aleatoria que
solo existe en `config.php` y en PostgreSQL. No vuelvas a ejecutar las etiquetas `bd` ni `nextcloud` con la
contraseña antigua: dejarían PostgreSQL y Nextcloud con contraseñas distintas.

## Copias de seguridad
- Cada día a las 03:00 (`/usr/local/sbin/backup-nextcloud.sh`): base de datos, configuración y archivos de Nextcloud,
  con Nextcloud en modo mantenimiento. Se guardan 7 días en `/var/backups/novacloud` (permisos 600, solo root).
- Probar la restauración: `sudo /usr/local/sbin/backup-probar-restauracion.sh` (la carga en una base temporal y la borra).
- Subida cifrada con rclone (14/12/2026): tras la copia local, `rclone copy` sube los ficheros a `cifrado-nube:novacloud`, un remoto `crypt` (nombres y contenido cifrados) sobre un OneDrive personal usado solo como prueba. La configuración (`/root/.config/rclone/rclone.conf`, root, 600) está solo en srv01 y nunca en el repositorio. Sin las dos contraseñas del cifrado las copias no se pueden recuperar. Comprobado el 14/12/2026: la copia subió completa (BD, configuración y datos) y en OneDrive los nombres salen cifrados. La rclone 1.60 de Debian 13 fallaba al subir con `unauthenticated`; se instaló el paquete oficial 1.76.1 (`rclone-current-linux-amd64.deb`, de downloads.rclone.org) y funcionó. Si apt vuelve a poner la versión de Debian, hay que reinstalar el oficial. En el cliente real habría que usar una cuenta de la empresa, no una personal ni de alumno.

## Pruebas
`scripts/pruebas_laboratorio.sh` ejecuta en srv01 T01, T03, T06 y T10. T04 y T08 se hacen desde Windows
(`Test-NetConnection` y `ssh`). Los resultados medidos están en la Tarea 10 (sección 8).

| Prueba | Estado |
|---|---|
| T01 direccionamiento, T03 DNS, T04 aislamiento, T06 proxy | Hechas |
| T02 ruta por el firewall | Hecha (adaptada: ICMP bloqueado, se comprobó la ruta de ida y vuelta) |
| T08 SSH | Hecha, también por la VPN (con clave entra; sin clave «Permission denied (publickey)») |
| T10 copia y restauración | Hecha (copia 4 s, restauración de la base de datos 2 s, 139 tablas) |
| T05 DMZ | No aplica (no hay DMZ separada) |
| T07 puertos expuestos | Pendiente: necesita la WAN en puente (solo en casa) |
| T09 VPN | Hecha: handshake, HTTPS 302 (R05), ping 100 % perdido (R08), SSH por clave; ver «VPN WireGuard» |

## VPN WireGuard
Servidor en fw01 (instancia `wg-lab`, UDP 51820, túnel 10.108.70.0/24) y un cliente (`windows-angel`, 10.108.70.2).
En el laboratorio el Windows se conecta a `127.0.0.1:51820` y VirtualBox reenvía ese puerto a la WAN de fw01.
Reglas: WAN UDP 51820; grupo WireGuard solo TCP 443 y 22 hacia 10.108.30.10 (lo demás, bloqueado).
Guía paso a paso y notas: `documentacion/vpn_wireguard_laboratorio.md`.

Resultados medidos (sin la ruta de la red de usuarios, solo por el túnel):

| Prueba | Resultado |
|---|---|
| Túnel | «Último saludo» a los pocos segundos |
| `curl.exe -kI https://10.108.30.10` | `HTTP/1.1 302 Found` de nginx |
| `ping 10.108.30.10` | 4 enviados, 0 recibidos |
| `ssh sysadmin@10.108.30.10 hostname` | `srv01` |
| `ssh -o PubkeyAuthentication=no ...` | `Permission denied (publickey)` |

## Mantenimiento de fw01
El 10/12/2026 se actualizó OPNsense de 26.7 a **26.7.11** (FreeBSD 15.1-p8, OpenSSL 3.5.10) desde System → Firmware,
tras descargar la copia de la configuración (System → Configuration → Backups; no se sube al repositorio porque
contiene claves). Tras el reinicio se comprobó: Nextcloud accesible desde Windows, reglas conservadas y la
instancia WireGuard `wg-lab` activa. El peer del cliente se dejó desactivado al terminar las pruebas. La clave del servidor se rotó el 14/12/2026 (ver `vpn_wireguard_laboratorio.md`, sección 11).

## Grafana
Escucha solo en local y se publica en `https://10.108.30.10/grafana/`. El origen de datos Prometheus y el panel
«NovaCloud · Estado del servidor» (CPU, memoria, disco, red y carga) se cargan solos (provisioning).

## Pendiente
- T07 con la WAN de fw01 en modo puente.
- Certificado real (ahora es autofirmado).
