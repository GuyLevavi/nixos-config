{
  lib,
  stdenv,
  autoPatchelfHook,
  buildNpmPackage,
  fetchNpmDeps,
  fetchurl,
  gitMinimal,
  jq,
  makeWrapper,
  nodejs_26,
  ripgrep,
}:
let
  version = "1.11.0";
  minNode = "26.15.1"; # pi-roam exits at startup on anything older

  # Upstream's prebuilt Node until nixpkgs catches up; from source takes hours.
  nodeBin = stdenv.mkDerivation {
    pname = "nodejs-bin";
    version = minNode;
    src = fetchurl (
      {
        x86_64-linux = {
          url = "https://nodejs.org/dist/v${minNode}/node-v${minNode}-linux-x64.tar.xz";
          sha256 = "382e7f8a496c242fcfa2063d23d7904cb5b0629a6cb059e26548f047511e41ae";
        };
        aarch64-linux = {
          url = "https://nodejs.org/dist/v${minNode}/node-v${minNode}-linux-arm64.tar.xz";
          sha256 = "47740c479c839dec174bfffccda8207540211c4d33031759fa168472f2fa6420";
        };
      }
      .${stdenv.hostPlatform.system}
    );
    nativeBuildInputs = [ autoPatchelfHook ];
    buildInputs = [ stdenv.cc.cc.lib ];
    installPhase = "install -Dm755 bin/node $out/bin/node";
    dontStrip = true;
  };
  node = if lib.versionAtLeast nodejs_26.version minNode then nodejs_26 else nodeBin;
in
buildNpmPackage {
  pname = "pi-roam";
  inherit version;

  src = fetchurl {
    url = "https://registry.npmjs.org/@earendil-works/pi-roam/-/pi-roam-${version}.tgz";
    hash = "sha512-LDuAsba/ETXIgH7uQV3GzJFEBQRBuQryI4U3FmXm9S9gBk8scTBCY32CWUSJFopJixNVe5+2j0JGaV8H/vy+BQ==";
  };

  # The tarball ships no lockfile. To bump: apply this same jq filter to its
  # package.json, then `npm install --package-lock-only`.
  postPatch = ''
    jq 'del(.devDependencies, .scripts)' package.json >package.json.tmp
    mv package.json.tmp package.json
    cp ${./package-lock.json} package-lock.json
  '';
  # Not npmDepsHash: that reruns postPatch in a sandbox without jq.
  npmDeps = fetchNpmDeps {
    name = "pi-roam-${version}-npm-deps";
    src = lib.fileset.toSource {
      root = ./.;
      fileset = ./package-lock.json;
    };
    hash = "sha256-m4ZNOjkJSul04c1PNklzDdowXu1Wu1Tw2gvykn5KsH4=";
  };

  dontNpmBuild = true; # published prebuilt
  npmFlags = [
    "--ignore-scripts"
    "--omit=dev"
  ];
  nativeBuildInputs = [
    jq
    makeWrapper
  ];

  postInstall = ''
    rm $out/bin/pi-roam
    makeWrapper ${node}/bin/node $out/bin/pi-roam \
      --add-flags $out/lib/node_modules/@earendil-works/pi-roam/dist/pi-roam.js \
      --prefix PATH : ${
        lib.makeBinPath [
          gitMinimal
          ripgrep
        ]
      }
  '';

  meta = {
    description = "Pi Roam: a self-hosted server and web app for Pi agents";
    homepage = "https://github.com/earendil-works/pi";
    license = lib.licenses.mit;
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    mainProgram = "pi-roam";
  };
}
