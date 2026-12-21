# Generic system administration tools

{ pkgs, ... }:

{
    environment.systemPackages = with pkgs; [
        dotnet-sdk_10
        btop
        exiftool
        gh
        git
        herdr
        pciutils
        vim
    ];

    environment.variables.EDITOR = "vim";

    # Put ~/.local/bin on PATH for manually installed binaries
    environment.localBinInPath = true;

    programs.direnv.enable = true;
}
