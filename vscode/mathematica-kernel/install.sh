#!/usr/bin/env bash
# Adds the kernel "Mathematica" for Jupyter notebooks (.ipynb). Run it again after a change.
#
#   ./install.sh [python]     a Python that has ipykernel; without it, the one in ~/venvs/numerics
set -eu
here=$(dirname "$(realpath "$0")")
python=${1:-$HOME/venvs/numerics/bin/python}
target=${JUPYTER_DATA_DIR:-$HOME/.local/share/jupyter}/kernels/mathematica

"$python" -c 'import ipykernel'
mkdir -p "$target"
cp "$here/kernel.py" "$here/loop.wl" "$target/"
cat > "$target/kernel.json" << EOF
{
  "argv": ["$python", "$target/kernel.py", "-f", "{connection_file}"],
  "display_name": "Mathematica",
  "language": "wolfram"
}
EOF
echo "Added. Choose \"Mathematica\" as the kernel of a notebook."
