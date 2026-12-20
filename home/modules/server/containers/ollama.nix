{
  config,
  lib,
  ...
}: let
  quadlet = import ../quadlet.nix {inherit config lib;};
in {
  homelab.containerDirs = ["${config.home.homeDirectory}/containers/ollama"];

  home.file = quadlet.mkQuadletFile {
    name = "ollama";
    description = "Ollama LLM server";
    image = "docker.io/ollama/ollama:0.40.25";
    ports = ["127.0.0.1:11434:11434"];
    volumes = ["%h/containers/ollama:/root/.ollama:Z"];
    podmanArgs = ["--device nvidia.com/gpu=all"];
    environment = [
      "OLLAMA_HOST=0.0.0.0:11434"
      "OLLAMA_MAX_LOADED_MODELS=1"
    ];
    restart = "always";
  };
}
