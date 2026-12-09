{
  lib,
  pkgs,
  config,
  ...
}: {
  xdg = {
    configFile."obs-studio/basic/profiles/default".source = ./cfg/obs-studio/basic/profiles/default;
    configFile."obs-studio/global.ini".source = ./cfg/obs-studio/global.ini;
    configFile."obs-studio/user.ini".source = ./cfg/obs-studio/user.ini;
    configFile."slick/slick/settings.json".source = ./cfg/slick/settings.json;
    configFile."Mangohud".source = ./cfg/mangohud;
    configFile."pear-desktop/themes".source = ./cfg/pear-desktop/themes;
  };

  programs = {
    jrnl = {
      enable = true;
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

  home.packages = with pkgs; [
    playerctl
    gnome-text-editor
    jrnl
    bubblewrap
    mission-center
    openssl
    proxmox-backup-client
    # NOTE: not from self.packages; that instance has no allowUnfree.
    (pkgs.callPackage ../../../pkgs/proton-drive-cli {})
  ];

  # NOTE: Pear Desktop rewrites its config on start, so it cannot be a store
  # symlink. The copy under /persist is what impermanence binds back in at boot,
  # so it gets seeded here; the rest of the profile stays ephemeral.
  home.activation.seedPearDesktopConfig = lib.hm.dag.entryAfter ["writeBoundary"] ''
    persist="/persist${config.home.homeDirectory}/.config/pear-desktop/config.json"
    live="${config.home.homeDirectory}/.config/pear-desktop/config.json"
    mkdir -p "$(dirname "$persist")" "$(dirname "$live")"
    chown "${config.nixcfgs.username}" "$(dirname "$persist")" "$(dirname "$live")"
    if [ ! -s "$persist" ]; then
      install -m600 ${./cfg/pear-desktop/config.json} "$persist"
      chown "${config.nixcfgs.username}" "$persist"
    fi
  '';
}
