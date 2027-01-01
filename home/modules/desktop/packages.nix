{
  lib,
  pkgs,
  config,
  ...
}: {
  xdg = {
    configFile =
      {
        "obs-studio/basic/profiles/default".source = ./cfg/obs-studio/basic/profiles/default;
        "obs-studio/global.ini".source = ./cfg/obs-studio/global.ini;
        "obs-studio/user.ini".source = ./cfg/obs-studio/user.ini;
        "MangoHud".source = ./cfg/mangohud;
      }
      // lib.optionalAttrs config.nixcfgs.desktop_extras {
        "slick/slick/settings.json".source = ./cfg/slick/settings.json;
        "pear-desktop/themes".source = ./cfg/pear-desktop/themes;
      };
  };

  programs = {
    jrnl = {
      enable = config.nixcfgs.desktop_extras;
      package = null;
      settings = {
        colors = {
          body = "none";
          date = "black";
          tags = "yellow";
          title = "cyan";
        };
        default_hour = 9;
        default_minute = 0;
        editor = "/run/current-system/sw/bin/nano";
        encrypt = true;
        highlight = true;
        indent_character = "|";
        journals = {
          default = {
            journal = "/home/${config.nixcfgs.username}/.local/share/jrnl/journal.txt";
          };
        };
        linewrap = 79;
        tagsymbols = "#@";
        template = false;
        timeformat = "%F %r";
        version = "v4.2";
      };
    };
  };

  home.packages = with pkgs;
    [
      playerctl
      bubblewrap
      mission-center
      baobab
      openssl
    ]
    ++ lib.optionals config.nixcfgs.desktop_extras [
      gnome-text-editor
      jrnl
      proxmox-backup-client
      # NOTE: not from self.packages; that instance has no allowUnfree.
      (pkgs.callPackage ../../../pkgs/proton-drive-cli {})
    ];

  # NOTE: Pear Desktop rewrites its config on start, so it cannot be a store
  # symlink. Seed the live file once so the app starts with this config; the
  # directory is ephemeral, so in-app edits do not survive a reboot.
  home.activation.seedPearDesktopConfig = lib.mkIf config.nixcfgs.desktop_extras (
    lib.hm.dag.entryAfter ["writeBoundary"] ''
      live="${config.home.homeDirectory}/.config/pear-desktop/config.json"
      mkdir -p "$(dirname "$live")"
      chown "${config.nixcfgs.username}" "$(dirname "$live")"
      if [ ! -s "$live" ]; then
        install -m600 ${./cfg/pear-desktop/config.json} "$live"
        chown "${config.nixcfgs.username}" "$live"
      fi
    ''
  );

  # NOTE: same as Pear Desktop, Audacity rewrites its config on start.
  home.activation.seedAudacityConfig = lib.mkIf config.nixcfgs.desktop_extras (
    lib.hm.dag.entryAfter ["writeBoundary"] ''
      live="${config.home.homeDirectory}/.config/Audacity/Audacity4.ini"
      mkdir -p "$(dirname "$live")"
      chown "${config.nixcfgs.username}" "$(dirname "$live")"
      if [ ! -s "$live" ]; then
        install -m600 ${./cfg/audacity/Audacity4.ini} "$live"
        chown "${config.nixcfgs.username}" "$live"
      fi
    ''
  );
}
