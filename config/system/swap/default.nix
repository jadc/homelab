{ config, lib, ... }:

let
    name = "swap";
    cfg = config.homelab.system.${name};
in
{
    options.homelab.system.${name} = with lib; {
        enable = mkEnableOption "a swap file";

        path = mkOption {
            type = types.str;
            default = "/var/lib/swapfile";
            description = "Path to the swap file, created automatically";
        };

        size = mkOption {
            type = types.ints.positive;
            description = "Size of the swap file in MiB";
            example = 8 * 1024;
        };

        swappiness = mkOption {
            type = types.ints.between 0 200;
            default = 10;
            description = "How readily the kernel swaps (vm.swappiness). Low values keep swap as a safety net rather than an extension of RAM.";
        };
    };

    config = lib.mkIf cfg.enable {
        swapDevices = [{
            device = cfg.path;
            size = cfg.size;
        }];

        boot.kernel.sysctl."vm.swappiness" = cfg.swappiness;
    };
}
