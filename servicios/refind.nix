{
  config,
  equipo,
  lib,
  pkgs,
  ...
}: let
  tema = builtins.fetchGit {
    url = "https://github.com/itsrdb/refind-snow.git";
    rev = "ba11857ae1b064c1b90ca2ded8cef4dde0b2fa00";
  };
  ruta = "EFI/refind";
  rutaTema = "${ruta}/themes/refind-snow";
  # Usar el binario oficial para evitar el fallo de la compilación con GNU-EFI 4.
  archivoRefind = pkgs.fetchurl {
    url = "mirror://sourceforge/project/refind/0.14.2/refind-bin-gnuefi-0.14.2.zip";
    sha256 = "f0f90fcc6d879d3d5d85f5b1480a4f45e9ae61821d0c81bd3adba01319075e83";
  };
  refind = pkgs.runCommand "refind-oficial-0.14.2.efi" {
    nativeBuildInputs = [pkgs.unzip];
  } ''
    unzip -p ${archivoRefind} '*/refind/refind_x64.efi' > "$out"
    test -s "$out"
  '';
  mando = pkgs.fetchurl {
    url = "https://github.com/jlobue10/UsbXbox360Dxe/releases/download/v1.8.2/UsbXbox360Dxe.efi";
    sha256 = "21dcbeb678a0105d8c54500a2dfd4c8378b03ab7a64aec88bac9ed68a8680720";
  };
  iconos = lib.mapAttrs' (nombre: _: lib.nameValuePair "${rutaTema}/icons/${nombre}" "${tema}/icons/${nombre}")
    (lib.filterAttrs (_: tipo: tipo == "regular") (builtins.readDir "${tema}/icons"));
  # Dejar espacio entre el logo y el borde de selección.
  iconoNix = pkgs.runCommand "refind-nixos-icon.png" {
    nativeBuildInputs = [pkgs.imagemagick];
  } ''
    magick "${pkgs.nixos-icons}/share/icons/hicolor/256x256/apps/nix-snowflake-white.png" \
      -background none -trim +repage -resize 92x92 -gravity center -extent 128x128 PNG32:"$out"
  '';
  seleccion = pkgs.runCommand "refind-snow-seleccion" {
    nativeBuildInputs = [pkgs.imagemagick];
  } ''
    mkdir -p "$out"
    magick -size 144x144 xc:none -fill none -stroke white -strokewidth 3 \
      -draw 'roundrectangle 5,5 138,138 20,20' PNG32:"$out/selection_big.png"
    magick -size 64x64 xc:none -fill none -stroke white -strokewidth 2 \
      -draw 'roundrectangle 3,3 60,60 10,10' PNG32:"$out/selection_small.png"
  '';
  habilitado = equipo.refind or false;
in lib.mkIf config.boot.loader.systemd-boot.enable {
  # Compartir las generaciones con systemd-boot y conservar el menú de emergencia.
  boot.loader.systemd-boot = {
    extraFiles = lib.optionalAttrs habilitado (iconos // {
      "${ruta}/refind_x64.efi" = refind;
      # Mantener visibles los nombres de las generaciones y las flechas.
      "${rutaTema}/theme.conf" = pkgs.writeText "refind-snow.conf" (
        builtins.replaceStrings ["hideui singleuser,hints,arrows,label,badges"] ["hideui hints,badges"]
        (builtins.readFile "${tema}/theme.conf")
      );
      "${rutaTema}/selection_big.png" = "${seleccion}/selection_big.png";
      "${rutaTema}/selection_small.png" = "${seleccion}/selection_small.png";
      "${rutaTema}/background.png" = "${tema}/background.png";
      "${rutaTema}/icons/os_nixos.png" = iconoNix;
    } // lib.optionalAttrs (equipo.refindMando or false) {
      "${ruta}/drivers_x64/UsbXbox360Dxe.efi" = mando;
    });
    extraInstallCommands = ''
      export PATH=${lib.makeBinPath [pkgs.efibootmgr pkgs.util-linux]}:$PATH
      ${pkgs.python3}/bin/python3 ${./refind.py} ${lib.escapeShellArg config.boot.loader.efi.efiSysMountPoint} ${if habilitado then "activar" else "desactivar"}
    '';
  };
}
