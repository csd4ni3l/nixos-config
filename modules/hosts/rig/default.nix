{
  self,
  inputs,
  ...
}: let
  hostname = "rig";
in {
  flake.nixosConfigurations.${hostname} = inputs.nixpkgs.lib.nixosSystem {
    specialArgs = {inherit inputs;};
    modules = [
      {
        system.stateVersion = "26.11";
        system.name = hostname;
      }
      self.nixosModules.RigConfiguration
    ];
  };
}
