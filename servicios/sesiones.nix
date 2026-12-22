{equipo, lib, pkgs, ...}: let
  salirDeSteam = pkgs.writeShellScriptBin "steamos-session-select" ''
    estado="''${XDG_STATE_HOME:-$HOME/.local/state}"
    ${pkgs.coreutils}/bin/mkdir -p "$estado/korunix"
    exec >>"$estado/korunix/steam-session-select.log" 2>&1
    echo "$(${pkgs.coreutils}/bin/date -Is): selector solicitado ($*)"

    # No cerrar otros escritorios ni una ventana normal de Steam.
    if [ "''${KORUNIX_STEAM_SESSION:-}" != 1 ]; then
      echo "Korunix: el selector solo funciona en la sesión Steam de Gamescope."
      exit 1
    fi
    case "''${1:-desktop}" in
      # SteamOS llama plasma al modo escritorio, aunque no se use KDE.
      desktop|plasma) ;;
      *) echo "Korunix: modo no admitido: $1"; exit 1 ;;
    esac

    sesion="''${XDG_SESSION_ID:-self}"
    uid="$(${pkgs.coreutils}/bin/id -u)"
    propietario="$(${pkgs.systemd}/bin/loginctl show-session "$sesion" -p User --value)"
    tipo="$(${pkgs.systemd}/bin/loginctl show-session "$sesion" -p Type --value)"
    if [ "$propietario" != "$uid" ] || [ "$tipo" != wayland ]; then
      echo "Korunix: no se pudo verificar la sesión gráfica propia ($sesion)."
      exit 1
    fi

    sesion="$(${pkgs.systemd}/bin/loginctl show-session "$sesion" -p Id --value)"
    [ -n "$sesion" ] || exit 1
    echo "Korunix: solicitando fin de la sesión $sesion para regresar a GDM."
    # Volver a la pantalla de inicio de sesión.
    exec ${pkgs.systemd}/bin/loginctl --no-ask-password terminate-session "$sesion"
  '';
in {
  # Acortar la transición a Steam sin cambiar el inicio de los demás escritorios.
  nixpkgs.overlays = [
    (final: prev: {
      # Orden del selector sin cambiar los nombres ni las sesiones.
      gnome-shell = prev.gnome-shell.overrideAttrs (old: {
        postPatch = (old.postPatch or "") + ''
          substituteInPlace js/gdm/loginDialog.js \
            --replace-fail 'sessions.sort((a, b) => a.sessionName.localeCompare(b.sessionName));' \
              'const order = ["steam", "umbriel", "gnome"]; const rank = id => order.includes(id) ? order.indexOf(id) : order.length; sessions.sort((a, b) => rank(a.id) - rank(b.id) || a.sessionName.localeCompare(b.sessionName));'
        '';
      });
      gdm = prev.gdm.overrideAttrs (old: {
        postPatch = (old.postPatch or "") + ''
          substituteInPlace daemon/gdm-wayland-session.c \
            --replace-fail 'g_debug ("gdm-wayland-session: Will register display in %d seconds", REGISTER_DISPLAY_TIMEOUT);' \
              'guint timeout = g_str_has_suffix (state->session_command, "/bin/steam-gamescope") ? 3 : REGISTER_DISPLAY_TIMEOUT; g_debug ("gdm-wayland-session: Will register display in %d seconds", timeout);' \
            --replace-fail 'g_timeout_add_seconds_once (REGISTER_DISPLAY_TIMEOUT,' \
              'g_timeout_add_seconds_once (timeout,'
          # No recuperar la última sesión utilizada como predeterminada.
          substituteInPlace daemon/gdm-session.c \
            --replace-fail 'if (self->saved_session != NULL) {' \
              'if (!self->is_program_session && get_session_command_for_name (self, ${builtins.toJSON (equipo.sesionPredeterminada or "steam")}, "wayland", NULL)) return ${builtins.toJSON (equipo.sesionPredeterminada or "steam")}; if (self->saved_session != NULL) {' \
            --replace-fail 'if (! get_session_command_for_name (self, session_name, self->saved_session_type, NULL)) {' \
              'if (!self->is_program_session && get_session_command_for_name (self, ${builtins.toJSON (equipo.sesionPredeterminada or "steam")}, "wayland", NULL)) { if (self->selected_session == NULL) gdm_session_defaults_changed (self); else update_session_type (self); return; } if (! get_session_command_for_name (self, session_name, self->saved_session_type, NULL)) {'
        '';
      });
    })
  ];

  programs.steam = {
    gamescopeSession = {
      enable = true;
      # Permitir la luz nocturna en el modo consola.
      args = ["--xwayland-count" "2"] ++ lib.optional (equipo.gamescopeForzarComposicion or true) "--force-composition";
      # No pasar -steamdeck: puede seleccionar el cliente Steam Deck (steamdeck_stable).
      # -gamepadui mantiene la interfaz Big Picture con el cliente público de escritorio.
      steamArgs = ["-gamepadui" "-steamos3" "-steampal" "-pipewire-dmabuf"];
      env = {
        KORUNIX_STEAM_SESSION = "1";
        STEAM_GAMESCOPE_COLOR_MANAGED = "1";
        STEAM_GAMESCOPE_VIRTUAL_WHITE = "1";
        STEAM_MULTIPLE_XWAYLANDS = "1";
        STEAM_ENABLE_VOLUME_HANDLER = "1";
        STEAM_DISPLAY_REFRESH_LIMITS = "40,120";
      };
    };
    extraPackages = [salirDeSteam];
  };
  environment.systemPackages = [salirDeSteam];

  services.displayManager = {
    defaultSession = if (equipo.inicioAutomaticoSteam or false) then "steam" else equipo.sesionPredeterminada or "steam";
    autoLogin = {
      enable = equipo.inicioAutomaticoSteam or false;
      user = "koru";
    };
    gdm.autoLogin.delay = 10;
  };
}
