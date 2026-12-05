{self, ...}: {
  flake.nixosModules.PublicVMConfiguration = {
    lib,
    pkgs,
    ...
  }: {
    imports = [
      # general stuff
      self.nixosModules.options
      self.nixosModules.general
      self.nixosModules.users
      self.nixosModules.impermanence
      self.nixosModules.systemd-boot
      self.nixosModules.networking
      self.nixosModules.dnscrypt
      self.nixosModules.zram
      self.nixosModules.podman
      self.nixosModules.ssh
      self.nixosModules.sops
      self.nixosModules.wings
      self.nixosModules.forgejo-runner

      # hardening
      self.nixosModules.HardeningKernel
      self.nixosModules.HardeningEnvironmentLockdown
      self.nixosModules.HardeningMisc
      self.nixosModules.HardeningNoSUID
      self.nixosModules.HardeningSUIDCheck
      self.nixosModules.HardeningPolkitNoSUID
      self.nixosModules.HardeningServices
      self.nixosModules.HardeningSysCtl

      # host stuff
      self.nixosModules.vm-boot
      self.nixosModules.vm-disko
      self.nixosModules.PublicVMSops
    ];

    nixpkgs.hostPlatform = "x86_64-linux";

    console.keyMap = "hu";
    networking.hostName = "public-vm";

    users.users.deploy = {
      isNormalUser = true;
      description = "unprivileged container runtime user";
      uid = 1001;
      extraGroups = [];
      shell = pkgs.zsh;
      linger = true;
    };

    users.users.guest = {
      isNormalUser = true;
      description = "untrusted unprivileged container runtime user";
      uid = 1002;
      extraGroups = [];
      shell = pkgs.zsh;
      linger = true;
    };

    environment.persistence."/persist/wings" = {
      hideMounts = true;
      directories = [
        {
          directory = "/var/lib/pelican";
          user = "guest";
          group = "users";
          mode = "0700";
        }
        {
          directory = "/var/log/pelican";
          user = "guest";
          group = "users";
          mode = "0750";
        }
      ];
    };

    environment.persistence."/persist/forgejo-runner" = {
      hideMounts = true;
      directories = [
        {
          directory = "/var/lib/forgejo-runner";
          user = "guest";
          group = "users";
          mode = "0700";
        }
      ];
    };

    systemd.targets.network-online.wantedBy = ["multi-user.target"];

    services.qemuGuest.enable = true;

    nixcfgs = {
      username = "user";
      flake_host = "publicvm";
      vm_disk_device = "/dev/sda";
      impermanence.var_tmp = true;
      kernel_module_lock = true;
      kernel_lockdown = "none"; # Upstream broke kernel lockdown, needs signed modules that our kernel image does not carry
    };

    home-manager.users."user" = import ../../../home/publicvm.nix;
    home-manager.users."deploy" = import ../../../home/deploy-publicvm.nix;
    home-manager.users."guest" = import ../../../home/guest-publicvm.nix;
  };
}
