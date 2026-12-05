{
  self,
  nixcfgs,
  config,
  ...
}: {
  home.username = "${config.nixcfgs.username}";
  home.homeDirectory = "/home/${config.nixcfgs.username}";

  imports = [
    self.homeModules.options
    ../common/default.nix
    ./impermanence.nix
    ./rebuild.nix
  ];

  # NOTE: the system config passes its nixcfgs down through extraSpecialArgs.
  nixcfgs = nixcfgs;
}
