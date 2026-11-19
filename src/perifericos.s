/* ============================================================================
 * perifericos.s - Sub-rotinas de controle de HEX, LEDs e Switches
 * ============================================================================ */
.include "constantes.s"

.global le_switches
.global digito_para_7seg
.global atualiza_ledr_unario
.global atualiza_ledg_vidas

.text

/* ----------------------------------------------------------------------------
 * le_switches
 * Lê o estado de SW[17:14] (entrada binária do jogador de 0000 a 1111)
 * Retorno: r2 = valor entre 0 e 15
 * ---------------------------------------------------------------------------- */
le_switches:
    movia r8, SW_BASE
    ldwio r9, 0(r8)          /* Lê todos os 18 switches */
    srli  r9, r9, 14         /* Desloca bits [17:14] para [3:0] */
    andi  r2, r9, 0x0F       /* Isola os 4 bits menos significativos */
    ret

/* ----------------------------------------------------------------------------
 * digito_para_7seg
 * Converte um número (0 a 15) no código de 7 segmentos correspondente
 * Parâmetro: r4 = dígito (0 a 15)
 * Retorno:   r2 = máscara de 7 segmentos (ex: 0x3F para 0)
 * ---------------------------------------------------------------------------- */
digito_para_7seg:
    andi  r4, r4, 0x0F       /* Garante índice seguro entre 0 e 15 */
    movia r8, TABELA_7SEG
    add   r8, r8, r4         /* Calcula endereço TABELA_7SEG[r4] */
    ldbu  r2, 0(r8)          /* Carrega o byte sem sinal */
    ret

/* ----------------------------------------------------------------------------
 * atualiza_ledr_unario
 * Acende n LEDs vermelhos (LEDR[17:0]) representando o próximo número em unário
 * Fórmula: (1 << n) - 1  (ex: n=5 -> 0b00011111 = 0x1F)
 * Parâmetro: r4 = próximo número alvo (0 a 15)
 * ---------------------------------------------------------------------------- */
atualiza_ledr_unario:
    andi  r4, r4, 0x0F       /* Garante valor entre 0 e 15 */
    movi  r8, 1
    sll   r8, r8, r4         /* r8 = 1 << n */
    subi  r8, r8, 1          /* r8 = (1 << n) - 1 */
    movia r9, LEDR_BASE
    stwio r8, 0(r9)          /* Escreve nos LEDs vermelhos */
    ret

/* ----------------------------------------------------------------------------
 * atualiza_ledg_vidas
 * Acende LEDs verdes (LEDG[7:0]) conforme o número de vidas restantes
 * Parâmetro: r4 = vidas restantes (0 a 8)
 * ---------------------------------------------------------------------------- */
atualiza_ledg_vidas:
    movi  r8, 1
    sll   r8, r8, r4         /* r8 = 1 << vidas */
    subi  r8, r8, 1          /* r8 = (1 << vidas) - 1 */
    movia r9, LEDG_BASE
    stwio r8, 0(r9)          /* Escreve nos LEDs verdes */
    ret