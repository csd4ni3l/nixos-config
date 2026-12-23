{self, ...}: let
  nixcfgsOptions = {lib, ...}: {
    options.nixcfgs.username = lib.mkOption {
      default = "user";
      example = "user";
      type = lib.types.strMatching "[a-z_][a-z0-9_-]*[$]?"; # Unix username regex
      description = ''
        Username for the single user of the system.
      '';
    };

    options.nixcfgs.firefox_full_dev_access = lib.mkEnableOption "firefox_full_dev_access";
    options.nixcfgs.kernel_module_lock = lib.mkEnableOption "kernel_module_lock";

    options.nixcfgs.nvidia = lib.mkEnableOption "NVIDIA GPU support";

    options.nixcfgs.sandbox = lib.mkOption {
      default = true;
      example = false;
      type = lib.types.bool;
      description = ''
        Whether to wrap desktop apps and games with jail.nix bubblewrap sandboxes.
      '';
    };

    options.nixcfgs.dms_greeter = lib.mkOption {
      default = true;
      example = false;
      type = lib.types.bool;
      description = ''
        Whether to enable the Dux greeter for local logins.
      '';
    };

    options.nixcfgs.desktop_extras = lib.mkOption {
      default = true;
      example = false;
      type = lib.types.bool;
      description = ''
        Whether to include the extra desktop app integrations, packages and persisted state used on framework16.
      '';
    };

    options.nixcfgs.kernel_lockdown = lib.mkOption {
      default = "confidentiality";
      example = "integrity";
      type = lib.types.enum ["confidentiality" "integrity" "none"];
      description = ''
        Kernel lockdown mode.
        "confidentiality" is the strictest mode (blocks hibernation, kexec, etc.).
        "integrity" allows hibernation but still restricts unsigned kernel modules.
        "none" disables lockdown entirely.
      '';
    };

    options.nixcfgs.flake_host = lib.mkOption {
      type = lib.types.str;
      example = "publicvm";
      description = ''
        The `nixosConfigurations` output to rebuild from the local clone with the rebuild command.
      '';
    };

    options.nixcfgs.vm_disk_device = lib.mkOption {
      type = lib.types.strMatching "/dev/[a-z]+";
      example = "/dev/vda";
      description = ''
        Block device the VM disk layout is written to.
      '';
    };

    options.nixcfgs.git_email = lib.mkOption {
      default = "example@example.com";
      example = "example@example.com";
      type = lib.types.str;
      description = ''
        Email for git pushes
      '';
    };

    options.nixcfgs.git_username = lib.mkOption {
      default = "exampleuser";
      example = "exampleuser";
      type = lib.types.strMatching "[a-z_][a-z0-9_-]*[$]?"; # Unix username regex
      description = ''
        Username for git pushes
      '';
    };

    options.nixcfgs.firefox_cookie_allowlist = lib.mkOption {
      default = [];
      example = ["https://slack.com" "http://slack.com"];
      type = lib.types.listOf lib.types.str;
      description = ''
        Origins (including scheme) that are allowed to keep cookies.
        Cookies for all other origins are purged on shutdown.
      '';
    };

    options.nixcfgs.dnscrypt_server_names = lib.mkOption {
      default = [
        "quad9-dnscrypt-ip4-filter-pri"
        "adguard-dns-family"
        "cs-hungary"
        "cloudflare-secure"
      ];
      example = ["cloudflare" "quad9-dnscrypt-ip4-filter-pri"];
      type = lib.types.listOf lib.types.str;
      description = ''
        dnscrypt-proxy server names to use for DNS resolution.
      '';
    };

    options.nixcfgs.impermanence = {
      networking = lib.mkEnableOption "persistence of NetworkManager connection profiles";
      bluetooth = lib.mkEnableOption "persistence of bluetooth pairing state";
      tailscale = lib.mkEnableOption "persistence of tailscale state";
      ssh = lib.mkEnableOption "persistence of ssh host keys";
      limine = lib.mkEnableOption "persistence of sbctl secure boot state";
      framework_control = lib.mkEnableOption "persistence of framework-control settings";
      var_tmp = lib.mkEnableOption "disk-backed /var/tmp for container image pulls, cleared at boot";
    };

    options.nixcfgs.jail_dirs = lib.mkOption {
      default = [];
      example = [".config/fluxercanary"];
      type = lib.types.listOf lib.types.str;
      description = ''
        Home-relative directories to pre-create for jailed applications.
        Each jail app module contributes the directories it bind-mounts.
      '';
    };
  };
in {
  flake.nixosModules.options = nixcfgsOptions;
  flake.homeModules.options = nixcfgsOptions;
}
