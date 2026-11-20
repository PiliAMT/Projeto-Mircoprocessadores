/* ============================================================================
 * interrupcoes.s - Vetor de Exceções e Tratadores (Timer e KEY1/KEY2)
 * ============================================================================ */
.include "constantes.s"

.global configura_interrupcoes
.global timer_inicia_ou_atualiza
.global timer_para
.global timer_retoma

/* Flags de eventos sinalizadas pelas ISRs para o loop principal */
.global flag_tick_timer
.global flag_key1
.global flag_key2

.data
.align 2
flag_tick_timer: .word 0
flag_key1:       .word 0
flag_key2:       .word 0

/* ============================================================================
 * Seção .exceptions: Ponto de entrada de hardware para interrupções no Nios II
 * ============================================================================ */
.section .exceptions, "ax"
.align 2
tratador_excecoes:
    /* Salva todos os registradores utilizados na pilha */
    subi  sp, sp, 44
    stw   et, 0(sp)
    rdctl et, ctl1              /* Salva status anterior (estatus) */
    stw   et, 4(sp)
    stw   ea, 8(sp)
    stw   ra, 12(sp)
    stw   r8, 16(sp)
    stw   r9, 20(sp)
    stw   r10, 24(sp)
    stw   r11, 28(sp)

    /* Verifica se foi interrupção externa de hardware (ctl4 / ipending != 0) */
    rdctl et, ctl4
    beq   et, r0, fim_excecao

    /* Ajusta endereço de retorno (ea = ea - 4) para reexecutar instrução interrompida */
    subi  ea, ea, 4
    stw   ea, 8(sp)

    /* Verifica IRQ 0: Interval Timer */
    andi  r8, et, IRQ_TIMER_MASK
    beq   r8, r0, verifica_irq_keys
    call  isr_timer

verifica_irq_keys:
    /* Verifica IRQ 1: Pushbuttons KEY[3:1] */
    rdctl et, ctl4
    andi  r8, et, IRQ_KEY_MASK
    beq   r8, r0, fim_excecao
    call  isr_pushbuttons

fim_excecao:
    /* Restaura registradores na ordem inversa */
    ldw   r11, 28(sp)
    ldw   r10, 24(sp)
    ldw   r9, 20(sp)
    ldw   r8, 16(sp)
    ldw   ra, 12(sp)
    ldw   ea, 8(sp)
    ldw   et, 4(sp)
    wrctl ctl1, et
    ldw   et, 0(sp)
    addi  sp, sp, 44
    eret

.text

/* ----------------------------------------------------------------------------
 * isr_timer (Curta: apenas limpa flag TO do hardware e ativa flag_tick_timer)
 * ---------------------------------------------------------------------------- */
isr_timer:
    movia r8, TIMER_BASE
    stwio r0, 0(r8)             /* Escreve 0 no registrador Status (+0) para limpar TO */

    movia r8, flag_tick_timer
    movi  r9, 1
    stw   r9, 0(r8)
    ret

/* ----------------------------------------------------------------------------
 * isr_pushbuttons (Identifica KEY1 ou KEY2 e limpa Edge Capture)
 * ---------------------------------------------------------------------------- */
isr_pushbuttons:
    movia r8, KEY_BASE
    ldwio r9, 12(r8)            /* Lê Edgecapture (+12) */
    stwio r9, 12(r8)            /* Limpa Edgecapture escrevendo os mesmos bits de volta */

    /* Testa KEY1 (Iniciar / Reiniciar) */
    andi  r10, r9, KEY1_MASK
    beq   r10, r0, testa_key2
    movia r11, flag_key1
    movi  r10, 1
    stw   r10, 0(r11)

testa_key2:
    /* Testa KEY2 (Pausar / Despausar) */
    andi  r10, r9, KEY2_MASK
    beq   r10, r0, fim_isr_keys
    movia r11, flag_key2
    movi  r10, 1
    stw   r10, 0(r11)

fim_isr_keys:
    ret

/* ----------------------------------------------------------------------------
 * configura_interrupcoes
 * Habilita interrupções nos Pushbuttons (KEY1 e KEY2) e no processador Nios II
 * ---------------------------------------------------------------------------- */
configura_interrupcoes:
    movia r8, KEY_BASE
    movi  r9, 0x0F
    stwio r9, 12(r8)            /* Limpa capturas pendentes */
    movi  r9, 0x06              /* Habilita máscara de IRQ apenas para KEY1 (bit 1) e KEY2 (bit 2) */
    stwio r9, 8(r8)             /* Interruptmask (+8) */

    /* Habilita IRQ 0 (Timer) e IRQ 1 (Keys) no registrador ctl3 (ienable) */
    movi  r8, IRQ_TODAS_MASK
    wrctl ctl3, r8

    /* Habilita interrupções globais no processador (bit 0 de ctl0 / status) */
    movi  r8, 1
    wrctl ctl0, r8
    ret

/* ----------------------------------------------------------------------------
 * timer_inicia_ou_atualiza
 * Carrega o período de 32 bits no Timer e inicia contagem contínua com IRQ
 * Parâmetro: r4 = período em ciclos de clock
 * ---------------------------------------------------------------------------- */
timer_inicia_ou_atualiza:
    movia r8, TIMER_BASE
    stwio r0, 0(r8)             /* Limpa status */

    /* Carrega 16 bits inferiores em PeriodL (+8) e superiores em PeriodH (+12) */
    andi  r9, r4, 0xFFFF
    stwio r9, 8(r8)
    srli  r9, r4, 16
    stwio r9, 12(r8)

    /* Control (+4): START=1 (bit 2), CONT=1 (bit 1), ITO=1 (bit 0) -> 0b0111 = 7 */
    movi  r9, 0x07
    stwio r9, 4(r8)
    ret

/* ----------------------------------------------------------------------------
 * timer_para (Usado na PAUSA, IDLE ou GAMEOVER)
 * ---------------------------------------------------------------------------- */
timer_para:
    movia r8, TIMER_BASE
    /* Control (+4): STOP=1 (bit 3) -> 0x08 */
    movi  r9, 0x08
    stwio r9, 4(r8)
    ret

/* ----------------------------------------------------------------------------
 * timer_retoma (Usado ao sair da PAUSA sem perder a contagem atual)
 * ---------------------------------------------------------------------------- */
timer_retoma:
    movia r8, TIMER_BASE
    /* Control (+4): START=1 (bit 2), CONT=1 (bit 1), ITO=1 (bit 0) -> 0x07 */
    movi  r9, 0x07
    stwio r9, 4(r8)
    ret