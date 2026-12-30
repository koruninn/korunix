# Waydroid en Korunix

## Plataforma declarada

Korunix usa `pkgs.waydroid-nftables` y declara Waydroid Helper, `wl-clipboard`,
`v4l-utils`, GeoClue2, ADB y las unidades de carpetas compartidas.

La imagen Android declarada es Waydroid-ATV A16 QPR2, LineageOS con GAPPS:

- Sistema: `https://waydroid-atv.github.io/ota/a16-qpr2/system`
- Vendor: `https://waydroid-atv.github.io/ota/a16-qpr2/vendor`

Se usa la imagen ATV porque la wiki de NixOS la documenta para el reenvío de
cámara V4L2, que no funciona correctamente con las imágenes upstream normales.

## Inicialización y persistencia

`korunix-waydroid-image.service` se ejecuta antes de `waydroid-container`.
La primera vez elimina la instalación Android 13 anterior y los datos de
`/var/lib/waydroid` y `/home/koru/.local/share/waydroid`, después ejecuta
`waydroid init -f` con los canales anteriores y escribe una marca de imagen.

En reconstrucciones normales, si la marca coincide con
`lineage-a16-qpr2-gapps`, no se borra ni reinicializa Android. Si en el futuro
se cambia deliberadamente la imagen declarada, el siguiente arranque volverá a
inicializar el contenedor y eliminará sus datos anteriores. Actualizar paquetes
del host no cambia por sí solo la marca.

La selección de imagen está declarada en Nix, pero los endpoints OTA son canales
de Waydroid-ATV: la descarga concreta la sirve el proyecto upstream. No se
almacenan los ZIP de Android en el Nix store.

## Waydroid Helper y carpetas compartidas

Waydroid Helper aparece en el lanzador de aplicaciones. Sus servicios se
gestionan declarativamente:

- `waydroid-mount.service` se habilita en el arranque.
- `waydroid-monitor.service` se inicia en la sesión del usuario.

Desde la GUI se pueden administrar carpetas compartidas y extensiones, entre
ellas la traducción ARM cuando una aplicación Android la necesite.

## Ubicación

El host habilita GeoClue2 y ya incluye `android-tools`. Se declara el grupo
`adbusers` para depuración USB cuando corresponda. Para Waydroid, ADB se
conecta por TCP al invitado y no requiere un daemon privilegiado en el host.
GNOME tiene el proveedor de ubicación habilitado por dconf.

Para terminar el puente de ubicación dentro del contenedor, la wiki de NixOS
también requiere inicializar Geobridge una vez en Android. Se hace después de
que Waydroid esté iniciado:

1. Obtener la IP del invitado con `waydroid shell ip addr show`.
2. Conectar ADB con `adb connect IP:5555`.
3. Ejecutar el inicializador oficial de Geobridge
   (`geobridge.sh --init`) dentro del flujo indicado por su proyecto.

El inicializador modifica el invitado Android, no el host NixOS; por eso no se
ejecuta en cada reconstrucción.

## Cámara del host

Se habilitan los grupos `video` y `render`, gphoto2 y el portal de cámara
GNOME. Para GNOME Snapshot, un servicio de sesión concede el permiso
`devices/camera` en PermissionStore, que corrige el caso en que GNOME Settings
no consigue registrar el permiso. El interruptor global de cámara de GNOME
queda en estado permitido.

El permiso se concede específicamente a `org.gnome.Snapshot`; no concede
acceso indiscriminado a todas las aplicaciones. Los permisos de otros
programas siguen siendo independientes.

## Pantallas

Umbriel recibe `eDP-1` con la posición lógica declarada en `equipo.nix` y
`outputs.toml` se regenera en cada activación. GNOME conserva sus identidades
reales de monitores en `~/.config/monitors.xml`; el script de activación mueve
la pantalla interna debajo de los monitores externos en cada configuración ya
registrada y guarda una copia de seguridad antes de modificarla.
