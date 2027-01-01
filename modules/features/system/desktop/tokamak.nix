{inputs, ...}: {
  flake.nixosModules.tokamak = {
    pkgs,
    lib,
    config,
    ...
  }: let
    stock = inputs.tokamak.inputs.nixpkgs.legacyPackages.${pkgs.stdenv.hostPlatform.system};

    pins = (lib.importJSON "${inputs.tokamak}/pins.json").kde;

    # NOTE: the release needs functions that are newer than the last KDE Frameworks release
    newer = map (name:
      stock.kdePackages.${name}.overrideAttrs {
        pname = "${name}-tokamak";
        src = stock.fetchFromGitLab {
          domain = "invent.kde.org";
          owner = dirOf pins.${name}.path;
          repo = name;
          inherit (pins.${name}) rev hash;
        };
      }) ["kconfigwidgets" "kitemmodels"];

    # NOTE: the official build for KDE Linux, pointed at the libraries of nixpkgs
    release = stock.stdenv.mkDerivation rec {
      pname = "tokamak-bin";
      version = "202612312110";

      src = stock.fetchurl {
        url = "https://download.tokam.ac/updates/v1/files/${version}/tokamak-202612310254.raw";
        sha256 = "4dfa3d1efcd1f90a8f3268651cc84f9ab865927a3b24cf2554944c652e85f660";
      };

      nativeBuildInputs = [stock.erofs-utils stock.autoPatchelfHook];

      buildInputs =
        (with stock.kdePackages; [
          appstream-qt
          baloo
          baloo-widgets
          frameworkintegration
          kcalendarcore
          kcontacts
          kdnssd
          kdoctools
          kdsoap
          kdsoap-ws-discovery-client
          kfilemetadata
          knewstuff
          knotifyconfig
          kparts
          kpty
          kquickimageedit
          ksvg
          kunitconversion
          kuserfeedback
          kwallet
          kwayland
          libkdcraw
          libkexiv2
          modemmanager-qt
          plasma5support
          polkit-qt-1
          prison
          purpose
          qt5compat
          qtkeychain
          qtmultimedia
          qtpositioning
          qtsensors
          qtspeech
          qtsvg
          qttools
          qtwayland
          qtwebchannel
          syntax-highlighting
          threadweaver
          (qcoro.overrideAttrs (old: {
            cmakeFlags = (old.cmakeFlags or []) ++ ["-DBUILD_SHARED_LIBS=ON"];
          }))
        ])
        ++ (with stock; [
          acl
          cups
          cyrus_sasl
          ddcutil
          editorconfig-core-c
          exiv2
          ffmpeg
          flatpak
          gpgme
          gpgmepp
          hunspell
          icu
          lcms2
          libcanberra
          libdisplay-info
          libei
          libepoxy
          libevdev
          libgbm
          libgit2
          libimobiledevice
          libinput
          libjpeg8
          libmpc
          libmtp
          libnl
          libpcap
          libplist
          libproxy
          libpulseaudio
          libqalculate
          librsvg
          libssh
          libtirpc
          libva
          libwacom
          libxcrypt
          libxcvt
          libxkbcommon
          libxkbfile
          libxml2
          libxslt
          lm_sensors
          networkmanager
          openconnect
          openexr
          openldap
          openssl_4_1
          ostree
          pam
          pipewire
          samba
          SDL2
          taglib
          tesseract5
          vulkan-loader
          libice
          libsm
          libxau
          libxcb-cursor
          libxcb-image
          libxcb-keysyms
          libxcb-util
          libxcb-wm
          libxcursor
          libxext
          libxfixes
          libxft
          libxi
          libxrender
          libxscrnsaver
          libxtst
        ]);

      # NOTE: only the dictionary applet, OpenConnect dialogs and AppImage thumbnails use these
      autoPatchelfIgnoreMissingDeps = ["libQt6WebEngine*" "libappimage.so.*"];

      dontWrapQtApps = true;
      dontStrip = true;

      unpackPhase = "fsck.erofs --extract=. --no-preserve $src";

      installPhase = ''
        cp -r opt/tokamak $out
        cp -r usr/lib/systemd/user/plasma-{kded6,kwin_wayland,plasmashell,xdg-desktop-portal-kde}.service.d $out/lib/systemd/user/
        cp -r usr/share/fonts $out/share/fonts
        cd $out

        # apps that are not part of the session
        rm -r include mkspecs metatypes share/doc lib/libreoffice lib/libstudio* lib/qt6/qml/Studio* lib/libgwenview* lib/plasma-discover
        rm -r lib/plugins/{pim6,okular_generators,discover,discover-notifier,akonadi_*} lib/plugins/kf6/parts/{gvpart,okularpart}.so
        rm -f bin/{akonadi*,gwenview*,okular*,plasma-discover*,plasmastudio,tokamak-office,*merkuro*,kalendarac,accountwizard,asapcat}
        rm etc/xdg/autostart/org.kde.{discover.notifier,kalendarac}.desktop
        rm libexec/tokamak-office-engine lib/libexec/DiscoverNotifier
        rm share/applications/{love.nicco,okularApplication,org.kde.{akonadi,discover,gwenview,merkuro,okular}}[._]*desktop

        cp -P ${lib.concatMapStringsSep " " (package: "${lib.getLib package}/lib/lib*.so*") newer} lib/

        substituteInPlace lib/systemd/user/plasma-restoresession.service \
          --replace-fail /usr/lib/qt6/bin/qdbus ${lib.getExe' stock.kdePackages.qttools "qdbus"}
        substituteInPlace lib/systemd/user/plasma-device-automounter-wait.service \
          --replace-fail "=grep " "=${lib.getExe stock.gnugrep} "

        # NOTE: otherwise some programs would get the unpatched Qt through the KDE libraries of nixpkgs
        find bin lib/libexec -type f -executable | while read -r program; do
          if patchelf --print-needed "$program" 2>/dev/null | grep -qE "^lib(Qt6|KF6|Plasma)"; then
            patchelf ${lib.concatMapStringsSep " " (name: "--add-needed libQt6${name}.so.6") ["Gui" "Widgets" "Quick" "QuickWidgets" "QuickTemplates2"]} "$program"
          fi
        done
      '';
    };

    # NOTE: the release expects these parts of KDE Linux around it
    desktop = pkgs.buildEnv {
      name = "tokamak-desktop";
      paths =
        [release]
        ++ (with stock.kdePackages; [
          breeze-icons
          frameworkintegration
          kcmutils
          kconfig
          kde-cli-tools
          kdeclarative
          kholidays
          ki18n
          kimageformats
          kio
          kirigami
          kirigami-addons
          kitemmodels
          knewstuff
          knotifications
          kquickcharts
          kservice
          ksvg
          kuserfeedback
          plasma5support
          prison
          purpose
          qt5compat
          qtbase
          qtdeclarative
          qtgraphs
          qtlocation
          qtmultimedia
          qtpositioning
          qtsensors
          qtspeech
          qtsvg
          qtvirtualkeyboard
          qtwayland
          solid
          sonnet
          syntax-highlighting
        ])
        ++ [
          pkgs.hicolor-icon-theme
          pkgs.xdg-desktop-portal-gtk
          pkgs.xwayland
        ];
      ignoreCollisions = true;
    };

    start = pkgs.writeShellScript "tokamak-session" ''
      desktop=${desktop}
      state="$HOME/.local/state/tokamak"
      units="$XDG_RUNTIME_DIR/systemd/user.control"
      services="$XDG_RUNTIME_DIR/dbus-1/services"

      export TOKAMAK=1
      export PATH="$desktop/bin:$PATH"
      export XDG_DATA_DIRS="$desktop/share:$XDG_DATA_DIRS"
      export XDG_CONFIG_DIRS="$desktop/etc/xdg:''${XDG_CONFIG_DIRS:-/etc/xdg}"
      export NIX_XDG_DESKTOP_PORTAL_DIR="$desktop/share/xdg-desktop-portal/portals"
      export XKB_DEFAULT_LAYOUT="''${XKB_DEFAULT_LAYOUT:-${config.console.keyMap}}"

      # NOTE: empty values override the Qt theme that Home Manager sets for every session
      export QT_PLUGIN_PATH="$desktop/lib/plugins:$desktop/lib/qt6/plugins:$desktop/${stock.kdePackages.qtbase.qtPluginPrefix}"
      export NIXPKGS_QT6_QML_IMPORT_PATH="$desktop/lib/qml:$desktop/lib/qt6/qml:$desktop/${stock.kdePackages.qtbase.qtQmlPrefix}"
      export QML2_IMPORT_PATH=
      export QT_QPA_PLATFORMTHEME=kde
      export QT_STYLE_OVERRIDE=
      export QT_QUICK_CONTROLS_STYLE=org.kde.union

      # NOTE: Plasma rewrites GTK, dconf and KDE settings, so it gets its own home directories
      export XDG_CONFIG_HOME="$state/config"
      export XDG_DATA_HOME="$state/data"
      export XDG_STATE_HOME="$state/state"
      export XDG_CACHE_HOME="$state/cache"
      mkdir -p "$XDG_CONFIG_HOME" "$XDG_DATA_HOME" "$XDG_STATE_HOME" "$XDG_CACHE_HOME" "$units" "$services"
      ln -sfn "$desktop/share/fonts" "$XDG_DATA_HOME/fonts"

      reload() {
        systemctl --user daemon-reload
        busctl --user --quiet call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus ReloadConfig
      }

      # NOTE: units and D-Bus services only exist in the runtime directory while the session runs
      ln -sf "$desktop"/share/systemd/user/* "$desktop"/lib/systemd/user/* "$units/"
      ln -sf "$desktop"/share/dbus-1/services/*.service "$services/"
      # NOTE: Dux Shell would start on top of Plasma because it is part of every graphical session
      ln -sf /dev/null "$units/dms.service"
      reload

      "$desktop/lib/libexec/plasma-dbus-run-session-if-needed" "$desktop/bin/startplasma-wayland" &
      pid=$!
      trap 'kill "$pid"' TERM
      wait "$pid"
      wait "$pid"

      find "$units" "$services" -lname "$desktop/*" -delete
      rm -f "$units/dms.service"
      reload
    '';
  in {
    services.displayManager.sessionPackages = [
      (pkgs.writeTextFile {
        name = "tokamak-session";
        destination = "/share/wayland-sessions/tokamak.desktop";
        text = ''
          [Desktop Entry]
          Type=Application
          Name=Tokamak
          Comment=Experimental Plasma fork, isolated from the other sessions
          Exec=${start}
          DesktopNames=KDE
        '';
        derivationArgs.passthru.providedSessions = ["tokamak"];
      })
    ];

    # NOTE: the lock screen cannot be unlocked without this service
    security.pam.services.kde = {};

    # NOTE: this path is compiled into the release
    systemd.tmpfiles.settings.tokamak-release."/opt/tokamak"."L+".argument = toString desktop;

    # NOTE: without a remembered session the greeter preselects a random one
    systemd.tmpfiles.settings.tokamak = lib.mkIf config.nixcfgs.dms_greeter (let
      state = "/var/lib/dms-greeter/.local/state";
      owner = {
        user = "greeter";
        group = "greeter";
      };
    in {
      ${dirOf state}.d = owner;
      ${state}.d = owner;
      "${state}/memory.json".C =
        owner
        // {
          mode = "0644";
          argument = toString (pkgs.writeText "memory.json" (builtins.toJSON {
            lastSessionDesktopId = "${config.services.displayManager.defaultSession}.desktop";
          }));
        };
    });
  };
}
