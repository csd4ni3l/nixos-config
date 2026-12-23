{
  lib,
  python3Packages,
}: let
  version = "0.1.6";
in
  python3Packages.buildPythonPackage (finalAttrs: {
    pname = "freehand-ai";
    inherit version;
    pyproject = true;

    # NOTE: on PyPI as freehand-ai, since the freehand name is taken there.
    src = python3Packages.fetchPypi {
      pname = "freehand_ai";
      inherit version;
      hash = "sha256-gynoSpiX08FuYjVEYr0PnA/ALiV1Gt3XyBlcZP3Fr7U=";
    };

    nativeBuildInputs = [python3Packages.setuptools];

    propagatedBuildInputs = with python3Packages; [
      anthropic
      pillow
      prompt-toolkit
      rich
    ];

    # NOTE: upstream caps anthropic at <2 over the SDK 2.x API-key change; nixpkgs only carries 2.x.
    dontCheckRuntimeDeps = true;

    pythonImportsCheck = ["freehand"];

    meta = {
      description = "Agent harness that leaves the decisions to the model";
      homepage = "https://github.com/microsoft/FreeHand";
      changelog = "https://github.com/microsoft/FreeHand/blob/v${version}/CHANGELOG.md";
      license = lib.licenses.mit;
      mainProgram = "freehand";
      platforms = lib.platforms.unix;
    };
  })
