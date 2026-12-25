{ pkgs }:
let
  inherit (pkgs) lib;
  engineSource = pkgs.fetchFromGitHub {
    owner = "nzp-team"; repo = "vril-engine";
    rev = "a66caa3e533aa7ce4d876bb0d592522cce4e4f15";
    hash = "sha256-e+R6mX2gG9a1CuLvELcOaNqmqtEyudLJSeJJOFirMxg=";
  };
  gameSource = pkgs.fetchFromGitHub {
    owner = "nzp-team"; repo = "quakec";
    rev = "383b8f75993239396e90d86e400c627bbaf2b249";
    hash = "sha256-5eo255BL0pXN/F93X2IrIueTh4P2oFm6mgnNNIO9S9A=";
  };
  assetsSource = pkgs.fetchFromGitHub {
    owner = "nzp-team"; repo = "assets";
    rev = "2a0160faa37b9e5cf538128a7dba8a81621f4ec6";
    hash = "sha256-J2qN1v4NgNnqFPqEp+b3VO2XnjOyYfB8rcL/1lpe920=";
  };
  gameCode = pkgs.stdenvNoCC.mkDerivation {
    pname = "nzportable-game-code";
    version = "2026-12-24";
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
    version = "2026-12-24";
    src = engineSource;
    nativeBuildInputs = [ pkgs.pkg-config pkgs.ffmpeg-headless pkgs.xxd ];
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
      #define GIT_HASH "a66caa3e533aa7ce4d876bb0d592522cce4e4f15"
      #define GIT_BRANCH "pinned"
      #define BUILD_DATE "2026-12-24T00:00:00Z"
      HEADER
    '';
    installPhase = ''install -Dm755 build/sdl/nzportable "$out/bin/nzportable-engine"'';
  };
in pkgs.stdenvNoCC.mkDerivation {
  pname = "nzportable";
  version = "2.0.0-unstable-2026-12-24";
  dontUnpack = true;
  nativeBuildInputs = [ pkgs.makeWrapper pkgs.copyDesktopItems ];
  desktopItems = [ (pkgs.makeDesktopItem {
    name = "nzportable"; desktopName = "NZPortable";
    genericName = "Nazi Zombies: Portable";
    keywords = [ "NZP" "NZ:P" "Nazi Zombies" "Portable" ];
    icon = "nzportable"; exec = "nzportable"; categories = [ "Game" "ActionGame" ];
  }) ];
  installPhase = ''
    runHook preInstall
    install -Dm644 ${engineSource}/source/platform/sdl/art/nzportable.png "$out/share/pixmaps/nzportable.png"
    mkdir -p "$out/share/nzportable/nzp" "$out/bin" "$out/share/doc/nzportable"
    cp -r --no-preserve=mode ${assetsSource}/common/. "$out/share/nzportable/nzp/"
    cp -r --no-preserve=mode ${assetsSource}/pc/nzp/. "$out/share/nzportable/nzp/"
    cp ${./maps}/*.bsp ${./maps}/*.nsz "$out/share/nzportable/nzp/maps/"
    cp ${./maps/provenance.json} "$out/share/doc/nzportable/MAPS-PROVENANCE.json"
    cp ${gameCode}/* "$out/share/nzportable/nzp/"
    echo '2.0.0-indev+20261224144452' > "$out/share/nzportable/nzp/version.txt"
    cp ${engineSource}/LICENSE "$out/share/doc/nzportable/ENGINE-LICENSE"
    cp ${gameSource}/LICENSE "$out/share/doc/nzportable/GAME-CODE-LICENSE"
    cp ${assetsSource}/LICENSE.md "$out/share/doc/nzportable/ASSETS-LICENSE.md"
    makeWrapper ${pkgs.python3}/bin/python3 "$out/bin/nzportable" \
      --add-flags "-I ${./launch.py} $out/share/nzportable ${engine}/bin/nzportable-engine"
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
