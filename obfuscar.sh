#!/usr/bin/env bash
# obfuscar.sh — Pipeline de obfuscação xollvm para alvos ARM (AArch64/ARM32)
#
# Uso:
#   ./obfuscar.sh <fonte.c> <saida> [--anotar funcao1,funcao2,...]
#
#   --anotar: aplica annotate("<TECNICA>") nas funções listadas
#             (técnica padrão: flattening; ex.: --anotar main --tecnica mba)
#
# Fluxo:
#   1. clang emite IR LLVM alvo AArch64 (com sysroot do toolchain cross)
#   2. opt aplica o pass de obfuscação (xollvm: flattening, mba, split,
#      strenc, substitution, bogus control flow...) guiado por anotações
#      __attribute__((annotate("..."))) no código-fonte
#   3. clang recompila o IR ofuscado para objeto AArch64
#   4. aarch64-linux-gnu-gcc linka estaticamente
#
# Anotações disponíveis (xollvm v0.12):
#   annotate("flattening")            — control-flow flattening
#   annotate("mba")                   — mixed boolean-arithmetic
#   annotate("split")                 — basic block splitting
#   annotate("substitution")          — substituição de instruções
#   annotate("strenc()")              — criptografia de strings
#
# Requer: source env.sh antes.

set -euo pipefail
LD_LIBRARY_PATH="${LD_LIBRARY_PATH:-}"
source "$(dirname "$0")/env.sh" >/dev/null

PLUGIN="$(dirname "$0")/tools/Obfuscator-linux-x64-llvm23.so"
SYSROOT="$(dirname "$0")/opt/local/usr"
SEED=42
TECNICA="flattening"

uso() {
    cat <<FIM
Uso: ./obfuscar.sh <fonte.c> [saida] [opções]

Argumentos:
  fonte.c            arquivo C de origem (seu código, nunca é modificado)
  saida              binário ARM64 de saída (padrão: <fonte>_obf_arm64)

Opções:
  --anotar fn1,fn2   anota as funções listadas com a técnica escolhida
  --tecnica T        técnica de obfuscação (padrão: flattening)
                     disponíveis: flattening, mba, split, substitution, strenc()
  --seed N           seed determinística (padrão: 42)
  -h, --help         esta ajuda

Exemplos:
  ./obfuscar.sh source_code/prime_sum.c bin --anotar main --tecnica flattening
  ./obfuscar.sh source_code/auth_check.c bin --anotar main --tecnica 'strenc()'

Depois teste o resultado:  echo entrada | qemu-aarch64 bin
FIM
}

SRC=""; OUT=""
ANOTAR=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        -h|--help)  uso; exit 0 ;;
        --anotar)  ANOTAR="${2:?--anotar exige lista de funções}"; shift 2 ;;
        --tecnica) TECNICA="${2:?--tecnica exige um valor}"; shift 2 ;;
        --seed)    SEED="${2:?--seed exige um valor}"; shift 2 ;;
        -*)        echo "Opção desconhecida: $1"; uso; exit 1 ;;
        *) if [[ -z "$SRC" ]]; then SRC="$1"; else OUT="$1"; fi; shift ;;
    esac
done
if [[ -z "$SRC" ]]; then
    echo "Erro: informe o arquivo fonte C." >&2
    echo >&2
    uso >&2
    exit 1
fi
if [[ ! -f "$SRC" ]]; then
    echo "Erro: arquivo não encontrado: $SRC" >&2
    exit 1
fi
OUT="${OUT:-${SRC%.c}_obf_arm64}"

BASE="$(mktemp -d)"
trap 'rm -rf "$BASE"' EXIT

# Se --anotar foi dado e o fonte não tem anotações, cria cópia anotada
FONTE="$SRC"
if [[ -n "$ANOTAR" ]] && ! grep -q 'annotate(' "$SRC"; then
    FONTE="$BASE/annotated.c"
    cp "$SRC" "$FONTE"
    IFS=',' read -ra FNS <<< "$ANOTAR"
    for fn in "${FNS[@]}"; do
        fn="${fn// /}"
        # insere anotação antes da definição da função (linha que termina com '{' ou 'fn(')
        sed -i "s/^\([a-zA-Z_][a-zA-Z0-9_ *]*\)\b\($fn\)(/__attribute__((annotate(\"$TECNICA\")))\n\1\2(/" "$FONTE"
    done
    echo "[i] Cópia anotada criada ($TECNICA em: $ANOTAR) — original intacto."
fi

echo "[1/4] Emitindo IR LLVM (alvo AArch64) de $FONTE ..."
clang --target=aarch64-linux-gnu --sysroot="$SYSROOT" -S -emit-llvm -O2 \
    "$FONTE" -o "$BASE/input.ll"

echo "[2/4] Aplicando obfuscação (xollvm, seed=$SEED) ..."
if grep -q 'annotate(' "$FONTE"; then
    opt -load-pass-plugin="$PLUGIN" -passes=obfuscation \
        "$BASE/input.ll" -S -o "$BASE/obf.ll" \
        -obf-seed="$SEED" -obf-deterministic
else
    echo "    AVISO: nenhuma annotate() no fonte; nada será ofuscado."
    echo "    Dica: ./obfuscar.sh src.c out --anotar main,compute --tecnica flattening"
    cp "$BASE/input.ll" "$BASE/obf.ll"
fi

echo "[3/4] Compilando e linkando binário estático ARM64 ..."
clang --target=aarch64-linux-gnu -O2 -c "$BASE/obf.ll" -o "$BASE/obf.o"
aarch64-linux-gnu-gcc -static "$BASE/obf.o" -o "$OUT"

echo "[4/4] Métricas:"
clang --target=aarch64-linux-gnu --sysroot="$SYSROOT" -S -emit-llvm -O2 \
    "$SRC" -o "$BASE/clean.ll" 2>/dev/null
clang --target=aarch64-linux-gnu -O2 -c "$BASE/clean.ll" -o "$BASE/clean.o" 2>/dev/null || true
T_ORIG=$(aarch64-linux-gnu-size "$BASE/clean.o" 2>/dev/null | tail -1 | awk '{print $1}')
T_OBF=$(aarch64-linux-gnu-size "$BASE/obf.o" | tail -1 | awk '{print $1}')
echo "    .text: limpo=${T_ORIG:-?}B  ofuscado=${T_OBF}B"
echo "    Binário: $OUT"
echo "    Teste: echo entrada | qemu-aarch64 $OUT"
