/* ============================================================================
 * interrupcoes.s - Tratadores de Interrupção (Timer e Pushbuttons KEY1/KEY2)
 * ============================================================================ */
.include "constantes.s"

.global isr_timer
.global isr_pushbuttons

.text
/* TODO: Salvar contexto, tratar interrupção de forma curta e restaurar contexto */