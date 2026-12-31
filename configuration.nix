{ config, inputs, ... }:

{
    homelab = {
        system = {
            timeZone = "America/Edmonton";
            locale = "en_CA.UTF-8";

            kernel = {
                enable = true;
                flags = {
                    intel = true;
                    nvidia = false;
                    performance = true;
                    quiet = true;

                    # Pass through NVIDIA GPU
                    vfio = [ "10de:2486" "10de:228b" ];
                };
            };

            envfs.enable = true;
            lumiere.enable = true;

            nix-ld.enable = true;

            superuser = {
                hashedPasswordFile = "${inputs.secrets}/passwd.hash";
            };

            devices = {
                data = {
                    mountPoint = "/data";
                    device = "/dev/disk/by-uuid/5db1a674-6c38-4956-a7ca-ae7dce2c7772";
                    fsType = "xfs";
                };
            };

            swap = {
                enable = true;
                size = 8 * 1024;
            };

            hd-idle = {
                enable = true;
                spindownTime = 10 * 60;
            };

            bridge = {
                enable = true;
                interface = "enp3s0";
                macAddress = "d8:bb:c1:0d:74:04";
            };
        };

        service = {
            wireguard = let cfg = config.homelab.service.wireguard; in {
                interface = "br0";
                ipv4Prefix = "10.66.66";
                ipv6Prefix = "fd42:42:42";
                peers = [
                    {
                        publicKey = "F5dy2UCbUGr9O3Qf5VMYrg3s49qlfNL4bmYPWUWWKQo=";
                        allowedIPs = [ "${cfg.ipv4Prefix}.2/32" "${cfg.ipv6Prefix}::2/128" ];
                    }
                    {
                        publicKey = "TBNNrmTvDnyR2L0BDoaUImsLetYX+KiYZgZUwYGjKVg=";
                        allowedIPs = [ "${cfg.ipv4Prefix}.3/32" "${cfg.ipv6Prefix}::3/128" ];
                    }
                ];
                port = 443;
                privateKeyFile = "${inputs.secrets}/wireguard-private.key";
            };

            caddy = {
                enable = true;
                tls.certFile = "${./config/service/caddy/cert.pem}";
                tls.keyFile = "${inputs.secrets}/ssl-private.key";
            };

            jellyfin = {
                enable = true;
                group = config.homelab.service.servarr.group;
                port = 8096;
            };
            caddy.proxies.jellyfin = {
                domain = "media.jad.red";
                port = 8096;
            };

            servarr = {
                enable = true;
                root = "${config.homelab.system.devices.data.mountPoint}/media";
                group = "media";
                sonarr.apiKeyFile = "${inputs.secrets}/sonarr.key";
                radarr.apiKeyFile = "${inputs.secrets}/radarr.key";
            };

            qbittorrent = {
                enable = true;
                root = "${config.homelab.system.devices.data.mountPoint}/torrents";
                user = "torrent";
                group = config.homelab.service.servarr.group;
                # Whitelist IPv6 loopback too; `localhost` resolves to ::1 first
                settings.Preferences.WebUI.AuthSubnetWhitelist = "127.0.0.1/32, ::1/128";
            };

            syncthing = {
                enable = true;
                root = "${config.homelab.system.devices.data.mountPoint}/sync";
                group = "sync";
            };

            filebrowser = {
                enable = false;
                root = "${config.homelab.system.devices.data.mountPoint}/sync";
                group = config.homelab.service.syncthing.group;
                port = 8099;
            };

            music = {
                libraryDir = "${config.homelab.system.devices.data.mountPoint}/music/library";
                downloadsDir = "${config.homelab.system.devices.data.mountPoint}/music/downloads";
                group = "music";

                navidrome = {
                    enable = true;
                    environmentFile = "${inputs.secrets}/navidrome.env";
                    domain = "music.jad.red";
                };
                feishin.enable = true;
                beets.enable = true;
                slskd = {
                    enable = true;
                    environmentFile = "${inputs.secrets}/slskd.env";
                };
            };

            immich = {
                enable = true;
                root = "${config.homelab.system.devices.data.mountPoint}/gallery";
                group = config.homelab.service.syncthing.group;
            };

            samba = {
                enable = true;
                group = config.homelab.service.syncthing.group;

                shares = {
                    shared = {
                        root = "${config.homelab.system.devices.data.mountPoint}/shared";
                    };
                    vault = {
                        root = "${config.homelab.system.devices.data.mountPoint}/sync/vault";
                    };
                    music = {
                        root = "${config.homelab.system.devices.data.mountPoint}/music";
                    };
                };
            };

            docker = {
                enable = true;
                buildCacheSize = "100GB";
                pruneAge = "336h";
            };

            k3s.enable = true;
            rex = {
                enable = true;
                port = 8000;
                user = "root";
                allow = let wg = config.homelab.service.wireguard; in [
                    "10.10.10.0/24"
                    "${wg.ipv4Prefix}.0/24"
                    "${wg.ipv6Prefix}::/64"
                ];
            };

            github-runner = {
                enable = true;
                url = "https://github.com/Tankeon";
                tokenFile = "${inputs.secrets}/chieftain-runner.token";
                count = 3;
                rustCache = {
                    enable = true;
                    size = "100G";
                };
            };

            vm = {
                enable = true;
                hugepages = {
                    enable = false;
                    size = 32 * 512;
                    guest = "win11";
                };
                wol = "win11";
            };

            telegram = {
                enable = true;
                environmentFile = "${inputs.secrets}/telegram.env";
            };

            wot-skins = {
                enable = true;
                port = 3000;
                rev = "main";
                hash = "sha256-MJppDm7T5gmxy5/fUWDZMXeYvV+dUEX5fm9n0KkiKLk=";
                contentDir = "${config.homelab.service.samba.shares.shared.root}/wot-skins";
            };
            caddy.proxies.wot-skins = {
                domain = "chems.gg";
                port = 3000;
                tls.certFile = "${./config/service/caddy/chems.gg.pem}";
                tls.keyFile = "${inputs.secrets}/chems.gg-private.key";
            };

            rudolfs = {
                enable = true;
                port = 8079;
                dataDir = "${config.homelab.system.devices.data.mountPoint}/lfs";
                hashedPasswordFile = "${inputs.secrets}/lfs.hash";
            };
            caddy.proxies.rudolfs = {
                domain = "lfs.chems.gg";
                port = 8079;
                tls.certFile = "${./config/service/caddy/chems.gg.pem}";
                tls.keyFile = "${inputs.secrets}/chems.gg-private.key";
            };

        };

        script = {
            fcm.enable = true;
        };
    };
}
