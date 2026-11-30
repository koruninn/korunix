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
      "x-systemd.automount"
      "x-systemd.idle-timeout=10s"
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

  # Evitar que el escritorio monte la tarjeta por su cuenta.
  services.udev.extraRules = ''
    ACTION=="add|change", SUBSYSTEM=="block", ENV{ID_FS_LABEL}=="EmuDeck", ENV{ID_FS_TYPE}=="ext4", ENV{UDISKS_AUTO}="0"
  '';
}
