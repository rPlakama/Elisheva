{
  lib,
  appimageTools,
  fetchurl,
  pkgs,
  variant ? "default",
}:
let
  pname = "atomic-chat";
  version = "2.7.3";

  src = fetchurl {
    url = "https://github.com/AtomicBot-ai/Atomic-Chat/releases/download/v${version}/Atomic.Chat_${version}_amd64.AppImage";
    hash = "sha256-qlt3vM1w7Ja3TZGkXbgNojm5/3JtLEXPAMDNZlNBjjY=";
  };

  appimageContents = appimageTools.extract {
    inherit pname version src;
    postExtract = ''
      # Tell Atomic Chat that its updates are owned by the package manager.
      touch "$out/usr/bin/atomic-chat-package-managed"
    '';
  };

  # Upstream ships the GPU llama.cpp backends at runtime, but the ROCm build links
  # against the system ROCm libraries rather than bundling them.
  rocmPackages = with pkgs.rocmPackages; [
    clr
    hipblas
    rocblas
    rocsolver
    hipblaslt
    rocm-runtime
    rocm-comgr
    rocprofiler-register
  ];

  # nvidia-smi lives next to the host's NVIDIA driver, not in nixpkgs. The shim lets
  # the hardware probe find it inside the FHS environment, including when launched
  # from the desktop instead of a shell.
  nvidiaSmiShim = pkgs.writeShellScriptBin "nvidia-smi" ''
    for candidate in \
      /run/current-system/sw/bin/nvidia-smi \
      /run/opengl-driver/bin/nvidia-smi \
      /run/wrappers/bin/nvidia-smi \
      /usr/lib/wsl/lib/nvidia-smi; do
      if [ -x "$candidate" ]; then
        exec "$candidate" "$@"
      fi
    done
    echo "nvidia-smi: NVIDIA driver tools are not available on the host" >&2
    exit 127
  '';

  # ROCm libraries stay on LD_LIBRARY_PATH rather than being copied into the FHS
  # /usr/lib tree: rocblas and hipblaslt ship thousands of Tensile kernel files, and
  # both the runtime probe and the llama.cpp backend accept LD_LIBRARY_PATH.
  extraPkgs =
    if variant == "nvidia" then
      [
        pkgs.vulkan-tools
        nvidiaSmiShim
      ]
    else
      [ pkgs.vulkan-tools ];

  gpuLibraryPath = lib.optionalString (variant == "rocm") (lib.makeLibraryPath rocmPackages);

  ldLibraryPath = lib.concatStringsSep ":" (
    lib.optional (gpuLibraryPath != "") gpuLibraryPath ++ [ "/run/opengl-driver/lib" ]
  );

  profile = ''
    # NixOS puts GPU drivers and their helper tools under /run.
    export LD_LIBRARY_PATH="${ldLibraryPath}''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
    export ATOMIC_CHAT_PACKAGE_MANAGED=1

    ${lib.optionalString (variant == "rocm") ''
      export ROCBLAS_TENSILE_LIBPATH="${pkgs.rocmPackages.rocblas}/lib/rocblas/library"
      export ROCM_PATH="${pkgs.rocmPackages.clr}"
      export HIP_PATH="${pkgs.rocmPackages.clr}"
      export HSA_PATH="${pkgs.rocmPackages.rocm-runtime}"
    ''}
  '';

  variantDescription =
    if variant == "rocm" then
      " (with AMD ROCm support)"
    else if variant == "nvidia" then
      " (with NVIDIA CUDA support)"
    else
      "";
in
assert lib.assertMsg (builtins.elem variant [
  "default"
  "nvidia"
  "rocm"
]) "atomic-chat: unknown variant '${variant}' (expected default, nvidia or rocm)";
appimageTools.wrapAppImage {
  inherit pname version profile;

  src = appimageContents;

  extraPkgs = _: extraPkgs;

  extraInstallCommands = ''
    install -Dm444 ${appimageContents}/usr/share/applications/Atomic\ Chat.desktop \
      $out/share/applications/atomic-chat.desktop
    substituteInPlace $out/share/applications/atomic-chat.desktop \
      --replace-fail 'Exec=Atomic-Chat' 'Exec=atomic-chat' \
      --replace-fail 'Icon=Atomic-Chat' 'Icon=atomic-chat'

    install -Dm444 ${appimageContents}/usr/share/icons/hicolor/32x32/apps/Atomic-Chat.png \
      $out/share/icons/hicolor/32x32/apps/atomic-chat.png
    install -Dm444 ${appimageContents}/usr/share/icons/hicolor/128x128/apps/Atomic-Chat.png \
      $out/share/icons/hicolor/128x128/apps/atomic-chat.png
    install -Dm444 ${appimageContents}/usr/share/icons/hicolor/256x256@2/apps/Atomic-Chat.png \
      $out/share/icons/hicolor/256x256/apps/atomic-chat.png
  '';

  meta = {
    description = "Local AI app and inference engine for agents${variantDescription}";
    homepage = "https://github.com/AtomicBot-ai/Atomic-Chat";
    mainProgram = "atomic-chat";
    license = lib.licenses.asl20;
    platforms = [ "x86_64-linux" ];
  };
}
