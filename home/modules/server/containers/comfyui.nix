{
  config,
  lib,
  ...
}: let
  quadlet = import ../quadlet.nix {inherit config lib;};
in {
  homelab.containerDirs = [
    "${config.home.homeDirectory}/containers/comfyui/models"
    "${config.home.homeDirectory}/containers/comfyui/input"
    "${config.home.homeDirectory}/containers/comfyui/output"
    "${config.home.homeDirectory}/containers/comfyui/user"
    "${config.home.homeDirectory}/containers/comfyui/custom_nodes"
  ];

  sops.secrets."hf-token" = {};

  sops.templates = quadlet.mkQuadlet {
    name = "comfyui";
    description = "ComfyUI image generation";
    image = "docker.io/yanwk/comfyui-boot:cu126-slim-20261215";
    ports = ["127.0.0.1:8188:8188"];
    volumes = [
      "%h/containers/comfyui/models:/root/ComfyUI/models:Z"
      "%h/containers/comfyui/input:/root/ComfyUI/input:Z"
      "%h/containers/comfyui/output:/root/ComfyUI/output:Z"
      "%h/containers/comfyui/user:/root/ComfyUI/user:Z"
      "%h/containers/comfyui/custom_nodes:/root/ComfyUI/custom_nodes:Z"
    ];
    podmanArgs = ["--device nvidia.com/gpu=all"];
    environment = [
      "HF_TOKEN=${config.sops.placeholder."hf-token"}"
      "PYTORCH_CUDA_ALLOC_CONF=expandable_segments:True"
    ];
    shmSize = "4g";
    restart = "always";
  };
}
