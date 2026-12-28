{self, ...}: {
  flake.nixosModules.RigConfiguration = {
    config,
    inputs,
    lib,
    pkgs,
    ...
  }: let
    sunshineFreeAi = pkgs.writeShellScriptBin "sunshine-free-ai" ''
      exec ${pkgs.curl}/bin/curl --fail --silent --show-error --output /dev/null \
        --connect-timeout 2 --max-time 120 \
        -X POST http://127.0.0.1:8190/free
    '';
    steamBigPicture = pkgs.writeShellScriptBin "sunshine-steam-big-picture" ''
      exec ${pkgs.util-linux}/bin/setsid ${config.programs.steam.package}/bin/steam steam://open/bigpicture
    '';
    steamBigPictureClose = pkgs.writeShellScriptBin "sunshine-steam-big-picture-close" ''
      exec ${pkgs.util-linux}/bin/setsid ${config.programs.steam.package}/bin/steam steam://close/bigpicture
    '';
    # NOTE: Sunshine runs cmd in its own process group, so record its pid and signal the group on cleanup.
    sunshineApp = name: command:
      pkgs.writeShellScriptBin "sunshine-${name}" ''
        set -eu
        runtime="''${XDG_RUNTIME_DIR:-/tmp}"
        printf '%s\n' "$$" > "$runtime/sunshine-${name}.pid"
        exec ${command}
      '';
    sunshineAppClose = name:
      pkgs.writeShellScriptBin "sunshine-${name}-close" ''
        set -eu
        runtime="''${XDG_RUNTIME_DIR:-/tmp}"
        pidfile="$runtime/sunshine-${name}.pid"
        if [ ! -r "$pidfile" ]; then
          exit 0
        fi
        pgid=$(${pkgs.coreutils}/bin/cat "$pidfile")
        ${pkgs.coreutils}/bin/rm -f "$pidfile"
        case "$pgid" in
          ""|*[!0-9]*) exit 0 ;;
        esac
        kill -TERM -- "-$pgid" 2>/dev/null || true
        i=0
        while kill -0 -- "-$pgid" 2>/dev/null && [ "$i" -lt 50 ]; do
          ${pkgs.coreutils}/bin/sleep 0.1
          i=$((i + 1))
        done
        kill -KILL -- "-$pgid" 2>/dev/null || true
      '';
    heroic = sunshineApp "heroic" "${pkgs.heroic}/bin/heroic --console";
    heroicClose = sunshineAppClose "heroic";
    prism = sunshineApp "prism" "${pkgs.prismlauncher}/bin/prismlauncher";
    prismClose = sunshineAppClose "prism";
    genshin = sunshineApp "genshin" "${pkgs.anime-game-launcher}/bin/anime-game-launcher --just-run-game";
    genshinClose = sunshineAppClose "genshin";
    virtualDisplayMode = pkgs.writeShellScript "rig-virtual-display-mode" ''
      set -eu
      kscreenctl=${pkgs.kdePackages.kscreen}/bin/kscreenctl
      output=
      i=0
      while [ "$i" -lt 50 ] && [ -z "$output" ]; do
        output=$("$kscreenctl" list-outputs --names 2>/dev/null | ${pkgs.coreutils}/bin/head -n1 || true)
        if [ -z "$output" ]; then
          i=$((i + 1))
          ${pkgs.coreutils}/bin/sleep 0.2
        fi
      done
      if [ -z "$output" ]; then
        echo "rig-virtual-display-mode: no output found" >&2
        exit 1
      fi
      "$kscreenctl" "$output" add-custom-mode 2560x1600@165
      "$kscreenctl" "$output" set-mode 2560x1600@165
    '';
  in {
    imports = [
      # general stuff
      inputs.aagl.nixosModules.default
      self.nixosModules.options
      self.nixosModules.general
      self.nixosModules.users
      self.nixosModules.desktop
      self.nixosModules.gaming
      self.nixosModules.impermanence
      self.nixosModules.podman
      self.nixosModules.networking
      self.nixosModules.dnscrypt
      self.nixosModules.zram
      self.nixosModules.ssh
      self.nixosModules.sops
      self.nixosModules.systemd-boot

      # hardening
      self.nixosModules.HardeningKernel
      self.nixosModules.HardeningEnvironmentLockdown
      self.nixosModules.HardeningFUSENoSUID
      self.nixosModules.HardeningMisc
      self.nixosModules.HardeningNoSUID
      self.nixosModules.HardeningSUIDCheck
      self.nixosModules.HardeningPolkitNoSUID
      self.nixosModules.HardeningServices
      self.nixosModules.HardeningSysCtl

      # host stuff
      self.nixosModules.RigBoot
      self.nixosModules.RigDisko
      self.nixosModules.RigSops
      self.nixosModules.RigInference
      self.nixosModules.nvidia

      # configured Firefox package without the jail
      self.nixosModules.Firefox
    ];

    nixpkgs.hostPlatform = "x86_64-linux";
    nixpkgs.config.allowUnfree = true; # NOTE: nvidia driver, steam and other unfree packages

    console.keyMap = "hu";
    networking.hostName = "rig";
    hardware.cpu.amd.updateMicrocode = true;

    users.users.user = {
      uid = 1000;
      extraGroups = ["uinput" "video" "render" "input"];
    };

    users.users.deploy = {
      isNormalUser = true;
      description = "unprivileged container runtime user";
      uid = 1001;
      extraGroups = ["video" "render"];
      shell = pkgs.zsh;
      linger = true;
    };

    systemd.targets.network-online.wantedBy = ["multi-user.target"];

    networking.mihoyo-telemetry.block = true;

    programs.steam.enable = true;

    environment.systemPackages = with pkgs; [
      heroic
      prismlauncher
      protonplus
      obs-studio
      mpv
      anime-game-launcher
      kdePackages.kcalc
    ];

    programs.niri.enable = lib.mkForce false;
    services.desktopManager.plasma6.enable = true;
    programs.kde-pim.enable = false;
    services.orca.enable = lib.mkForce false;
    services.power-profiles-daemon.enable = lib.mkForce false;
    environment.plasma6.excludePackages = with pkgs.kdePackages; [
      aurorae
      discover
      dolphin-plugins
      elisa
      khelpcenter
      krdp
      plasma-browser-integration
      plasma-keyboard
      plasma-workspace-wallpapers
      qrca
      qtvirtualkeyboard
      spectacle
      union
    ];
    services.accounts-daemon.enable = lib.mkForce false; # NOTE: kept disabled by hardening; not needed for the autologin session.

    # NOTE: no physical display; KWin renders to a virtual framebuffer and greetd autologins to Plasma.
    services.greetd = {
      enable = true;
      settings.initial_session = {
        command = "${pkgs.kdePackages.plasma-workspace}/libexec/plasma-dbus-run-session-if-needed ${pkgs.kdePackages.plasma-workspace}/bin/startplasma-wayland";
        user = "user";
      };
    };

    systemd.user.services.plasma-kwin_wayland = {
      overrideStrategy = "asDropin";
      serviceConfig.ExecStart = lib.mkForce "${pkgs.kdePackages.kwin}/bin/kwin_wayland_wrapper --xwayland --virtual --width 2560 --height 1600 --scale 1 --output-count 1 --no-lockscreen";
    };

    systemd.user.services.rig-virtual-display-mode = {
      description = "Set the KWin virtual output to 2560x1600@165";
      after = ["plasma-kwin_wayland.service"];
      partOf = ["graphical-session.target"];
      wantedBy = ["graphical-session.target"];
      environment.QT_QPA_PLATFORM = "wayland";
      serviceConfig = {
        Type = "oneshot";
        ExecStart = "${virtualDisplayMode}";
      };
    };

    # NOTE: Sunshine opens Moonlight's ports: TCP 47984, 47989, 47990, 48010 and UDP 47998, 47999, 48000, 48002, 48010. LAN only, no tunnel.

    services.sunshine = {
      enable = true;
      openFirewall = true;
      capSysAdmin = false;
      settings = {
        sunshine_name = "rig";
        capture = "kwin";
        encoder = "nvenc";
        global_prep_cmd = builtins.toJSON [
          {
            do = "${sunshineFreeAi}/bin/sunshine-free-ai";
            undo = "";
            elevated = false;
          }
        ];
      };
      applications.apps = [
        {
          name = "Desktop";
          image-path = "desktop.png";
        }
        {
          name = "Steam Big Picture";
          detached = ["${steamBigPicture}/bin/sunshine-steam-big-picture"];
          prep-cmd = [
            {
              undo = "${steamBigPictureClose}/bin/sunshine-steam-big-picture-close";
            }
          ];
        }
        {
          name = "Heroic Games Launcher";
          cmd = "${heroic}/bin/sunshine-heroic";
          prep-cmd = [
            {
              undo = "${heroicClose}/bin/sunshine-heroic-close";
            }
          ];
        }
        {
          name = "PrismLauncher";
          cmd = "${prism}/bin/sunshine-prism";
          prep-cmd = [
            {
              undo = "${prismClose}/bin/sunshine-prism-close";
            }
          ];
        }
        {
          name = "Genshin Impact";
          cmd = "${genshin}/bin/sunshine-genshin";
          prep-cmd = [
            {
              undo = "${genshinClose}/bin/sunshine-genshin-close";
            }
          ];
        }
      ];
    };

    nixcfgs = {
      username = "user";
      flake_host = "rig";
      nvidia = true;
      dms_greeter = false;
      desktop_extras = false;
      sandbox = false;
      impermanence.var_tmp = true;
      kernel_module_lock = true;
      kernel_lockdown = "none"; # Upstream broke kernel lockdown, needs signed modules that our kernel image does not carry
    };

    home-manager.users."user" = import ../../../home/rig.nix;
    home-manager.users."deploy" = import ../../../home/deploy-rig.nix;
  };
}
