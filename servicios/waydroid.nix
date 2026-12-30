{config, lib, pkgs, ...}: let
  usuario = config.users.users.koru;
  imagen = "lineage-a16-qpr2-gapps";
  marcaImagen = "/var/lib/korunix/waydroid-image";

  # La imagen ATV A16 QPR2 habilita el camino V4L2 recomendado por la wiki.
  # La marca evita borrar datos en reconstrucciones normales.
  inicializarWaydroid = pkgs.writeShellScript "korunix-waydroid-atv-init" ''
    set -euo pipefail

    marcador=${lib.escapeShellArg marcaImagen}
    imagen=${lib.escapeShellArg imagen}
    datosUsuario=${lib.escapeShellArg "${usuario.home}/.local/share/waydroid"}

    if [ -s "$marcador" ] && [ "$(${pkgs.coreutils}/bin/cat "$marcador")" = "$imagen" ]; then
      exit 0
    fi

    echo "Korunix: preparando Waydroid $imagen; se eliminarán los datos Android anteriores."
    estadoContenedor="$(${pkgs.systemd}/bin/systemctl show -p ActiveState --value waydroid-container.service 2>/dev/null || true)"
    if [ "$estadoContenedor" = "active" ]; then
      ${pkgs.systemd}/bin/systemctl stop waydroid-container.service
    fi

    # El primer despliegue sustituye Android 13 y sus datos por la imagen ATV.
    ${pkgs.coreutils}/bin/rm -rf -- /var/lib/waydroid "$datosUsuario"
    ${pkgs.coreutils}/bin/install -d -m 0755 /var/lib/waydroid /var/lib/korunix

    export HOME=/root
    ${pkgs.waydroid-nftables}/bin/waydroid init -f \
      -c https://waydroid-atv.github.io/ota/a16-qpr2/system \
      -v https://waydroid-atv.github.io/ota/a16-qpr2/vendor \
      -r lineage \
      -s GAPPS

    printf '%s\n' "$imagen" > "$marcador"
    ${pkgs.coreutils}/bin/chmod 0644 "$marcador"
    echo "Korunix: imagen Waydroid ATV A16 QPR2 preparada."
  '';

  # GNOME Snapshot usa PermissionStore. Esta concesión declarativa corrige
  # el caso en que GNOME Settings no consigue registrar el permiso de cámara.
  concederCamaraSnapshot = pkgs.writeShellScript "korunix-camera-permission" ''
    set -u
    for intento in $(${pkgs.coreutils}/bin/seq 1 30); do
      if ${pkgs.systemd}/bin/busctl --user call \
        org.freedesktop.impl.portal.PermissionStore \
        /org/freedesktop/impl/portal/PermissionStore \
        org.freedesktop.impl.portal.PermissionStore \
        SetPermission sbssas \
        "devices" true "camera" "org.gnome.Snapshot" 1 "yes"; then
        exit 0
      fi
      ${pkgs.coreutils}/bin/sleep 1
    done

    echo "Korunix: PermissionStore no respondió; se volverá a intentar en la próxima sesión." >&2
    exit 0
  '';
in {
  virtualisation.waydroid = {
    enable = true;
    # Los kernels recientes de la Ally ya no incluyen ip_tables.
    package = pkgs.waydroid-nftables;
  };

  # Elementos indicados por la wiki de NixOS y utilidades V4L2.
  environment.systemPackages = with pkgs; [
    waydroid-helper
    wl-clipboard
    v4l-utils
  ];

  # Reenvío de ubicación Android <-> GeoClue/ADB.
  # android-tools ya está instalado en aplicaciones/paquetes.nix; ADB sobre
  # TCP no necesita un daemon privilegiado del host.
  services.geoclue2.enable = true;

  # Grupos y reglas udev para cámaras USB/PTP y escáneres.
  programs.gphoto2.enable = true;
  hardware.sane.enable = true;

  # Waydroid Helper instala las políticas D-Bus y ambas unidades systemd.
  systemd.packages = [pkgs.waydroid-helper];
  services.dbus.packages = [pkgs.waydroid-helper];

  # Servicio privilegiado para montar las carpetas compartidas que configura
  # Waydroid Helper.
  systemd.services.waydroid-mount.wantedBy = ["multi-user.target"];

  # Monitor D-Bus de Waydroid Helper, persistente en cada sesión del usuario.
  systemd.user.services.waydroid-monitor = {
    description = "Waydroid Helper D-Bus monitor";
    wantedBy = ["default.target"];
    after = ["dbus.service"];
    serviceConfig = {
      Type = "simple";
      ExecStart = "${pkgs.waydroid-helper}/bin/waydroid-helper --start-monitor";
      StandardOutput = "journal";
      StandardError = "journal";
      Restart = "always";
      RestartSec = 5;
    };
  };

  # Inicialización transaccional de la imagen. Se ejecuta en el primer arranque
  # y cuando cambia la versión declarada; no borra datos en rebuilds normales.
  systemd.services.korunix-waydroid-image = {
    description = "Inicializar imagen Waydroid ATV declarada por Korunix";
    wantedBy = ["multi-user.target"];
    wants = ["network-online.target"];
    after = ["network-online.target"];
    before = ["waydroid-container.service"];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${inicializarWaydroid}";
      RemainAfterExit = true;
      Restart = "on-failure";
      RestartSec = "30s";
      TimeoutStartSec = "45min";
    };
  };

  systemd.services.waydroid-container = {
    requires = ["korunix-waydroid-image.service"];
    after = ["korunix-waydroid-image.service"];
  };

  # Conceder a GNOME Snapshot el permiso de cámara si PermissionStore está
  # disponible. El servicio se vuelve a ejecutar al iniciar cada sesión gráfica.
  systemd.user.services.korunix-camera-permission = {
    description = "Permiso de cámara para GNOME Snapshot";
    wantedBy = ["graphical-session.target"];
    wants = ["xdg-desktop-portal.service"];
    after = ["xdg-desktop-portal.service"];
    partOf = ["graphical-session.target"];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${concederCamaraSnapshot}";
    };
  };
}
