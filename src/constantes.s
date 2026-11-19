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