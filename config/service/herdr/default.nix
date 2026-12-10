{ config, lib, pkgs, ... }:

let
    name = "herdr";
    cfg = config.homelab.service.${name};
in
{
    options.homelab.service.${name} = with lib; {
        enable = mkEnableOption name;

        core = {
            enable = mkOption {
                type = types.bool;
                default = true;
                description = "Install herdr-core";
            };

            package = mkPackageOption pkgs "herdr-core" { };
        };

        cli = {
            enable = mkOption {
                type = types.bool;
                default = true;
                description = "Install herdr CLI";
            };

            package = mkPackageOption pkgs "herdr" { };
        };
    };

    config = lib.mkIf cfg.enable {
        environment.systemPackages =
            lib.optional cfg.core.enable cfg.core.package
            ++ lib.optional cfg.cli.enable cfg.cli.package;
    };
}
