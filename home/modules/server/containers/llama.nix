{
  config,
  lib,
  pkgs,
  ...
}: let
  quadlet = import ../quadlet.nix {inherit config lib;};

  modelsDir = "${config.home.homeDirectory}/containers/llama/models";

  preset = pkgs.writeText "llama-models.ini" ''
    version = 1

    [qwen4-35b-a3b]
    load-on-startup = false
    model = /models/Qwen4-35B-A3B-QUASAR-Q3_K_XL-00001-of-00002.gguf
    ple = /models/ngram/Qwen4-35B-A3B-ngram-IQ4_NL.gguf_file
    ctx-size = 262144
    n-gpu-layers = 99
    parallel = 1
    fit = off
    flash-attn = on
    cache-type-k = q8_0
    cache-type-v = q8_0
    override-tensor = per_layer_token_embd=CPU
    load-mode = mmap
    lazy-mode = on
    spec-type = draft-mtp
    spec-draft-n-max = 2
    cache-ram = 1024
    ctx-checkpoints = 4
    jinja = true
    temp = 1.0
    top-p = 0.95
    top-k = 20
    min-p = 0.0
    repeat-penalty = 1.05
    reasoning-effort = high
    sleep-idle-seconds = -1
    stop-timeout = 30

    [qwen4-35b-a3b-uncensored]
    load-on-startup = false
    model = /models/Qwen4-35B-A3B-Uncensored-AD-IQ3_S-00001-of-00002.gguf
    ple = /models/Qwen4-35B-A3B-Uncensored-AD-IQ3_S-00002-of-00002.gguf
    lora = /models/Qwen4-35B-A3B-Uncensored-Repair-LoRA.gguf
    ctx-size = 262144
    n-gpu-layers = 99
    parallel = 1
    fit = off
    flash-attn = on
    cache-type-k = q8_0
    cache-type-v = q8_0
    override-tensor = per_layer_token_embd=CPU
    load-mode = mmap
    lazy-mode = on
    spec-type = draft-mtp
    spec-draft-n-max = 2
    cache-ram = 1024
    ctx-checkpoints = 4
    jinja = true
    temp = 0.35
    top-p = 0.9
    top-k = 20
    min-p = 0.0
    repeat-penalty = 1.05
    reasoning-effort = high
    sleep-idle-seconds = -1
    stop-timeout = 30
  '';

  llamaDownload = pkgs.writeShellApplication {
    name = "llama-download";
    runtimeInputs = [pkgs.curl pkgs.coreutils];
    text = ''
      models=${lib.escapeShellArg modelsDir}
      token_file=${lib.escapeShellArg config.sops.secrets."hf-token".path}

      usage() {
        echo "usage: llama-download [main|uncensored|all]"
      }

      if [[ ! -r "$token_file" ]]; then
        echo "llama-download: $token_file is not readable; is sops-nix activated?" >&2
        exit 1
      fi

      curl_config="$(mktemp)"
      trap 'rm -f "$curl_config"' EXIT
      token="$(tr -d '\r\n' < "$token_file")"
      printf 'header = "Authorization: Bearer %s"\n' "$token" > "$curl_config"
      unset token

      fetch() {
        local repo="$1"
        local remote="$2"
        local dest="$3"
        local out="$models/$dest"
        local part="$out.part"

        if [[ -s "$out" ]]; then
          echo "present: $dest"
          return 0
        fi

        mkdir -p "$(dirname "$out")"
        echo "download: $dest"
        if ! curl --fail --location --retry 5 --retry-delay 5 \
          --continue-at - --config "$curl_config" \
          --output "$part" \
          "https://huggingface.co/$repo/resolve/main/$remote"; then
          echo "llama-download: failed $dest; rerun to resume (401/403 means accept the repo terms or check hf-token)" >&2
          return 1
        fi
        mv -f "$part" "$out"
      }

      download_main() {
        fetch QUASAR-QAT/Qwen4-35B-A3B-GGUF \
          Qwen4-35B-A3B-QUASAR-Q3_K_XL-00001-of-00002.gguf \
          Qwen4-35B-A3B-QUASAR-Q3_K_XL-00001-of-00002.gguf
        fetch QUASAR-QAT/Qwen4-35B-A3B-GGUF \
          ngram/Qwen4-35B-A3B-ngram-IQ4_NL.gguf_file \
          ngram/Qwen4-35B-A3B-ngram-IQ4_NL.gguf_file
      }

      download_uncensored() {
        fetch AtomicChat/Qwen4-35B-A3B-Uncensored-GGUF \
          Qwen4-35B-A3B-Uncensored-AD-IQ3_S-00001-of-00002.gguf \
          Qwen4-35B-A3B-Uncensored-AD-IQ3_S-00001-of-00002.gguf
        fetch AtomicChat/Qwen4-35B-A3B-Uncensored-GGUF \
          Qwen4-35B-A3B-Uncensored-AD-IQ3_S-00002-of-00002.gguf \
          Qwen4-35B-A3B-Uncensored-AD-IQ3_S-00002-of-00002.gguf
        fetch AtomicChat/Qwen4-35B-A3B-Uncensored-GGUF \
          Qwen4-35B-A3B-Uncensored-Repair-LoRA.gguf \
          Qwen4-35B-A3B-Uncensored-Repair-LoRA.gguf
      }

      case "''${1:-all}" in
        main) download_main ;;
        uncensored) download_uncensored ;;
        all)
          download_main
          download_uncensored
          ;;
        -h | --help) usage ;;
        *)
          usage >&2
          exit 2
          ;;
      esac
    '';
  };
in {
  homelab.containerDirs = [modelsDir];

  sops.secrets."hf-token" = {};

  home.packages = [llamaDownload];

  home.file = quadlet.mkQuadletFile {
    name = "llama";
    description = "llama.cpp router for local LLMs";
    image = "ghcr.io/ggml-org/llama.cpp:server-cuda-v1.2.0";
    ports = ["127.0.0.1:11434:8080"];
    volumes = [
      "%h/containers/llama/models:/models:ro,Z"
      "${preset}:/models.ini:ro"
    ];
    podmanArgs = ["--device nvidia.com/gpu=all"];
    exec = "--models-preset /models.ini --models-max 1";
    environment = [
      "LLAMA_ARG_HOST=0.0.0.0"
      "LLAMA_ARG_PORT=8080"
    ];
  };
}
