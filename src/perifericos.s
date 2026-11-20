/* ============================================================================
 * perifericos.s - Sub-rotinas de controle de HEX, LEDs e Switches
 * ============================================================================ */
.include "constantes.s"

.global le_switches
.global digito_para_7seg
.global atualiza_ledr_unario
.global atualiza_ledg_vidas
.global apaga_todos_hex
.global atualiza_campo_hex

/* ============================================================================
 * Tabela de conversão Hexadecimal -> Display 7 Segmentos (Tabela 2 do PDF)
 * Bit 0 = seg a ... Bit 6 = seg g (1 = aceso). 'b' e 'd' em minúsculas.
 * ============================================================================ */
.data
.align 2
TABELA_7SEG:
    .byte 0x3F  /* 0: abcdef  */
    .byte 0x06  /* 1: bc      */
    .byte 0x5B  /* 2: abdeg   */
    .byte 0x4F  /* 3: abcdg   */
    .byte 0x66  /* 4: bcfg    */
    .byte 0x6D  /* 5: acdfg   */
    .byte 0x7D  /* 6: acdefg  */
    .byte 0x07  /* 7: abc     */
    .byte 0x7F  /* 8: abcdefg */
    .byte 0x6F  /* 9: abcdfg  */
    .byte 0x77  /* A: abcefg  */
    .byte 0x7C  /* b: cdefg   */
    .byte 0x39  /* C: adef    */
    .byte 0x5E  /* d: bcdeg   */
    .byte 0x79  /* E: adefg   */
    .byte 0x71  /* F: aefg    */

.text

/* ----------------------------------------------------------------------------
 * le_switches
 * Lê o estado de SW[17:14] (entrada binária do jogador de 0000 a 1111)
 * Retorno: r2 = valor entre 0 e 15
 * ---------------------------------------------------------------------------- */
le_switches:
    movia r8, SW_BASE
    ldwio r9, 0(r8)             /* Lê todos os 18 switches */
    srli  r9, r9, 14            /* Desloca bits [17:14] para [3:0] */
    andi  r2, r9, 0x0F          /* Isola os 4 bits menos significativos */
    ret

/* ----------------------------------------------------------------------------
 * digito_para_7seg
 * Converte um número (0 a 15) no código de 7 segmentos correspondente
 * Parâmetro: r4 = dígito (0 a 15)
 * Retorno:   r2 = máscara de 7 segmentos (ex: 0x3F para 0)
 * ---------------------------------------------------------------------------- */
digito_para_7seg:
    andi  r4, r4, 0x0F          /* Garante índice seguro entre 0 e 15 */
    movia r8, TABELA_7SEG
    add   r8, r8, r4            /* Calcula endereço TABELA_7SEG[r4] */
    ldbu  r2, 0(r8)             /* Carrega o byte sem sinal */
    ret

/* ----------------------------------------------------------------------------
 * atualiza_ledr_unario
 * Acende n LEDs vermelhos (LEDR[17:0]) representando o próximo número em unário
 * Fórmula: (1 << n) - 1  (ex: n=5 -> 0b00011111 = 0x1F)
 * Parâmetro: r4 = próximo número alvo (0 a 15)
 * ---------------------------------------------------------------------------- */
atualiza_ledr_unario:
    andi  r4, r4, 0x0F          /* Garante valor entre 0 e 15 */
    movi  r8, 1
    sll   r8, r8, r4            /* r8 = 1 << n */
    subi  r8, r8, 1             /* r8 = (1 << n) - 1 */
    movia r9, LEDR_BASE
    stwio r8, 0(r9)             /* Escreve nos LEDs vermelhos */
    ret

/* ----------------------------------------------------------------------------
 * atualiza_ledg_vidas
 * Acende LEDs verdes (LEDG[7:0]) conforme o número de vidas restantes
 * Parâmetro: r4 = vidas restantes (0 a 8)
 * ---------------------------------------------------------------------------- */
atualiza_ledg_vidas:
    movi  r8, 1
    sll   r8, r8, r4            /* r8 = 1 << vidas */
    subi  r8, r8, 1             /* r8 = (1 << vidas) - 1 */
    movia r9, LEDG_BASE
    stwio r8, 0(r9)             /* Escreve nos LEDs verdes */
    ret

/* ----------------------------------------------------------------------------
 * apaga_todos_hex
 * Desliga todos os segmentos de HEX7 a HEX0 (usado no IDLE ou reinício)
 * ---------------------------------------------------------------------------- */
apaga_todos_hex:
    movia r8, HEX3_HEX0_BASE
    stwio r0, 0(r8)
    movia r8, HEX7_HEX4_BASE
    stwio r0, 0(r8)
    ret

/* ----------------------------------------------------------------------------
 * atualiza_campo_hex
 * Exibe o dígito do jogador em HEX0 e o alvo na posição indicada (7 a 1),
 * mantendo os demais displays apagados.
 * Parâmetros:
 *   r4 = dígito do jogador (0 a 15) -> exibido em HEX0
 *   r5 = dígito do alvo (0 a 15)    -> exibido em HEX[r6]
 *   r6 = posição do alvo (7 = HEX7 ... 1 = HEX1)
 * ---------------------------------------------------------------------------- */
atualiza_campo_hex:
    subi  sp, sp, 16
    stw   ra, 0(sp)
    stw   r16, 4(sp)
    stw   r17, 8(sp)
    stw   r18, 12(sp)

    mov   r16, r5               /* Salva dígito do alvo */
    mov   r17, r6               /* Salva posição do alvo (7..1) */

    /* 1. Converte dígito do jogador para 7-seg (vai para HEX0 -> byte 0) */
    call  digito_para_7seg      /* r4 já contém o dígito do jogador */
    mov   r18, r2               /* r18 = máscara inicial de HEX3_HEX0 */

    /* 2. Converte dígito do alvo para 7-seg */
    mov   r4, r16
    call  digito_para_7seg      /* r2 = máscara 7-seg do alvo */

    /* 3. Posiciona o alvo no registrador correto (HEX3_HEX0 ou HEX7_HEX4) */
    movi  r8, 4
    bge   r17, r8, alvo_em_hex7_hex4

alvo_em_hex3_hex1:
    /* Posição 1, 2 ou 3 -> desloca (pos * 8) bits e combina com HEX0 */
    slli  r9, r17, 3            /* r9 = pos * 8 */
    sll   r2, r2, r9            /* Posiciona o byte do alvo */
    or    r18, r18, r2          /* Junta jogador (HEX0) + alvo (HEX1..3) */

    movia r8, HEX3_HEX0_BASE
    stwio r18, 0(r8)
    movia r8, HEX7_HEX4_BASE
    stwio r0, 0(r8)             /* Mantém HEX7..4 apagados */
    br    fim_atualiza_hex

alvo_em_hex7_hex4:
    /* Posição 4, 5, 6 ou 7 -> desloca ((pos - 4) * 8) bits */
    subi  r9, r17, 4
    slli  r9, r9, 3             /* r9 = (pos - 4) * 8 */
    sll   r2, r2, r9            /* Posiciona o byte do alvo */

    movia r8, HEX3_HEX0_BASE
    stwio r18, 0(r8)            /* Escreve apenas o jogador em HEX0 */
    movia r8, HEX7_HEX4_BASE
    stwio r2, 0(r8)             /* Escreve apenas o alvo em HEX7..4 */

fim_atualiza_hex:
    ldw   ra, 0(sp)
    ldw   r16, 4(sp)
    ldw   r17, 8(sp)
    ldw   r18, 12(sp)
    addi  sp, sp, 16
    ret