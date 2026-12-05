{self, ...}: {
  flake.nixosModules.HomeLabVMConfiguration = {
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
      self.nixosModules.tailscale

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
      self.nixosModules.HomeLabVMSops
    ];

    nixpkgs.hostPlatform = "x86_64-linux";

    console.keyMap = "hu";
    networking.hostName = "homelab-vm";

    networking.firewall.allowedTCPPorts = [80 443];

    users.users.deploy = {
      isNormalUser = true;
      description = "unprivileged container runtime user";
      uid = 1001;
      extraGroups = [];
      shell = pkgs.zsh;
      linger = true;
    };

    systemd.targets.network-online.wantedBy = ["multi-user.target"];

    services.qemuGuest.enable = true;

    # NOTE: security degradation but NPM needs to use 80 and 443
    boot.kernel.sysctl = {
      "net.ipv4.ip_unprivileged_port_start" = 80;
      "net.ipv6.ip_unprivileged_port_start" = 80;
      "net.ipv4.ip_forward" = 1;
      "net.ipv6.conf.all.forwarding" = 1;
    };

    nixcfgs = {
      username = "user";
      flake_host = "homelabvm";
      vm_disk_device = "/dev/sda";
      impermanence.var_tmp = true;
      kernel_module_lock = true;
      kernel_lockdown = "none"; # Upstream broke kernel lockdown, needs signed modules that our kernel image does not carry
    };

    home-manager.users."user" = import ../../../home/homelabvm.nix;
    home-manager.users."deploy" = import ../../../home/deploy-homelabvm.nix;
  };
}
