{
  config,
  equipo,
  lib,
  pkgs,
  ...
}: let
  greeter = config.services.displayManager.noctalia-greeter;
  usuario = config.users.users.koru.name;
  sesiones = config.services.displayManager.sessionData.desktops;
  inicio = pkgs.writeShellScript "korunix-noctalia-greeter" ''
    export XDG_DATA_DIRS="${sesiones}/share:/run/current-system/sw/share"
    exec ${lib.getExe' greeter.package "noctalia-greeter-session"}
  '';
in lib.mkIf (equipo.usarNoctaliaGreeter or false) {
  services.displayManager.noctalia-greeter = {
    enable = true;
    passwordlessSyncUsers = [usuario];
    cursorTheme = {
      package = pkgs.bibata-cursors;
      name = "Bibata-Modern-Classic";
    };
    settings = {
      user.default = usuario;
      keyboard = {
        layout = config.services.xserver.xkb.layout;
        variant = config.services.xserver.xkb.variant;
      };
      cursor.size = 24;
    };
  };

  # Mostrar las sesiones de NixOS, no solo las del perfil de programas.
  services.greetd.settings.default_session.command = "${inicio}";
}
