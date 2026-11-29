{
  makeWrapper,
  lib,
  stdenv,
  fetchurl,
  alsa-lib,
  fontconfig,
  freetype,
  glib,
  libGL,
  libdrm,
  libxkbcommon,
  vulkan-loader,
  wayland,
  libx11,
  libXcursor,
  libXi,
  libXrandr,
  libxcb,
}: let
  pname = "wordcraft";
  version = "0.19.1-nightly.20261129.46219246875.1.ga3b0f9835fac";

  arch = "x86_64";
  hash = "sha256:sha256-7I2MwrkgSsA9E4DOyRDe/fLohQ2T6bh9YYTq/vYZaLQ=";

  runtimeLibs = [
    alsa-lib
    fontconfig
    freetype
    glib
    libGL
    libdrm
    libxkbcommon
    stdenv.cc.cc
    vulkan-loader
    wayland
    libx11
    libXcursor
    libXi
    libXrandr
    libxcb
  ];
in
  stdenv.mkDerivation {
    inherit pname version;

    src = fetchurl {
      url = "https://github.com/storytold/${pname}/releases/download/v${version}/${pname}-${version}-linux-${arch}.tar.gz";
      inherit hash;
    };

    sourceRoot = "${pname}-${version}-linux-${arch}";

    nativeBuildInputs = [makeWrapper];

    dontConfigure = true;
    dontBuild = true;

    installPhase = ''
      runHook preInstall

      mkdir -p "$out/libexec/${pname}" "$out/bin"
      cp -r share "$out/share"
      install -Dm755 "bin/${pname}" "$out/libexec/${pname}/${pname}"

      makeWrapper "$out/libexec/${pname}/${pname}" "$out/bin/${pname}" \
        --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath runtimeLibs}

      runHook postInstall
    '';

    meta = {
      description = "${pname} - part of the ArtCraft Craft App Suite, pure Rust";
      homepage = "https://github.com/storytold/${pname}";
      license = lib.licenses.asl20;
      sourceProvenance = with lib.sourceTypes; [binaryNativeCode];
      mainProgram = pname;
      platforms = ["x86_64-linux"];
    };
  }
