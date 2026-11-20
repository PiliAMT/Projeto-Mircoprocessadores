/* ============================================================================
 * main.s - Ponto de entrada, PRNG (LFSR) e Máquina de Estados do HexRush
 * ============================================================================ */
.include "constantes.s"

.global _start
.global sorteia_proximo_alvo

/* Variáveis globais de estado do jogo (acessíveis pelos demais módulos) */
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

.text
_start:
    /* Inicializa o Stack Pointer (sp) no topo da memória SDRAM */
    movia sp, 0x03FFFFFC

    /* Estado inicial limpo: apaga displays e LEDs */
    call  apaga_todos_hex
    mov   r4, r0
    call  atualiza_ledr_unario
    mov   r4, r0
    call  atualiza_ledg_vidas

    /* TODO: Configurar interrupções (Timer e KEY1/KEY2) e implementar FSM */

loop_principal:
    /* Em estado IDLE, pode girar o LFSR para variar a semente conforme o tempo */
    call  sorteia_proximo_alvo
    br    loop_principal

/* ----------------------------------------------------------------------------
 * sorteia_proximo_alvo
 * Avança o LFSR de 16 bits (polinômio x^16 + x^14 + x^13 + x^11 + 1)
 * Retorno: r2 = número pseudoaleatório entre 0 e 15 (0x0 a 0xF)
 * ---------------------------------------------------------------------------- */
sorteia_proximo_alvo:
    movia r8, lfsr_seed
    ldw   r9, 0(r8)             /* Carrega estado atual da semente */

    /* Calcula bit de realimentação: bit0 ^ bit2 ^ bit3 ^ bit5 */
    andi  r10, r9, 1            /* bit 0 */
    srli  r11, r9, 2
    andi  r11, r11, 1           /* bit 2 */
    xor   r10, r10, r11

    srli  r11, r9, 3
    andi  r11, r11, 1           /* bit 3 */
    xor   r10, r10, r11

    srli  r11, r9, 5
    andi  r11, r11, 1           /* bit 5 */
    xor   r10, r10, r11

    /* Desloca para a direita e insere o novo bit no bit 15 */
    srli  r9, r9, 1
    slli  r10, r10, 15
    or    r9, r9, r10
    andi  r9, r9, 0xFFFF        /* Mantém em 16 bits */

    stw   r9, 0(r8)             /* Salva nova semente */
    andi  r2, r9, 0x0F          /* Retorna apenas os 4 bits inferiores (0..15) */
    ret