{
  config,
  pkgs,
  lib,
  ...
}: {
  imports = [./refind.nix];

  boot.loader.systemd-boot = {
    enable = true;
    configurationLimit = 10;
  };

  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.systemd-boot.edk2-uefi-shell.enable = true;

  boot.kernelPackages = pkgs.linuxPackages_latest;
  # Mantener limpio el arranque sin perder el registro de errores.
  boot.consoleLogLevel = 3;
  boot.kernelParams = lib.mkBefore ["quiet" "splash" "boot.shell_on_fail"];
  boot.plymouth.enable = true;

}
