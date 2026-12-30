{self, ...}: {
  home.username = "deploy";
  home.homeDirectory = "/home/deploy";

  imports = [
    self.homeModules.options
    ./modules/common/default.nix
    ./modules/server/base.nix

    ./modules/server/containers/degoog.nix
    ./modules/server/containers/degoog-mcp.nix
    ./modules/server/containers/nginx-proxy-manager.nix
    ./modules/server/containers/vikunja.nix
    ./modules/server/containers/freshrss.nix
    ./modules/server/containers/ittools.nix
    ./modules/server/containers/vaultwarden.nix
    ./modules/server/containers/navidrome.nix
    ./modules/server/containers/karakeep.nix
    ./modules/server/containers/ntfy.nix
    ./modules/server/containers/wyzebridge.nix

    ./modules/server/containers/openwebui.nix
    ./modules/server/containers/mcp-gateway.nix
    ./modules/server/containers/mornye.nix
    ./modules/server/containers/open-terminal.nix
  ];

  sops.defaultSopsFile = ../modules/hosts/homelabvm/secrets/deploy.yml;
}
