{self, ...}: {
  flake.nixosModules.Firefox = {
    pkgs,
    inputs,
    lib,
    config,
    ...
  }: let
    jail = import ../../lib/_jail.nix {inherit pkgs inputs;};
    moz = short: "https://addons.mozilla.org/firefox/downloads/latest/${short}/latest.xpi";
    addons = {
      "uBlock0@raymondhill.net" = "ublock-origin";
      "{446900e4-71c2-419f-a6a7-df9c091e268b}" = "bitwarden-password-manager";
      "{f4c9e1d6-6630-4600-ad50-d223eab7f3e7}" = "nord-firefox";
    };
    legitShortener = "https://github.com/DandelionSprout/adfilt/raw/master/LegitimateURLShortener.txt";
    adminSettings = {
      userSettings = {
        uiTheme = "dark";
        uiAccentCustom = true;
        uiAccentCustom0 = "#89b4fa";
        cloudStorageEnabled = false;
        advancedUserEnabled = true;
        importedLists = [legitShortener];
        externalLists = legitShortener;
      };
      selectedFilterLists = [
        "ublock-filters"
        "ublock-badware"
        "ublock-privacy"
        "ublock-unbreak"
        "ublock-quick-fixes"
        "easylist"
        "easyprivacy"
        "urlhaus-1"
        legitShortener
      ];
      hostnameSwitchesString = "no-csp-reports: * true\nno-large-media: behind-the-scene false\n";
    };
    extensionSettings =
      lib.listToAttrs
      (lib.mapAttrsToList
        (id: slug:
          lib.nameValuePair id {
            install_url = moz slug;
            installation_mode = "force_installed";
            updates_disabled = false;
          })
        addons)
      // {
        "*".installation_mode = "blocked";
      };
    uBlockAdminSettings = {
      Extensions."uBlock0@raymondhill.net".adminSettings = adminSettings;
    };
    policies = {
      AppAutoUpdate = false;
      BackgroundAppUpdate = false;
      # No phoning home
      DisableTelemetry = true;
      DisableFirefoxStudies = true;
      UserMessaging = {
        ExtensionRecommendations = false;
        FeatureRecommendations = false;
        UrlbarInterventions = false;
        SkipOnboarding = true;
        MoreFromMozilla = false;
        FirefoxLabs = false;
        Locked = true;
      };
      # no AI
      GenerativeAI = {
        Enabled = false;
        Chatbot = false;
        LinkPreviews = false;
        TabGroups = false;
        Locked = true;
      };
      AIControls = let
        blocked = {
          Value = "blocked";
          Locked = true;
        };
      in {
        Default = blocked;
        Translations = "available";
        PDFAltText = blocked;
        SmartTabGroups = blocked;
        LinkPreviewKeyPoints = blocked;
        SidebarChatbot = blocked;
        SmartWindow = blocked;
      };
      TranslateEnabled = true;
      IPProtectionAvailable = false;
      HttpsOnlyMode = "force_enabled";
      DNSOverHTTPS = {
        Enabled = false; # I use ProtonVPN
        Fallback = true;
        Locked = true;
      };
      EnableTrackingProtection = {
        Category = "strict";
        BaselineExceptions = true;
        ConvenienceExceptions = false;
        Locked = true;
      };
      SanitizeOnShutdown = {
        Cache = true;
        Cookies = true;
        FormData = true;
        History = false;
        Sessions = true;
        SiteSettings = false;
        Exceptions = config.nixcfgs.firefox_cookie_allowlist;
        Locked = true;
      };
      NoDefaultBookmarks = true;
      NewTabPage = false;
      FirefoxHome = {
        Search = false;
        TopSites = false;
        SponsoredTopSites = false;
        Highlights = false;
        Pocket = false;
        SponsoredPocket = false;
        Stories = false;
        SponsoredStories = false;
        Snippets = false;
        Locked = true;
      };
      FirefoxSuggest = {
        WebSuggestions = false;
        SponsoredSuggestions = false;
        ImproveSuggest = false;
        Locked = true;
      };
      Homepage = {
        StartPage = "none";
        Locked = true;
      };
      # Passwords are handled by Bitwarden (better)
      PasswordManagerEnabled = false;
      OfferToSaveLogins = false;
      AutofillAddressEnabled = false;
      AutofillCreditCardEnabled = false;
      # random bloat
      DisableFirefoxAccounts = true;
      DisableFirefoxScreenshots = true;
      DisableForgetButton = true;
      DisableMasterPasswordCreation = true;
      DisablePasswordReveal = true;
      DisableProfileImport = true;
      DisableProfileRefresh = true;
      DisableSetDesktopBackground = true;
      DisablePocket = true;
      DisableFormHistory = true;
      BlockAboutConfig = false;
      BlockAboutProfiles = false;
      BlockAboutSupport = false;
      InstallAddonsPermission.Default = false;
      DisplayMenuBar = "never";
      DontCheckDefaultBrowser = true;
      HardwareAcceleration = true;
      DefaultDownloadDirectory = "/home/${config.nixcfgs.username}/Downloads";
      Extensions.Locked = lib.attrNames addons;
      ExtensionSettings = extensionSettings;
      "3rdparty" = uBlockAdminSettings;
    };
  in {
    nixcfgs.jail_dirs = lib.optionals config.nixcfgs.sandbox [".cache/mozilla" ".config/mozilla" "Documents/firefox"];

    environment.systemPackages = [
      (
        let
          firefox = pkgs.firefox.override {extraPolicies = policies;};
          permissions = with jail.combinators; [
            default
            network
            (dbus {
              own = [
                "org.mozilla.firefox.*"
                "org.mpris.MediaPlayer2.firefox"
                "org.mpris.MediaPlayer2.firefox.*"
              ];
              talk = ["org.mozilla.*"];
            })
            (rw-bind (noescape "~/.cache/mozilla") (noescape "~/.cache/mozilla"))
            (rw-bind (noescape "~/.config/mozilla") (noescape "~/.config/mozilla"))
            (rw-bind (noescape "~/Downloads") (noescape "~/Downloads"))
            (rw-bind (noescape "~/Documents/firefox") (noescape "~/Documents/firefox"))
            (
              if config.nixcfgs.firefox_full_dev_access
              then (unsafe-add-raw-args "--dev-bind /dev /dev")
              else fido-token
            )
          ];
        in
          if config.nixcfgs.sandbox
          then jail.mkSandboxed firefox "firefox" permissions
          else firefox
      )
    ];
  };
}
