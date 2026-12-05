{...}: {
  imports = [./modules/server/user.nix];

  sops.defaultSopsFile = ../modules/hosts/homelabvm/secrets/user.yml;
}
