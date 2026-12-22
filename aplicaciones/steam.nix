{
  config,
  lib,
  pkgs,
  ...
}: let
  usuario = config.users.users.koru;
in {
  programs.steam = {
    enable = true;
    # Fija el cliente de 64 bits que corresponde al Steam actual.
    # Evita que el launcher seleccione el cliente antiguo ubuntu12_32.
    package = pkgs.steam.override {
      extraEnv = {
        STEAM_FORCE_CLIENT = "steamrt64";
      };
    };
    remotePlay.openFirewall = true;
    dedicatedServer.openFirewall = true;
  };

  programs.gamescope.enable = true;

  hardware.steam-hardware.enable = true;
  hardware.uinput.enable = true;
  hardware.xpadneo.enable = true;
  services.udev.packages = [pkgs.game-devices-udev-rules];

  programs.gamemode.enable = true;

  system.activationScripts.korunixSteamPath.text = ''
    home=${lib.escapeShellArg usuario.home}
    owner=${lib.escapeShellArg usuario.name}
    group=${lib.escapeShellArg usuario.group}

    steam_dir="$home/.steam"
    steam_link="$steam_dir/steam"
    steam_data="$home/.local/share/Steam"

    install -d -m 0755 -o "$owner" -g "$group" \
      "$steam_dir" "$home/.local/share"

    # Salir de la rama SteamOS heredada. Solo se elimina esta selección exacta.
    steam_beta="$steam_data/package/beta"
    if [ -f "$steam_beta" ] && [ ! -L "$steam_beta" ] &&
       [ "$(${pkgs.coreutils}/bin/cat "$steam_beta")" = "steamdeck_stable" ]; then
      rm -- "$steam_beta"
      echo "Korunix: se eliminó la selección obsoleta steamdeck_stable."
    fi

    if [ -L "$steam_link" ]; then
      :
    elif [ -d "$steam_link" ]; then
      if [ -d "$steam_data" ] && [ ! -L "$steam_data" ]; then
        backup="$steam_dir/steam.korunix-backup-$(date +%Y%m%d-%H%M%S)-$$"
        mv -- "$steam_link" "$backup"
      elif [ ! -e "$steam_data" ] && [ ! -L "$steam_data" ]; then
        mv -- "$steam_link" "$steam_data"
      else
        echo "Korunix: no se reparó la ruta de Steam; el destino existe o es un enlace."
      fi
    fi

    if [ ! -e "$steam_link" ] && [ ! -L "$steam_link" ]; then
      if [ -d "$steam_data" ] && [ ! -L "$steam_data" ]; then
        ln -s "$steam_data" "$steam_link"
        chown -h "$owner:$group" "$steam_link"
      elif [ ! -e "$steam_data" ] && [ ! -L "$steam_data" ]; then
        ln -s "$steam_data" "$steam_link"
        chown -h "$owner:$group" "$steam_link"
      else
        echo "Korunix: no se creó el enlace de Steam porque el destino no es seguro."
      fi
    fi
  '';
}
