#!/usr/bin/env bash
# gpu: the driver is loaded and sees a GPU (nvidia-smi), nvcc compiles, nvtop and nsys exist.
. "$SETUP_ROOT/lib/common.sh"

if ! lspci 2>/dev/null | grep -qi nvidia; then
  vskip "no NVIDIA device on this machine"
  verify_done
fi

if quick; then
  if have nvidia-smi; then ok "nvidia-smi present (quick: not run)"; else fail "nvidia-smi missing"; fi
else
  check "driver loaded, GPU visible" nvidia-smi --query-gpu=name,driver_version --format=csv,noheader
fi

nvcc_bin=$(command -v nvcc || true)
[ -z "$nvcc_bin" ] && [ -x /usr/local/cuda/bin/nvcc ] && nvcc_bin=/usr/local/cuda/bin/nvcc
if [ -z "$nvcc_bin" ]; then
  fail "nvcc: not on PATH and no /usr/local/cuda/bin/nvcc"
elif quick; then
  ok "nvcc present: $nvcc_bin (quick: no compile)"
else
  # behaviour, not version: compile a trivial kernel to an object file
  tmp=$(mktemp -d)
  printf '__global__ void k(int *x) { *x = 1; }\n' > "$tmp/k.cu"
  if out=$("$nvcc_bin" -c "$tmp/k.cu" -o "$tmp/k.o" 2>&1); then
    ok "nvcc compiles a kernel ($nvcc_bin)"
  else
    fail "nvcc cannot compile a kernel: $(printf '%s' "$out" | head -n1)"
  fi
  rm -rf "$tmp"
  [ "$nvcc_bin" = "$(command -v nvcc || true)" ] || vskip "nvcc is not on PATH (found at $nvcc_bin; add its directory to PATH to call it as nvcc)"
fi

check "nvtop present" sh -c 'command -v nvtop'
check "nsight-systems (nsys) present" sh -c 'command -v nsys'
verify_done
