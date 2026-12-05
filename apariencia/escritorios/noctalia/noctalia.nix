{
  config,
  equipo,
  inputs,
  lib,
  pkgs,
  ...
}: let
  usuario = config.users.users.koru;
  plugins = import ./plugins.nix;
  toml = pkgs.formats.toml {};
  ajustes = import ./ajustes.nix {
    inherit equipo lib plugins;
    noctaliaPackage = config.programs.noctalia.package;
    compositor = "umbriel";
  };
  noctaliaConfig = toml.generate "noctalia-config.toml" ajustes;

  noctaliaConfigSync = pkgs.writeShellApplication {
    name = "korunix-noctalia-config-sync";
    runtimeInputs = [pkgs.coreutils pkgs.python3 pkgs.xdg-user-dirs];
    text = ''
      home=${lib.escapeShellArg usuario.home}
      owner=${lib.escapeShellArg usuario.name}
      group=${lib.escapeShellArg usuario.group}
      config_dir="$home/.config/noctalia"
      settings_file="$home/.local/state/noctalia/settings.toml"

      install -d -m 0755 -o "$owner" -g "$group" "$config_dir"

      # Conservar las preferencias personales.
      if [ -f "$settings_file" ]; then
        tmp_file="$settings_file.korunix-tmp"
        skip_managed=false
        while IFS= read -r line || [ -n "$line" ]; do
          case "$line" in
            "[accessibility]"|\
            "[shell]"|"[shell."*|\
            "[location]"|"[location."*|\
            "[control_center]"|"[control_center."*|"[[control_center."*|\
            "[bar]"|"[bar."*|"[[bar."*|\
            "[dock]"|"[dock."*|\
            "[osd]"|"[osd."*|\
            "[lockscreen]"|"[lockscreen."*|\
            "[calendar]"|"[calendar."*|\
            "[plugins]"|"[plugins."*|\
            "[theme]"|"[theme."*|\
            "[plugin_settings.\"noctalia/notes\"]"|\
            "[widget.fecha]"|"[widget.weather]"|"[widget.media]"|"[widget.cat]"|\
            "[widget.bongo_cat]"|"[widget.calculator]"|"[widget.pomodoro_timer]"|\
            "[widget.notes]"|"[widget.udiskie_manager]"|"[widget.tray]"|\
            "[widget.network]"|"[widget.bluetooth]"|"[widget.lock_keys]"|\
            "[widget.volume_input]"|"[widget.temperatura]"|"[widget.umbriel_displays]"|\
            "[widget.umbriel_companion]"|"[widget.speedtest_meter]"|\
            "[widget.phone_connect]"|"[widget.emoji_picker]"|"[widget.printers]"|"[widget.red_rx]"|\
            "[widget.red_tx]"|"[widget.privacy]"|"[widget.screen_recorder]")
              skip_managed=true
              continue
              ;;
            "["*)
              skip_managed=false
              ;;
          esac
          if [ "$skip_managed" = false ]; then
            printf '%s\n' "$line"
          fi
        done < "$settings_file" > "$tmp_file"
        install -m 0644 -o "$owner" -g "$group" "$tmp_file" "$settings_file"
        rm -f "$tmp_file"
      fi

      install -m 0644 -o "$owner" -g "$group" ${noctaliaConfig} "$config_dir/config.toml"

      documents_dir="$(HOME="$home" xdg-user-dir DOCUMENTS)"
      if [ -n "$documents_dir" ]; then
        notes_dir="$documents_dir/Notes"
        notes_value="$(python3 -c 'import json, sys; print(json.dumps(sys.argv[1], ensure_ascii=False))' "$notes_dir")"
        xdg_file="$config_dir/zz-korunix-xdg.toml"
        xdg_tmp="$xdg_file.korunix-tmp"
        {
          printf '%s\n' '[plugin_settings."noctalia/notes"]'
          printf 'notes_dir = %s\n' "$notes_value"
        } > "$xdg_tmp"
        install -m 0644 -o "$owner" -g "$group" "$xdg_tmp" "$xdg_file"
        rm -f "$xdg_tmp"
      fi
    '';
  };
in lib.mkIf (equipo.habilitarUmbriel or false) {
  # Reutilizar las compilaciones de Noctalia sin cambiar los demás paquetes.
  programs.ccache.enable = true;
  nix.settings.extra-sandbox-paths = [config.programs.ccache.cacheDir];
  nixpkgs.overlays = [
    (final: prev: {
      ccacheWrapper = prev.ccacheWrapper.override {
        extraConfig = ''
          export CCACHE_DIR="${config.programs.ccache.cacheDir}"
          export CCACHE_COMPRESS=1
          export CCACHE_UMASK=007
          export CCACHE_MAXSIZE=5G
          export CCACHE_SLOPPINESS=random_seed
          # La primera reconstrucción aún puede usar el daemon anterior.
          if [ ! -w "$CCACHE_DIR" ]; then
            export CCACHE_DISABLE=1
          fi
        '';
      };
    })
  ];

  programs.noctalia = {
    enable = true;
    package = (inputs.noctalia.packages.${pkgs.stdenv.hostPlatform.system}.default.override {
      stdenv = pkgs.ccacheStdenv;
    }).overrideAttrs (old: {
      # La versión de Umbriel aún no admite colors.title_bar.
      postPatch = (old.postPatch or "") + ''
        sed -i '/^\[colors\.title_bar\]$/,/^\[/ { /^\[colors\.title_bar\]$/d; /^\[/!d; }' assets/templates/umbriel/umbriel.toml
        # EmuDeck escribe sus lanzadores con sangría.
        substituteInPlace src/system/desktop_entry.cpp \
          --replace-fail '      // Strip trailing whitespace/carriage return' \
            '      line.erase(0, line.find_first_not_of(" \t"));
      // Strip trailing whitespace/carriage return'
        # Umbriel todavía recibe las acciones de ventana mediante msg.
        runtime=src/compositors/umbriel/umbriel_runtime.cpp
        if [ -f "$runtime" ] && grep -Fq 'fields["cmd"] = "action";' "$runtime"; then
          substituteInPlace "$runtime" \
            --replace-fail 'return send(fields).has_value();' \
              'if (send(fields).has_value()) {
                return true;
              }
              if (action == "window-focus" || action == "window-focus-warp" || action == "window-close") {
                const auto window = fields.find("window");
                if (window != fields.end() && window->is_string()) {
                  return send({{"cmd", "msg"}, {"arg", std::string(action) + ":" + window->get<std::string>()}}).has_value();
                }
              }
              return false;'
        fi
      '';
    });
  };
  environment.systemPackages = with pkgs; [udiskie glib sshfs];
  environment.etc."noctalia/config.toml".source = noctaliaConfig;

  system.activationScripts.noctaliaConfig.text = ''
    ${noctaliaConfigSync}/bin/korunix-noctalia-config-sync
  '';
}
