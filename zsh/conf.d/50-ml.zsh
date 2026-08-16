# Python / data-science / ML.

# --- python basics ---------------------------------------------------------
alias py='python3'
alias ipy='ipython'
alias pipi='pip install'
alias pipu='pip install --upgrade'
alias pipr='pip install -r requirements.txt'
alias pipf='pip freeze > requirements.txt'
alias pipls='pip list --format=columns'
alias pipout='pip list --outdated'
export PYTHONDONTWRITEBYTECODE=1          # no __pycache__ clutter in repos
export PYTHONUNBUFFERED=1                 # see prints immediately in pipes
export PIP_REQUIRE_VIRTUALENV=false

# venv: one command to create+activate, one to activate whatever's here
venv() { python3 -m venv "${1:-.venv}" && source "${1:-.venv}/bin/activate" && pip install -qU pip; }
act()  {
  for d in .venv venv env ../.venv; do
    [[ -f "$d/bin/activate" ]] && { source "$d/bin/activate"; echo "→ $d"; return; }
  done
  echo "no venv found"; return 1
}
alias deact='deactivate'

# uv — if installed, it replaces pip/venv for speed
if (( $+commands[uv] )); then
  alias uvr='uv run'
  alias uvs='uv sync'
  alias uva='uv add'
  alias uvv='uv venv'
fi

# --- conda: lazy-loaded ----------------------------------------------------
# `conda init` costs ~300-500ms per shell. We stub it and only pay on first use.
_CONDA_ROOT="${_CONDA_ROOT:-$HOME/anaconda3}"
[[ -d $_CONDA_ROOT ]] || _CONDA_ROOT="$HOME/miniconda3"
[[ -d $_CONDA_ROOT ]] || _CONDA_ROOT="$HOME/miniforge3"

if [[ -f "$_CONDA_ROOT/etc/profile.d/conda.sh" ]]; then
  _load_conda() {
    unfunction conda mamba activate_conda 2>/dev/null
    source "$_CONDA_ROOT/etc/profile.d/conda.sh"
    [[ -f "$_CONDA_ROOT/etc/profile.d/mamba.sh" ]] && source "$_CONDA_ROOT/etc/profile.d/mamba.sh"
  }
  conda()  { _load_conda; conda  "$@"; }
  mamba()  { _load_conda; mamba  "$@"; }
  # `ca envname` activates without thinking about init
  ca()     { _load_conda; conda activate "${1:-base}"; }
  alias cda='conda deactivate'
  alias cls='conda env list'
  alias crm='conda env remove -n'
  cnew()   { _load_conda; conda create -n "${1:?usage: cnew name [pyver]}" "python=${2:-3.11}" -y && conda activate "$1"; }
fi

# --- jupyter ---------------------------------------------------------------
alias jl='jupyter lab --no-browser'
alias jn='jupyter notebook --no-browser'
alias jls='jupyter server list'
alias jkill='pkill -f jupyter'
# jupyter lab bound to all interfaces for remote access over an ssh tunnel
jlr() { jupyter lab --no-browser --ip=0.0.0.0 --port="${1:-8888}"; }
# register the active venv/conda env as a jupyter kernel
jkernel() {
  local name="${1:-$(basename "${VIRTUAL_ENV:-$CONDA_DEFAULT_ENV:-py}")}"
  python -m ipykernel install --user --name "$name" --display-name "$name"
}
alias jkernels='jupyter kernelspec list'

# --- gpu / training --------------------------------------------------------
if (( $+commands[nvidia-smi] )); then
  alias smi='nvidia-smi'
  alias gpuwatch='watch -n1 nvidia-smi'
  # compact live view: util, memory, temp, power per GPU
  alias gpu='nvidia-smi --query-gpu=index,name,utilization.gpu,memory.used,memory.total,temperature.gpu,power.draw --format=csv,noheader'
  # which processes are holding the GPU
  alias gpuproc='nvidia-smi --query-compute-apps=pid,process_name,used_memory --format=csv'
  # free VRAM by killing your own stuck python procs (asks first)
  gpukill() { nvidia-smi --query-compute-apps=pid --format=csv,noheader | xargs -r -p kill -9; }
  (( $+commands[nvtop] )) && alias gputop='nvtop'
fi

# pick the least-busy GPU and export CUDA_VISIBLE_DEVICES
gpupick() {
  local g
  g=$(nvidia-smi --query-gpu=index,memory.used --format=csv,noheader,nounits | sort -t, -k2 -n | head -1 | cut -d, -f1)
  export CUDA_VISIBLE_DEVICES="$g"; echo "CUDA_VISIBLE_DEVICES=$g"
}
alias nogpu='export CUDA_VISIBLE_DEVICES=""'

# --- experiment tracking / serving ----------------------------------------
alias mlf='mlflow ui --host 0.0.0.0'
alias tb='tensorboard --logdir'
alias tbr='tensorboard --logdir . --bind_all'

# --- dataset / model plumbing ---------------------------------------------
export HF_HOME="${HF_HOME:-$HOME/.cache/huggingface}"
alias hfls='du -sh $HF_HOME/hub/* 2>/dev/null | sort -rh | head -20'
alias hfclean='huggingface-cli delete-cache'

# quick shape/head peek at a csv/parquet without opening python
peek() {
  local f=${1:?usage: peek file.csv|file.parquet}
  python3 - "$f" <<'PY'
import sys, pandas as pd
f = sys.argv[1]
df = pd.read_parquet(f) if f.endswith(('.parquet','.pq')) else pd.read_csv(f, nrows=1000)
print(f"shape (first 1000 rows if csv): {df.shape}\n")
print(df.head(10).to_string())
print("\ndtypes:\n", df.dtypes.to_string())
print("\nnulls:\n", df.isna().sum().to_string())
PY
}

# environment fingerprint — paste into a bug report
mlenv() {
  python3 - <<'PY'
import platform, importlib
print("python  ", platform.python_version(), "|", platform.platform())
for m in ("numpy","pandas","scipy","sklearn","torch","tensorflow","jax","transformers","datasets","lightning"):
    try:
        mod = importlib.import_module(m)
        print(f"{m:<13}", getattr(mod, "__version__", "?"))
    except Exception:
        pass
try:
    import torch
    print("cuda available", torch.cuda.is_available(),
          "| devices", torch.cuda.device_count(),
          "| cuda", torch.version.cuda)
except Exception:
    pass
PY
}

# long-running training: run it, then report duration + exit code
train() {
  local start=$SECONDS
  "$@"; local rc=$?
  local d=$(( SECONDS - start ))
  printf '\n\033[1;%sm%s\033[0m after %02d:%02d:%02d\n' \
    "$([[ $rc -eq 0 ]] && echo 32 || echo 31)" \
    "$([[ $rc -eq 0 ]] && echo '✔ done' || echo "✘ exit $rc")" \
    $((d/3600)) $((d%3600/60)) $((d%60))
  (( $+commands[notify-send] )) && notify-send "train $([[ $rc -eq 0 ]] && echo finished || echo failed)" "${1} — ${d}s"
  return $rc
}
