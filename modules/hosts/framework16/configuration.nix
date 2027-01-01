{self, ...}: {
  flake.nixosModules.framework16Configuration = {
    lib,
    pkgs,
    ...
  }: {
    imports = [
      # general stuff
      self.nixosModules.options
      self.nixosModules.general
      self.nixosModules.users
      self.nixosModules.desktop
      self.nixosModules.gaming
      self.nixosModules.impermanence
      self.nixosModules.podman
      self.nixosModules.virt-manager
      self.nixosModules.powersave
      self.nixosModules.limine
      self.nixosModules.compatibility
      self.nixosModules.bluetooth
      self.nixosModules.networking
      self.nixosModules.dnscrypt
      self.nixosModules.zram
      self.nixosModules.tor
      self.nixosModules.sops
      self.nixosModules.tailscale
      self.nixosModules.tokamak

      # hardening
      self.nixosModules.HardeningKernel
      self.nixosModules.HardeningMisc
      self.nixosModules.HardeningNoSUID
      self.nixosModules.HardeningSUIDCheck
      self.nixosModules.HardeningServices
      self.nixosModules.HardeningSysCtl
      self.nixosModules.HardeningUSBGuard
      self.nixosModules.HardeningFaillock
      self.nixosModules.HardeningEnvironmentLockdown
      self.nixosModules.HardeningFUSENoSUID
      self.nixosModules.HardeningQEMUNoSUID
      self.nixosModules.HardeningPolkitNoSUID
      self.nixosModules.HardeningRandomMAC
      self.nixosModules.HardeningBluetooth
      self.nixosModules.HardeningPlymouth

      # host-specific/framework stuff
      self.nixosModules.FrameworkControl
      self.nixosModules.Framework16Disko
      self.nixosModules.Framework16Boot
      self.nixosModules.Framework16USBGuard
      self.nixosModules.Framework16Sops

      # jail.nix apps
      self.nixosModules.Audacity
      self.nixosModules.Mpv
      self.nixosModules.FreeHand
      self.nixosModules.OpenTerminal
      self.nixosModules.Firefox
      self.nixosModules.Ladybird
      self.nixosModules.AaglGtk
      self.nixosModules.FedoraMediaWriter
      self.nixosModules.GeForceInfinity
      self.nixosModules.Ghidra
      self.nixosModules.GnomeCalculator
      self.nixosModules.HeroicGamesLauncher
      self.nixosModules.Kdenlive
      self.nixosModules.MoneroGui
      self.nixosModules.NicotinePlus
      self.nixosModules.Obsidian
      self.nixosModules.ObsStudio
      self.nixosModules.OpenCode
      self.nixosModules.OrcaSlicer
      self.nixosModules.PearDesktop
      self.nixosModules.PrismLauncher
      self.nixosModules.ProtonPlus
      self.nixosModules.Steam
      self.nixosModules.Supersonic
      self.nixosModules.TorBrowser
      self.nixosModules.ZedEditor
      self.nixosModules.Slick
      self.nixosModules.FluxerCanary
      self.nixosModules.WordCraft
      self.nixosModules.DeckCraft
      self.nixosModules.GridCraft
      self.nixosModules.PdfCraft
      self.nixosModules.VectorCraft
      self.nixosModules.PhotoCraft
      self.nixosModules.JailDirs
    ];

    nixpkgs.config.allowUnfree = true; # NOTE: needed because of veracrypt
    nixpkgs.hostPlatform = "x86_64-linux";

    console.keyMap = "hu";
    networking.hostName = "framework16";
    hardware.cpu.amd.updateMicrocode = true;
    services.openssh.enable = false;
    services.ratbagd.enable = true;

    environment.systemPackages = with pkgs; [
      piper
    ];

    nixcfgs = {
      username = "csd4ni3l";
      git_email = "csd4ni3l_contact.ladle014@passmail.com";
      git_username = "csd4ni3l";
      kernel_module_lock = true;
      kernel_lockdown = "none"; # Upstream broke kernel lockdown, needs signed modules that our kernel image does not carry
      firefox_full_dev_access = true; # changed my mind, for me, its a fair tradeoff between security and convenience
      firefox_cookie_allowlist = let
        origins = [
          "slack.com"
          "csd4ni3l.hu"
          "jgj52.dev"
          "proton.me"
          "fluxer.app"
          "hackclub.com"
          "discord.com"
          "tryhackme.com"
          "hackthebox.com"
          "github.com"
          "openrouter.ai"
        ];
      in
        lib.flatten (map (o: ["https://${o}" "http://${o}"]) origins);
    };

    home-manager.users."csd4ni3l" = import ../../../home/framework16.nix;
  };
}
