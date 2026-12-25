#!/bin/bash
# Launch Qwen4-35B-A3B via splash-m1, ensuring the GPU wired-memory limit
# is set first (it resets to 0 on every reboot).
set -euo pipefail

WIRED_LIMIT_MB=24576

if ! command -v splash-m1 >/dev/null 2>&1; then
    echo "splash-m1 not found. Install it first:" >&2
    echo "  curl -fsSL https://github.com/paperniuk/splash/releases/latest/download/install-m1.sh | sh" >&2
    exit 1
fi

current=$(sysctl -n iogpu.wired_limit_mb)
if [ "$current" != "$WIRED_LIMIT_MB" ]; then
    echo "Raising iogpu.wired_limit_mb: $current -> $WIRED_LIMIT_MB (needs sudo)..."
    sudo /usr/sbin/sysctl "iogpu.wired_limit_mb=$WIRED_LIMIT_MB"
fi

exec splash-m1 serve --model unsloth/Qwen4-35B-A3B-GGUF:UD-IQ4_XS \
    --kv-format nvfp4 --language-only
