#!/usr/bin/env bash
# gpu: the NVIDIA driver ubuntu-drivers recommends, the CUDA toolkit from NVIDIA's apt repo
# (latest cuda-toolkit), nvtop (PPA) and the newest nsight-systems package. Never a fixed version.
. "$SETUP_ROOT/lib/common.sh"

if ! lspci 2>/dev/null | grep -qi 'nvidia'; then
  skip "gpu: no NVIDIA device on this machine"
  exit 0
fi

# ppa OWNER/PPA: add a Launchpad PPA once
ppa() {
  local owner=${1%%/*} name=${1##*/}
  if compgen -G "/etc/apt/sources.list.d/${owner}-ubuntu-${name}-*" >/dev/null; then keep "apt source ppa:$1"; return 0; fi
  apt_install software-properties-common
  sudo_run add-apt-repository -y "ppa:$1" >/dev/null && add "apt source ppa:$1"
  _APT_UPDATED=0
}

# ---- driver: whatever ubuntu-drivers recommends today ----
if nvidia-smi >/dev/null 2>&1; then
  keep "NVIDIA driver $(nvidia-smi --query-gpu=driver_version --format=csv,noheader | head -n1) (loaded)"
else
  apt_install ubuntu-drivers-common
  rec=$(ubuntu-drivers devices 2>/dev/null | awk '/recommended/{print $3; exit}')
  if [ -n "$rec" ] && pkg_installed "$rec"; then
    warn "NVIDIA driver $rec is installed but not loaded: reboot (sudo reboot), then run: setup verify gpu"
  else
    sudo_run ubuntu-drivers install && add "NVIDIA driver ${rec:-recommended by ubuntu-drivers}"
    warn "reboot needed to load the NVIDIA driver: sudo reboot, then run: setup verify gpu"
  fi
fi

# ---- CUDA toolkit: NVIDIA's apt repo (cuda-keyring) + the cuda-toolkit meta package ----
. /etc/os-release
repo_dist=ubuntu${VERSION_ID//./}
case "$(uname -m)" in x86_64) repo_arch=x86_64 ;; aarch64) repo_arch=sbsa ;; *) repo_arch=$(uname -m) ;; esac
repo_url=https://developer.download.nvidia.com/compute/cuda/repos/$repo_dist/$repo_arch
if pkg_installed cuda-keyring; then keep "apt cuda-keyring"
else
  deb=$(curl -fsSL "$repo_url/" | grep -oE 'cuda-keyring_[0-9][^"<>]*_all\.deb' | sort -uV | tail -n1)
  [ -n "$deb" ] || die "no cuda-keyring deb listed at $repo_url/"
  if dry; then printf '  .  would install %s from %s\n' "$deb" "$repo_url"
  else
    tmp=$(mktemp -d)
    download "$repo_url/$deb" "$tmp/$deb"
    sudo_run env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "$tmp/$deb" && add "apt cuda-keyring ($deb)"
    rm -rf "$tmp"
    _APT_UPDATED=0
  fi
fi
nvcc_bin=$(command -v nvcc || ls -1d /usr/local/cuda/bin/nvcc 2>/dev/null || true)
if pkg_installed cuda-toolkit || [ -n "$nvcc_bin" ]; then
  keep "CUDA toolkit (${nvcc_bin:-cuda-toolkit package})"
else
  apt_install cuda-toolkit
fi

# ---- nvtop (PPA, newer than the archive's) ----
if pkg_installed nvtop; then keep "apt nvtop"
else ppa quentiumyt/nvtop; apt_install nvtop
fi

# ---- nsight-systems: the newest versioned package the CUDA repo offers ----
if have nsys || dpkg-query -W -f='${Package} ${Status}\n' 'nsight-systems*' 2>/dev/null | grep -q 'install ok installed'; then
  keep "nsight-systems ($(command -v nsys || echo installed))"
else
  pkg=$(apt-cache search --names-only '^nsight-systems-[0-9]' 2>/dev/null | awk '{print $1}' | sort -V | tail -n1)
  if [ -z "$pkg" ] && dry; then printf '  .  would install the newest nsight-systems-<year.n> package (after the CUDA repo is added)\n'
  elif [ -z "$pkg" ]; then apt_update; pkg=$(apt-cache search --names-only '^nsight-systems-[0-9]' | awk '{print $1}' | sort -V | tail -n1)
  fi
  if [ -n "$pkg" ]; then apt_install "$pkg"; fi
fi
