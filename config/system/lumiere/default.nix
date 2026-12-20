{ config, inputs, lib, pkgs, ... }:

let
    name = "lumiere";
    cfg = config.homelab.system.${name};

    # Built from source because the upstream flake pins a nixpkgs with a too-old rustc.
    lumiere = pkgs.rustPlatform.buildRustPackage {
        pname = "lumiere";
        version = (lib.importTOML "${inputs.lumiere}/Cargo.toml").package.version;
        src = inputs.lumiere;
        cargoLock.lockFile = "${inputs.lumiere}/Cargo.lock";

        nativeBuildInputs = [ pkgs.pkg-config pkgs.cmake pkgs.perl ];
        dontUseCmakeConfigure = true;

        # The cargo setup hook forces system libgit2, but nixpkgs lacks the
        # experimental variant libgit2-sys wants, so build the vendored copy.
        preBuild = "export LIBGIT2_NO_VENDOR=0";

        doCheck = false;
        meta.mainProgram = "lumiere";
    };
in
{
    options.homelab.system.${name} = with lib; {
        enable = mkEnableOption name;
    };

    config = lib.mkIf cfg.enable {
        environment.systemPackages = [ lumiere ];
    };
}
