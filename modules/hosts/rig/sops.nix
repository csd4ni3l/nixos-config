{self, ...}: {
  flake.nixosModules.RigSops = {lib, ...}: {
    sops.defaultSopsFile = ./secrets/user.yml;
  };
}
