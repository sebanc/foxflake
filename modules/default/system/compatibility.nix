{
  lib,
  config,
  pkgs,
  ...
}:
with lib;

{

  options.foxflake.system.compatibility = {
    enable = mkOption {
      type = types.bool;
      default = true;
      description = "Enable FoxFlake appimages and scripts compatibility tweaks.";
    };
  };

  config = mkIf (config.foxflake.system.compatibility.enable) {

    nixpkgs.overlays = [
      (final: prev: {
        clangNative = prev.wrapCCWith {
          cc = prev.rustc.llvmPackages.clang-unwrapped;
          bintools = prev.rustc.llvmPackages.bintools;
          libcxx = prev.rustc.llvmPackages.libcxx;
          extraBuildCommands = ''
            echo "-Wno-unused-command-line-argument" >> $out/nix-support/cc-cflags
          '';
        };
        bzip2-compat = prev.runCommand "bzip2-compat" { nativeBuildInputs = [ final.patchelf ]; } ''
          mkdir -p "$out"/lib
          cp -L ${final.bzip2.out}/lib/libbz2.so.1.0 "$out"/lib/libbz2-compat.so.1.0
          chmod +w "$out"/lib/libbz2-compat.so.1.0
          patchelf --set-soname libbz2.so.1.0 "$out"/lib/libbz2-compat.so.1.0
          ln -s libbz2-compat.so.1.0 "$out"/lib/libbz2.so.1.0
        '';
        buildFHSEnv = args: prev.buildFHSEnv (
          args // {
            extraBuildCommands = (args.extraBuildCommands or "") + ''
              ln -sf libFLAC.so "$out"/usr/lib64/libFLAC.so.8
            '';
          }
        );
        appimage-run-foxflake = prev.runCommand "appimage-run-foxflake" {
          meta = (prev.appimage-run.meta or { }) // {
            mainProgram = "appimage-run";
          };
        } ''
          mkdir -p "$out"/bin
          cp "$(readlink -f ${prev.appimage-run.override { extraPkgs = prev: config.programs.nix-ld.libraries; }}/bin/appimage-run)" $out/bin/appimage-run
          chmod +w $out/bin/appimage-run
          substituteInPlace "$out"/bin/appimage-run \
            --replace-fail \
              'exec "''${cmd[@]}"' \
              'if [ ! -z "$APPIMAGE_USE_NIX_LD" ] && [ "$APPIMAGE_USE_NIX_LD" -eq 1 ]; then
                 echo "APPIMAGE_USE_NIX_LD is set to 1, using Nix-ld instead of appimage-run FHSEnv"
                 export GIO_EXTRA_MODULES=""$NIX_LD_LIBRARY_PATH"/gio/modules"
                 export GST_PLUGIN_SYSTEM_PATH_1_0=""$NIX_LD_LIBRARY_PATH"/gstreamer-1.0"
                 export LD_LIBRARY_PATH=""$NIX_LD_LIBRARY_PATH":"$LD_LIBRARY_PATH""
                 export LD_PRELOAD=""$NIX_LD_LIBRARY_PATH"/libthai.so.0:"$LD_PRELOAD""
                 export SSL_CERT_FILE="/etc/ssl/certs/ca-bundle.crt"
                 export XDG_DATA_DIRS="${prev.gsettings-desktop-schemas}/share/gsettings-schemas/${prev.gsettings-desktop-schemas.name}:${prev.gtk3}/share/gsettings-schemas/${prev.gtk3.name}"
                 exec ${prev.appimageTools.appimage-exec}/bin/appimage-exec.sh "$@"
               fi
               export GIO_EXTRA_MODULES=/usr/lib/gio/modules
               exec "''${cmd[@]}"'
          chmod +x "$out"/bin/appimage-run
        '';
        appimageTools = prev.appimageTools // {
          appimage-exec = prev.writeShellApplication {
            name = "appimage-exec.sh";
            bashOptions = [ "errexit" "pipefail" ];
            runtimeInputs = with final; [ binutils gnutar pv squashfsTools stable.dwarfs ];
            text = builtins.replaceStrings
              [ ''unsquashfs -q -d "$out" -o "$offset" "$src"'' ]
              [ ''
                dwarfs="$(dd if="$src" bs=1 skip="$offset" count=6 2>/dev/null | tr -d "\0")"
                if [ "$dwarfs" == "DWARFS" ]; then
                  echo "Detected DwarFS payload, using dwarfsextract"
                  mkdir -p "$out"
                  dwarfsextract -o "$out" -O "$offset" -i "$src"
                else
                  echo "Using default unsquashfs format"
                  unsquashfs -q -d "$out" -o "$offset" "$src"
                fi
              '' ]
              (builtins.readFile "${prev.path}/pkgs/build-support/appimage/appimage-exec.sh");
          };
        };
      })
    ];

    programs.appimage = {
      enable = mkDefault true;
      binfmt = mkDefault true;
      package = mkDefault pkgs.appimage-run-foxflake;
    };

    programs.nix-ld = {
      enable = mkDefault true;
      libraries = with pkgs; [ alsa-lib alsa-plugins at-spi2-atk at-spi2-core atk binutils brotli bzip2-compat cairo cargo clangNative cups curlFull dbus dbus-glib desktop-file-utils dotnet-runtime e2fsprogs elfutils expat ffmpeg file flac fontconfig freeglut freetype fribidi fuse fuse3 gcc gdk-pixbuf git glew glib glib-networking gmp gnutls gobject-introspection gradle graphene gsettings-desktop-schemas gst_all_1.gstreamer gst_all_1.gst-plugins-base gst_all_1.gst-plugins-bad gst_all_1.gst-plugins-good gst_all_1.gst-plugins-ugly gtk3 gtk3.dev gtk4 gtk4.dev harfbuzz hpl icu jdk json-glib lerc libadwaita libappindicator-gtk3 libayatana-appindicator libbsd libcaca libcanberra libcap libdbusmenu libdeflate libdrm libelf libepoxy libffi libgcc libgbm libgpg-error libgcrypt libGL libGLU libice libidn2 libjpeg libmanette libmspack libnotify libogg libopus libpciaccess libpng libpsl libpulseaudio librsvg libsamplerate libsecret libsm libsoup_3 libthai libtheora libtiff libunwind libuuid libv4l libva libvdpau libvorbis libvpx libx11 libxcb libxcb-cursor libxcb-errors libxcb-image libxcb-keysyms libxcb-render-util libxcb-util libxcb-wm libxcomposite libxcrypt libxcrypt-legacy libxcursor libxdamage libxext libxfixes libxft libxi libxinerama libxkbcommon libxml2 libxmu libxrandr libxrender libxscrnsaver libxshmfence libxt libxtst libxxf86vm libyaml rustc.llvmPackages.libclang.lib rustc.llvmPackages.llvm mesa mono mtdev ncurses nghttp2.lib nspr nss ocl-icd openal openssl p11-kit pango patchelf pcscliteWithPolkit pkcs11helper pipewire pixman procps readline rocmPackages.clr rocmPackages.hiprt rtmpdump rust-bindgen rustc rustfmt sane-backends SDL_image SDL_mixer SDL_ttf SDL2_image SDL2_mixer SDL2_ttf shared-mime-info skia speex speexdsp sqlite srtp sudo systemd tbb udev vulkan-loader wayland webkitgtk_4_1 webkitgtk_6_0 x264 xz zlib zstd ]
        ++ optionals (config.foxflake.graphics.compute) (with pkgs; [ rocmPackages.hipblas rocmPackages.rocblas ])
        ++ optionals (config.foxflake.nvidia.enable) (with pkgs; [ config.hardware.nvidia.package ])
        ++ optionals (config.foxflake.nvidia.enable && config.foxflake.graphics.compute) (with pkgs; [ cudaPackages.cudnn cudaPackages.libcublas cudaPackages.libcusolver cudaPackages.libcusparse ]);
    };

    environment = {
      pathsToLink = [ "/include" "/lib/pkgconfig" ];
      systemPackages = with pkgs; [
        elfutils.dev
        glibc.dev
        openssl.dev
        zlib.dev
        (pkgs.writeShellScriptBin "foxflake-run" ''
          # Enable the Nvidia GPU by default if detected
          if [ -e /dev/nvidia0 ] && [ ! "$FOXFLAKE_DISABLE_NVIDIA_FIX" == "1" ]; then
            if [ ! -f /run/opengl-driver/share/vulkan/icd.d/nvidia_icd.json ] || [ ! -f /run/opengl-driver/share/vulkan/icd.d/nvidia_icd.json ]; then
              echo "foxflake-run: NVIDIA GPU detected but not correctly configured, falling back to default."
            else
              echo "foxflake-run: NVIDIA GPU detected, giving it priority. This behavior can be reverted by setting FOXFLAKE_DISABLE_NVIDIA_FIX=1."
              export OCL_ICD_VENDORS="/run/opengl-driver/etc/OpenCL/vendors/nvidia.icd"
              export VK_DRIVER_FILES="/run/opengl-driver/share/vulkan/icd.d/nvidia_icd.json"
              export __GLX_VENDOR_LIBRARY_NAME="nvidia"
            fi
          fi

          # Add custom environment variables when launching standalone binaries to improve Nix-ld support
          bin="$1"; shift || true
          interp="$(${pkgs.patchelf}/bin/patchelf --print-interpreter "$bin" 2>/dev/null || true)"
          if [ ! -z "$interp" ] && echo "$interp" | grep -q '^/lib64/ld-linux-x86-64.so'; then
            export JAVA_HOME="${pkgs.jdk}"
            export LD_LIBRARY_PATH=""$(dirname "$(realpath "$bin")")"/../libs:"$(dirname "$(realpath "$bin")")"/../lib64:"$(dirname "$(realpath "$bin")")"/../lib:"$NIX_LD_LIBRARY_PATH":"$LD_LIBRARY_PATH""
            export PATH=""$(dirname "$(realpath "$bin")")":"$JAVA_HOME"/bin:"$PATH""
            export QT_XKB_CONFIG_ROOT="${pkgs.xkeyboard_config}/share/X11/xkb"
            export SSL_CERT_FILE="/etc/ssl/certs/ca-bundle.crt"
            export XDG_DATA_DIRS=""$(dirname "$(realpath "$bin")")"/../share:${pkgs.gsettings-desktop-schemas}/share/gsettings-schemas/${pkgs.gsettings-desktop-schemas.name}:${pkgs.gtk3}/share/gsettings-schemas/${pkgs.gtk3.name}:"$XDG_DATA_DIRS""
            export XLOCALEDIR="${pkgs.libx11}/share/X11/locale"
            export XKB_CONFIG_ROOT="${pkgs.xkeyboard_config}/share/X11/xkb"
          fi

          exec "$bin" "$@"
        '')
        (pkgs.writeShellScriptBin "python" ''    
          if [ -d /usr/lib64 ]; then
            export LD_LIBRARY_PATH=/usr/lib64
            export GI_TYPELIB_PATH=/usr/lib64/girepository-1.0
          else
            export LD_LIBRARY_PATH="$NIX_LD_LIBRARY_PATH"
            export GI_TYPELIB_PATH=""$NIX_LD_LIBRARY_PATH"/girepository-1.0"
          fi
          exec ${pkgs.python3.withPackages (module: [ module.protobuf module.pygobject3 module.pyqt6 ])}/bin/python "$@"
        '')
        (pkgs.writeShellScriptBin "python3" ''
          if [ -d /usr/lib64 ]; then
            export LD_LIBRARY_PATH=/usr/lib64
            export GI_TYPELIB_PATH=/usr/lib64/girepository-1.0
          else
            export LD_LIBRARY_PATH="$NIX_LD_LIBRARY_PATH"
            export GI_TYPELIB_PATH=""$NIX_LD_LIBRARY_PATH"/girepository-1.0"
          fi
          exec ${pkgs.python3.withPackages (module: [ module.protobuf module.pygobject3 module.pyqt6 ])}/bin/python "$@"
        '')
      ];
      variables = {
        BINDGEN_EXTRA_CLANG_ARGS = "-Wno-unused-command-line-argument";
        C_INCLUDE_PATH = "/run/current-system/sw/include";
        JAVA_HOME = "${pkgs.jdk}";
        NIX_CC_WRAPPER_SUPPRESS_TARGET_WARNING = 1;
        PKG_CONFIG_PATH = "/run/current-system/sw/lib/pkgconfig";
        LIBRARY_PATH = "/run/current-system/sw/share/nix-ld/lib";
        RUST_LIB_SRC = "${pkgs.rustPlatform.rustLibSrc}";
      };
    };

  };

}
