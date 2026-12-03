# Prototipo de laboratorio (srv01)

Variante del proyecto para un portátil con VirtualBox. No sustituye a la arquitectura de
`arquitectura.md`: es la versión reducida con la que se prueba el diseño.

| Máquina | Recursos | Función |
|---|---|---|
| fw01 | 1 vCPU, 1 GB, 16 GB | OPNsense (se administra a mano) |
| srv01 | 2 vCPU, 2 GB, 80 GB | Debian 13: Ansible, bastion, Nginx, Nextcloud, PostgreSQL, Prometheus, Grafana |

Redes: `10.108.30.0/24` (servicios, enp0s3), `10.108.10.0/24` (gestión, enp0s8),
`10.108.60.0/24` (usuarios, host-only con el Windows anfitrión).

## Uso (desde srv01)
```
git clone -b laboratorio https://github.com/AngelIESconselleria/proyecto-novacloud.git
cd proyecto-novacloud
ansible-playbook -i inventario/laboratorio.yml playbooks/laboratorio.yml -K --check --diff \
  -e vault_db_nextcloud_password='UNA-CLAVE-LARGA'
```
Sin `--check` se aplica. No se guardan contraseñas en el repositorio.

## Contraseñas (no se guardan en el repositorio)
Se pasan en la línea de comandos sin escribirlas en el historial:
```
read -rs DBPASS; read -rs NCPASS
ansible-playbook -i inventario/laboratorio.yml playbooks/laboratorio.yml -K \
  -e "vault_db_nextcloud_password=$DBPASS" -e "vault_nextcloud_admin_password=$NCPASS"
```

## Cómo queda la publicación
Navegador → Nginx (443, certificado autofirmado de laboratorio) → Apache + PHP 8.4 en
`127.0.0.1:8443` → PostgreSQL en local. Apache y PostgreSQL no escuchan hacia la red.

## Pendiente en esta rama
Subida cifrada de las copias a la nube (rclone, hace falta la cuenta), VPN en fw01 (WireGuard), prueba T07 (WAN en puente, en casa) y certificado real.

## Contraseñas cambiadas tras la instalación (3-dic-2026)

- La contraseña del usuario de base de datos `nextcloud_app` se cambió por una aleatoria que solo existe
  en `/var/www/nextcloud/config/config.php` y en PostgreSQL. No está en el repositorio.
- Por eso, **no** vuelvas a ejecutar las etiquetas `bd` ni `nextcloud` con la contraseña antigua: dejarían
  PostgreSQL y Nextcloud con contraseñas distintas. Para el resto de cambios usa etiquetas concretas:
  `--tags firewall`, `--tags copias` o `--tags seguridad`.
- Si hubiera que rehacer la base de datos, se cambia la contraseña en PostgreSQL y en `config.php` a la vez.

## Grafana (3-dic-2026)
- Se instala con `--tags grafana` desde el repositorio oficial. Escucha solo en `127.0.0.1:3000` y se publica
  por Nginx en `https://10.108.30.10/grafana/`. La contraseña del administrador se pasa con
  `-e vault_grafana_admin_password=...` y no se guarda en el repositorio.
- Origen de datos Prometheus y el panel «NovaCloud · Estado del servidor» (CPU, memoria, disco, red y carga) se
  cargan solos (provisioning), así que se recrean igual en cualquier instalación.
