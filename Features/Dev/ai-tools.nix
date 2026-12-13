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

  strataPkg = pkgs.callPackage ../../pkgs/strata.nix { };
in
{
  options.features.ai-tools = {
    enable = lib.mkEnableOption "General AI tools";
    externalInference.enable = lib.mkEnableOption "External Inference";
    localInference = {
      llama.enable = lib.mkEnableOption "llama.cpp and the Hugging Face CLI";
      strata.enable = lib.mkEnableOption "Strata, a local AI app with its own inference engine";
    };
  };

  config = lib.mkIf featureCall.ai-tools.enable {
    environment.systemPackages =
      lib.optionals featureCall.ai-tools.localInference.llama.enable [
        llamaCppPkg
        pkgs.python3Packages.huggingface-hub
      ]
      ++ lib.optionals featureCall.ai-tools.localInference.strata.enable [
        strataPkg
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
