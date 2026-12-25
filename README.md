# Qwen4-35B-A3B on an M1 Pro (32 GB) — splash-m1 setup

A step-by-step guide and a start script for running **Qwen4-35B-A3B** (a 35B Mixture-of-Experts model) locally on an **M1 Pro / M1 Max Mac with 32 GB of RAM**, using [splash-m1](https://github.com/timlikesai/splash-m1) — an unofficial M1/M2 port of Inco's Splash inference engine.

On a 32 GB Mac the model (~32 GB on disk) doesn't fit entirely in GPU memory; this setup makes it fit using expert streaming from the SSD and a 4-bit KV cache. It's tight, but it runs.

## What's inside

| File | What it is |
|---|---|
| `setup-plan.md` | The full setup plan: prerequisites, install steps, flags to use (and avoid) on M1/M2, expected performance, troubleshooting. |
| `serve-qwen4.sh` | Start script. Raises the GPU wired-memory limit (which macOS resets on every reboot) and then starts the model server. |

## Quick start

1. **Mac requirements:** Apple M1 Pro/Max (or M2) with 32 GB RAM, macOS 26.4 or later, ~35 GB free disk.
2. **Upgrade macOS** if needed (System Settings → Software Update).
3. **Install splash-m1:**

   ```bash
   curl -fsSL https://github.com/paperniuk/splash/releases/latest/download/install-m1.sh | sh
   ```

4. **Start the model** (first run downloads ~33 GB and is slow; later runs are fast):

   ```bash
   ./serve-qwen4.sh
   ```

   The first time it needs the limit raised it will ask for your password — that's the one `sudo` it does.

5. Once it prints `Ready`:
   - Web UI: <http://127.0.0.1:8000>
   - Or attach a coding agent from another terminal: `splash-m1 opencode` (also `claude`, `codex`, `hermes`, `pi`)

## Notes

- The wired-memory limit (`iogpu.wired_limit_mb`) resets to 0 on every reboot; `serve-qwen4.sh` handles it, so **always start the server with the script** rather than `splash-m1 serve` directly.
- Expected decode speed on an M1 Pro is in the ballpark of the [measured numbers in the splash-m1 README](https://github.com/timlikesai/splash-m1), scaled down for a Pro. See `setup-plan.md` step 6 for what to check if it's slow.
- All model weights are downloaded by splash-m1 from Hugging Face under their own licenses; nothing here bundles model files.
