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
	nix flake update
	just switch
	@echo "NixOS actualizado. Actualizando Flatpak..."
	sudo flatpak update --system --noninteractive

# Preparar el próximo arranque sin cerrar la sesión actual.
arranque:
	sudo nixos-rebuild boot --flake ".#veskalia" --no-update-lock-file
	@echo "La nueva configuración se usará al reiniciar."

# Mostrar los cambios locales y comprobar la configuración sin activarla.
revisar:
	git status --short
	nix flake check --no-build --no-update-lock-file
	nix eval --raw ".#nixosConfigurations.veskalia.config.system.build.toplevel.drvPath" --no-update-lock-file
	@echo

# Construir sin activar el sistema.
probar:
	nix build ".#nixosConfigurations.veskalia.config.system.build.toplevel" --no-link --no-update-lock-file

# Activar temporalmente sin cambiar el próximo arranque.
temporal:
	sudo nixos-rebuild test --flake ".#veskalia" --no-update-lock-file

# Mostrar la configuración en uso, la del arranque y los cambios locales.
estado:
	@nixos-version
	@echo "Sistema en uso:"
	@readlink -f /run/current-system
	@echo "Sistema con el que arrancó:"
	@readlink -f /run/booted-system
	@echo "Generación seleccionada:"
	@readlink /nix/var/nix/profiles/system
	@readlink -f /nix/var/nix/profiles/system
	@git status --short --branch

# Dar formato a los archivos Nix.
formatear:
	nix fmt . --no-update-lock-file

# Volver a la generación anterior sin cambiar los archivos del repositorio.
volver:
	sudo nixos-rebuild switch --rollback
	@echo "La configuración del repositorio no se ha revertido."

# Liberar espacio sin eliminar las generaciones guardadas.
limpiar:
	sudo nix-collect-garbage
