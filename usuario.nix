{...}: {
  # Grupos de acceso a hardware habituales en un equipo de escritorio/handheld.
  # Los servicios de CUPS, SANE, ADB y gphoto2 aportan además lp, scanner,
  # adbusers y camera, respectivamente.
  users.groups = {
    adbusers = {};
    audio = {};
    dialout = {};
    input = {};
    render = {};
    uinput = {};
    video = {};
  };

  users.users.koru = {
    isNormalUser = true;
    description = "André";
    extraGroups = [
      "adbusers"
      "audio"
      "camera"
      "dialout"
      "input"
      "lp"
      "networkmanager"
      "render"
      "scanner"
      "uinput"
      "video"
      "wheel"
    ];
  };
}
