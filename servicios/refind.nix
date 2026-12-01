{
  config,
  equipo,
  lib,
  pkgs,
  ...
}: let
  tema = builtins.fetchGit {
    url = "https://github.com/Paradox-AT/rEFInd-minimal-rog.git";
    rev = "4aed12ad9964341ccba2a3822a8bacee72d1d6bb";
  };
  ruta = "EFI/refind";
  rutaTema = "${ruta}/themes/rEFInd-minimal-rog";
  mando = pkgs.fetchurl {
    url = "https://github.com/jlobue10/UsbXbox360Dxe/releases/download/v1.8.2/UsbXbox360Dxe.efi";
    sha256 = "21dcbeb678a0105d8c54500a2dfd4c8378b03ab7a64aec88bac9ed68a8680720";
  };
  iconos = lib.mapAttrs' (nombre: _: lib.nameValuePair "${rutaTema}/icons/${nombre}" "${tema}/icons/${nombre}")
    (lib.filterAttrs (_: tipo: tipo == "regular") (builtins.readDir "${tema}/icons"));
  gestor = pkgs.writeShellApplication {
    name = "korunix-refind";
    runtimeInputs = [pkgs.python3 pkgs.efibootmgr pkgs.util-linux];
    text = ''
      exec python3 ${./refind.py} ${lib.escapeShellArg config.boot.loader.efi.efiSysMountPoint} "$@"
    '';
  };
in lib.mkIf (equipo.refind or false) {
  # Compartir las generaciones con systemd-boot y conservar el menú de emergencia.
  boot.loader.systemd-boot = {
    extraFiles = iconos // {
      "${ruta}/refind_x64.efi" = "${pkgs.refind}/share/refind/refind_x64.efi";
      "${ruta}/drivers_x64/UsbXbox360Dxe.efi" = mando;
      "${rutaTema}/theme.conf" = "${tema}/theme.conf";
      "${rutaTema}/background.png" = "${tema}/background.png";
      "${rutaTema}/icons/os_nixos.png" = "${pkgs.nixos-icons}/share/icons/hicolor/256x256/apps/nix-snowflake-white.png";
    };
    extraInstallCommands = ''
      ${gestor}/bin/korunix-refind generar
    '';
  };
  environment.systemPackages = [gestor];
}
