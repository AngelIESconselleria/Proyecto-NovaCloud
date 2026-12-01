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

## Pendiente en esta rama
Roles de Nextcloud, Apache local, Grafana, copias (pg_dump, tar y rclone) y reglas finales del firewall.
