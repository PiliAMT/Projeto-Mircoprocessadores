# 🎮 HexRush — Projeto Final de Microprocessadores

Jogo de conversão **binário → hexadecimal** em *assembly* **Nios II** para a placa **DE2-115** (Intel/Altera), desenvolvido para a disciplina de Microprocessadores.

* **Professor:** Alexandro Baldassin | **Monitor:** André Pupin
* **Autores:** Pedro Luiz Menezes Magalhães Bastos, Gustavo Abelio e Igor Gonçalves
* **Relatório técnico:** [RELATORIO.md](RELATORIO.md) | **Enunciado:** [projeto-Micro-2026.pdf](projeto-Micro-2026.pdf)

---

## 🕹️ Como o jogo funciona

Um dígito hexadecimal **alvo** (`0` a `F`) surge em `HEX7` e se desloca uma posição para a direita a cada período do temporizador, até `HEX1`. O jogador ajusta as chaves `SW[17:14]`, mostradas continuamente em `HEX0`, para que o valor coincida com o do alvo.

| Situação | O que acontece |
| :--- | :--- |
| **Acerto** — `SW[17:14]` igual ao alvo antes de ele chegar a `HEX0` | Soma pontos, sorteia a próxima rodada e **acelera** o jogo. |
| **Erro** — o alvo alcança `HEX0` sem acerto | Perde 1 das 8 vidas. Sem vidas, a partida termina. |

- **Pontuação:** `posição do alvo × 10`. Acertar com o alvo em `HEX7` vale 70 pontos, e em `HEX1` vale 10. Quanto mais cedo, mais pontos.
- **Aceleração:** o período do temporizador diminui cerca de 3 % a cada acerto, de 1,0 s por posição até o limite de 0,2 s (atingido após 51 acertos).
- **Próximo alvo:** `LEDR` mostra em unário o próximo número, com o valor `n` acendendo `n` LEDs.
- **Vidas:** `LEDG[7:0]` mostra as vidas restantes.
- **Placar:** a pontuação também aparece no LCD da placa (`Pts: N`).

### Controles

| Entrada | Função |
| :--- | :--- |
| `KEY1` | Inicia ou reinicia a partida (a qualquer momento) |
| `KEY2` | Pausa / despausa a partida |
| `SW[17:14]` | Resposta do jogador (`0000` a `1111`) |

---

## 🔌 Mapeamento de periféricos

| Periférico | Função no sistema | Técnica de acesso |
| :--- | :--- | :--- |
| `HEX7`–`HEX1` | Trilha de deslocamento do alvo | Escrita direta (mapeado em memória) |
| `HEX0` | Valor de `SW[17:14]` em hexadecimal | Escrita direta |
| `SW[17:14]` | Entrada binária de 4 bits do jogador | *Polling* no laço principal |
| `LEDR[17:0]` | Próximo alvo em unário, `(1 << n) - 1` | Escrita direta |
| `LEDG[7:0]` | Vidas restantes | Escrita direta |
| `KEY1`, `KEY2` | Iniciar/reiniciar e pausar | Interrupção (IRQ 1, *edge capture*) |
| *Interval Timer* | Cadência do jogo | Interrupção (IRQ 0) |
| JTAG UART | Log de cada rodada e resumo final | *Polling* do `WSPACE` na escrita |
| LCD de caracteres | Pontuação (`Pts: N`) | Escrita direta |

---

## ▶️ Como executar

Requer a placa **DE2-115** e o **Altera Monitor Program**.

1. No Monitor Program, crie um projeto com a arquitetura **Nios II** e o sistema **DE2-115 Computer**, escolhendo **Assembly** como tipo de programa.
2. Adicione os arquivos de [`src/`](src/): `main.s`, `perifericos.s`, `uart.s` e `interrupcoes.s`. O arquivo `constantes.s` é incluído por `.include`.
3. Compile, carregue o programa na placa e execute.
4. Abra o **terminal da JTAG UART** do Monitor Program para acompanhar o log das rodadas.
5. Aperte `KEY1` para começar.

> ⚠️ Mantenha o terminal da JTAG UART aberto durante o jogo. As escritas aguardam espaço no FIFO, então, se ninguém ler a saída, o programa pode ficar esperando.

### Saída no terminal

```text
Rodada 05 | Alvo: C | Resposta: C | ACERTO | Pontos: 50
Rodada 06 | Alvo: 7 | Resposta: 3 | ERRO | Vidas: 2
...
=== FIM DE JOGO === Pontuacao final: 80 | Sequencia: 4A9bC73
```

---

## 🏗️ Arquitetura

### Estrutura do repositório

```text
.
├── README.md                # Este arquivo
├── RELATORIO.md             # Relatório técnico (decisões e dificuldades)
├── projeto-Micro-2026.pdf   # Enunciado do projeto
└── src/
    ├── constantes.s         # Endereços de E/S, máscaras e parâmetros do jogo
    ├── perifericos.s        # Tabela 7-seg e drivers de SW, LEDR, LEDG e HEX
    ├── uart.s               # Driver da JTAG UART e formatação dos logs
    ├── interrupcoes.s       # Tratador de exceções, ISRs e controle do Timer
    └── main.s               # FSM, LFSR, regras do jogo e placar no LCD
```

### Máquina de estados

```mermaid
stateDiagram-v2
    [*] --> IDLE
    IDLE --> JOGANDO: KEY1
    JOGANDO --> PAUSA: KEY2
    PAUSA --> JOGANDO: KEY2
    JOGANDO --> GAMEOVER: vidas = 0
    PAUSA --> JOGANDO: KEY1 (reinicia)
    GAMEOVER --> JOGANDO: KEY1 (nova partida)
    JOGANDO --> JOGANDO: KEY1 (reinicia)
```

| Estado | Comportamento |
| :--- | :--- |
| **IDLE** | Displays apagados, aguardando `KEY1`. |
| **JOGANDO** | O laço principal lê `SW`, redesenha o campo e confere o acerto. A cada tick do *Timer*, o alvo avança uma posição. |
| **PAUSA** | *Timer* parado e campo congelado. `KEY2` retoma de onde parou. |
| **GAMEOVER** | *Timer* parado e displays apagados. Imprime na UART a pontuação final e a sequência de alvos. |

### Interrupções

As ISRs são mínimas: apenas limpam a causa da interrupção e levantam uma *flag* (`flag_tick_timer`, `flag_key1`, `flag_key2`). Todo o processamento, inclusive a escrita na UART, acontece no laço principal. Isso evita bloquear as interrupções e mantém a lógica do jogo em um só lugar.

### Números pseudoaleatórios

Os alvos vêm de um **LFSR de 16 bits** (polinômio x¹⁶ + x¹⁴ + x¹³ + x¹¹ + 1, período máximo). O LFSR avança a cada volta do laço principal, então o estado no momento em que o jogador aperta `KEY1` depende do tempo até esse pressionamento, que funciona como semente.

Mais detalhes sobre essas escolhas estão no [relatório técnico](RELATORIO.md).

---

## 🔢 Tabela de referência — display de 7 segmentos

Lógica ativa em nível alto (`1` = segmento aceso, bit 0 = `a` até bit 6 = `g`). As letras `b` e `d` são minúsculas, para não se confundirem com `8` e `0`.

| Dígito | Código | Dígito | Código | Dígito | Código | Dígito | Código |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **`0`** | `0x3F` | **`4`** | `0x66` | **`8`** | `0x7F` | **`C`** | `0x39` |
| **`1`** | `0x06` | **`5`** | `0x6D` | **`9`** | `0x6F` | **`d`** | `0x5E` |
| **`2`** | `0x5B` | **`6`** | `0x7D` | **`A`** | `0x77` | **`E`** | `0x79` |
| **`3`** | `0x4F` | **`7`** | `0x07` | **`b`** | `0x7C` | **`F`** | `0x71` |

---

## ⚙️ Parâmetros ajustáveis

Todos ficam em [`src/constantes.s`](src/constantes.s):

| Constante | Valor | Significado |
| :--- | :--- | :--- |
| `VIDAS_INICIAIS` | 8 | Vidas no início da partida |
| `PONTOS_ACERTO` | 10 | Pontos por posição restante do alvo |
| `PERIODO_INICIAL` | 50 000 000 | Período inicial do *Timer* (1,0 s a 50 MHz) |
| `PERIODO_MINIMO` | 10 000 000 | Limite de velocidade (0,2 s) |

---

## ✅ Status

O jogo implementa partida, pausa, reinício, aceleração progressiva, vidas, pontuação e log na JTAG UART, e foi executado na placa DE2-115 na última aula, onde funcionou como esperado. O código foi desenvolvido sem acesso à placa e não passou por testes sistemáticos de estresse. Veja as seções 5 e 6 do [relatório](RELATORIO.md) para a validação e as limitações conhecidas.
