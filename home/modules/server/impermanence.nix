{pkgs, ...}: {
  home.persistence."/persist" = {
    hideMounts = true;
    directories = [
      ".local/bin"
      ".local/share/containers"
      ".local/share/zoxide"
      ".local/share/zsh"
      "containers"
      ".ssh"
      ".config/sops"
    ];
  };
}
