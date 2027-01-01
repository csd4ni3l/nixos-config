{
  self,
  inputs,
  config,
  nixcfgs,
  ...
}: {
  home.username = "${config.nixcfgs.username}";
  home.homeDirectory = "/home/${config.nixcfgs.username}";

  imports = [
    inputs.dms.homeModules.dank-material-shell
    self.homeModules.options
    ./modules/common/default.nix
    ./modules/server/rebuild.nix

    ./modules/desktop/desktop.nix
    ./modules/desktop/shell.nix
    ./modules/desktop/theme.nix
    ./modules/desktop/xdg.nix
    ./modules/desktop/impermanence.nix
    ./modules/desktop/packages.nix
    ./modules/desktop/browsing.nix
    ./modules/desktop/privacy.nix
  ];

  nixcfgs = nixcfgs;

  xdg.configFile."kscreenlockerrc".text = ''
    [Daemon]
    Autolock=false
    LockOnResume=false
  '';

  sops.defaultSopsFile = ../modules/hosts/rig/secrets/user.yml;
}
