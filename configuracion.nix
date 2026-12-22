{
  config,
  lib,
  pkgs,
  ...
}: let
  usuario = config.users.users.koru;
  actualizarFuentes = pkgs.writeShellScript "korunix-font-cache" ''
    set -eu
    export HOME=${lib.escapeShellArg usuario.home}
    export XDG_CACHE_HOME="$HOME/.cache"
    [ -d "$HOME" ] || exit 0
    marca="$XDG_CACHE_HOME/korunix/fontconfig"
    version=${lib.escapeShellArg "${config.environment.etc.fonts.source}:${pkgs.fontconfig}"}
    if [ -f "$marca" ] && [ "$(${pkgs.coreutils}/bin/cat "$marca")" = "$version" ]; then
      exit 0
    fi
    ${pkgs.fontconfig}/bin/fc-cache -fr
    ${pkgs.coreutils}/bin/mkdir -p "$XDG_CACHE_HOME/korunix"
    printf '%s\n' "$version" > "$marca"
  '';
in {
  time.timeZone = "America/Lima";
  i18n.defaultLocale = "es_PE.UTF-8";

  services.printing.enable = true;
  nixpkgs.config.allowUnfree = true;

  # Fuentes para aplicaciones Wine/Proton que buscan rutas X11 tradicionales.
  fonts.fontDir.enable = true;

  fonts = {
    enableDefaultPackages = true;
    packages = with pkgs; [
      noto-fonts
      # Variante estática para glifos CJK en launchers de HoYoverse bajo Wine.
      noto-fonts-cjk-sans-static
    ];
  };

  # Renovar la caché del usuario cuando cambien las fuentes del sistema.
  system.activationScripts.korunixFontCache = {
    deps = ["etc" "users"];
    text = ''
      ${pkgs.util-linux}/bin/runuser -u ${lib.escapeShellArg usuario.name} -- ${actualizarFuentes} || echo "Korunix: no se pudo renovar la caché de fuentes." >&2
    '';
  };

  environment.systemPackages = [
    pkgs.alejandra
  ];

  programs.ssh.askPassword =
    lib.mkForce "${pkgs.seahorse}/libexec/seahorse/ssh-askpass";

  system.stateVersion = "26.05";
}
