# Pruebas de idempotencia y validación

```
ansible-playbook playbooks/site.yml --syntax-check
ansible-playbook playbooks/site.yml --check --diff
ansible-playbook playbooks/site.yml          # primera ejecución
ansible-playbook playbooks/site.yml          # segunda: debe terminar con changed=0
```

Las pruebas de red (ping, traceroute, nmap) y la de copia y restauración (T10) están en el plan de la Tarea 10 (v2).

En el prototipo de laboratorio, `scripts/pruebas_laboratorio.sh` (se ejecuta en srv01) hace T01, T03, T06 y T10;
T04 y T08 se hacen desde Windows. El estado de cada prueba está en `documentacion/laboratorio.md`.
