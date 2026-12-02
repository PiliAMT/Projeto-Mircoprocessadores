/* ============================================================================
 * main.s - Ponto de entrada, PRNG (LFSR) e Máquina de Estados do HexRush
 * ============================================================================ */
.include "constantes.s"

.global _start
.global sorteia_proximo_alvo

/* Variáveis globais de estado do jogo (acessíveis por uart.s e interrupcoes.s) */
.global estado_jogo
.global vidas_restantes
.global pontuacao
.global rodada_atual
.global alvo_atual
.global prox_alvo
.global pos_alvo

.data
.align 2
lfsr_seed:       .word 0xACE1   /* Semente inicial diferente de zero */
estado_jogo:     .word 0        /* 0=IDLE, 1=JOGANDO, 2=PAUSA, 3=GAMEOVER */
vidas_restantes: .word 0
pontuacao:       .word 0
rodada_atual:    .word 0
alvo_atual:      .word 0
prox_alvo:       .word 0
pos_alvo:        .word 7        /* Posição inicial do alvo em HEX7 */
periodo_atual:   .word PERIODO_INICIAL

/* Buffer para armazenar a sequência de até 256 alvos jogados (log de Game Over) */
historico_alvos: .space 256

.text
_start:
    /* Inicializa Stack Pointer */
    movia sp, 0x03FFFFFC

    /* Limpa periféricos e configura interrupções */
    call  timer_para
    call  apaga_todos_hex
    mov   r4, r0
    call  atualiza_ledr_unario
    mov   r4, r0
    call  atualiza_ledg_vidas
    call  configura_interrupcoes

/* ============================================================================
 * Loop Principal da Máquina de Estados (FSM)
 * ============================================================================ */
loop_principal:
    /* Gira o LFSR continuamente para entropia baseada no tempo de reação */
    call  sorteia_proximo_alvo

    /* 1. Verifica botão KEY1 (Iniciar ou Reiniciar a qualquer momento) */
    movia r8, flag_key1
    ldw   r9, 0(r8)
    beq   r9, r0, verifica_key2
    stw   r0, 0(r8)             /* Consome flag */
    call  inicia_nova_partida
    br    loop_principal

verifica_key2:
    /* 2. Verifica botão KEY2 (Pausar / Despausar) */
    movia r8, flag_key2
    ldw   r9, 0(r8)
    beq   r9, r0, despacha_estado
    stw   r0, 0(r8)             /* Consome flag */
    call  alterna_pausa

despacha_estado:
    movia r8, estado_jogo
    ldw   r9, 0(r8)

    movi  r10, 1
    beq   r9, r10, executa_estado_jogando
    br    loop_principal        /* Em IDLE (0), PAUSA (2) ou GAMEOVER (3), apenas aguarda botões */

/* ----------------------------------------------------------------------------
 * Estado JOGANDO (estado_jogo == 1)
 * ---------------------------------------------------------------------------- */
executa_estado_jogando:
    /* Lê continuamente SW[17:14] e atualiza os displays HEX7..HEX0 */
    call  le_switches
    mov   r16, r2               /* r16 = resposta atual do jogador */

    mov   r4, r16               /* Jogador em HEX0 */
    movia r8, alvo_atual
    ldw   r5, 0(r8)             /* Alvo atual */
    movia r8, pos_alvo
    ldw   r6, 0(r8)             /* Posição do alvo (7..1) */
    call  atualiza_campo_hex

    /* Verifica se o jogador acertou o alvo antes dele alcançar HEX0 */
    movia r8, alvo_atual
    ldw   r9, 0(r8)
    beq   r16, r9, processa_acerto

    /* Verifica se o Timer disparou um passo de deslocamento */
    movia r8, flag_tick_timer
    ldw   r9, 0(r8)
    beq   r9, r0, loop_principal
    stw   r0, 0(r8)             /* Consome tick do timer */

    /* Decrementa posição do alvo (HEX7 -> HEX6 -> ... -> HEX1 -> 0=Erro) */
    movia r8, pos_alvo
    ldw   r9, 0(r8)
    subi  r9, r9, 1
    stw   r9, 0(r8)

    /* Se pos_alvo chegou a 0 (alcançou HEX0 sem acerto), jogador errou */
    beq   r9, r0, processa_erro
    br    loop_principal

/* ----------------------------------------------------------------------------
 * Lógica de ACERTO
 * ---------------------------------------------------------------------------- */
processa_acerto:
    /* Soma pontos */
    movia r8, pontuacao
    ldw   r9, 0(r8)
    movia r10, pos_alvo
    ldw   r10, 0(r10)
    muli  r10, r10, PONTOS_ACERTO
    add   r9, r9, r10
    stw   r9, 0(r8)
    call  lcd_mostra_pontos

    /* Envia log de ACERTO pela JTAG UART */
    movia r8, rodada_atual
    ldw   r4, 0(r8)
    movia r8, alvo_atual
    ldw   r5, 0(r8)
    mov   r6, r16               /* Resposta do jogador */
    movi  r7, 1                 /* 1 = ACERTO */
    call  uart_log_rodada

    /* Reduz o período do Timer em 10% (periodo = periodo * 9 / 10) até PERIODO_MINIMO */
    movia r8, periodo_atual
    ldw   r9, 0(r8)
    srli  r10, r9, 5
    sub   r9, r9, r10

    movia r10, PERIODO_MINIMO
    bge   r9, r10, salva_novo_periodo
    mov   r9, r10
salva_novo_periodo:
    stw   r9, 0(r8)

    /* Prepara próxima rodada */
    call  avanca_para_proxima_rodada
    br    loop_principal

/* ----------------------------------------------------------------------------
 * Lógica de ERRO
 * ---------------------------------------------------------------------------- */
processa_erro:
    /* Decrementa 1 vida e atualiza LEDG */
    movia r8, vidas_restantes
    ldw   r9, 0(r8)
    subi  r9, r9, 1
    stw   r9, 0(r8)

    mov   r4, r9
    call  atualiza_ledg_vidas

    /* Envia log de ERRO pela JTAG UART */
    movia r8, rodada_atual
    ldw   r4, 0(r8)
    movia r8, alvo_atual
    ldw   r5, 0(r8)
    call  le_switches
    mov   r6, r2                /* Resposta atual nos switches */
    movi  r7, 0                 /* 0 = ERRO */
    call  uart_log_rodada

    /* Verifica se acabaram as vidas */
    movia r8, vidas_restantes
    ldw   r9, 0(r8)
    beq   r9, r0, processa_gameover

    /* Ainda tem vidas: avança para a próxima rodada */
    call  avanca_para_proxima_rodada
    br    loop_principal

/* ----------------------------------------------------------------------------
 * Lógica de FIM DE JOGO (Game Over)
 * ---------------------------------------------------------------------------- */
processa_gameover:
    call  timer_para
    call  apaga_todos_hex

    movia r8, estado_jogo
    movi  r9, 3                 /* ESTADO_GAMEOVER */
    stw   r9, 0(r8)

    movia r4, historico_alvos
    movia r8, rodada_atual
    ldw   r5, 0(r8)
    call  uart_log_gameover
    br    loop_principal

/* ----------------------------------------------------------------------------
 * Sub-rotinas auxiliares da Máquina de Estados
 * ---------------------------------------------------------------------------- */
inicia_nova_partida:
    subi  sp, sp, 4
    stw   ra, 0(sp)

    /* Reseta variáveis */
    movia r8, vidas_restantes
    movi  r9, VIDAS_INICIAIS
    stw   r9, 0(r8)
    mov   r4, r9
    call  atualiza_ledg_vidas

    movia r8, pontuacao
    stw   r0, 0(r8)
    call  lcd_mostra_pontos

    movia r8, rodada_atual
    stw   r0, 0(r8)

    movia r8, periodo_atual
    movia r9, PERIODO_INICIAL
    stw   r9, 0(r8)

    /* Sorteia o primeiro 'prox_alvo' antes de chamar avanca_para_proxima_rodada */
    call  sorteia_proximo_alvo
    movia r8, prox_alvo
    stw   r2, 0(r8)

    movia r8, estado_jogo
    movi  r9, 1                 /* ESTADO_JOGANDO */
    stw   r9, 0(r8)

    call  avanca_para_proxima_rodada

    ldw   ra, 0(sp)
    addi  sp, sp, 4
    ret

avanca_para_proxima_rodada:
    subi  sp, sp, 4
    stw   ra, 0(sp)

    /* Incrementa rodada */
    movia r8, rodada_atual
    ldw   r9, 0(r8)
    addi  r9, r9, 1
    stw   r9, 0(r8)

    /* Promove prox_alvo para alvo_atual */
    movia r8, prox_alvo
    ldw   r10, 0(r8)
    movia r8, alvo_atual
    stw   r10, 0(r8)

    /* Grava alvo_atual no vetor historico_alvos[rodada - 1] */
    subi  r11, r9, 1
    andi  r11, r11, 0xFF        /* Evita estourar buffer de 256 bytes */
    movia r8, historico_alvos
    add   r8, r8, r11
    stb   r10, 0(r8)

    /* Sorteia novo prox_alvo e exibe em LEDR (unário) */
    call  sorteia_proximo_alvo
    movia r8, prox_alvo
    stw   r2, 0(r8)
    mov   r4, r2
    call  atualiza_ledr_unario

    /* Reseta posição do alvo para HEX7 e reinicia o Timer com periodo_atual */
    movia r8, pos_alvo
    movi  r9, 7
    stw   r9, 0(r8)

    movia r8, flag_tick_timer
    stw   r0, 0(r8)

    movia r8, periodo_atual
    ldw   r4, 0(r8)
    call  timer_inicia_ou_atualiza

    ldw   ra, 0(sp)
    addi  sp, sp, 4
    ret

alterna_pausa:
    subi  sp, sp, 4
    stw   ra, 0(sp)

    movia r8, estado_jogo
    ldw   r9, 0(r8)

    movi  r10, 1                /* Se JOGANDO (1) -> vai para PAUSA (2) */
    beq   r9, r10, entra_em_pausa

    movi  r10, 2                /* Se PAUSA (2) -> volta para JOGANDO (1) */
    beq   r9, r10, sai_da_pausa
    br    fim_alterna_pausa

entra_em_pausa:
    movi  r9, 2
    stw   r9, 0(r8)
    call  timer_para
    br    fim_alterna_pausa

sai_da_pausa:
    movi  r9, 1
    stw   r9, 0(r8)
    call  timer_retoma

fim_alterna_pausa:
    ldw   ra, 0(sp)
    addi  sp, sp, 4
    ret

/* ----------------------------------------------------------------------------
 * sorteia_proximo_alvo (LFSR de 16 bits)
 * ---------------------------------------------------------------------------- */
sorteia_proximo_alvo:
    movia r8, lfsr_seed
    ldw   r9, 0(r8)

    andi  r10, r9, 1
    srli  r11, r9, 2
    andi  r11, r11, 1
    xor   r10, r10, r11

    srli  r11, r9, 3
    andi  r11, r11, 1
    xor   r10, r10, r11

    srli  r11, r9, 5
    andi  r11, r11, 1
    xor   r10, r10, r11

    srli  r9, r9, 1
    slli  r10, r10, 15
    or    r9, r9, r10
    andi  r9, r9, 0xFFFF

    stw   r9, 0(r8)
    andi  r2, r9, 0x0F
    ret

.data
lcd_rotulo: .asciz "Pts: "

.text
.align 2
lcd_mostra_pontos:
    movia r8, 0x10003050
    movi  r9, 1
    stbio r9, 0(r8)          /* Limpa o LCD e volta ao início da primeira linha */

    movia r10, lcd_rotulo
lcd_escreve_rotulo:
    ldbu  r9, 0(r10)
    beq   r9, r0, lcd_prepara_numero
    stbio r9, 1(r8)
    addi  r10, r10, 1
    br    lcd_escreve_rotulo

lcd_prepara_numero:
    movia r10, pontuacao
    ldw   r10, 0(r10)
    subi  sp, sp, 12
    mov   r11, sp
    movi  r12, 10

lcd_separa_digitos:
    divu  r13, r10, r12
    muli  r14, r13, 10
    sub   r14, r10, r14
    addi  r14, r14, '0'
    stb   r14, 0(r11)
    addi  r11, r11, 1
    mov   r10, r13
    bne   r10, r0, lcd_separa_digitos

lcd_escreve_digitos:
    subi  r11, r11, 1
    ldbu  r9, 0(r11)
    stbio r9, 1(r8)
    bne   r11, sp, lcd_escreve_digitos

    addi  sp, sp, 12
    ret