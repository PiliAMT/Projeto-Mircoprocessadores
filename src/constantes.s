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

/* Temporização (Clock padrão de 50 MHz -> 50.000.000 ciclos = 1 segundo) */
.equ PERIODO_INICIAL, 50000000   /* 1.0 segundo por passo */
.equ PERIODO_MINIMO,  10000000   /* 0.2 segundos (limite mínimo de velocidade) */

/* Máscaras de Interrupção (IRQ 0 = Interval Timer, IRQ 1 = Pushbuttons) */
.equ IRQ_TIMER_MASK,  0x01
.equ IRQ_KEY_MASK,    0x02
.equ IRQ_TODAS_MASK,  0x03

/* Máscaras dos botões KEY1 (bit 1) e KEY2 (bit 2) */
.equ KEY1_MASK,       0x02
.equ KEY2_MASK,       0x04