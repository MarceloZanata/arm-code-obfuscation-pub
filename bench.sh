#!/usr/bin/env bash
# bench.sh — Compara tempo de execução e tamanho: limpo vs. ofuscado (ARM64/QEMU)
#
# Uso:
#   ./bench.sh <fonte.c> <entrada.txt|-> [--rodadas N] [--tecnica T] [--anotar fns]
#
#   <entrada.txt|-> : stdin fixo para os programas (ex.: "1000" ou "-")
#   --rodadas N     : repetições para média (padrão 5)
#   --tecnica T     : técnica de obfuscação (padrão flattening)
#   --anotar fns    : funções anotadas (separadas por vírgula)
#
# Exemplo:
#   echo 100000 > /tmp/in.txt
#   ./bench.sh source_code/prime_sum.c /tmp/in.txt --anotar main --tecnica flattening

set -euo pipefail
LD_LIBRARY_PATH="${LD_LIBRARY_PATH:-}"
source "$(dirname "$0")/env.sh" >/dev/null

uso() {
    cat <<FIM
Uso: ./bench.sh <fonte.c> <entrada|-|-> [opções]

Compara versão limpa vs. ofuscada: tamanho, tempo médio no QEMU e correção da saída.

Argumentos:
  fonte.c        arquivo C de origem (nunca é modificado)
  entrada        arquivo com a entrada stdin do programa, ou '-' para stdin vazio

Opções:
  --rodadas N    repetições para a média de tempo (padrão: 5)
  --tecnica T    técnica de obfuscação (padrão: flattening)
                 disponíveis: flattening, mba, split, substitution, strenc()
  --anotar fns   funções anotadas, separadas por vírgula (ex.: main,compute)
  -h, --help     esta ajuda

Exemplos:
  echo 100000 > /tmp/ent.txt
  ./bench.sh source_code/prime_sum.c /tmp/ent.txt --anotar main --tecnica flattening

  printf 'bisbilhotecos\n' > /tmp/ent.txt
  ./bench.sh source_code/auth_check.c /tmp/ent.txt --anotar main --tecnica 'strenc()'
FIM
}

SRC=""; IN=""; RODADAS=5; TECNICA="flattening"; ANOTAR=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        -h|--help)  uso; exit 0 ;;
        --rodadas) RODADAS="${2:?--rodadas exige um número}"; shift 2 ;;
        --tecnica) TECNICA="${2:?--tecnica exige um valor}"; shift 2 ;;
        --anotar)  ANOTAR="${2:?--anotar exige lista de funções}"; shift 2 ;;
        -*)        echo "Opção desconhecida: $1"; uso; exit 1 ;;
        *) if [[ -z "$SRC" ]]; then SRC="$1"; else IN="$1"; fi; shift ;;
    esac
done
if [[ -z "$SRC" ]]; then
    echo "Erro: informe o arquivo fonte C e a entrada." >&2
    echo >&2
    uso >&2
    exit 1
fi
if [[ ! -f "$SRC" ]]; then
    echo "Erro: arquivo não encontrado: $SRC" >&2
    exit 1
fi
IN="${IN:--}"

NOME=$(basename "${SRC%.c}")
DIR="workspace_test/bench_${NOME}"
mkdir -p "$DIR"

# 1. Binário limpo (gcc cross, -O2)
aarch64-linux-gnu-gcc -O2 -static "$SRC" -o "$DIR/${NOME}_limpo"

# 2. Binário ofuscado (pipeline xollvm)
ARGS=("$SRC" "$DIR/${NOME}_obf" --tecnica "$TECNICA")
[[ -n "$ANOTAR" ]] && ARGS+=(--anotar "$ANOTAR")
./obfuscar.sh "${ARGS[@]}" >/dev/null

# 3. Tamanhos
SZ_LIMPO=$(stat -c%s "$DIR/${NOME}_limpo")
SZ_OBF=$(stat -c%s "$DIR/${NOME}_obf")

# 4. Timing (média de $RODADAS execuções no QEMU, stdin fixo)
mede() { # $1 = binário
    local total=0 t0 t1
    for _ in $(seq "$RODADAS"); do
        t0=$(date +%s%N)
        if [[ "$IN" == "-" ]]; then
            qemu-aarch64 "$1" >/dev/null 2>&1 || true
        else
            qemu-aarch64 "$1" < "$IN" >/dev/null 2>&1 || true
        fi
        t1=$(date +%s%N)
        total=$((total + (t1 - t0)))
    done
    echo $((total / RODADAS / 1000000))  # média em ms
}

T_LIMPO=$(mede "$DIR/${NOME}_limpo")
T_OBF=$(mede "$DIR/${NOME}_obf")

# 5. Verificação de correção (saída idêntica?)
if [[ "$IN" == "-" ]]; then
    SAIDA_L=$(qemu-aarch64 "$DIR/${NOME}_limpo" 2>&1 || true)
    SAIDA_O=$(qemu-aarch64 "$DIR/${NOME}_obf" 2>&1 || true)
else
    SAIDA_L=$(qemu-aarch64 "$DIR/${NOME}_limpo" < "$IN" 2>&1 || true)
    SAIDA_O=$(qemu-aarch64 "$DIR/${NOME}_obf" < "$IN" 2>&1 || true)
fi
if [[ "$SAIDA_L" == "$SAIDA_O" ]]; then CORRETO="sim"; else CORRETO="NÃO — verificar!"; fi

echo "=================================================="
echo " Benchmark: $NOME  (técnica: $TECNICA, $RODADAS rodadas)"
echo "--------------------------------------------------"
printf " %-14s %10s %14s\n" "" "tamanho" "tempo médio"
printf " %-14s %8s B %11s ms\n" "limpo" "$SZ_LIMPO" "$T_LIMPO"
printf " %-14s %8s B %11s ms\n" "ofuscado" "$SZ_OBF" "$T_OBF"
if [[ "$T_LIMPO" -gt 0 ]]; then
    printf " overhead tempo: %.1fx | tamanho: %.1fx\n" \
        "$(echo "$T_OBF $T_LIMPO" | awk '{print $1/$2}')" \
        "$(echo "$SZ_OBF $SZ_LIMPO" | awk '{print $1/$2}')"
fi
echo " saída correta: $CORRETO"
echo " binários: $DIR/"
echo "=================================================="
