# Adaptado de Jovian-NixOS (6ec148e, MIT). Véase LICENSES/third-party-notices.txt.
{
  lib,
  fetchFromGitHub,
  nodejs,
  pnpm_11,
  fetchPnpmDeps,
  pnpmConfigHook,
  python3,
  coreutils,
  psmisc,
}:
python3.pkgs.buildPythonPackage rec {
  pname = "decky-loader";
  version = "4.0.0";

  src = fetchFromGitHub {
    owner = "SteamDeckHomebrew";
    repo = "decky-loader";
    rev = "v${version}";
    hash = "sha256-zsEwAj44ZZSJRuge2xCBYXE5By24YdNJBl2KBSU4UTA=";
  };

  pnpmDeps = fetchPnpmDeps {
    fetcherVersion = 4;
    inherit pname version src;
    pnpm = pnpm_11;
    sourceRoot = "${src.name}/frontend";
    hash = "sha256-MhO7iyLW//51vaGjMIJdqWJRn8FRp3g8ofFQYAsradk=";
  };

  pyproject = true;

  pnpmRoot = "frontend";

  # Decky se actualiza con NixOS, no desde Steam.
  postPatch = ''
    ${python3}/bin/python3 - <<'PY'
    from pathlib import Path
    p = Path("backend/decky_loader/updater.py")
    source = p.read_text()
    for signature in (
        "    async def do_update(self):",
        "    async def download_testing_version(self, pr_id: int, sha_id: str):",
    ):
        assert source.count(signature) == 1, signature
        source = source.replace(signature, signature + '\n        raise RuntimeError("Decky Loader is managed by Korunix; update with nixos-rebuild.")', 1)
    p.write_text(source)
    PY
  '';

  nativeBuildInputs = [
    nodejs
    pnpm_11
    pnpmConfigHook
  ];

  preBuild = ''
    cd frontend
    pnpm build
    cd ../backend
  '';

  build-system = with python3.pkgs; [
    poetry-core
    poetry-dynamic-versioning
  ];

  dependencies = with python3.pkgs; [
    aiohttp
    aiohttp-cors
    aiohttp-jinja2
    certifi
    multidict
    packaging
    setproctitle
    watchdog
  ];

  makeWrapperArgs = [
    "--prefix"
    "PATH"
    ":"
    (lib.makeBinPath [
      coreutils
      psmisc
    ])
  ];

  pythonRelaxDeps = [
    "aiohttp-cors"
    "multidict"
    "packaging"
    "watchdog"
  ];

  passthru.python = python3;

  meta = with lib; {
    description = "A plugin loader for the Steam Deck";
    homepage = "https://github.com/SteamDeckHomebrew/decky-loader";
    platforms = platforms.linux;
    license = licenses.gpl2Only;
  };
}
