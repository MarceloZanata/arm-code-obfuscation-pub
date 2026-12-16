# env.fish — Ambiente do Projeto PUB: Obfuscação em ARM (versão fish shell)
# Uso: source env.fish
#
# Equivalente ao env.sh (bash). Os scripts obfuscar.sh e bench.sh têm shebang
# bash próprio e podem ser executados direto do fish: ./obfuscar.sh ...

set PROJ_DIR (cd (dirname (status filename)) && pwd)

set -gx PATH "$PROJ_DIR/opt/local/usr/bin" "$PROJ_DIR/venv/bin" $PATH
set -gx LD_LIBRARY_PATH "$PROJ_DIR/opt/local/usr/lib" "$PROJ_DIR/opt/local/usr/aarch64-linux-gnu/lib" $LD_LIBRARY_PATH

echo "Ambiente ativado. Ferramentas disponíveis:"
for tool in qemu-aarch64 qemu-arm aarch64-linux-gnu-gcc arm-none-eabi-gcc radare2 rabin2 r2 ghidra
    if command -sq $tool
        printf "  %-25s %s\n" "$tool" (command -s $tool)
    end
end
python3 -c "import angr, capstone, keystone, lief, r2pipe; print('  python RE libs (angr, capstone, keystone, lief, r2pipe): OK')" 2>/dev/null
