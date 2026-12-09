{pkgs, ...}: {
  home.persistence."/persist" = {
    hideMounts = true;
    directories = [
      "Music"
      "Pictures"
      "Documents"
      "Projects"
      "Videos"
      "programs"
      "retro-game-roms"
      "Templates"

      ".rustup"

      ".config/Code" # NOTE: I don't use VSCode anymore and it is not installed but i might need my old data
      ".config/audacity"
      ".config/mozilla"
      ".config/Proton"
      ".config/dconf"
      ".config/sops"
      ".config/libvirt"
      ".config/slick"
      ".config/fluxercanary"
      ".config/deckcraft"
      ".config/gridcraft"
      ".config/pdfcraft"
      ".config/photocraft"
      ".config/vectorcraft"
      ".config/wordcraft"
      ".config/dms"
      ".config/niri"

      ".local/bin"

      ".local/state/wireplumber"

      ".local/share/audacity"
      ".local/share/zoxide"
      ".local/share/uv"
      ".local/share/anime-game-launcher"
      ".local/share/opentui"
      ".local/share/opencode/snapshot"
      ".local/share/zed"
      ".local/share/jrnl"
      ".local/share/nix"
      ".local/share/PrismLauncher"
      ".local/share/keyrings"
      ".local/share/Steam"
      ".local/share/deckcraft"
      ".local/share/gridcraft"
      ".local/share/pdfcraft"
      ".local/share/photocraft"
      ".local/share/vectorcraft"
      ".local/share/wordcraft"
      ".local/state/dms"

      ".freehand/skills"
      ".freehand/workspaces"

      ".wakatime"
      ".ssh"
    ];
    files = [
      ".config/supersonic/config.toml"

      ".rustup/settings.toml"

      ".local/share/opencode/account.json"
      ".local/share/opencode/auth.json"
      ".local/share/opencode/opencode.db"
      ".local/share/opencode/opencode-stable.db"

      ".local/state/opencode/model.json"

      ".freehand/AGENTS.md"
      ".freehand/auth.json"
      ".freehand/config.json"

      ".config/proxmox-backup/fingerprints"
      ".config/gtk-3.0/bookmarks"

      ".config/pear-desktop/config.json"
    ];
  };
}
