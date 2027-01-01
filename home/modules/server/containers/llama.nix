{
  config,
  lib,
  pkgs,
  ...
}: let
  quadlet = import ../quadlet.nix {inherit config lib;};

  modelsDir = "${config.home.homeDirectory}/containers/llama/models";
  comfyModelsDir = "${config.home.homeDirectory}/containers/comfyui/models";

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

  modelsDownload = pkgs.writeShellApplication {
    name = "models-download";
    runtimeInputs = [pkgs.curl pkgs.coreutils];
    text = ''
      llama_models=${lib.escapeShellArg modelsDir}
      comfy_models=${lib.escapeShellArg comfyModelsDir}
      token_file=${lib.escapeShellArg config.sops.secrets."hf-token".path}

      usage() {
        cat <<'EOF'
      usage: models-download <group> [preset]

      groups:
        llm [main|uncensored|all]      llama.cpp models (default: all)
        image [flux3|ming|zimage|all]  ComfyUI image models (default: flux3)
        video [ltx|wan|all]            ComfyUI video models (default: ltx)
        music [ace|all]                ComfyUI music models (default: ace)
        all                            primary models for every group
      EOF
      }

      group="''${1:-}"
      preset="''${2:-}"

      if [[ -z "$group" ]]; then
        usage >&2
        exit 2
      fi
      if [[ "$group" == "-h" || "$group" == "--help" ]]; then
        usage
        exit 0
      fi

      if [[ ! -r "$token_file" ]]; then
        echo "models-download: $token_file is not readable; is sops-nix activated?" >&2
        exit 1
      fi

      curl_config="$(mktemp)"
      trap 'rm -f "$curl_config"' EXIT
      token="$(tr -d '\r\n' < "$token_file")"
      printf 'header = "Authorization: Bearer %s"\n' "$token" > "$curl_config"
      unset token

      fetch() {
        local root="$1"
        local repo="$2"
        local remote="$3"
        local dest="$4"
        local out="$root/$dest"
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
          echo "models-download: failed $dest; rerun to resume (401/403 means accept the repo terms or check hf-token)" >&2
          return 1
        fi
        mv -f "$part" "$out"
      }

      download_llm_main() {
        fetch "$llama_models" QUASAR-QAT/Qwen4-35B-A3B-GGUF \
          Qwen4-35B-A3B-QUASAR-Q3_K_XL-00001-of-00002.gguf \
          Qwen4-35B-A3B-QUASAR-Q3_K_XL-00001-of-00002.gguf
        fetch "$llama_models" QUASAR-QAT/Qwen4-35B-A3B-GGUF \
          ngram/Qwen4-35B-A3B-ngram-IQ4_NL.gguf_file \
          ngram/Qwen4-35B-A3B-ngram-IQ4_NL.gguf_file
      }

      download_llm_uncensored() {
        fetch "$llama_models" AtomicChat/Qwen4-35B-A3B-Uncensored-GGUF \
          Qwen4-35B-A3B-Uncensored-AD-IQ3_S-00001-of-00002.gguf \
          Qwen4-35B-A3B-Uncensored-AD-IQ3_S-00001-of-00002.gguf
        fetch "$llama_models" AtomicChat/Qwen4-35B-A3B-Uncensored-GGUF \
          Qwen4-35B-A3B-Uncensored-AD-IQ3_S-00002-of-00002.gguf \
          Qwen4-35B-A3B-Uncensored-AD-IQ3_S-00002-of-00002.gguf
        fetch "$llama_models" AtomicChat/Qwen4-35B-A3B-Uncensored-GGUF \
          Qwen4-35B-A3B-Uncensored-Repair-LoRA.gguf \
          Qwen4-35B-A3B-Uncensored-Repair-LoRA.gguf
      }

      download_image_flux3() {
        fetch "$comfy_models" black-forest-labs/flux-3-image-klein-comfy \
          diffusion_models/flux3-image-klein-int8-convrot.safetensors \
          diffusion_models/flux3-image-klein-int8-convrot.safetensors
        fetch "$comfy_models" black-forest-labs/flux-3-image-klein-comfy \
          text_encoders/qwen3vl_4b_int8_convrot.safetensors \
          text_encoders/qwen3vl_4b_int8_convrot.safetensors
        fetch "$comfy_models" black-forest-labs/flux-3-image-klein-comfy \
          text_encoders/qwen3.5_9b_flux3_prompt_upsampler_w4a8.safetensors \
          text_encoders/qwen3.5_9b_flux3_prompt_upsampler_w4a8.safetensors
        fetch "$comfy_models" black-forest-labs/flux-3-image-klein-comfy \
          vae/flux2-vae.safetensors \
          vae/flux2-vae.safetensors
      }

      download_image_ming() {
        fetch "$comfy_models" Comfy-Org/Ming-Image \
          diffusion_models/ming_image_0.2_design_int8_convrot.safetensors \
          diffusion_models/ming_image_0.2_design_int8_convrot.safetensors
        fetch "$comfy_models" Comfy-Org/Ming-Image \
          text_encoders/ming_image_0.2_ling_mini_2.0_w4a8.safetensors \
          text_encoders/ming_image_0.2_ling_mini_2.0_w4a8.safetensors
        fetch "$comfy_models" Comfy-Org/Ming-Image \
          vae/ming_image_vae_bf16.safetensors \
          vae/ming_image_vae_bf16.safetensors
      }

      download_image_zimage() {
        fetch "$comfy_models" Comfy-Org/Z-Image-Turbo \
          split_files/diffusion_models/z_image_turbo_int8_convrot.safetensors \
          diffusion_models/z_image_turbo_int8_convrot.safetensors
        fetch "$comfy_models" Comfy-Org/Z-Image-Turbo \
          split_files/text_encoders/qwen_3_4b_fp8_mixed.safetensors \
          text_encoders/qwen_3_4b_fp8_mixed.safetensors
        fetch "$comfy_models" Comfy-Org/Z-Image-Turbo \
          split_files/vae/ae.safetensors \
          vae/ae.safetensors
      }

      download_video_ltx() {
        fetch "$comfy_models" Lightricks/LTX-2.5 \
          diffusion_models/ltx-2.5-22b-distilled-transformer-comfy-int8-convrot.safetensors \
          diffusion_models/ltx-2.5-22b-distilled-transformer-comfy-int8-convrot.safetensors
        fetch "$comfy_models" Lightricks/LTX-2.5 \
          text_encoders/gemma4-12b-with-proj-ltx-2.5-comfy-int8-convrot.safetensors \
          text_encoders/gemma4-12b-with-proj-ltx-2.5-comfy-int8-convrot.safetensors
        fetch "$comfy_models" Lightricks/LTX-2.5 \
          vae/ltx-2.5-video-vae-bf16.safetensors \
          vae/ltx-2.5-video-vae-bf16.safetensors
        fetch "$comfy_models" Lightricks/LTX-2.5 \
          vae/ltx-2.5-audio-vae-bf16.safetensors \
          vae/ltx-2.5-audio-vae-bf16.safetensors
        fetch "$comfy_models" Lightricks/LTX-2.5 \
          latent_upscale_models/ltx-2.5-latent-spatial-upscaler-x2-bf16-1.0.safetensors \
          latent_upscale_models/ltx-2.5-latent-spatial-upscaler-x2-bf16-1.0.safetensors
      }

      download_video_wan() {
        fetch "$comfy_models" Comfy-Org/Wan-2.2 \
          split_files/diffusion_models/wan2.2_i2v_high_noise_14B_fp8_scaled.safetensors \
          diffusion_models/wan2.2_i2v_high_noise_14B_fp8_scaled.safetensors
        fetch "$comfy_models" Comfy-Org/Wan-2.2 \
          split_files/diffusion_models/wan2.2_i2v_low_noise_14B_fp8_scaled.safetensors \
          diffusion_models/wan2.2_i2v_low_noise_14B_fp8_scaled.safetensors
        fetch "$comfy_models" Comfy-Org/Wan-2.2 \
          split_files/loras/wan2.2_i2v_lightx2v_4steps_lora_v1_high_noise.safetensors \
          loras/wan2.2_i2v_lightx2v_4steps_lora_v1_high_noise.safetensors
        fetch "$comfy_models" Comfy-Org/Wan-2.2 \
          split_files/loras/wan2.2_i2v_lightx2v_4steps_lora_v1_low_noise.safetensors \
          loras/wan2.2_i2v_lightx2v_4steps_lora_v1_low_noise.safetensors
        fetch "$comfy_models" Comfy-Org/Wan-2.1 \
          split_files/text_encoders/umt5_xxl_fp8_e4m3fn_scaled.safetensors \
          text_encoders/umt5_xxl_fp8_e4m3fn_scaled.safetensors
        fetch "$comfy_models" Comfy-Org/Wan-2.1 \
          split_files/vae/wan_2.1_vae.safetensors \
          vae/wan_2.1_vae.safetensors
      }

      download_music_ace() {
        fetch "$comfy_models" Comfy-Org/ACE-Step-1.5 \
          split_files/diffusion_models/acestep_v1.5_xl_turbo_bf16.safetensors \
          diffusion_models/acestep_v1.5_xl_turbo_bf16.safetensors
        fetch "$comfy_models" Comfy-Org/ACE-Step-1.5 \
          split_files/text_encoders/qwen_0.6b_ace15.safetensors \
          text_encoders/qwen_0.6b_ace15.safetensors
        fetch "$comfy_models" Comfy-Org/ACE-Step-1.5 \
          split_files/text_encoders/qwen_4b_ace15.safetensors \
          text_encoders/qwen_4b_ace15.safetensors
        fetch "$comfy_models" Comfy-Org/ACE-Step-1.5 \
          split_files/vae/ace_1.5_vae.safetensors \
          vae/ace_1.5_vae.safetensors
      }

      case "$group" in
        llm)
          case "''${preset:-all}" in
            main) download_llm_main ;;
            uncensored) download_llm_uncensored ;;
            all)
              download_llm_main
              download_llm_uncensored
              ;;
            *)
              usage >&2
              exit 2
              ;;
          esac
          ;;
        image)
          case "''${preset:-flux3}" in
            flux3) download_image_flux3 ;;
            ming) download_image_ming ;;
            zimage) download_image_zimage ;;
            all)
              download_image_flux3
              download_image_ming
              download_image_zimage
              ;;
            *)
              usage >&2
              exit 2
              ;;
          esac
          ;;
        video)
          case "''${preset:-ltx}" in
            ltx) download_video_ltx ;;
            wan) download_video_wan ;;
            all)
              download_video_ltx
              download_video_wan
              ;;
            *)
              usage >&2
              exit 2
              ;;
          esac
          ;;
        music)
          case "''${preset:-ace}" in
            ace | all) download_music_ace ;;
            *)
              usage >&2
              exit 2
              ;;
          esac
          ;;
        all)
          if [[ -n "$preset" ]]; then
            usage >&2
            exit 2
          fi
          download_llm_main
          download_llm_uncensored
          download_image_flux3
          download_video_ltx
          download_music_ace
          ;;
        *)
          usage >&2
          exit 2
          ;;
      esac
    '';
  };

  llamaDownload = pkgs.writeShellApplication {
    name = "llama-download";
    runtimeInputs = [modelsDownload];
    text = ''
      case "''${1:-all}" in
        main) exec models-download llm main ;;
        uncensored) exec models-download llm uncensored ;;
        all) exec models-download llm all ;;
        -h | --help) exec models-download --help ;;
        *)
          echo "usage: llama-download [main|uncensored|all]" >&2
          exit 2
          ;;
      esac
    '';
  };
in {
  homelab.containerDirs = [modelsDir];

  sops.secrets."hf-token" = {};

  home.packages = [modelsDownload llamaDownload];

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
