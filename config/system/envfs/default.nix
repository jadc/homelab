{ config, lib, ... }:

let
    name = "envfs";
    cfg = config.homelab.system.${name};
in
{
    options.homelab.system.${name} = with lib; {
        enable = mkEnableOption "envfs";
    };

    config = lib.mkIf cfg.enable {
        services.envfs.enable = true;
    };
}
