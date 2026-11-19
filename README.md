# 🎮 HexRush — Projeto Final de Microprocessadores

Implementação do jogo de conversão **Binário $\rightarrow$ Hexadecimal** para placa de desenvolvimento FPGA (Altera/Intel), desenvolvido para a disciplina de Microprocessadores.

* **Professor:** Alexandro Baldassin | **Monitor:** André Pupin
* **Início:** 19/11 | **Entrega Final:** 09/12 (20 dias / 3 Sprints)

---

## 📋 Visão Geral do Jogo

Um dígito hexadecimal alvo (`0` a `F`) surge no display `HEX7` e se desloca para a direita até `HEX1` em intervalos regulares. O jogador deve ajustar rapidamente as chaves `SW[17:14]` (exibidas continuamente em `HEX0`) para corresponder ao valor do alvo antes que ele atinja `HEX0`.

### Mapeamento de Periféricos

| Periférico | Função no Sistema | Técnica de Acesso |
| :--- | :--- | :--- |
| **`HEX7` – `HEX1`** | Trilha de deslocamento do número-alvo (`0` a `F`). | Escrita direta (Mapeado em memória) |
| **`HEX0`** | Exibe continuamente o valor hexadecimal de `SW[17:14]`. | Escrita direta |
| **`SW[17:14]`** | Entrada binária de 4 bits do jogador (`0000` a `1111`). | *Polling* no laço principal |
| **`LEDR[17:0]`** | Indica em **unário** o próximo alvo (valor $n$ acende $n$ LEDs). | Escrita direta (`(1 << n) - 1`) |
| **`LEDG[7:0]`** | Indica as vidas restantes do jogador (máx. 8 vidas). | Escrita direta |
| **`KEY1`** | Inicia ou reinicia a partida. | Interrupção (IRQ) |
| **`KEY2`** | Pausa ou despausa a partida em andamento. | Interrupção (IRQ) |
| **JTAG UART** | Exibe log de cada rodada e resumo final no terminal do Monitor Program. | *Polling* (escrita no FIFO TX) |

---

## 📅 Cronograma e Checklist Passo a Passo

### 🟢 Sprint 1: Arquitetura e Drivers Isolados (19/11 a 25/11)
*Objetivo: Configurar o ambiente, definir interfaces e validar cada periférico individualmente.*

- [ ] **Passo 1.1:** Criar estrutura modular de arquivos no repositório e definir todas as constantes (endereços base, máscaras, códigos de 7 segmentos).
- [ ] **Passo 1.2:** Implementar e testar tabela de conversão de 7 segmentos (`0` a `F`, atentando para `b` e `d` minúsculos).
- [ ] **Passo 1.3:** Validar leitura de `SW[17:14]` refletindo instantaneamente em `HEX0`.
- [ ] **Passo 1.4:** Validar escrita em `LEDR[17:0]` (modo unário) e `LEDG[7:0]` (contador de vidas).
- [ ] **Passo 1.5:** Configurar e testar saída de caracteres e strings na **JTAG UART** (usar como ferramenta de *debug* desde cedo).
- [ ] **Passo 1.6:** Configurar **Timer** com interrupção periódica (ex: piscar um LED a cada 1s) e interrupções dos botões **`KEY1`** e **`KEY2`**.

### 🟡 Sprint 2: Core do Jogo e Máquina de Estados (26/11 a 02/12)
*Objetivo: Integrar os módulos na Máquina de Estados (FSM) e fazer o jogo funcionar de ponta a ponta.*

- [ ] **Passo 2.1:** Implementar o gerador de números pseudoaleatórios (**LFSR**) utilizando o tempo até o primeiro pressionamento de `KEY1` como semente (*seed*).
- [ ] **Passo 2.2:** Implementar a FSM principal com os 4 estados (`IDLE`, `JOGANDO`, `PAUSA`, `GAMEOVER`).
- [ ] **Passo 2.3:** Conectar a interrupção do Timer ao deslocamento do alvo (`HEX7` $\rightarrow$ `HEX6` $\rightarrow \dots \rightarrow$ `HEX1`).
- [ ] **Passo 2.4:** Implementar lógica de **Acerto** (`SW[17:14] == alvo_atual` antes de chegar em `HEX0`): soma pontos, atualiza alvos e reinicia posição em `HEX7`.
- [ ] **Passo 2.5:** Implementar lógica de **Erro** (Timer expira com alvo em `HEX1`): decrementa `LEDG`, verifica Game Over (`vidas == 0`) ou inicia nova rodada.
- [ ] **Passo 2.6:** Validar controles de pausa (`KEY2`) e reinício imediato (`KEY1`) durante uma partida ativa.

### 🔴 Sprint 3: Dificuldade, Logs UART e Relatório (03/12 a 09/12)
*Objetivo: Refinar a jogabilidade, formatar saídas e redigir a documentação final.*

- [ ] **Passo 3.1:** Implementar aceleração progressiva: reduzir o período do Timer a cada acerto (ex: $-10\%$ por rodada, respeitando um limite mínimo jogável de $\approx 150\text{ ms}$).
- [ ] **Passo 3.2:** Formatar mensagens da **JTAG UART** ao final de cada rodada (`Rodada XX | Alvo: Y | Resposta: Z | ACERTO/ERRO | Pontos/Vidas`).
- [ ] **Passo 3.3:** Implementar armazenamento do histórico de alvos da partida e impressão da mensagem de `=== FIM DE JOGO ===`.
- [ ] **Passo 3.4:** Realizar testes de estresse (bordas de temporização, troca rápida de switches, múltiplas pausas).
- [ ] **Passo 3.5:** Escrever o relatório final em Markdown (`RELATORIO.md`) justificando decisões técnicas (interrupções vs. polling, PRNG, temporização) e dificuldades superadas.

---

## 🏗️ Arquitetura do Projeto

### Estrutura de Diretórios Sugerida
```text
/
├── README.md           # Este guia de planejamento e acompanhamento
├── RELATORIO.md        # Relatório técnico final (entregável)
└── src/
    ├── constantes.s    # Endereços de E/S, máscaras e tabela 7-segmentos
    ├── perifericos.s   # Sub-rotinas de controle de HEX, SW, LEDR e LEDG
    ├── uart.s          # Drivers de transmissão serial e formatação de texto
    ├── interrupcoes.s  # Configuração de IRQ e ISRs (Timer e Pushbuttons)
    └── main.s          # Máquina de estados principal, LFSR e regras do jogo
```

### Máquina de Estados (FSM)

1. **`ESTADO_IDLE`:** Aguarda o jogador pressionar `KEY1`. Displays limpos ou em tela de espera.
2. **`ESTADO_JOGANDO`:**
   * Loop principal atualiza `HEX0` com `SW[17:14]` e verifica condição de acerto.
   * Interrupção do Timer avança o alvo para a direita; se passar de `HEX1`, contabiliza erro.
   * `KEY2` transita para `ESTADO_PAUSA` (congela o Timer).
3. **`ESTADO_PAUSA`:** Interrupção do Timer suspensa. `KEY2` retoma `ESTADO_JOGANDO`; `KEY1` reinicia para `ESTADO_IDLE`/`ESTADO_JOGANDO`.
4. **`ESTADO_GAMEOVER`:** Exibe pontuação final e sequência completa na JTAG UART. Aguarda `KEY1` para nova partida.

---

## 🔢 Tabela de Referência — Display 7 Segmentos

Lógica ativa em nível alto (`1` = segmento aceso, bit 0 = `a` até bit 6 = `g`):

| Dígito | Código Hex | Dígito | Código Hex | Dígito | Código Hex | Dígito | Código Hex |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **`0`** | `0x3F` | **`4`** | `0x66` | **`8`** | `0x7F` | **`C`** | `0x39` |
| **`1`** | `0x06` | **`5`** | `0x6D` | **`9`** | `0x6F` | **`d`** | `0x5E` |
| **`2`** | `0x5B` | **`6`** | `0x7D` | **`A`** | `0x77` | **`E`** | `0x79` |
| **`3`** | `0x4F` | **`7`** | `0x07` | **`b`** | `0x7C` | **`F`** | `0x71` |

---

## 💡 Boas Práticas Acordadas pelo Grupo

* **Commits pequenos e frequentes:** Sempre testar um módulo isoladamente antes de fazer *merge* na branch principal.
* **ISRs curtas:** Nas rotinas de interrupção, salvar e restaurar todos os registradores utilizados na pilha (`sp`) e apenas atualizar *flags* ou contadores, deixando o processamento pesado (como escrita na UART) para o laço principal.
* **Sem *Busy Waiting*:** Toda temporização de jogo deve ser controlada pelo Timer do sistema, nunca por laços vazios de atraso.