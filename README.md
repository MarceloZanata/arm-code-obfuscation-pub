# Projeto PUB: Análise de Técnicas de Obfuscação de Código em Arquiteturas ARM

Configuração e artefatos do projeto de Iniciação Científica (PUB 2025-2026/USP):
**"Análise de Técnicas de Obfuscação de Código em Arquiteturas ARM"** —
Responsável: Profª. Drª. Sarita Mazzini Bruschi (SSC/ICMC/USP).

- Proposta: `Projeto PUB Obfuscacao_ARM.pdf`
- Texto extraído: `projeto_pub.txt` (via `pdftotext`)

---

## 🛠️ Ambiente

Tudo é instalado **em nível de usuário (sem root)** dentro do repositório.
Ative com (bash):

```bash
source env.sh
```

Ou no **fish** (shell padrão deste ambiente):

```fish
source env.fish
```

> Os scripts `obfuscar.sh` e `bench.sh` têm shebang `bash` próprio e rodam
> diretamente de qualquer shell — só o `source` do ambiente precisa da versão
> correta (`.sh` para bash, `.fish` para fish).

| Ferramenta | Uso no projeto | Instalação |
|---|---|---|
| `aarch64-linux-gnu-gcc` (GCC 16.2) | Cross-compilação C/C++ → ARM64 | `opt/local/` (pacotes Arch extraídos) |
| `arm-none-eabi-gcc` | Bare-metal ARM (Thumb/ARM 32 bits) | `opt/local/` |
| `qemu-aarch64` / `qemu-arm` / `qemu-system-arm` | Emulação ARM (execução dos binários) | `opt/local/` |
| `radare2` / `rabin2` / `rasm2` | Engenharia reversa / disassembling | `opt/local/` |
| `clang` / `opt` (LLVM 23, do sistema) | Emissão de IR e aplicação de passes | já instalado |
| `ghidra` (do sistema) | Descompilação/análise estática | já instalado |
| **xollvm** `tools/Obfuscator-linux-x64-llvm23.so` | Plugin LLVM de obfuscação (flattening, MBA, split, strenc, substituição, bogus control flow) — backends X86/AArch64/ARM | release oficial v0.12.0 |
| `venv/` (Python) | `angr`, `capstone`, `keystone`, `lief`, `r2pipe` | `pip install` local |

> **Nota (Tigress):** o download exige registro com aceite de licença
> (gratuita para uso em pesquisa sem fins lucrativos). Pendente de decisão.

---

## 🔁 Pipeline de obfuscação (`obfuscar.sh`)

```bash
source env.sh
./obfuscar.sh arquivo_fonte.c [saida]
```

Etapas: IR LLVM (alvo AArch64) → obfuscação via `opt -passes=obfuscation`
(xollvm, seed determinístico) → recompilação → link estático → validação no QEMU,
com comparação do tamanho do `.text`.

As técnicas são selecionadas por **anotações** no código-fonte:

```c
__attribute__((annotate("flattening")))            // control-flow flattening
__attribute__((annotate("mba")))                   // mixed boolean-arithmetic
__attribute__((annotate("split")))                 // basic block splitting
__attribute__((annotate("substitution")))          // substituição de instruções
__attribute__((annotate("strenc()")))              // criptografia de strings
```

Exemplo validado (Fase 3 do cronograma): `compute()` com flattening foi
ofuscado (IR gerou dispatcher `switch` com estados embaralhados), compilado
para ARM64 e executado corretamente sob `qemu-aarch64`
(`.text`: 228 B → 1376 B, ~6x).

---

## ⏱️ Benchmark (`bench.sh`)

Compila a versão limpa e a ofuscada para ARM64, executa ambas no QEMU
(N rodadas, stdin fixo) e compara **tamanho, tempo médio e correção da saída**:

```bash
echo 100000 > /tmp/entrada.txt
./bench.sh source_code/prime_sum.c /tmp/entrada.txt \
    --anotar main --tecnica flattening --rodadas 5
```

Resultados obtidos (QEMU user-mode, média de 5 execuções):

| Programa | Técnica | Overhead tempo | String-chave oculta |
|---|---|---|---|
| `prime_sum.c` | flattening em `main` | ~1.5x | — |
| `auth_check.c` | `strenc()` em `main` | ~1.1x | ✓ (`bisbilhotecos` some do binário) |

Técnicas disponíveis em `--tecnica`: `flattening`, `mba`, `split`,
`substitution`, `strenc()`. O fonte original **nunca é modificado** —
a cópia anotada é criada em diretório temporário.

---

## 📁 Estrutura

- `projeto_pub.txt` — proposta extraída do PDF
- `env.sh` — ativa o ambiente (PATH/LD_LIBRARY_PATH locais)
- `obfuscar.sh` — pipeline de obfuscação xollvm → ARM64 → QEMU
- `tools/` — plugin de obfuscação (xollvm)
- `opt/local/` — toolchain ARM, QEMU, radare2 (extraídos sem root)
- `venv/` — bibliotecas Python de análise binária
- `source_code/` — programas de teste em C (Fase 2 do projeto)
- `workspace_test/` — artefatos de teste (ignorado pelo git)
- `referencias/` — artigos da taxonomia de Collberg et al. e afins (ignorado)
