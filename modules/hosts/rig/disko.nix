{...}: {
  flake.nixosModules.RigDisko = {inputs, ...}: {
    imports = [inputs.disko.nixosModules.disko];
    disko.devices = {
      disk.main = {
        type = "disk";
        device = "/dev/nvme0n1";
        content = {
          type = "gpt";
          partitions = {
            ESP = {
              priority = 1;
              name = "ESP";
              label = "EFI";
              start = "1M";
              end = "1025M";
              type = "EF00";
              content = {
                type = "filesystem";
                format = "vfat";
                mountpoint = "/boot";
                mountOptions = ["umask=0077" "noexec" "nodev" "nosuid"];
              };
            };
            persist = {
              name = "persist";
              label = "persist";
              size = "100%";
              content = {
                type = "filesystem";
                format = "ext4";
                mountpoint = "/persist";
                mountOptions = ["relatime" "nosuid" "nodev"];
                postMountHook = "mkdir -p /mnt/persist/nix";
              };
            };
          };
        };
      };
    };
    fileSystems."/" = {
      device = "none";
      fsType = "tmpfs";
      options = ["defaults" "size=25%" "mode=755" "nosuid" "nodev"];
    };
    fileSystems."/persist".neededForBoot = true;
    fileSystems."/nix" = {
      device = "/persist/nix";
      fsType = "none";
      # NOTE: Cannot have nosuid here because that also drops capabilities, i have a suid check though
      options = ["bind" "exec"];
      neededForBoot = true;
    };
  };
}
