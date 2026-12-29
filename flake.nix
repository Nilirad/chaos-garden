{
  description = "Chaos Garden with the Blood UI build dependencies";

  inputs.blood.url = "path:/home/nilirad/dev/flakes/blood";

  outputs = { self, blood }:
    let
      system = "x86_64-linux";
      pkgs = import blood.inputs.nixpkgs { inherit system; };
      base = blood.devShells.${system}.default;
      ui = import ./tools/ui.nix { bloodFlake = blood; };
    in {
      devShells.${system}.default = pkgs.mkShell {
        name = "chaos-garden-devshell";
        packages = (base.nativeBuildInputs or []) ++ (ui.nativeBuildInputs or []);
        env = {
          BLOOD_TOOLCHAIN = "local";
          BLOOD_CC = ui.BLOOD_CC;
          BLOOD_SKILL_DIR = base.BLOOD_SKILL_DIR;
          LD_LIBRARY_PATH = ui.LD_LIBRARY_PATH;
          CHAOS_GARDEN_DEV_SHELL = "1";
        };
        shellHook = (base.shellHook or "") + "\n" + (ui.shellHook or "");
      };
    };
}
