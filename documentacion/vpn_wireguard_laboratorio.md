# VPN WireGuard en fw01 (laboratorio) — guía paso a paso

Objetivo: cerrar **T09** (usuario remoto por VPN) y la parte de VPN de **T08** (SSH con clave por VPN).
Tiempo estimado: 60-90 minutos. Se hace en casa o en cualquier sitio, con fw01 y srv01 arrancadas.
Guía ejecutada y verificada el 10/12/2026 en OPNsense 26.7. Notas de la ejecución real:
- Los menús coinciden con la guía. La instancia se llama `wg0` internamente y hay que marcar «Enable WireGuard» y pulsar Apply.
- Para tocar rutas hace falta una **PowerShell de administrador** (`route delete` / `route -p add`).
- Si la prueba falla con handshake correcto, la causa fue el firewall local de srv01: había que aplicar `--tags firewall` (paso 7) antes de probar.
- En comandos, el guion es `-`, no `_` (`curl.exe -kI`).

## Cómo encaja en el laboratorio
```
Windows (cliente WireGuard) ──UDP 51820──▶ NAT de VirtualBox ──▶ fw01 WAN (10.0.2.15)
                                                                   túnel 10.108.70.0/24
                                                                   └─▶ solo 443 y 22 hacia srv01 (10.108.30.10)
```
- Red del túnel: `10.108.70.0/24`. fw01 = `10.108.70.1`, el Windows = `10.108.70.2`.
- Como el cliente y las máquinas están en el mismo portátil, el Windows se conecta a `127.0.0.1:51820` y VirtualBox
  reenvía ese puerto a fw01.
- El tráfico por la VPN es el de un usuario remoto: solo HTTPS y SSH hacia srv01; ping y el resto, bloqueado
  (reglas R05 y R08 del diseño).

## 0. Antes de empezar
1. Instalar **WireGuard para Windows** desde la web oficial (wireguard.com/install). Es una descarga: pídesela a Claude o hazla tú.
2. Comprobar que `https://10.108.30.10` carga y que tienes entrada al panel `https://10.108.60.1`.

## 1. Reenviar el puerto en VirtualBox
fw01 → **Configuración → Red →** adaptador NAT (el de la WAN) → **Avanzadas → Reenvío de puertos** → añadir:

| Nombre | Protocolo | IP anfitrión | Puerto anfitrión | IP invitado | Puerto invitado |
|---|---|---|---|---|---|
| wireguard | UDP | (vacío) | 51820 | 10.0.2.15 | 51820 |

(Con la máquina encendida también funciona desde la interfaz de VirtualBox.)

## 2. Crear el servidor WireGuard en OPNsense
Panel de fw01 → **VPN → WireGuard** (desde OPNsense 24.1 viene de serie; no hace falta plugin).
1. **Instances → +**: Name `wg-lab`, **Listen port** `51820`, **Tunnel address** `10.108.70.1/24`.
   Pulsa el icono de las llaves para **generar el par de claves** y copia la **clave pública** (la necesitas en el paso 4). Guarda.
2. Marca **Enable** (si hay una pestaña *General*, actívalo ahí también) y aplica.
3. **Interfaces → Assignments**: asigna `wg0` si quieres reglas por interfaz (opcional; también sirven las reglas del grupo *WireGuard*).

## 3. Generar las claves del cliente (Windows)
Abre la app **WireGuard** → **Añadir túnel → Añadir túnel vacío…**. Se genera sola una clave privada y se muestra la **pública**.
Copia la pública (paso 4). **La privada no sale del Windows y no se sube al repositorio.**

## 4. Dar de alta al cliente en OPNsense
**VPN → WireGuard → Peers → +**: Name `windows-angel`, **Public key** = la pública del cliente (paso 3),
**Allowed IPs** `10.108.70.2/32`, y ligarlo a la instancia `wg-lab`. Guarda y aplica.

## 5. Configurar el túnel en el cliente (Windows)
En el editor del túnel vacío, deja algo así (sustituyendo lo que va entre `<>`):
```
[Interface]
PrivateKey = <la que generó WireGuard>
Address = 10.108.70.2/32

[Peer]
PublicKey = <clave pública de fw01 (paso 2)>
Endpoint = 127.0.0.1:51820
AllowedIPs = 10.108.30.0/24, 10.108.10.0/24
PersistentKeepalive = 25
```

## 6. Reglas de firewall en fw01
1. **Firewall → Rules → WAN → +**: Pass, protocolo **UDP**, destino **WAN address**, puerto **51820**, descripción «WireGuard (laboratorio)».
2. **Interfaces → WAN**: desmarcar **Block private networks** (solo en el laboratorio: la conexión llega desde 10.0.2.2, que es privada, y si no se descarta). Anótalo como diferencia con una instalación real.
3. **Firewall → Rules → WireGuard (Group)** (o la interfaz `wg0`), en este orden:
   - Pass, TCP, origen `10.108.70.0/24`, destino `10.108.30.10`, puerto **443** — «VPN → Nextcloud (R05)».
   - Pass, TCP, origen `10.108.70.0/24`, destino `10.108.30.10`, puerto **22** — «VPN → SSH srv01».
   - Lo demás queda bloqueado por defecto (ping incluido).

## 7. Permitir al cliente VPN en el firewall local de srv01
Las variables ya están preparadas (`variables/laboratorio.yml`). Solo hay que aplicarlas en srv01:
```
git pull
ansible-playbook -i inventario/laboratorio.yml playbooks/laboratorio.yml -K --tags firewall
```

## 8. Pruebas
Para que la prueba sea real, el Windows **no debe llegar a srv01 por la red de usuarios** mientras se prueba la VPN:
```
route delete 10.108.30.0
```
(Al terminar: `route -p add 10.108.30.0 mask 255.255.255.0 10.108.60.1`.)

Activa el túnel en WireGuard y comprueba:

| Prueba | Comando (PowerShell de Windows) | Resultado esperado |
|---|---|---|
| Túnel arriba | pestaña del túnel: «Último handshake» | aparece un handshake reciente |
| HTTPS (T09, R05) | `curl.exe -kI https://10.108.30.10` | `HTTP/1.1 200` o `302` |
| Ping bloqueado (T09, R08) | `ping 10.108.30.10` | sin respuesta |
| SSH con clave (T08) | `ssh sysadmin@10.108.30.10 "hostname"` | `srv01` |
| SSH sin clave (T08) | `ssh -o PubkeyAuthentication=no sysadmin@10.108.30.10` | `Permission denied (publickey)` |

En fw01, **Firewall → Log Files → Live View**, filtro `10.108.70.2`, muestra las conexiones permitidas y las bloqueadas.

## 9. Si algo falla
| Síntoma | Causa probable |
|---|---|
| Sin handshake | Falta el reenvío de puerto, la regla UDP 51820 en la WAN, o «Block private networks» sigue marcado |
| Handshake bien pero HTTPS no carga | Falta la regla en la interfaz WireGuard, o srv01 no tiene `10.108.70.0/24` en el firewall local (paso 7) |
| Todo carga aunque la VPN esté apagada | Sigue la ruta `10.108.30.0` por la red de usuarios: `route print -4` y borrarla |
| El ping funciona | Hay una regla WireGuard demasiado amplia: comprobar el orden y que no haya «pass any» |

## 10. Al terminar
Anotar los resultados medidos en la Tarea 10 (T08 completa y T09), cambiar «Pendiente» y actualizar la tabla de
`documentacion/laboratorio.md`. Guardar la configuración de OPNsense: **System → Configuration → Backups → Download**
(el archivo contiene claves: no se sube al repositorio).

## 11. Rotación de la clave del servidor (14/12/2026)
La clave privada del servidor `wg-lab` apareció en una copia de seguridad compartida, así que se generó un par nuevo
(VPN → WireGuard → Instances → `wg-lab`; también por la API `server/key_pair` y `set_server`). Clave pública actual:
`L4jB6KP9nPuOlqDkfWuL9QbIIUtCDzkTYgQTIXsPwyQ=`. El peer `windows-angel` sigue desactivado y conserva su enlace con la
instancia.

Para volver a usar la VPN: en el cliente de Windows, editar el túnel `novacloud` y poner esa clave en
`PublicKey` del par, y en fw01 activar el peer `windows-angel` y aplicar. Con la clave antigua no hay handshake.
La clave privada no se anota en ningún documento.
