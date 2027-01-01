{
  lib,
  config,
  ...
}: {
  home.persistence."/persist" = {
    hideMounts = true;
    directories =
      [
        "Music"
        "Pictures"
        "Documents"
        "Projects"
        "Videos"
        "programs"
        "retro-game-roms"
        "Templates"
        "Games/Heroic"

        ".config/Proton"
        ".config/dconf"
        ".config/mozilla"
        ".config/tor-browser"
        ".config/sops"
        ".config/dms"
        ".config/heroic"
        ".config/niri"

        ".local/bin"

        ".local/state/wireplumber"
        ".local/state/Heroic"

        ".local/share/zoxide"
        ".local/share/anime-game-launcher"
        ".local/share/nix"
        ".local/share/PrismLauncher"
        ".local/share/keyrings"
        ".local/share/Steam"
        ".local/state/dms"

        ".gnupg"
        ".ssh"
      ]
      ++ lib.optionals config.nixcfgs.desktop_extras [
        ".rustup"
        ".config/Code"
        ".config/audacity"
        ".config/libvirt"
        ".config/slick"
        ".config/fluxercanary"
        ".config/deckcraft"
        ".config/gridcraft"
        ".config/pdfcraft"
        ".config/photocraft"
        ".config/vectorcraft"
        ".config/wordcraft"
        ".local/share/audacity"
        ".local/share/uv"
        ".local/share/opentui"
        ".local/share/opencode/snapshot"
        ".local/share/zed"
        ".local/share/jrnl"
        ".local/share/deckcraft"
        ".local/share/gridcraft"
        ".local/share/pdfcraft"
        ".local/share/photocraft"
        ".local/share/vectorcraft"
        ".local/share/wordcraft"
        ".freehand"
        ".wakatime"
        ".cargo"
        ".config/open-terminal"
        ".local/share/open-terminal"
        ".local/state/open-terminal"
        ".open-terminal"
      ];
    files =
      [
        ".config/gtk-3.0/bookmarks"
        ".config/zsh/.zsh_history"
      ]
      ++ lib.optionals config.nixcfgs.desktop_extras [
        ".config/supersonic/config.toml"
        ".rustup/settings.toml"

        ".local/share/opencode/account.json"
        ".local/share/opencode/auth.json"
        ".local/share/opencode/opencode.db"
        ".local/share/opencode/opencode-stable.db"

        ".local/state/opencode/model.json"

        ".config/proxmox-backup/fingerprints"
      ];
  };
}
