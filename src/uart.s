/* ============================================================================
 * uart.s - Sub-rotinas de envio de caracteres e logs via JTAG UART
 * ============================================================================ */
.include "constantes.s"

.global uart_envia_char
.global uart_envia_string
.global uart_log_rodada
.global uart_log_gameover

.text
/* TODO: Implementar polling do registrador de controle da JTAG UART */