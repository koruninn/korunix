{config, ...}: let
  usuario = config.users.users.koru.name;
  montaje = "/run/media/${usuario}/EmuDeck";
in {
  # Usar siempre la misma ruta, incluso al cambiar de lector.
  fileSystems."${montaje}" = {
    device = "/dev/disk/by-label/EmuDeck";
    fsType = "ext4";
    options = [
      "nofail"
      "x-systemd.device-timeout=5s"
      "x-systemd.mount-timeout=15s"
      "x-systemd.device-bound"
      "nosuid"
      "nodev"
      "exec"
      "noatime"
      "x-gvfs-show"
    ];
  };

  # Montar al insertar la tarjeta, sin esperar a que Steam intente acceder.
  services.udev.extraRules = ''
    ACTION=="add|change", SUBSYSTEM=="block", ENV{ID_FS_LABEL}=="EmuDeck", ENV{ID_FS_TYPE}=="ext4", ENV{UDISKS_AUTO}="0", TAG+="systemd", ENV{SYSTEMD_WANTS}+="run-media-${usuario}-EmuDeck.mount"
  '';
}
