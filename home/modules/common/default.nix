{...}: {
  imports = [
    ./cli.nix
    ./sops.nix
    ./envlockdown.nix
  ];
  home.stateVersion = "26.11";

  # NOTE: shell init files are blanked by envlockdown, so PATH additions go
  # through home.sessionPath, which zsh sources via hm-session-vars.sh.
  home.sessionPath = ["$HOME/.local/bin"];
}
