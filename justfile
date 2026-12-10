# Mostrar los comandos disponibles sin cambiar el sistema.
ayuda:
	@just --list --unsorted

# Aplicar los cambios con las versiones de flake.lock.
switch:
	sudo nixos-rebuild switch --flake ".#veskalia" --no-update-lock-file

# Descargar los cambios de Git y aplicarlos si no hay conflictos.
sincronizar:
	git pull --ff-only
	just switch

# Actualizar los programas y aplicar los cambios.
actualizar:
	#!/usr/bin/env bash
	set -euo pipefail
	respaldo="$(mktemp)"
	cp -p flake.lock "$respaldo"
	restaurar_lock() {
	  estado=$?
	  trap - EXIT
	  if (( estado != 0 )); then
	    if cp -p -- "$respaldo" flake.lock; then
	      echo "La actualización falló; se restauró flake.lock." >&2
	    else
	      echo "No se pudo restaurar flake.lock desde $respaldo." >&2
	      estado=1
	    fi
	  fi
	  rm -f -- "$respaldo"
	  exit "$estado"
	}
	trap restaurar_lock EXIT
	nix flake update
	trap - EXIT
	rm -f -- "$respaldo"
	just switch
	@echo "NixOS actualizado. Actualizando Flatpak..."
	sudo flatpak update --system --noninteractive

# Preparar el próximo arranque sin cerrar la sesión actual.
arranque:
	sudo nixos-rebuild boot --flake ".#veskalia" --no-update-lock-file
	@echo "La nueva configuración se usará al reiniciar."

# Volver a la generación anterior sin cambiar los archivos del repositorio.
volver:
	sudo nixos-rebuild switch --rollback
	@echo "La configuración del repositorio no se ha revertido."

# Conservar solo la última generación y liberar espacio.
limpiar:
	#!/usr/bin/env bash
	set -euo pipefail
	perfil=/nix/var/nix/profiles/system
	ultima=0
	for enlace in "$perfil"-*-link; do
	  nombre=${enlace##*/}
	  if [[ -L "$enlace" && "$nombre" =~ ^system-([0-9]+)-link$ ]]; then
	    numero=${BASH_REMATCH[1]}
	    if (( numero > ultima )); then ultima=$numero; fi
	  fi
	done
	actual=$(readlink -f "$perfil")
	if [[ "$ultima" == 0 || "$(basename "$(readlink "$perfil")")" != "system-$ultima-link" || "$actual" != "$(readlink -f /run/current-system)" || "$actual" != "$(readlink -f /run/booted-system)" ]]; then
	  echo "Primero arranca con la última generación de NixOS. No se ha eliminado nada." >&2
	  exit 1
	fi
	sudo nix-env --profile "$perfil" --delete-generations old
	sudo "$perfil/bin/switch-to-configuration" boot
	sudo nix-collect-garbage
	echo "Se conserva la generación $ultima."
