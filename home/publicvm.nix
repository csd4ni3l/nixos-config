{...}: {
  imports = [./modules/server/user.nix];

  sops.defaultSopsFile = ../modules/hosts/publicvm/secrets/user.yml;
}
