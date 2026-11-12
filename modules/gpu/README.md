# gpu

NVIDIA driver, CUDA toolkit and GPU tools. Skipped (with a `-` line) on a machine without an
NVIDIA device. Nothing here has a fixed version (user, 2026-11-12: "do not fix the gpu driver
version").

## What it installs

- **Driver**: `ubuntu-drivers install`, i.e. whatever `ubuntu-drivers devices` marks
  *recommended* on that machine on that day (today's machine: an `-open` driver). When
  `nvidia-smi` already works the driver is kept. A freshly installed driver needs a reboot:
  the script prints `sudo reboot` and the verify step fails until then (`needs = reboot`).
- **CUDA toolkit**: NVIDIA's apt repository for this Ubuntu release, added by installing the
  newest `cuda-keyring_*_all.deb` listed in the repo directory, then the `cuda-toolkit` meta
  package (the newest CUDA). An existing toolkit (`/usr/local/cuda/bin/nvcc` or the
  `cuda-toolkit` package) is kept rather than upgraded across major versions.
- **nvtop**: from the `quentiumyt/nvtop` PPA (newer than the Ubuntu archive's).
- **nsight-systems**: the newest versioned `nsight-systems-<year.n>` package the CUDA repo
  offers (the package name carries the version, so it is looked up at install time).

Not installed (user decision): Docker and `nvidia-container-toolkit`.

## Verify

`nvidia-smi` lists the GPU and driver; `nvcc` compiles a trivial kernel (found on `PATH` or at
`/usr/local/cuda/bin/nvcc`); `nvtop` and `nsys` exist. `--quick` only checks that the
binaries exist.

## Caveats

- The CUDA apt repo installs `nvcc` under `/usr/local/cuda/bin`, which is not on `PATH` by
  default; add it in a shell fragment if you call `nvcc` directly (verify reports a `skip` line
  when it is not on `PATH`).
- Secure Boot machines may ask for a MOK enrollment password during the driver install; that
  is a console step at the next boot.
