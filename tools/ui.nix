{ bloodFlake ? builtins.getFlake "/home/nilirad/dev/flakes/blood" }:

let
  pkgs = import bloodFlake.inputs.nixpkgs { system = "x86_64-linux"; };
  inherit (pkgs) lib;

  blood = bloodFlake.packages.x86_64-linux.blood;
  clangUnwrapped = pkgs.llvmPackages.clang-unwrapped;
  clangMajor = lib.versions.major clangUnwrapped.version;

  # Every header is copied under one prefix. The Blood native-link policy
  # only accepts external include trees inside the compiler prefix or a
  # small set of FHS system directories; Nix store symlinks outside that
  # prefix are refused.
  headerPackages = [
    pkgs.glibc
    pkgs.linuxHeaders
    pkgs.wayland
    pkgs.libxkbcommon
    pkgs.libxcb
    pkgs.freetype
    pkgs.harfbuzz
    pkgs.fontconfig
    pkgs.dbus
    pkgs.wgpu-native
  ];

  copyHeaders = lib.concatMapStringsSep "\n" (pkg: ''
    if [ -d "${lib.getDev pkg}/include" ]; then
      cp -rL --no-preserve=mode "${lib.getDev pkg}/include/." "$out/include/"
    fi
  '') headerPackages;

  runtimePackages = [
    pkgs.wayland
    pkgs.libxkbcommon
    pkgs.libxcb
    pkgs.freetype
    pkgs.harfbuzz
    pkgs.fontconfig
    pkgs.dbus
    pkgs.wgpu-native
    pkgs.vulkan-loader
  ];

  linkDirs = lib.concatMapStringsSep " " (pkg: "-L${lib.getLib pkg}/lib -rpath ${lib.getLib pkg}/lib") runtimePackages;
  linkLibs = "-lwayland-client -lxkbcommon -lxcb -lxcb-randr -lwgpu_native -lharfbuzz -lfontconfig -lfreetype -ldbus-1 -lvulkan";

  ccWrapper = pkgs.writeShellScript "blood-ui-cc" ''
    prefix="$(cd -- "$(dirname -- "$0")/.." && pwd -P)"
    resource_root="$(ls -d "$prefix"/lib/clang/* | head -n 1)"
    cflags="-DUI_LINUX_HAS_WGPU=1 -resource-dir $resource_root -isystem $prefix/include -isystem $resource_root/include"
    for directory in "$prefix/include/freetype2" "$prefix/include/harfbuzz"; do
      if [ -d "$directory" ]; then
        cflags="$cflags -isystem $directory"
      fi
    done
    export NIX_CFLAGS_COMPILE="$cflags"
    export NIX_LDFLAGS="${linkDirs} ${linkLibs}"
    # -nostdinc makes Nix's compiler wrapper skip the baked-in glibc
    # -idirafter; the copied headers above are the only system headers.
    exec ${pkgs.clang}/bin/clang -nostdinc "$@"
  '';

  uiToolchain = pkgs.runCommand "garden-ui-toolchain" {
    nativeBuildInputs = [ pkgs.coreutils ];
  } ''
    mkdir -p "$out/bin" "$out/include" "$out/lib/clang/${clangMajor}"
    ${copyHeaders}
    cp -rL --no-preserve=mode "${lib.getLib clangUnwrapped}/lib/clang/${clangMajor}/." "$out/lib/clang/${clangMajor}/"
    install -Dm755 "${ccWrapper}" "$out/bin/blood-ui-cc"
  '';
in
pkgs.mkShell {
  packages = [
    blood
    pkgs.clang
    pkgs.lld
    pkgs.binutils
    pkgs.pkg-config
    pkgs.xvfb-run
    pkgs.imagemagick
    pkgs.mesa
    pkgs.xkeyboard-config
    pkgs.dejavu_fonts
  ] ++ runtimePackages;

  env = {
    BLOOD_TOOLCHAIN = "local";
    BLOOD_CC = "${uiToolchain}/bin/blood-ui-cc";
    LD_LIBRARY_PATH = lib.makeLibraryPath runtimePackages;
  };

  shellHook = ''
    if [ -z "''${VK_ICD_FILENAMES:-}" ] && [ -z "''${VK_DRIVER_FILES:-}" ] && [ -d /run/opengl-driver/share/vulkan/icd.d ]; then
      vk_icds=""
      for vk_file in /run/opengl-driver/share/vulkan/icd.d/*.json; do
        [ -e "$vk_file" ] || continue
        if [ -z "$vk_icds" ]; then
          vk_icds="$vk_file"
        else
          vk_icds="$vk_icds:$vk_file"
        fi
      done
      if [ -n "$vk_icds" ]; then
        export VK_ICD_FILENAMES="$vk_icds"
      fi
    fi
    if [ -z "''${VK_ICD_FILENAMES:-}" ] && [ -z "''${VK_DRIVER_FILES:-}" ]; then
      vk_icds=""
      for vk_file in ${pkgs.mesa}/share/vulkan/icd.d/*_icd.x86_64.json; do
        [ -e "$vk_file" ] || continue
        if [ -z "$vk_icds" ]; then
          vk_icds="$vk_file"
        else
          vk_icds="$vk_icds:$vk_file"
        fi
      done
      if [ -n "$vk_icds" ]; then
        export VK_ICD_FILENAMES="$vk_icds"
      fi
    fi
    echo "Chaos Garden UI shell: blood build/test/run use the native window toolchain."
  '';
}
