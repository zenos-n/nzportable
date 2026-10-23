{ pkgs }:
let
  inherit (pkgs) lib;
  engineSource = pkgs.fetchFromGitHub {
    owner = "nzp-team"; repo = "vril-engine";
    rev = "ac0a0ac6b081be3b44e669dafe842b21b2a033d1";
    hash = "sha256-3nabMZ0VtpG3Oz1WQOHVIRYD2pwHjq7R2mIfpunjC3Y=";
  };
  gameSource = pkgs.fetchFromGitHub {
    owner = "nzp-team"; repo = "quakec";
    rev = "06c49a0cac21f2729587893b065c514748a1c8e2";
    hash = "sha256-k0mC3jCnxgNl//AeqwJ3Y4W8iF5p8Sw5HetN9VIc4fc=";
  };
  assetsSource = pkgs.fetchFromGitHub {
    owner = "nzp-team"; repo = "assets";
    rev = "f59187789f3d83f0502ac61dbc8bf7105daa4ff0";
    hash = "sha256-IZDSBjuiHK3IwEVOvoABsVP1mQWDJUidmhx/iUYCdWc=";
  };
  gameCode = pkgs.stdenvNoCC.mkDerivation {
    pname = "nzportable-game-code";
    version = "2026-10-23";
    src = gameSource;
    nativeBuildInputs = [ (pkgs.python3.withPackages (p: [ p.pandas p.fastcrc p.colorama ])) pkgs.patchelf ];
    dontConfigure = true;
    buildPhase = ''
      runHook preBuild
      chmod +x bin/fteqcc-cli-lin
      patchelf --set-interpreter ${pkgs.stdenv.cc.bintools.dynamicLinker} bin/fteqcc-cli-lin
      python3 bin/qc_hash_generator.py -i tools/asset_conversion_table.csv -o source/server/hash_table.qc
      mkdir -p build/standard
      bin/fteqcc-cli-lin -O3 -Ono-compound_jumps -Wall -srcfile progs/ssqc.src
      runHook postBuild
    '';
    installPhase = ''
      mkdir -p "$out"
      cp build/standard/* "$out/"
    '';
  };
  engine = pkgs.stdenv.mkDerivation {
    pname = "nzportable-engine";
    version = "2026-10-23";
    src = engineSource;
    nativeBuildInputs = [ pkgs.pkg-config ];
    buildInputs = [ pkgs.SDL2 pkgs.SDL2_mixer pkgs.libGL pkgs.libGLU ];
    env.NIX_CFLAGS_COMPILE = "-I${lib.getDev pkgs.SDL2_mixer}/include/SDL2";
    dontConfigure = true;
    enableParallelBuilding = true;
    makefile = "Makefile.sdl";
    postPatch = ''
      # glibc 2.42 added double rsqrt(double); keep the engine's float helper distinct.
      find source -type f \( -name '*.c' -o -name '*.h' \) -exec sed -i 's/\<rsqrt\>/NZP_InvSqrt/g' {} +
    '';
    preBuild = ''
      mkdir -p build/sdl
      cat > build/sdl/_build_info.h <<'HEADER'
      #define GIT_HASH "ac0a0ac6b081be3b44e669dafe842b21b2a033d1"
      #define GIT_BRANCH "pinned"
      #define BUILD_DATE "2026-10-23T00:00:00Z"
      HEADER
    '';
    installPhase = ''install -Dm755 build/sdl/nzportable "$out/bin/nzportable-engine"'';
  };
in pkgs.stdenvNoCC.mkDerivation {
  pname = "nzportable";
  version = "2.0.0-unstable-2026-10-23";
  dontUnpack = true;
  nativeBuildInputs = [ pkgs.makeWrapper pkgs.copyDesktopItems ];
  desktopItems = [ (pkgs.makeDesktopItem {
    name = "nzportable"; desktopName = "Nazi Zombies: Portable";
    exec = "nzportable"; categories = [ "Game" "ActionGame" ];
  }) ];
  installPhase = ''
    runHook preInstall
    mkdir -p "$out/share/nzportable/nzp" "$out/bin" "$out/share/doc/nzportable"
    cp -r --no-preserve=mode ${assetsSource}/common/. "$out/share/nzportable/nzp/"
    cp -r --no-preserve=mode ${assetsSource}/pc/nzp/. "$out/share/nzportable/nzp/"
    cp ${./maps}/*.bsp ${./maps}/*.nsz "$out/share/nzportable/nzp/maps/"
    cp ${./maps/provenance.json} "$out/share/doc/nzportable/MAPS-PROVENANCE.json"
    cp ${gameCode}/* "$out/share/nzportable/nzp/"
    echo '2.0.0-indev+pinned-20261023' > "$out/share/nzportable/nzp/version.txt"
    cp ${engineSource}/LICENSE "$out/share/doc/nzportable/ENGINE-LICENSE"
    cp ${gameSource}/LICENSE "$out/share/doc/nzportable/GAME-CODE-LICENSE"
    cp ${assetsSource}/LICENSE.md "$out/share/doc/nzportable/ASSETS-LICENSE.md"
    cat > "$out/bin/nzportable" <<SCRIPT
    #!${pkgs.runtimeShell}
    set -eu
    nzp_data="\''${XDG_DATA_HOME:-\$HOME/.local/share}/nzportable"
    mkdir -p "\$nzp_data/nzp"
    for asset in "$out/share/nzportable/nzp/"*; do
      name=\''${asset##*/}
      if [ "\$name" = config.cfg ]; then
        [ -e "\$nzp_data/nzp/\$name" ] || cp --no-preserve=mode "\$asset" "\$nzp_data/nzp/\$name"
      elif [ ! -e "\$nzp_data/nzp/\$name" ] || [ -L "\$nzp_data/nzp/\$name" ]; then
        ln -sfn "\$asset" "\$nzp_data/nzp/\$name"
      fi
    done
    exec ${engine}/bin/nzportable-engine -basedir "\$nzp_data" "\$@"
    SCRIPT
    chmod +x "$out/bin/nzportable"
    runHook postInstall
  '';
  passthru = { inherit engine gameCode assetsSource; };
  meta = {
    description = "Nazi Zombies: Portable, built from pinned engine, QuakeC and assets";
    homepage = "https://github.com/nzp-team/nzportable";
    license = [ lib.licenses.gpl2Plus lib.licenses.cc-by-sa-40 ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "nzportable";
  };
}
