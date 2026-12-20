{self, ...}: {
  home.username = "deploy";
  home.homeDirectory = "/home/deploy";

  imports = [
    self.homeModules.options
    ./modules/common/default.nix
    ./modules/server/base.nix

    ./modules/server/containers/ollama.nix
    ./modules/server/containers/comfyui.nix
    ./modules/server/rig-ai.nix
  ];

  sops.defaultSopsFile = ../modules/hosts/rig/secrets/deploy.yml;
}
