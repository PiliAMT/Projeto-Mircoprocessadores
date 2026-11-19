/* ============================================================================
 * constantes.s - Endereços de periféricos e parâmetros do jogo HexRush
 * ============================================================================ */

/* Endereços base Memory-Mapped I/O (Placa DE2-115 / Altera Monitor) */
.equ LEDR_BASE,      0x10000000
.equ LEDG_BASE,      0x10000010
.equ SW_BASE,        0x10000040
.equ KEY_BASE,       0x10000050
.equ HEX3_HEX0_BASE, 0x10000020
.equ HEX7_HEX4_BASE, 0x10000030
.equ JTAG_UART_BASE, 0x10001000
.equ TIMER_BASE,     0x10002000

/* Parâmetros de jogo */
.equ VIDAS_INICIAIS, 8
.equ PONTOS_ACERTO,  10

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