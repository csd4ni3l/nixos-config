{
  config,
  lib,
  pkgs,
  ...
}: let
  quadlet = import ../quadlet.nix {inherit config lib;};

  degoogConfig = pkgs.writeText "degoog-mcp.yml" ''
    search:
      textMode: full
    scrape:
      textMode: full
    bundleSearch:
      textMode: full
  '';
in {
  homelab.containerDirs = ["${config.home.homeDirectory}/containers/degoog-mcp"];

  sops.secrets."degoog-mcp-auth-token" = {};

  sops.templates = quadlet.mkQuadlet {
    name = "degoog-mcp";
    description = "Degoog MCP sidecar";
    image = "ghcr.io/degoog-org/mcp:0.5.0";
    userNS = "keep-id:uid=1000,gid=1000";
    network = "container:openwebui";
    environment = [
      "DEGOOG_MCP_DEGOOG_URL=https://search.home.csd4ni3l.hu"
      "DEGOOG_MCP_BIND_HOST=127.0.0.1"
      "DEGOOG_MCP_PORT=4443"
      "DEGOOG_MCP_AUTH_TOKEN=${config.sops.placeholder."degoog-mcp-auth-token"}"
      "DEGOOG_MCP_CONFIG=/etc/degoog-mcp.yml"
      "DEGOOG_MCP_LOG_LEVEL=info"
    ];
    volumes = [
      "${config.home.homeDirectory}/containers/degoog-mcp:/data"
      "${degoogConfig}:/etc/degoog-mcp.yml:ro"
    ];
  };
}
