/* ============================================================================
 * uart.s - Sub-rotinas de envio de caracteres e logs via JTAG UART
 * ============================================================================ */
.include "constantes.s"

.global uart_envia_char
.global uart_envia_string
.global uart_envia_hex_digito
.global uart_envia_decimal
.global uart_log_rodada
.global uart_log_gameover

.data
.align 2
STR_RODADA:   .asciz "Rodada "
STR_ALVO:     .asciz " | Alvo: "
STR_RESP:     .asciz " | Resposta: "
STR_ACERTO:   .asciz " | ACERTO | Pontos: "
STR_ERRO:     .asciz " | ERRO | Vidas: "
STR_FIM_1:    .asciz "=== FIM DE JOGO === Pontuacao final: "
STR_FIM_2:    .asciz " | Sequencia: "
STR_NOVA_LIN: .asciz "\n"

/* Tabela ASCII para dígitos hexadecimais (com 'b' e 'd' minúsculos como no display) */
TABELA_ASCII_HEX:
    .ascii "0123456789AbCdEF"

.text

/* ----------------------------------------------------------------------------
 * uart_envia_char
 * Envia 1 caractere ASCII pela JTAG UART (aguarda espaço no buffer WSPACE)
 * Parâmetro: r4 = caractere ASCII (8 bits inferiores)
 * ---------------------------------------------------------------------------- */
uart_envia_char:
    movia r8, JTAG_UART_BASE
aguarda_fifo_uart:
    ldwio r9, 4(r8)             /* Lê registrador de controle (offset +4) */
    srli  r9, r9, 16            /* Bits [31:16] = WSPACE (espaços livres) */
    beq   r9, r0, aguarda_fifo_uart

    andi  r4, r4, 0xFF
    stwio r4, 0(r8)             /* Escreve caractere no registrador de dados (+0) */
    ret

/* ----------------------------------------------------------------------------
 * uart_envia_string
 * Envia uma string terminada em '\0' pela JTAG UART
 * Parâmetro: r4 = endereço inicial da string
 * ---------------------------------------------------------------------------- */
uart_envia_string:
    subi  sp, sp, 8
    stw   ra, 0(sp)
    stw   r16, 4(sp)

    mov   r16, r4               /* Salva ponteiro da string */
loop_string:
    ldbu  r4, 0(r16)            /* Carrega próximo caractere */
    beq   r4, r0, fim_string    /* Se '\0', encerra */
    call  uart_envia_char
    addi  r16, r16, 1
    br    loop_string

fim_string:
    ldw   ra, 0(sp)
    ldw   r16, 4(sp)
    addi  sp, sp, 8
    ret

/* ----------------------------------------------------------------------------
 * uart_envia_hex_digito
 * Converte um valor de 0 a 15 em caractere ASCII ('0'-'9', 'A'-'F') e envia
 * Parâmetro: r4 = valor entre 0 e 15
 * ---------------------------------------------------------------------------- */
uart_envia_hex_digito:
    subi  sp, sp, 4
    stw   ra, 0(sp)

    andi  r4, r4, 0x0F
    movia r8, TABELA_ASCII_HEX
    add   r8, r8, r4
    ldbu  r4, 0(r8)
    call  uart_envia_char

    ldw   ra, 0(sp)
    addi  sp, sp, 4
    ret

/* ----------------------------------------------------------------------------
 * uart_envia_decimal
 * Imprime um número inteiro sem sinal (0 a 999) em decimal (mínimo 2 dígitos)
 * Parâmetro: r4 = número inteiro >= 0
 * ---------------------------------------------------------------------------- */
uart_envia_decimal:
    subi  sp, sp, 16
    stw   ra, 0(sp)
    stw   r16, 4(sp)
    stw   r17, 8(sp)
    stw   r18, 12(sp)

    mov   r16, r4               /* r16 = número restante */
    movi  r17, 100              /* Divisor das centenas */
    movi  r18, 0                /* Flag: já imprimiu centena? */

    /* Centenas (só imprime se >= 100) */
    divu  r8, r16, r17
    beq   r8, r0, calc_dezenas
    addi  r4, r8, '0'
    call  uart_envia_char
    muli  r8, r8, 100
    sub   r16, r16, r8

calc_dezenas:
    movi  r17, 10
    divu  r8, r16, r17          /* Dezenas (sempre imprime para formatar ex: 05) */
    addi  r4, r8, '0'
    call  uart_envia_char
    muli  r8, r8, 10
    sub   r16, r16, r8

    /* Unidades */
    addi  r4, r16, '0'
    call  uart_envia_char

    ldw   ra, 0(sp)
    ldw   r16, 4(sp)
    ldw   r17, 8(sp)
    ldw   r18, 12(sp)
    addi  sp, sp, 16
    ret

/* ----------------------------------------------------------------------------
 * uart_log_rodada
 * Imprime o resumo da jogada conforme Seção 4.3 do PDF:
 *   "Rodada XX | Alvo: Y | Resposta: Z | ACERTO | Pontos: W"
 *   ou "Rodada XX | Alvo: Y | Resposta: Z | ERRO | Vidas: V"
 * Parâmetros:
 *   r4 = número da rodada
 *   r5 = alvo (0..15)
 *   r6 = resposta do jogador (0..15)
 *   r7 = flag resultado (1 = ACERTO, 0 = ERRO)
 *   (Lê 'pontuacao' ou 'vidas_restantes' diretamente das variáveis globais)
 * ---------------------------------------------------------------------------- */
uart_log_rodada:
    subi  sp, sp, 20
    stw   ra, 0(sp)
    stw   r16, 4(sp)
    stw   r17, 8(sp)
    stw   r18, 12(sp)
    stw   r19, 16(sp)

    mov   r16, r4               /* rodada */
    mov   r17, r5               /* alvo */
    mov   r18, r6               /* resposta */
    mov   r19, r7               /* 1=acerto, 0=erro */

    movia r4, STR_RODADA
    call  uart_envia_string
    mov   r4, r16
    call  uart_envia_decimal

    movia r4, STR_ALVO
    call  uart_envia_string
    mov   r4, r17
    call  uart_envia_hex_digito

    movia r4, STR_RESP
    call  uart_envia_string
    mov   r4, r18
    call  uart_envia_hex_digito

    beq   r19, r0, log_caso_erro

log_caso_acerto:
    movia r4, STR_ACERTO
    call  uart_envia_string
    movia r8, pontuacao
    ldw   r4, 0(r8)
    call  uart_envia_decimal
    br    fim_log_rodada

log_caso_erro:
    movia r4, STR_ERRO
    call  uart_envia_string
    movia r8, vidas_restantes
    ldw   r4, 0(r8)
    call  uart_envia_decimal

fim_log_rodada:
    movia r4, STR_NOVA_LIN
    call  uart_envia_string

    ldw   ra, 0(sp)
    ldw   r16, 4(sp)
    ldw   r17, 8(sp)
    ldw   r18, 12(sp)
    ldw   r19, 16(sp)
    addi  sp, sp, 20
    ret

/* ----------------------------------------------------------------------------
 * uart_log_gameover
 * Imprime: "=== FIM DE JOGO === Pontuacao final: XX | Sequencia: ...\n"
 * Parâmetros:
 *   r4 = endereço do vetor de bytes com o histórico de alvos jogados
 *   r5 = quantidade total de rodadas jogadas
 * ---------------------------------------------------------------------------- */
uart_log_gameover:
    subi  sp, sp, 16
    stw   ra, 0(sp)
    stw   r16, 4(sp)
    stw   r17, 8(sp)
    stw   r18, 12(sp)

    mov   r16, r4               /* ponteiro para o vetor historico_alvos */
    mov   r17, r5               /* quantidade de elementos */
    movi  r18, 0                /* índice i = 0 */

    movia r4, STR_FIM_1
    call  uart_envia_string

    movia r8, pontuacao
    ldw   r4, 0(r8)
    call  uart_envia_decimal

    movia r4, STR_FIM_2
    call  uart_envia_string

loop_seq_gameover:
    bge   r18, r17, fim_seq_gameover
    add   r8, r16, r18
    ldbu  r4, 0(r8)
    call  uart_envia_hex_digito
    addi  r18, r18, 1
    br    loop_seq_gameover

fim_seq_gameover:
    movia r4, STR_NOVA_LIN
    call  uart_envia_string

    ldw   ra, 0(sp)
    ldw   r16, 4(sp)
    ldw   r17, 8(sp)
    ldw   r18, 12(sp)
    addi  sp, sp, 16
    ret