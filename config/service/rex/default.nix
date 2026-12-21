{ config, lib, inputs, ... }:

let
    name = "rex";
    cfg = config.homelab.service.${name};
in
{
    imports = [ inputs.rex.nixosModules.default ];

    options.homelab.service.${name} = with lib; {
        enable = mkEnableOption "Rex server, a terminal multiplexer";

        user = mkOption {
            type = types.str;
            default = name;
            description = "User account under which Rex (and its sessions) runs";
        };

        group = mkOption {
            type = types.str;
            default = name;
            description = "Group under which Rex runs";
        };

        port = mkOption {
            type = types.port;
            default = 8080;
            description = "Port on which Rex listens";
        };
    };

    config = lib.mkIf cfg.enable {
        # Create user and group, unless running as root
        users = {
            users.${cfg.user} = lib.mkIf (cfg.user != "root") {
                isSystemUser = true;
                group = cfg.group;
            };
            groups.${cfg.group} = {};
        };

        services.rex = {
            enable = true;
            user = cfg.user;
            group = cfg.group;

            # Listen on TCP instead of the default Unix socket
            socketPath = null;
            listenAddress = "0.0.0.0";
            port = cfg.port;
            openFirewall = true;

            # Required for plain TCP; clients get full access without logging in
            allowAnonymous = true;
        };
    };
}
