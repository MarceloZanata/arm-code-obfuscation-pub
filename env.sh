#!/usr/bin/env bash
# Ambiente do Projeto PUB: Obfuscação em ARM
# Uso: source env.sh
# Instala tudo em nível de usuário (sem root) em ./opt/local

PROJ_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

export PATH="$PROJ_DIR/opt/local/usr/bin:$PROJ_DIR/venv/bin:$PATH"
export LD_LIBRARY_PATH="$PROJ_DIR/opt/local/usr/lib:$PROJ_DIR/opt/local/usr/aarch64-linux-gnu/lib:$LD_LIBRARY_PATH"

echo "Ambiente ativado. Ferramentas disponíveis:"
for tool in qemu-aarch64 qemu-arm aarch64-linux-gnu-gcc arm-none-eabi-gcc radare2 rabin2 r2 ghidra; do
    if command -v "$tool" >/dev/null 2>&1; then
        printf "  %-25s %s\n" "$tool" "$(command -v "$tool")"
    fi
done
python3 -c "import angr, capstone, keystone, lief, r2pipe; print('  python RE libs (angr, capstone, keystone, lief, r2pipe): OK')" 2>/dev/null
