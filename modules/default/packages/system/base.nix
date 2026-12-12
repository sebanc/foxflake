{
  lib,
  config,
  pkgs,
  ...
}:
with lib;

{

  options.foxflake.system.defaultPackages = {
    enable = mkOption {
      type = types.bool;
      default = true;
      description = "Install FoxFlake default set of packages.";
    };
  };

  config = mkIf (config.foxflake.system.defaultPackages.enable) {

    environment.systemPackages = with pkgs; [
      bc
      binutils
      bison
      btrfs-progs
      bzip2
      cargo
      clangNative
      dmidecode
      dnsmasq
      e2fsprogs
      efibootmgr
      elfutils
      exfatprogs
      fastfetch
      file
      findutils
      flex
      gawk
      gcc
      git
      gnumake
      go
      gradle
      gzip
      jdk
      jq
      lm_sensors
      lsof
      lz4
      ntfs3g
      openssl
      p7zip
      pahole
      patchelf
      pciutils
      procps
      psmisc
      pv
      rust-bindgen
      rustc
      rustc.llvmPackages.llvm
      rustc.llvmPackages.llvm.dev
      rustc.llvmPackages.lld
      rustfmt
      squashfsTools
      sysstat
      unzip
      usbutils
      vim
      wget
      xz
      zip
      zstd
    ];

  };

}
