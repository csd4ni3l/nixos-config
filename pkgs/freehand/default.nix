{
  lib,
  python3Packages,
  fetchurl,
}: let
  version = "0.1.5";
in
  python3Packages.buildPythonPackage (finalAttrs: {
    pname = "freehand-ai";
    inherit version;
    pyproject = true;

    # NOTE: on PyPI as freehand-ai, since the freehand name is taken there.
    src = fetchurl {
      url = "https://files.pythonhosted.org/packages/46/33/df806b3fa451ff6a11c9ee0096184d8667c4908a522642c960c1b9127842/freehand_ai-${version}.tar.gz";
      hash = "sha256-9WF6mzpYEI8ZFKGKYbIoFOuwxP83rvl1MxVtgepogDc=";
    };

    nativeBuildInputs = [python3Packages.setuptools];

    propagatedBuildInputs = with python3Packages; [
      anthropic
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
