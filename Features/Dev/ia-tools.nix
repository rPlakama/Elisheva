{
  lib,
  config,
  pkgs,
  inputs,
  pkgsM,
  ...
}:
let
  featureCall = config.features;
  user = config.core.user;
  gpu = config.core.gpu;
  system = pkgs.stdenv.hostPlatform.system;

  ollamaPkg =
    if gpu.nvidia.enable then
      pkgsM.ollama-cuda
    else if gpu.amd then
      pkgsM.ollama-rocm
    else
      pkgsM.ollama;

  llamaCppPkg =
    if gpu.nvidia.enable then
      inputs.llama-cpp.packages.${system}.cuda
    else if gpu.amd then
      inputs.llama-cpp.packages.${system}.rocm
    else
      inputs.llama-cpp.packages.${system}.default;
in
{
  options.features.ia-tools = {
    enable = lib.mkEnableOption "General IA Tools";
    LocalInference.enable = lib.mkEnableOption "Local LLM inference tools (llama.cpp and Hugging Face CLI)";
  };

  config = lib.mkIf featureCall.ia-tools.enable {
    environment.systemPackages = [
      ollamaPkg
    ]
    ++ lib.optionals featureCall.ia-tools.LocalInference.enable [
      llamaCppPkg
      pkgs.python3Packages.huggingface-hub
    ];

    features.preservation.system.directories =
      lib.optionals featureCall.ia-tools.LocalInference.enable
        [
          "/var/lib/models"
        ];

    hjem.users.${user}.packages = (
      with inputs.llm-agents.packages.${system};
      [
        opencode
        dsh
        antigravity-hub
      ]
    );
  };
}
