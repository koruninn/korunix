{
  config,
  equipo,
  lib,
  pkgs,
  ...
}: let
  usuario = config.users.users.koru;
  uuidOsk = "gjsosk@vishram1123.com";
  # El código de desarrollo ya incluye los cambios para GNOME 51.
  gjsOsk = pkgs.stdenvNoCC.mkDerivation {
    pname = "gjs-osk";
    version = "gnome51-1d17487";
    src = builtins.fetchGit {
      url = "https://github.com/Vishram1123/gjs-osk.git";
      rev = "1d17487a8f0d3749cdbb549cc58a243173892037";
    };
    nativeBuildInputs = [pkgs.glib];
    dontBuild = true;
    installPhase = ''
      runHook preInstall
      destino="$out/share/gnome-shell/extensions/${uuidOsk}"
      mkdir -p "$destino"
      cp -r ${uuidOsk}/. "$destino/"
      chmod -R u+w "$destino"
      glib-compile-schemas "$destino/schemas"
      runHook postInstall
    '';
  };
in {
  imports = [
    ./hatter.nix
    ./cursor.nix
    ./gtk.nix
    ./fondos.nix
    ./escritorios/gnome-paleta.nix
  ];

  services.xserver.enable = true;
  services.desktopManager.gnome.enable = true;

  services.xserver.xkb = {
    layout = "es";
    variant = "deadtilde";
  };
  console.keyMap = "es";

  services.displayManager.gdm.enable = true;

  environment.systemPackages = with pkgs; [
    gnomeExtensions.dash-to-dock
    gnomeExtensions.blur-my-shell
    gnomeExtensions.alphabetical-app-grid
    gnomeExtensions.advanced-media-controller
    gnomeExtensions.extension-list
    gnomeExtensions.appindicator
    gnomeExtensions.runcat
    gnomeExtensions.legacy-gtk3-theme-scheme-auto-switcher
    gnome-extension-manager
    snapshot
    gjsOsk
  ];

  programs.kdeconnect = {
    enable = true;
    package = pkgs.gnomeExtensions.gsconnect;
  };

  # Una copia antigua instalada por el usuario impediría cargar la nueva.
  system.activationScripts.korunixGjsOsk.text = ''
    ${pkgs.util-linux}/bin/runuser -u ${lib.escapeShellArg usuario.name} -- ${pkgs.bash}/bin/bash -c '
      set -eu
      origen="$1/.local/share/gnome-shell/extensions/$2"
      if [ -e "$origen" ] || [ -L "$origen" ]; then
        respaldo="$1/.local/state/korunix"
        mkdir -p "$respaldo"
        destino="$(mktemp -d "$respaldo/gjs-osk-anterior.XXXXXX")"
        mv -- "$origen" "$destino/"
      fi
    ' bash ${lib.escapeShellArg usuario.home} ${lib.escapeShellArg uuidOsk}
  '';

  # Mantener eDP-1 debajo de los monitores externos en GNOME.
  # Se modifica cada configuración que GNOME ya haya registrado en monitors.xml.
  system.activationScripts.korunixGnomeMonitorLayout.text = ''
    archivo=${lib.escapeShellArg "${usuario.home}/.config/monitors.xml"}
    if [ -f "$archivo" ]; then
      ${pkgs.util-linux}/bin/runuser -u ${lib.escapeShellArg usuario.name} -- \
        ${pkgs.python3}/bin/python ${./escritorios/gnome-monitors.py} \
        "$archivo" ${lib.escapeShellArg equipo.pantalla.nombre}
    fi
  '';

  programs.dconf.enable = true;
  programs.dconf.profiles.user.databases = [
    {
      # El dock conserva las aplicaciones de Korunix.
      locks = ["/org/gnome/shell/favorite-apps"];
      settings = {
        "org/gnome/desktop/interface" = {
          icon-theme = "Hatter-Slate";
          cursor-theme = "Bibata-Modern-Classic";
          cursor-size = lib.gvariant.mkInt32 24;
        };

        "org/gnome/shell" = {
          favorite-apps = (import ./escritorios/dock.nix).gnome;
          disable-user-extensions = false;
          enabled-extensions = [
            "dash-to-dock@micxgx.gmail.com"
            "blur-my-shell@aunetx"
            "AlphabeticalAppGrid@stuarthayhurst"
            "user-accent-colors@fabito02"
            uuidOsk
            pkgs.gnomeExtensions.advanced-media-controller.extensionUuid
            pkgs.gnomeExtensions.extension-list.extensionUuid
            pkgs.gnomeExtensions.appindicator.extensionUuid
            pkgs.gnomeExtensions.runcat.extensionUuid
            pkgs.gnomeExtensions.gsconnect.extensionUuid
            pkgs.gnomeExtensions.legacy-gtk3-theme-scheme-auto-switcher.extensionUuid
          ];
        };

        "org/gnome/settings-daemon/plugins/power" = {
          power-button-action = "suspend";
        };

        "org/gnome/settings-daemon/plugins/media-keys" = {
          custom-keybindings = ["/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/korunix-terminal/"];
        };
        "org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/korunix-terminal" = {
          name = "Ptyxis";
          command = "ptyxis";
          binding = "<Control><Alt>t";
        };

        # No bloquear los dispositivos de cámara desde la política de privacidad.
        "org/gnome/desktop/privacy" = {
          disable-camera = false;
        };

        # GeoClue queda disponible para el reenvío de ubicación a Waydroid.
        "org/gnome/system/location" = {
          enabled = true;
        };

        "org/gnome/desktop/a11y/applications" = {
          screen-keyboard-enabled = true;
        };
      };
    }
  ];
}
