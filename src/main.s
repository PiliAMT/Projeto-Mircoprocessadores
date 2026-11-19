/* ============================================================================
 * main.s - Ponto de entrada, PRNG (LFSR) e Máquina de Estados do HexRush
 * ============================================================================ */
.include "constantes.s"

.global _start

.data
/* Variáveis globais de estado do jogo (vidas, pontos, alvo_atual, prox_alvo) */

.text
_start:
    /* TODO: Inicializar pilha, configurar interrupções e entrar no loop da FSM */
loop_principal:
    br loop_principal