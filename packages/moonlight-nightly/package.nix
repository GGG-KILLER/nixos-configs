{
  stdenv,
  lib,
  pnpm_10,
  fetchPnpmDeps,
  pnpmConfigHook,
  nodejs,
  fetchFromGitHub,
}:
let
  pnpm = pnpm_10;
in
stdenv.mkDerivation (finalAttrs: {
  pname = "moonlight-nightly";
  version = "2026.10.1-unstable-2026-10-28";

  src = fetchFromGitHub {
    owner = "moonlight-mod";
    repo = "moonlight";
    rev = "649f96a05468a238c9f021021b4993036ca75b0f";
    hash = "sha256-E51fkzzqe1nZt3S/9f0zJWEo5XKQ23A7Bllqrd/Cndc=";
  };

  nativeBuildInputs = [
    nodejs
    pnpmConfigHook
    pnpm
  ];

  pnpmDeps = fetchPnpmDeps {
    inherit (finalAttrs) pname version src;
    inherit pnpm;
    fetcherVersion = 3;
    hash = "sha256-g1wlpbUlGwE3Chrry89gJX2+3+jY/jyXYwiAWAfoHlA=";
  };

  env = {
    NODE_ENV = "production";
    MOONLIGHT_BRANCH = "nightly";
    MOONLIGHT_VERSION = "${finalAttrs.src.rev} (nixpkgs)";
  };

  patches = [
    ./disable_updates.patch
  ];

  buildPhase = ''
    runHook preBuild

    pnpm run build

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    cp -r dist $out

    runHook postInstall
  '';

  meta = {
    description = "Discord client modification, focused on enhancing user and developer experience (nightly builds from main)";
    longDescription = ''
      Moonlight is a ***passion project***—yet another Discord client mod—focused on providing a decent user
      and developer experience. Heavily inspired by hh3 (a private client mod) and the projects before it, namely EndPwn.
      All core code is original or used with permission from their respective authors where not copyleft.

      This package tracks the latest commit of the `main` branch, which is what upstream publishes as the nightly branch.
    '';
    homepage = "https://moonlight-mod.github.io";
    downloadPage = "https://moonlight-mod.github.io/using/install/#nix";
    license = lib.licenses.lgpl3;
  };
})
