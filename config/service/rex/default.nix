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
            description = "TCP port on which Rex listens for remote apps";
        };

        allow = mkOption {
            type = types.listOf types.str;
            default = [];
            example = [ "192.168.1.0/24" "fd00::/64" ];
            description = "Networks (CIDR) allowed to connect without logging in";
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

            # Use the default Unix socket
            extraListen = [ "0.0.0.0:${toString cfg.port}" ];

            # Required for plain TCP; clients get full access without logging in
            allowAnonymous = true;
        };

        # Accept the port only from allowed networks
        networking.firewall.extraCommands = lib.concatMapStrings (source: ''
            ${if lib.hasInfix ":" source then "ip6tables" else "iptables"} -A nixos-fw -p tcp --dport ${toString cfg.port} -s ${source} -j nixos-fw-accept
        '') cfg.allow;
    };
}
