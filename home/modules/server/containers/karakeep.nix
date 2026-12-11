{
  config,
  lib,
  ...
}: let
  quadlet = import ../quadlet.nix {inherit config lib;};

  karakeep = quadlet.mkQuadlet {
    name = "karakeep";
    description = "Karakeep";
    image = "ghcr.io/karakeep-app/karakeep:0.36.0";
    network = "karakeep.network";
    ports = ["127.0.0.1:63001:3000"];
    volumes = ["%h/containers/karakeep/data:/data:Z"];
    environment = [
      "DATA_DIR=/data"
      "MEILI_ADDR=http://karakeep-meilisearch:7700"
      "BROWSER_WEB_URL=http://karakeep-chrome:9222"
      "NEXTAUTH_SECRET=${config.sops.placeholder."karakeep-nextauth-secret"}"
      "NEXTAUTH_URL=http://localhost:3000"
      "MEILI_MASTER_KEY=${config.sops.placeholder."karakeep-meili-master-key"}"
      "OPENAI_BASE_URL=https://openrouter.ai/api/v1"
      "OPENAI_API_KEY=${config.sops.placeholder."karakeep-openai-api-key"}"
      "INFERENCE_TEXT_MODEL=deepseek/deepseek-v4-flash-0731"
      "INFERENCE_IMAGE_MODEL=qwen/qwen3.8-flash"
      "EMBEDDING_TEXT_MODEL=qwen/qwen3-embedding-8b"
      "EMBEDDING_DIMENSIONS=4096"
      "EMBEDDING_ENABLE_AUTO_INDEXING=true"
    ];
    restart = "on-failure";
  };

  meilisearch = quadlet.mkQuadlet {
    name = "karakeep-meilisearch";
    description = "Karakeep Meilisearch";
    image = "docker.io/getmeili/meilisearch:v1.41.0";
    network = "karakeep.network";
    volumes = ["%h/containers/karakeep/meilisearch:/meili_data:Z"];
    environment = [
      "MEILI_NO_ANALYTICS=true"
      "MEILI_MASTER_KEY=${config.sops.placeholder."karakeep-meili-master-key"}"
    ];
    restart = "on-failure";
  };
in {
  homelab.containerDirs = [
    "${config.home.homeDirectory}/containers/karakeep/data"
    "${config.home.homeDirectory}/containers/karakeep/meilisearch"
  ];

  sops.secrets."karakeep-nextauth-secret" = {};
  sops.secrets."karakeep-meili-master-key" = {};
  sops.secrets."karakeep-openai-api-key" = {};

  sops.templates = karakeep // meilisearch;

  home.file =
    quadlet.mkNetworkFile {
      name = "karakeep";
    }
    // quadlet.mkQuadletFile {
      name = "karakeep-chrome";
      description = "Karakeep Chrome";
      image = "ghcr.io/karakeep-app/karakeep-chrome:158.0.8127.88-r2";
      network = "karakeep.network";
      exec = "--disable-gpu --disable-dev-shm-usage --hide-scrollbars --disable-blink-features=AutomationControlled --window-size=1440,900";
      restart = "on-failure";
    };
}
