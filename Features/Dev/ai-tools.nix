{
  lib,
  config,
  pkgs,
  inputs,
  ...
}:
let
  featureCall = config.features;
  gpu = config.core.gpu;
  system = pkgs.stdenv.hostPlatform.system;

  llamaCppPkg =
    if gpu.nvidia.enable then
      inputs.llama-cpp.packages.${system}.cuda
    else if gpu.amd then
      inputs.llama-cpp.packages.${system}.rocm
    else
      inputs.llama-cpp.packages.${system}.default;

  atomicChatPkg = pkgs.callPackage ../../pkgs/atomic-chat.nix {
    variant =
      if gpu.nvidia.enable then
        "nvidia"
      else if gpu.amd then
        "rocm"
      else
        "default";
  };
in
{
  options.features.ai-tools = {
    enable = lib.mkEnableOption "General AI tools";
    externalInference.enable = lib.mkEnableOption "External Inference";
    localInference = {
      llama.enable = lib.mkEnableOption "llama.cpp and the Hugging Face CLI";
      atomicChat.enable = lib.mkEnableOption "Atomic Chat, a local AI app and inference engine for agents";
    };
  };

  config = lib.mkIf featureCall.ai-tools.enable {
    environment.systemPackages =
      lib.optionals featureCall.ai-tools.localInference.llama.enable [
        llamaCppPkg
        pkgs.ollama
      ]
      ++ lib.optionals featureCall.ai-tools.localInference.atomicChat.enable [
        atomicChatPkg
      ]
      ++ lib.optionals featureCall.ai-tools.externalInference.enable (
        with inputs.llm-agents.packages.${system};
        [
          dsh
          opencode
          antigravity-cli
        ]
      );
    features.preservation.system.directories =
      lib.optionals featureCall.ai-tools.localInference.llama.enable
        [
          "/var/lib/models"
        ];
  };
}
