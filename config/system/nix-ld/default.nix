# Dynamic loader shim so unpatched, generic Linux binaries can run

{ config, options, lib, ... }:

let
    name = "nix-ld";
    cfg = config.homelab.system.${name};
in
{
    options.homelab.system.${name} = with lib; {
        enable = mkEnableOption name;

        libraries = mkOption {
            type = types.listOf types.package;
            default = [ ];
            description = "Extra libraries exposed to unpatched binaries, on top of the nix-ld defaults";
        };
    };

    config = lib.mkIf cfg.enable {
        programs.nix-ld = {
            enable = true;
            libraries = options.programs.nix-ld.libraries.default ++ cfg.libraries;
        };
    };
}
