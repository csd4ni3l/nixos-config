{self, ...}: {
  flake.nixosModules.HeroicGamesLauncher = {
    pkgs,
    inputs,
    ...
  }: let
    jail = import ../../lib/_jail.nix {inherit pkgs inputs;};
  in {
    nixcfgs.jail_dirs = [
      ".config/heroic"
      ".config/MangoHud"
      ".local/state/Heroic"
      "Games/Heroic"
      ".cache/mesa_shader_cache"
      ".cache/mesa_shader_cache_db"
      ".cache/radv_builtin_shaders"
      ".cache/radv_builtin_shaders64"
    ];

    environment.systemPackages = [
      (jail.mkSandboxed pkgs.heroic "heroic" (with jail.combinators; [
        default
        network
        unsafe-x11
        keyring-access

        (ro-bind "/sys" "/sys")
        (try-ro-bind "/run/udev" "/run/udev")

        (try-ro-bind "/etc/asound.conf" "/etc/asound.conf")
        (try-ro-bind "/etc/alsa" "/etc/alsa")
        (try-ro-bind "/etc/pulse" "/etc/pulse")
        (try-ro-bind "/etc/pipewire" "/etc/pipewire")

        (rw-bind (noescape "~/.config/heroic") (noescape "~/.config/heroic"))
        (rw-bind (noescape "~/.config/MangoHud") (noescape "~/.config/MangoHud"))
        (rw-bind (noescape "~/.local/state/Heroic") (noescape "~/.local/state/Heroic"))
        (rw-bind (noescape "~/Games/Heroic") (noescape "~/Games/Heroic"))
        (rw-bind (noescape "~/Downloads") (noescape "~/Downloads"))
        (try-rw-bind (noescape "/run/media") (noescape "/run/media"))

        (rw-bind (noescape "~/.cache/mesa_shader_cache") (noescape "~/.cache/mesa_shader_cache"))
        (rw-bind (noescape "~/.cache/mesa_shader_cache_db") (noescape "~/.cache/mesa_shader_cache_db"))
        (rw-bind (noescape "~/.cache/radv_builtin_shaders") (noescape "~/.cache/radv_builtin_shaders"))
        (rw-bind (noescape "~/.cache/radv_builtin_shaders64") (noescape "~/.cache/radv_builtin_shaders64"))

        (unsafe-add-raw-args "--dev-bind-try /dev/input /dev/input")
        (unsafe-add-raw-args "--dev-bind-try /dev/uinput /dev/uinput")
        (unsafe-add-raw-args "--dev-bind-try /dev/ntsync /dev/ntsync")
        (unsafe-add-raw-args "--dev-bind-try /dev/snd /dev/snd")
        (add-runtime ''
          for DEV in /dev/hidraw*; do
            [ -e "$DEV" ] || continue
            RUNTIME_ARGS+=(--dev-bind-try "$DEV" "$DEV")
          done
        '')

        (dbus {
          own = ["com.heroicgameslauncher.hgl" "com.heroicgameslauncher.hgl.*"];
          talk = [
            "org.freedesktop.ScreenSaver"
            "org.freedesktop.PowerManagement"
            "org.gnome.SessionManager"
            "com.feralinteractive.GameMode"
          ];
        })

        # NOTE: pressure-vessel needs host store paths for locales, MangoHud and GameMode.
        (set-env "PRESSURE_VESSEL_FILESYSTEMS_RO" "/nix/store")
      ]))
    ];
  };
}
