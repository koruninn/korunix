from pathlib import Path
import fnmatch
import os
import re
import subprocess
import sys


esp = Path(sys.argv[1])
ruta = esp / "EFI/refind"
etiqueta = "Korunix rEFInd"
efi = r"\EFI\refind\refind_x64.efi"


def ejecutar(*args):
    return subprocess.check_output(args, text=True).strip()


def comprobar_esp(habilitado):
    if os.geteuid() != 0:
        raise SystemExit("Ejecuta este comando con sudo.")
    if not esp.is_mount():
        raise SystemExit("La partición de arranque no está montada.")
    if habilitado and not (ruta / "refind_x64.efi").is_file():
        raise SystemExit("Todavía no se ha instalado rEFInd.")
    if not (esp / "EFI/systemd/systemd-bootx64.efi").is_file():
        raise SystemExit("No se encontró systemd-boot para el respaldo.")


def leer_campos(archivo):
    campos = {}
    for linea in archivo.read_text().splitlines():
        partes = linea.strip().split(None, 1)
        if len(partes) == 2 and not partes[0].startswith("#"):
            campos.setdefault(partes[0], []).append(partes[1])
    return campos


def generar():
    entradas = []
    for archivo in (esp / "loader/entries").glob("nixos-*.conf"):
        campos = leer_campos(archivo)
        version = campos.get("version", [""])[0]
        gen = re.match(r"^(?:Generation )?(\d+)(?:\s|$)", version)
        linux = campos.get("linux", [])
        initrd = campos.get("initrd", [])
        opciones = campos.get("options", [])
        if not gen or len(linux) != 1 or len(initrd) != 1 or len(opciones) != 1:
            continue
        if campos.get("devicetree") or '"' in opciones[0]:
            continue
        if not all(p.startswith("/") and (esp / p.lstrip("/")).is_file()
                   for p in linux + initrd):
            continue
        nombre = f"NixOS - Generacion {gen[1]}"
        titulo = campos.get("title", ["NixOS"])[0]
        if titulo != "NixOS":
            nombre += " - " + titulo.replace('"', "")
        entradas.append((int(gen[1]), archivo.name, nombre, linux[0], initrd[0], opciones[0]))

    if not entradas:
        print("No se encontraron generaciones compatibles; se usará systemd-boot.", file=sys.stderr)
        return False

    loader = leer_campos(esp / "loader/loader.conf")
    preferida = loader.get("preferred", loader.get("default", ["nixos-*"]))[0]
    entradas.sort(key=lambda e: (fnmatch.fnmatch(e[1], preferida)
                                or fnmatch.fnmatch(e[1].removesuffix(".conf"), preferida),
                                e[0]), reverse=True)
    lineas = [
        "include themes/refind-snow/theme.conf",
        "resolution 1920 1080",
        "timeout 5",
        "scanfor manual",
        "default_selection 1",
        "showtools reboot,shutdown,firmware",
        "max_tags 4",
        "hideui badges",
        "use_graphics_for linux",
        "",
    ]
    for _, _, nombre, linux, initrd, opciones in entradas:
        lineas.extend([
            f'menuentry "{nombre}" {{',
            "    icon /EFI/refind/themes/refind-snow/icons/os_nixos.png",
            "    graphics on",
            f"    loader {linux}",
            f"    initrd {initrd}",
            f'    options "{opciones}"',
            "}",
            "",
        ])
    lineas.extend([
        'menuentry "systemd-boot (respaldo)" {',
        "    icon /EFI/refind/themes/refind-snow/icons/os_linux.png",
        "    loader /EFI/systemd/systemd-bootx64.efi",
        "}",
        "",
    ])
    temporal = ruta / "refind.conf.tmp"
    with temporal.open("w") as salida:
        salida.write("\n".join(lineas))
        salida.flush()
        os.fsync(salida.fileno())
    temporal.replace(ruta / "refind.conf")
    print(f"rEFInd: {len(entradas)} generaciones disponibles.")
    return True


def estado():
    salida = ejecutar("efibootmgr", "-v")
    orden = re.search(r"^BootOrder:\s*([0-9A-Fa-f,]+)", salida, re.M)
    if not orden:
        raise SystemExit("No se pudo leer el orden de arranque UEFI.")
    numero = None
    for linea in salida.splitlines():
        m = re.match(r"^Boot([0-9A-Fa-f]{4})\*?\s+Korunix rEFInd(?:\s|$)", linea)
        if m and efi.lower() in linea.lower():
            numero = m[1].upper()
            break
    return numero, orden[1].upper().split(",")


def registrar():
    numero, orden = estado()
    if numero is None:
        particion = ejecutar("findmnt", "-n", "-o", "SOURCE", "--mountpoint", str(esp))
        padre = ejecutar("lsblk", "-ndo", "PKNAME", particion)
        indice = ejecutar("lsblk", "-ndo", "PARTN", particion)
        if not padre or not indice.isdecimal():
            raise SystemExit("No se pudo identificar la partición EFI.")
        # Crear la entrada sin cambiar el orden de arranque.
        ejecutar("efibootmgr", "-C", "-d", "/dev/" + padre, "-p", indice,
                 "-L", etiqueta, "-l", efi)
        numero, orden = estado()
    if numero is None:
        raise SystemExit("No se pudo registrar rEFInd en UEFI.")
    return numero, orden


def cambiar(modo):
    if modo == "desactivar":
        numero, orden = estado()
        if numero in orden:
            nuevo = [n for n in orden if n != numero]
            if not nuevo:
                raise SystemExit("No hay otro arranque registrado.")
            ejecutar("efibootmgr", "-o", ",".join(nuevo))
        print("Se conserva el orden de arranque anterior sin rEFInd.")
        return
    numero, orden = registrar()
    nuevo = [numero] + [n for n in orden if n != numero]
    if nuevo != orden:
        ejecutar("efibootmgr", "-o", ",".join(nuevo))
    print("rEFInd queda como primera opción. systemd-boot sigue disponible.")


if __name__ == "__main__":
    modo = sys.argv[2] if len(sys.argv) == 3 else ""
    if modo not in ("activar", "desactivar"):
        raise SystemExit("Modo de arranque no válido.")
    comprobar_esp(modo == "activar")
    if modo == "activar" and not generar():
        cambiar("desactivar")
    else:
        cambiar(modo)
