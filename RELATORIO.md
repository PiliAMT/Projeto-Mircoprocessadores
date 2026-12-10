# Relatório Técnico — HexRush

**Disciplina:** Microprocessadores — **Professor:** Alexandro Baldassin | **Monitor:** André Pupin
**Autores:** Pedro Luiz Menezes Magalhães Bastos, Gustavo Abelio e Igor Gonçalves
**Plataforma:** Placa DE2-115 (Intel/Altera), processador Nios II, programa em *assembly* executado pelo Altera Monitor Program.

Este relatório descreve as principais decisões do projeto, as dificuldades encontradas e como foram resolvidas. O código completo está em [`src/`](src/); aqui aparecem apenas os trechos relevantes.

---

## 1. Visão geral

O HexRush é um jogo de conversão binário → hexadecimal. Um dígito hexadecimal (alvo) surge em `HEX7` e se desloca uma posição à direita a cada período do temporizador. O jogador deve colocar `SW[17:14]` com o mesmo valor do alvo antes que ele alcance `HEX0`. Um acerto soma pontos e acelera o jogo. Um erro custa uma das 8 vidas (`LEDG`). Cada rodada é registrada na JTAG UART.

O projeto foi dividido em cinco arquivos:

| Arquivo | Responsabilidade |
| :--- | :--- |
| `constantes.s` | Endereços de E/S, máscaras de IRQ e de botões, vidas, pontuação e períodos do jogo |
| `perifericos.s` | Tabela de 7 segmentos e *drivers* de `SW`, `LEDR`, `LEDG` e `HEX` |
| `uart.s` | Envio de caractere, string, dígito hexadecimal e decimal, e formatação dos logs |
| `interrupcoes.s` | Tratador de exceções, ISRs do *Timer* e dos botões, controle do *Timer* |
| `main.s` | Inicialização, máquina de estados, regras do jogo, LFSR e placar no LCD |

Todas as constantes de ajuste (períodos, pontuação, vidas, endereços) ficam em `constantes.s`, o que permite alterar a dificuldade em um único lugar.

---

## 2. Arquitetura

### 2.1 Máquina de estados

A variável `estado_jogo` assume um de quatro valores: `0` = IDLE, `1` = JOGANDO, `2` = PAUSA, `3` = GAMEOVER.

| De | Evento | Para |
| :--- | :--- | :--- |
| IDLE, PAUSA, GAMEOVER ou JOGANDO | `KEY1` | JOGANDO (partida nova) |
| JOGANDO | `KEY2` | PAUSA |
| PAUSA | `KEY2` | JOGANDO |
| JOGANDO | vidas chegam a zero | GAMEOVER |

`KEY2` é ignorado em IDLE e em GAMEOVER, pois não há partida em andamento.

### 2.2 Fluxo de execução

O programa tem dois contextos: o laço principal e as ISRs. As ISRs apenas registram que algo aconteceu, e o laço principal faz todo o processamento.

```
   Hardware ──IRQ──▶ ISR (curta) ──▶ flag_tick_timer / flag_key1 / flag_key2
                                                │
   loop_principal ◀──────── consome as flags ◀──┘
        │
        ├─ gira o LFSR
        ├─ trata KEY1 / KEY2
        └─ se JOGANDO: lê SW, redesenha HEX, confere acerto, avança o alvo no tick
```

### 2.3 Convenção de registradores

Os parâmetros são passados em `r4`–`r7` e o retorno vem em `r2`. Os registradores `r8`–`r15` são temporários da sub-rotina que os usa. Os registradores `r16` em diante são preservados na pilha por quem os utiliza, o que ocorre em `uart.s` e em `atualiza_campo_hex`. O `sp` é inicializado em `0x03FFFFFC`. Com interfaces fixas, cada módulo pode ser desenvolvido e testado em separado, como sugere o enunciado.

---

## 3. Decisões técnicas

### 3.1 Interrupção versus *polling*

| Periférico | Técnica | Justificativa |
| :--- | :--- | :--- |
| *Timer* | Interrupção | Dá a cadência do jogo com precisão e sem *busy waiting*. O laço principal fica livre para ler as chaves e atualizar os displays enquanto o tempo corre. |
| `KEY1`, `KEY2` | Interrupção (*edge capture*) | Os pressionamentos são eventos curtos e esporádicos. O registrador de captura de borda guarda o evento mesmo que o laço esteja ocupado, então nenhum clique é perdido. |
| `SW[17:14]` | *Polling* no laço principal | É um valor contínuo que precisa aparecer em `HEX0` e ser comparado ao alvo. Ler a cada volta do laço dá latência de microssegundos, e uma interrupção não traria vantagem. |
| JTAG UART | *Polling* do `WSPACE` na escrita | É só saída e roda no laço principal, nunca dentro de ISR. Consultar o espaço livre no FIFO antes de escrever é simples e suficiente. |
| `HEX`, `LEDR`, `LEDG`, LCD | Escrita direta | São periféricos de saída mapeados em memória. |

### 3.2 ISRs curtas com *flags*

As ISRs não fazem nada além de limpar a causa da interrupção e levantar uma *flag*:

```asm
isr_timer:
    movia r8, TIMER_BASE
    stwio r0, 0(r8)             /* limpa TO */
    movia r8, flag_tick_timer
    movi  r9, 1
    stw   r9, 0(r8)
    ret
```

A escrita na UART é lenta, porque espera o FIFO, e o desenho dos displays depende do estado do jogo. Fazer isso dentro da interrupção deixaria o sistema surdo a novos eventos por muito tempo. Com as *flags*, o laço principal consome cada evento no momento adequado, e a lógica do jogo fica toda em um só lugar.

O tratador em `.exceptions` salva na pilha os registradores que usa, além de `et`, `estatus` e `ea`. Para interrupções de hardware, ele decrementa `ea` em 4 para que a instrução interrompida seja reexecutada no retorno, e só então chama a ISR correspondente ao bit de `ipending`.

### 3.3 Geração de números pseudoaleatórios (LFSR)

Usamos um LFSR de 16 bits na configuração de Fibonacci, com *taps* nos bits 0, 2, 3 e 5, o que corresponde ao polinômio x¹⁶ + x¹⁴ + x¹³ + x¹¹ + 1. Esse polinômio tem período máximo (65 535 estados). O alvo é o nibble menos significativo do estado, ou seja, um valor de 0 a 15.

```asm
andi  r10, r9, 1          /* bit 0  */
srli  r11, r9, 2          /* bit 2  */  ... xor
srli  r11, r9, 3          /* bit 3  */  ... xor
srli  r11, r9, 5          /* bit 5  */  ... xor
srli  r9, r9, 1           /* desloca; o bit de realimentação entra no bit 15 */
```

**Por que um LFSR?** O Nios II não tem gerador aleatório em hardware, e o LFSR custa só algumas instruções de deslocamento e XOR, sem multiplicação nem divisão.

**Semente.** O estado inicial é `0xACE1`, diferente de zero (o zero travaria o LFSR). Além disso, o laço principal avança o LFSR a cada volta, inclusive em IDLE. Assim o estado no instante em que o jogador aperta `KEY1` depende do tempo que ele levou para apertar, e o resultado equivale a usar esse tempo como semente, como sugere o planejamento do projeto. Cada partida começa, portanto, com uma sequência diferente.

### 3.4 Temporização e aceleração

O *Timer* é programado em modo contínuo e com interrupção. O período é um valor de 32 bits, em ciclos do *clock* de 50 MHz, dividido entre `PeriodL` e `PeriodH`:

| Constante | Valor | Equivale a |
| :--- | :--- | :--- |
| `PERIODO_INICIAL` | 50 000 000 | 1,0 s por posição |
| `PERIODO_MINIMO` | 10 000 000 | 0,2 s por posição |

A cada acerto o período diminui de 1/32 (cerca de 3,1 %), calculado com um deslocamento à direita, sem divisão:

```asm
srli  r10, r9, 5          /* r10 = periodo / 32 */
sub   r9, r9, r10         /* periodo -= periodo / 32 */
```

Com essa taxa, o período mínimo de 0,2 s é atingido depois de 51 acertos seguidos. O enunciado cita 10 % por rodada como exemplo. Optamos por um aumento mais suave: com 10 % o limite de 0,2 s seria atingido em cerca de 15 rodadas, e com 1/32 a velocidade cresce de forma mais gradual e a partida dura mais.

**Pausa.** Pausar usa o bit STOP do *Timer*, e despausar usa START. Como o contador é só interrompido, a posição dentro do período atual é mantida e o jogador não ganha nem perde tempo ao pausar. A cada nova rodada o *Timer* é reprogramado com o período vigente.

### 3.5 Pontuação e vidas

O jogador começa com 8 vidas, mostradas em `LEDG` como `(1 << vidas) - 1`. Cada acerto vale `posição do alvo × 10` pontos, onde a posição é 7 em `HEX7` e 1 em `HEX1`. A resposta rápida rende mais, de 70 pontos até 10, o que premia a agilidade. A pontuação aparece também no LCD da placa, além do log na UART.

### 3.6 Exibição

- **`HEX`**: só o alvo (na posição atual) e o valor do jogador (em `HEX0`) ficam acesos. Os demais ficam apagados, o que deixa o campo de jogo fácil de ler. Os segmentos seguem a Tabela 2 do enunciado, com `b` e `d` em minúsculas.
- **`LEDR`**: o próximo alvo `n` é mostrado em unário. A máscara `(1 << n) - 1` acende `n` LEDs.
- **UART**: cada rodada gera uma linha no formato do enunciado, e o fim de jogo imprime a pontuação final e a sequência de alvos:

```
Rodada 05 | Alvo: C | Resposta: C | ACERTO | Pontos: 50
Rodada 06 | Alvo: 7 | Resposta: 3 | ERRO | Vidas: 2
=== FIM DE JOGO === Pontuacao final: 80 | Sequencia: 4A9bC73
```

A sequência vem de `historico_alvos`, um vetor de bytes preenchido a cada rodada.

---

## 4. Dificuldades e soluções

1. **Desenvolver sem a placa.** Foi a maior dificuldade do projeto. O código foi escrito em casa, sem acesso à placa, e só era possível ver se funcionava quando levado para a aula. Como o programa roda direto no hardware, um erro de temporização ou de interrupção só aparece nos displays, nos LEDs ou no terminal da UART, então não dava para validar cada alteração na hora. Cada versão precisava ser escrita com cuidado, na expectativa de que rodasse corretamente na aula. Na última aula o código foi executado na placa e funcionou (veja a seção 5).
2. **Fazer o código certinho.** Em *assembly*, pequenos detalhes (registradores, pilha, endereço de retorno das interrupções, formato dos logs) quebram o programa inteiro. Para ajudar nessa parte do desenvolvimento, o grupo utilizou um LLM (modelo de linguagem) como apoio.
3. **ISRs longas.** Tratar tudo dentro da IRQ tornaria a ISR longa, porque a UART precisa esperar o FIFO e a regra do jogo depende do estado. A solução foi o padrão de *flags* da seção 3.2, que mantém as ISRs mínimas e concentra a lógica no laço principal.
4. **Retorno correto da exceção.** No Nios II, o endereço em `ea` aponta para a instrução seguinte à interrompida, então o tratador precisa subtrair 4 para reexecutá-la. Além disso, os registradores `estatus`, `ea` e `ra` têm de ser salvos na pilha, porque o tratador usa `call`.
5. **Impressão de números decimais.** Os números são separados por divisão por 10 (`divu`), e os dígitos saem em ordem inversa, então são empilhados e impressos de trás para frente. Os valores menores que 10 precisavam ser mostrados com dois dígitos (`Rodada 01`). Um *bug* nessa rotina foi corrigido no último *commit* do projeto.
6. **Pausa sem perder a contagem.** Reprogramar o *Timer* ao despausar reiniciaria o período. Por isso a pausa usa apenas STOP e START.
7. **Ritmo da dificuldade.** A aceleração foi suavizada em relação ao exemplo do enunciado, para que a partida dure mais rodadas antes de chegar à velocidade máxima (seção 3.4).

---

## 5. Validação

O código foi desenvolvido em casa, sem acesso à placa, e executado na placa DE2-115 na última aula. O jogo funcionou como esperado e foi jogado, inclusive com o professor. Como o acesso à placa se limitou a essa aula, não foi feita uma bateria sistemática de testes de estresse. Situações como partidas longas, muitas pausas seguidas, troca rápida de chaves e os limites de temporização não foram verificadas de forma sistemática.

---

## 6. Limitações conhecidas

- O histórico guarda os alvos das **256 primeiras rodadas**. Partidas com mais de 256 rodadas não são cobertas por esse vetor.
- A escrita na JTAG UART espera espaço no FIFO. Com o jogo rodando **sem o terminal da UART aberto** no Monitor Program, o FIFO pode encher e o programa fica aguardando a leitura.
- `HEX0` mostra o valor das chaves apenas durante o estado JOGANDO. Em IDLE e GAMEOVER os displays ficam apagados, e em PAUSA ficam congelados.

---

## 7. Conclusão

O projeto implementa as regras do enunciado: controle por `KEY1` e `KEY2`, campo de jogo nos displays, `LEDR` em unário, `LEDG` com as vidas, aceleração progressiva e log completo na JTAG UART. A divisão em módulos, o uso de interrupções para tudo o que é temporal ou esporádico e a política de ISRs curtas deixaram o código organizado e fácil de ajustar, já que os parâmetros do jogo estão concentrados em `constantes.s`.
