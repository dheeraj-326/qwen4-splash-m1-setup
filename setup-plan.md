# Qwen4-35B-A3B (UD-IQ4_XS + DFlash 2) on M1 Pro 32 GB via splash-m1 — Setup Plan

Goal: run **Qwen4-35B-A3B** (Unsloth `UD-IQ4_XS` GGUF + Inco's DFlash 2 draft) with **timlikesai/splash-m1** (releases hosted under `paperniuk/splash`) on this **M1 Pro 32 GB** Mac.

---

## Current state of this machine

| Item | Status |
|---|---|
| Chip | Apple M1 Pro (MacBookPro18,3) — supported by splash-m1's Apple7 kernels ✅ |
| RAM | 32 GB ✅ (tight but workable, see step 4) |
| Disk | 875 GB free ✅ (model needs ~32 GB + 0.8 GB draft) |
| macOS | **27.3.1** ✅ (upgraded from 26.2; confirmed working) |
| splash-m1 / splash | Not installed ✅ (clean slate; install won't clash with an official Splash) |
| `iogpu.wired_limit_mb` | 24576 (currently set; re-applied after each reboot by `serve-qwen4.sh` — see step 3) |

> Version note: the version originally targeted (1.7.7-m1.1 / 1.8.0+) has been superseded. The current release is **1.9.1-m1.1** (Dec 24, 2026), which carries important fixes for exactly this class of machine (the #177 hang / 2–3 tok/s decode fix from 1.8.2-m1.1, plus M1-Pro-specific GGUF and NVFP4 speedups measured on an M1 Pro). Go straight to latest.

## The tight spot: UD-IQ4_XS is ~32 GB on disk

The unsloth UD-IQ4_XS is two shards (20.5 GB + 11.5 GB). On a 32 GB Mac, full GPU placement of weights + KV + draft won't fit comfortably. Fit comes from the default expert streaming (`--expert-memory auto`, not `--weights auto`) and **4-bit KV** (`--kv-format nvfp4`).

---

## Plan

### 1. Upgrade macOS

From 26.2 → **27.3.1**. The stated minimum is macOS 26.4+ (Metal 4 toolchain); 27.x satisfies it and is actively used — the 1.8.2-m1 release checks were run on an M1 Pro with macOS 27.3, and issue #128 covers streamed experts on a 32 GB M1 Pro under 27.2.1. This is the only hard blocker. **Requires a restart.**

> Note on 27.3: the one open issue there (#195, Muse Glimmer's Neural Engine split) affects a different model and is fixed in 1.9.1-m1.1; Qwen4 (MoE) is unaffected.

### 2. Install splash-m1

One line, no Xcode/Homebrew/pip:

```bash
curl -fsSL https://github.com/paperniuk/splash/releases/latest/download/install-m1.sh | sh
```

This installs `splash-m1` and leaves any official `splash` alone. Re-running the same line later upgrades; models survive. (The `timlikesai/splash-m1` repo hosts the fork; releases/installer live under `paperniuk/splash` per its README.)

### 3. Raise the GPU wired-memory limit (via wrapper script)

`iogpu.wired_limit_mb` resets to 0 on every reboot, and splash-m1 has no flag for it — so it's set by a wrapper script (`serve-qwen4.sh`, in this folder) that raises the limit with sudo and then starts the server:

```bash
./serve-qwen4.sh
```

The script checks the current value first and only invokes sudo when needed (i.e. after a reboot), so repeated starts within a session don't prompt. It `exec`s the serve command, so logs/exit codes behave like running `splash-m1` directly.

> Alternative (not used here): a root LaunchDaemon in `/Library/LaunchDaemons/` applying `sysctl iogpu.wired_limit_mb=24576` at boot via `RunAtLoad`. That covers *every* way of starting the server (including `splash-m1 opencode` spawning serve itself), at the cost of a system-level plist. The wrapper is simpler and self-contained; just always start via the wrapper.

### 4. First start

```bash
./serve-qwen4.sh
```

Downloads the model + Inco's DFlash2 draft (0.79 GB), prepares weights, calibrates. First start is slow; later starts reuse everything. Equivalent to:

```bash
splash-m1 serve --model unsloth/Qwen4-35B-A3B-GGUF:UD-IQ4_XS \
    --kv-format nvfp4 --language-only
```

- Do **not** pass `--weights auto`. In 1.9.1 it does not stream experts; it requantizes leftover BF16/F16 tensors to Q8_0. This GGUF is already 4-bit, so that flag does not shrink the download and can change the output head.
- Expert streaming is already the default (`--expert-memory auto`). If the experts do not fit, they stream from the SSD. The 32 GB "some starts decode at ~2 tok/s" bug (#128) is fixed in 1.7.7-m1.1 and later, including this build.
- `--kv-format nvfp4` is the 4-bit KV this model was trained with. That is what buys context on 32 GB. Avoid `bf16`.
- `--language-only` skips the vision encoder. Drop it only if you need images or PDFs.
- Leave `--prefill-mode` at the default `bounded`. Do **not** pass `--prefill-mode full` on M1.

### 5. Use it

Once it prints `Ready`:

- Web UI at `http://127.0.0.1:8000` (OpenAI Chat/Responses + Anthropic Messages APIs, streaming, tools).
- Or launch an agent: `splash-m1 opencode` (also `claude`, `codex`, `hermes`, `pi`).
- Reasoning off per request: `"reasoning_effort": "none"`.

### 6. Verify & tune

- Check tok/s in the UI/logs; expect the fork's Qwen4 MoE numbers scaled from M1 Max → M1 Pro (the 35B MoE's M1/M2 expert kernels historically lag the M1 Max numbers, but 1.9.x closed much of that gap).
- If you see hangs or 2–3 tok/s, confirm you're on ≥ 1.8.2-m1.1 (fixed) and that the wired limit is actually set (`sysctl iogpu.wired_limit_mb`).

### 7. (Optional) Keep it updated

- Re-run the install line occasionally; add `SPLASH_M1_KEEP=2` to prune old releases.
- Uninstall via `uninstall-m1.sh`.

---

## Flags to watch on M1/M2

| Flag | Guidance |
|---|---|
| `--prefill-mode` | Keep default `bounded`. Never `full` on M1/M2 (macOS aborts long GPU commands). |
| `--prefill-bound-scope` | Keep default `buffer` (`command` is slower). |
| `--kv-format` | `nvfp4` (4-bit) or default INT8. Avoid `bf16` (2× memory, slower). |
| Neural Engine | MoE models prefill on GPU only; `--disable-ane` if troubleshooting. |
| `--weights` | Leave the default `original`. Do not pass `auto` for this GGUF: it requantizes leftover BF16/F16 tensors to Q8_0 and does not stream experts. |
| `--expert-memory` | Leave the default `auto`. That is what streams experts from the SSD when they do not fit. |
| `--language-only` | On for this 32 GB setup. Drop it only if vision is needed. |

---

## Caveats

- The macOS upgrade is the long pole — everything else is ~30–60 min including the ~33 GB download.
- If NVFP4 output quality ever concerns you, drop that flag and accept less context, or drop to a smaller quant — but the release notes show same wording on short code prompts.
- The 1.9.1-m1.1 release explicitly notes "Nothing changes on 32 GB" for its memory-pause fix, i.e. 32 GB Macs were already handled correctly there — good sign for this config.

## Reference links

- Fork: https://github.com/timlikesai/splash-m1
- Releases / installer: https://github.com/paperniuk/splash/releases
- Model: https://huggingface.co/unsloth/Qwen4-35B-A3B-GGUF (UD-IQ4_XS folder, 2 shards)
- Upstream Splash: https://github.com/incoai/splash
