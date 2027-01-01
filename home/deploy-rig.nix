{self, ...}: {
  home.username = "deploy";
  home.homeDirectory = "/home/deploy";

  imports = [
    self.homeModules.options
    ./modules/common/default.nix
    ./modules/server/base.nix

    ./modules/server/containers/llama.nix
    ./modules/server/containers/comfyui.nix
    ./modules/server/containers/wyzebridge.nix
    ./modules/server/containers/frigate.nix
    ./modules/server/rig-ai.nix
  ];

  sops.defaultSopsFile = ../modules/hosts/rig/secrets/deploy.yml;
}
