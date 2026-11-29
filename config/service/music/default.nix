{ config, lib, pkgs, ... }:

let
    name = "music";
    cfg = config.homelab.service.${name};
in
{
    options.homelab.service.${name} = with lib; {
        user = mkOption {
            type = types.str;
            default = name;
            description = "User under which music services run";
        };

        group = mkOption {
            type = types.str;
            default = name;
            description = "Group under which music services run";
        };

        libraryDir = mkOption {
            type = types.str;
            description = "Path to the organized music library";
        };

        downloadsDir = mkOption {
            type = types.str;
            description = "Path to the downloads directory for new music";
        };

        navidrome = {
            enable = mkEnableOption "navidrome";

            port = mkOption {
                type = types.port;
                default = 4533;
                description = "Port on which Navidrome listens";
            };

            environmentFile = mkOption {
                type = types.nullOr types.path;
                default = null;
                description = "Path to environment file for Navidrome";
            };

            domain = mkOption {
                type = types.nullOr types.str;
                default = null;
                description = "Domain to serve Navidrome on via Caddy (null = no reverse proxy)";
                example = "music.example.com";
            };
        };

        feishin = {
            enable = mkEnableOption "Feishin as the web UI on navidrome.domain, replacing Navidrome's UI";

            serverName = mkOption {
                type = types.str;
                default = "Navidrome";
                description = "Server name shown in Feishin";
            };
        };

        slskd = {
            enable = mkEnableOption "slskd";

            port = mkOption {
                type = types.port;
                default = 5030;
                description = "Port on which the slskd web interface listens";
            };

            environmentFile = mkOption {
                type = types.path;
                description = "Path to environment file containing SLSKD_SLSK_USERNAME, SLSKD_SLSK_PASSWORD, and SLSKD_PASSWORD";
            };
        };

        beets = {
            enable = mkEnableOption "beets";
        };
    };

    config = lib.mkMerge [
        (lib.mkIf (cfg.navidrome.enable || cfg.slskd.enable || cfg.beets.enable) {
            users.users.${cfg.user} = {
                isSystemUser = true;
                group = cfg.group;
            };

            # Allow samba user to read/write music directories
            users.users.${config.homelab.service.samba.user}.extraGroups = [ cfg.group ];
            users.groups.${cfg.group} = {};

            # Create music directories
            systemd.tmpfiles.rules = [
                "d ${cfg.libraryDir} 2775 ${cfg.user} ${cfg.group} - -"
                "d ${cfg.downloadsDir} 2775 ${cfg.user} ${cfg.group} - -"
            ];
        })

        # Navidrome
        (lib.mkIf cfg.navidrome.enable {
            services.navidrome = {
                enable = true;
                openFirewall = true;
                withPlugins = p: [ p.lyrics-plugin ];
                settings = {
                    Address = "0.0.0.0";
                    Port = cfg.navidrome.port;
                    MusicFolder = cfg.libraryDir;
                    # Remove deleted files from the database after each scan
                    Scanner.PurgeMissing = "always";
                    # Scan less aggressively than the default 1m
                    Scanner.Schedule = "@every 15m";
                    # Sort "recently added" by file mod time, not DB insert time
                    RecentlyAddedByModTime = true;
                    # Allow editing transcoding profiles from the web UI
                    EnableTranscodingConfig = true;
                    # Substring search instead of prefix-only
                    "Search.FullString" = true;
                    # Show artists in albums they featured on
                    SubsonicArtistParticipations = true;
                    # Prefer lyrics stored with the files, falling back to the lyrics plugin
                    LyricsPriority = ".ttml,.yaml,.yml,.elrc,.lrc,.srt,.txt,embedded,nd-lyrics";
                };
            };

            systemd.tmpfiles.rules = [
                "Z /var/lib/navidrome 0700 ${cfg.user} ${cfg.group} - -"
            ];

            systemd.services.navidrome.serviceConfig = {
                User = lib.mkForce cfg.user;
                Group = lib.mkForce cfg.group;
                EnvironmentFile = lib.mkIf (cfg.navidrome.environmentFile != null) cfg.navidrome.environmentFile;
            };
        })

        # Reverse proxy for navidrome.domain
        (let
            domain = cfg.navidrome.domain;
            caddyTls = config.homelab.service.caddy.tls;
            tls = lib.optionalString (caddyTls.certFile != null && caddyTls.keyFile != null)
                "tls /etc/caddy/cert.pem /etc/caddy/private.key";
            navidrome = "reverse_proxy localhost:${toString cfg.navidrome.port}";
        in lib.mkMerge [
            # Without Feishin: whole domain goes to Navidrome (native web UI)
            (lib.mkIf (cfg.navidrome.enable && domain != null && !cfg.feishin.enable) {
                services.caddy.virtualHosts.${domain}.extraConfig = ''
                    ${tls}
                    ${navidrome}
                '';
            })

            # With Feishin: Feishin serves the UI, Navidrome API paths are proxied.
            # More specific handle paths win over Feishin's catch-all handle.
            (lib.mkIf (cfg.navidrome.enable && domain != null && cfg.feishin.enable) {
                services.feishin = {
                    enable = true;
                    domain = domain;
                    caddy.enable = true;
                    settings = {
                        ANALYTICS_DISABLED = "true";
                        SERVER_NAME = cfg.feishin.serverName;
                        SERVER_TYPE = "navidrome";
                        SERVER_URL = "https://${domain}";
                        SERVER_LOCK = "true";
                    };
                };

                services.caddy.virtualHosts.${domain}.extraConfig = ''
                    ${tls}
                    handle /rest/* { ${navidrome} }
                    handle /share/* { ${navidrome} }
                    handle /auth/* { ${navidrome} }
                    handle /api/* { ${navidrome} }
                '';
            })
        ])

        # slskd
        (lib.mkIf cfg.slskd.enable {
            services.slskd = {
                enable = true;
                openFirewall = true;
                user = cfg.user;
                group = cfg.group;
                environmentFile = cfg.slskd.environmentFile;
                settings = {
                    web.port = cfg.slskd.port;
                    directories.downloads = cfg.downloadsDir;
                    shares.directories = [ cfg.libraryDir ];
                };
            };

            # Open port for WebUI
            networking.firewall.allowedTCPPorts = [ cfg.slskd.port ];
        })

        # beets
        (lib.mkIf cfg.beets.enable (let
            # pygobject3 lets GStreamer-based decoding (audioread) work instead of failing with "No module named gi"
            beets = pkgs.beets.overridePythonAttrs (old: {
                dependencies = (old.dependencies or [ ]) ++ [ pkgs.python3Packages.pygobject3 ];
            });
            beetsConfig = pkgs.writeText "beets-config.yaml" ''
              directory: ${cfg.libraryDir}
              library: /var/lib/beets/library.db
              plugins: chroma fromfilename fetchart embedart lastgenre scrub deezer spotify
              import:
                move: yes
              fetchart:
                auto: yes
                minwidth: 500
                maxwidth: 0
                quality: 0
                max_filesize: 0
                sources:
                  - filesystem
                  - itunes
                  - coverart
                  - amazon
              embedart:
                auto: yes
              lastgenre:
                auto: yes
              scrub:
                auto: yes
            '';
        in {
            environment.systemPackages = [
                (pkgs.writeShellScriptBin "beet" ''
                    exec sudo -u ${cfg.user} env BEETSDIR=/var/lib/beets \
                        ${beets}/bin/beet -c ${beetsConfig} "$@"
                '')
            ];
        }))
    ];
}
