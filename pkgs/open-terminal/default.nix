{
  fetchPypi,
  lib,
  python3Packages,
}:
python3Packages.buildPythonApplication (finalAttrs: {
  pname = "open-terminal";
  version = "0.19.4";
  pyproject = true;

  src = fetchPypi {
    pname = "open_terminal";
    inherit (finalAttrs) version;
    hash = "sha256-GHiHYLp6mq4pD0LKrN7ZUorLY8f8IHCNhvGJbTtSjUQ=";
  };

  nativeBuildInputs = [python3Packages.hatchling];

  # NOTE: upstream pins conservative minimums, disable to fix build issues (e.g. pyautogui>=0.9.54)
  pythonRuntimeDepsCheck = false;
  dontCheckRuntimeDeps = true;

  # NOTE: uvicorn[standard] also wants uvloop and httptools; skipped, they are
  # performance extras only.
  dependencies = with python3Packages; [
    aiofiles
    click
    dbus-next
    fastapi
    httpx
    mss
    openpyxl
    pillow
    psutil
    pyautogui
    pypdf
    pyperclip
    python-docx
    python-multipart
    python-pptx
    striprtf
    uvicorn
    watchfiles
    websockets
    xlrd
  ];

  meta = {
    description = "Remote machine API for AI agents";
    homepage = "https://github.com/open-webui/open-terminal";
    license = lib.licenses.mit;
    mainProgram = "open-terminal";
    platforms = lib.platforms.linux;
  };
})
