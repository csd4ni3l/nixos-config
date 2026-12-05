{...}: {
  imports = [./modules/server/user.nix];

  sops.defaultSopsFile = ../modules/hosts/anotherpublicvm/secrets/user.yml;
}
