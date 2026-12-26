{self, ...}: {
  flake.nixosModules.users = {
    pkgs,
    inputs,
    config,
    ...
  }: {
    imports = [
      inputs.home-manager.nixosModules.home-manager
    ];

    home-manager = {
      useGlobalPkgs = true;
      useUserPackages = true;
      backupFileExtension = "backup";
      # NOTE: apps like slick leave their own .backup files behind; overwrite stale backups instead of failing activation.
      overwriteBackup = true;
      extraSpecialArgs = {
        inherit inputs self;
        nixcfgs = config.nixcfgs;
      };
    };

    users = {
      users.${config.nixcfgs.username} = {
        isNormalUser = true;
        description = "me";
        extraGroups = ["wheel" "networkmanager"];
        shell = pkgs.zsh;
        hashedPasswordFile = config.sops.secrets."password-hash".path;
      };

      mutableUsers = false;
    };

    # / is a tmpfs but this adds mode and uid/guid
    fileSystems."/home/${config.nixcfgs.username}/.cache" = {
      device = "none";
      fsType = "tmpfs";
      options = ["size=4G" "mode=0700" "uid=1000" "gid=100" "nodev" "nosuid"];
    };
  };
}
