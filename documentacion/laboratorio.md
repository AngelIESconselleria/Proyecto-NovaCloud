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
Grafana, copias (pg_dump, tar y rclone), reglas finales del firewall y certificado real.
