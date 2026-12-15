{config, lib, pkgs, ...}: let
  usuario = config.users.users.koru;
  fijarGestorUmbriel = pkgs.writeText "korunix-nautilus-mime.py" ''
    import os
    import re
    import shutil
    import sys
    from pathlib import Path

    home = Path(sys.argv[1])
    path = home / ".config" / "umbriel-mimeapps.list"
    path.parent.mkdir(parents=True, exist_ok=True)

    lines = path.read_text().splitlines() if path.exists() else []
    section = "[Default Applications]"
    setting = "inode/directory=org.gnome.Nautilus.desktop;"
    if section not in lines:
        if lines and lines[-1]:
            lines.append("")
        lines.extend([section, setting])
    else:
        start = lines.index(section) + 1
        end = next(
            (i for i in range(start, len(lines)) if lines[i].lstrip().startswith("[")),
            len(lines),
        )
        matches = [
            i for i in range(start, end)
            if re.match(r"^\s*inode/directory\s*=", lines[i])
        ]
        if matches:
            lines[matches[0]] = setting
            for i in reversed(matches[1:]):
                del lines[i]
        else:
            lines.insert(end, setting)

    updated = "\n".join(lines) + "\n"
    if path.exists() and path.read_text() == updated:
        raise SystemExit(0)

    backup = path.with_name(path.name + ".pre-korunix-nautilus")
    if path.exists() and not backup.exists():
        shutil.copy2(path, backup)

    temporary = path.with_name(path.name + ".korunix-tmp")
    temporary.write_text(updated)
    os.replace(temporary, path)
  '';
in {
  programs.nautilus-open-any-terminal = {
    enable = true;
    terminal = "ptyxis";
  };

  # Corregir la asociación de carpetas específica de Umbriel.
  system.activationScripts.korunixNautilusMime.text = ''
    ${pkgs.util-linux}/bin/runuser -u ${lib.escapeShellArg usuario.name} -- \
      ${lib.getExe pkgs.python3} ${fijarGestorUmbriel} ${lib.escapeShellArg usuario.home}
  '';
}
