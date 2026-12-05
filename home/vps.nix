{...}: {
  imports = [./modules/server/user.nix];

  sops.defaultSopsFile = ../modules/hosts/vps/secrets/user.yml;
}
