.data
	cotacoes: .space 400		# Reseva espaço para 100 floats
	
	str_n1: .asciiz "Digite o tamanho da Média Movel 1: "
	str_n2: .asciiz "Digite o tamanho da Média Movel 2: "
	dados:	.asciiz "Adicione nova entrada de dado na série: "
	error:	.asciiz "O valor de n não pode ser 0"
	
	# Tendencias
	str_alta: .asciiz "Tendência: Alta\n"
	str_queda:.asciiz "Tendência: Queda\n"
	str_constante: .asciiz "Tendência: Constante\n"
	estado_relacao_anterior: .word 0
	
	# Exibir resultados (para testes)
	str_mm1: .asciiz "MM1: "
	str_mm2: .asciiz "MM2: "
	str_separador: .asciiz ", " 	# Separador entre os valores da série
	str_nova_linha:.asciiz "\n"
	
	# Usado nas rotinas de calculo da soma/divisão
	float_zero:	.float 0.0
	mm1_result:	.float 0.0
	mm2_result:	.float 0.0
	
.text
# Main será onde iremos implementar os valores de n para as duas médias moveis.
main:
	li	$v0, 4
	la	$a0, str_n1
	syscall
	li	$v0, 5
	syscall
	move	$s0, $v0		# $s0 = tamanho da MM1
	
	# Testar se o valor de n é 0
	beq	$s0, $zero, erro
	
	li	$v0, 4
	la	$a0, str_n2
	syscall
	li	$v0, 5
	syscall
	move	$s1, $v0		# $s1 = tamanho da MM2
	
	# Testar se o valor de n é 0
	beq	$s1, $zero, erro
	
	li	$s2, 0			# $s2 = índice da série (começa em 0)
	la	$s3, cotacoes		# $s3 = Endereço base do array
	
	j	loop_principal
	
# Loop_principal será onde todas as sub-rotinas serão chamadas.
# Começando pela chamada para o usuario inserir os valores de entrada
loop_principal:
	li	$v0, 4
	la	$a0, dados
	syscall
	li	$v0, 6
	syscall 
	
	jal	adicionar_valor
	
	# Valores do tamanho da MM passados para $s0 para reutilizar a mesmo rotina
	move	$a0, $s0		# $a0 = Tamanho da MM1
	jal	calcular_mm
	
	move	$a0, $s1		# $a0 = Tamanho da MM2
	jal	calcular_mm
	
	jal	determinar_tendencia
	
	jal	exibir_resultados
	
	j	loop_principal

# adicionar_valor será onde iremos implementar os valores de entrada	
adicionar_valor: 
	mul	$t0, $s2, 4		# $t0 = Offset em bytes. 
					# Necessário para "selecionar" o slot de memória
	add	$t1, $s3, $t0		# $t1 = Endereço de memória
	s.s	$f0, 0($t1)
	addi	$s2, $s2, 1
	
	jr	$ra			# Retorna
	
# Inicio da sub-rotina de CALCULO-MM

# calcular_mm é onde, inicialmente, irá se certificar que a quantidade
# de valores de entrada adicionador é igual ou maior ao valor de n.
# E caso não seja, fará uma média com todos valores presentes
calcular_mm:
	move	$t2, $s2		# $t2 (divisor) = $s2 (total de elementos)
	
	bge	$s2, $a0, usar_n_completo	# Se $s2 >= n, usa o n completo como divisor
	# Se $s2 < n, $t2 já está correto (igual a $s2). Pula o bloco 'usar_n_completo'.
    	j calcular_inicio_soma
    	
usar_n_completo:
	move	$t2, $a0		# $t2 (divisor) = n (o tamanho da MM desejada)
	
calcular_inicio_soma:
	sub 	$t3, $s2, $t2    	# $t3 = Índice de partida (índice_final - divisor)
	mul 	$t4, $t3, 4      	# $t4 = Offset de partida
    	add 	$t5, $s3, $t4    	# $t5 = Endereço de memória de onde começar a somar
    	
	la	$t7, float_zero
	l.s	$f2, 0($t7)		# $f2 = Acumulador de soma
	move	$t6, $t2		# $t6 = contador do loop
					# Passamos o valor de $t2 para proteger o divisor. Uma vez 
					# que $t6 será alterado posteriormente
	
# loop_soma irá pegar o valor do enderço do array e colocar no acumulador.
# Logo em seguida irá avançar para o próximo endereço do array, e adicionar
# o novo valor no acumulador, para fazer a divisão posteriormente
loop_soma:
	beq	$t6, $zero, divisao_final
	
	l.s	$f0, 0($t5)		# Carrega o valor do endereço do array
	add.s	$f2, $f2, $f0		# Adiciona ao acumulador
	
	addi	$t5, $t5, 4		# Avança para o próximo endereço
	addi	$t6, $t6, -1		# Decrementa o contador
	j 	loop_soma

# divisao_final irá converter $t2 para um float 
# e fazer a operção de divisão
divisao_final:
	mtc1	$t2, $f12
	cvt.s.w	$f12, $f12		# Converte inteiro para float
	
	div.s	$f4, $f2, $f12		# $f4 = $f2 / $f12 (Soma / Divisor)
	
	# Decidir onde salvar o resultado em $f4
	beq	$a0, $s0, salva_mm1	# Se $a0 == $s0 (MM1)
    	j 	salva_mm2		# 'else', salva MM2
    	
	salva_mm1:
	la 	$t7, mm1_result
    	s.s 	$f4, 0($t7)          	# Salva o resultado $f4 no local da MM1
    	jr 	$ra                   	# Retorna
	
	salva_mm2:
	la 	$t7, mm2_result
    	s.s 	$f4, 0($t7)          	# Salva o resultado $f4 no local da MM2
    	jr 	$ra                   	# Retorna
    	
# Fim da sub-rotina de CALCULO-MM

#Início da sub-rotina DETERMINAR TENDÊNCIA

# LÓGICA DE TENDÊNCIA POR CROSSOVER (CRUZAMENTO):
# A sub-rotina determina o Estado Atual (MM1 > MM2: 1, MM1 < MM2: -1) e compara com o Estado Anterior.
#
# Imprime "Alta" ou "Queda" SOMENTE se houver uma transição (cruzamento de estado:
# - Crossover: de -1 para 1 (Alta) ou de 1 para -1 (Queda).
# - Primeiro Movimento: de 0 (Igual/Neutro) para 1 ou -1.
#
# Se o estado for mantido (ex: 1 para 1), a saída impressa é "Constante" para replicar o comportamento da tabela.
# O Estado Atual é salvo para ser o Estado Anterior na próxima iteração.
determinar_tendencia:
	la	$t0, mm1_result
	l.s	$f0, 0($t0)		# $f0 = valor de MM1
	
	la	$t1, mm2_result
	l.s	$f2, 0($t1)		# $f2 = valor de MM2
	
	# 1: MM1 estava ACIMA de MM2
	# -1: MM1 estava ABAIXO de MM2
	# 0: Estado inicial ou MM1 igual a MM2
	lw	$t3, estado_relacao_anterior	# $t3 = Estado Anterior
	
	# Determinar o estado atual ------
	li $t4, 0			# $t4 = Estado atual (por padrão será 0)
	
	c.le.s	$f0, $f2
	bc1f	estado_acima		# MM1 > MM2 (Estado = 1)
	
	c.lt.s	$f0, $f2
	bc1t	estado_abaixo		# MM1 < MM2 (Estado = -1)
	
	j	verifica_cruzamento
	
	estado_acima:
	li	$t4, 1
	j	verifica_cruzamento
	
	estado_abaixo:
	li	$t4, -1
	j	verifica_cruzamento
	
	# Parte mais complicada do código. Verificar com atenção
verifica_cruzamento:
	beq	$t4, 1, check_alta
	beq	$t4, -1, check_queda
	j	tendencia_constante_print
	
	check_alta:
	# Cruzamento para Alta: de ABAIXO (-1) OU IGUAL (0) para ACIMA (1)
	
	# Condição 1: Crossover Padrão (-1 -> 1)
    	beq 	$t3, -1, tendencia_alta_print
    	
    	# Condição 2: Primeiro Movimento (0 -> 1)
   	beq 	$t3, 0, tendencia_alta_print
   	 
   	j	tendencia_constante_print
   	
   	check_queda:
   	# Cruzamento para Queda: de ACIMA (1) OU IGUAL (0) para ABAIXO (-1)
    
    	# Condição 1: Crossover Padrão (1 -> -1)
    	beq 	$t3, 1, tendencia_queda_print
    
    	# Condição 2: Primeiro Movimento (0 -> -1)
    	beq 	$t3, 0, tendencia_queda_print
    
    	j 	tendencia_constante_print
   	
# Imprime a tendência
tendencia_queda_print:
	li 	$v0, 4
	la	$a0, str_queda
	syscall
	j	tendencia_fim
	
tendencia_alta_print:
	li 	$v0, 4
	la	$a0, str_alta
	syscall
	j	tendencia_fim
	
tendencia_constante_print:
	li 	$v0, 4
	la	$a0, str_constante
	syscall
	
tendencia_fim:
	sw 	$t4, estado_relacao_anterior
	jr	$ra
	
# Fim da sub-rotina DETERMINAR TENDÊNCIA

# Início da sub-rotina EXIBIR RESULTADO
exibir_resultados:
	li	$t0, 0			# $t0 = Contador do loop
exibir_loop:
	beq	$t0, $s2, exibir_mm_titulo	# Se $t0 == $s2, terminou a exibição da série
	
	mul	$t1, $t0, 4
	add	$t2, $s3, $t1		# $t2 = Enderenço do valor
	
	l.s	$f12, 0($t2)
	li	$v0, 2			# Imprimir valor
	syscall
	
	li 	$v0, 4
    	la 	$a0, str_separador
    	syscall
    	
    	addi 	$t0, $t0, 1		# Incrementa o contador
    	j 	exibir_loop
    	
 exibir_mm_titulo:
 	li 	$v0, 4
    	la 	$a0, str_nova_linha
    	syscall
    	
    	# EXIBIR MM1
    	li 	$v0, 4
    	la 	$a0, str_mm1
    	syscall
    
    	la 	$t0, mm1_result
    	l.s 	$f12, 0($t0)
    	li 	$v0, 2
    	syscall
    
    	li 	$v0, 4
    	la 	$a0, str_nova_linha
    	syscall
    	
    	# EXIBIR MM2
    	li 	$v0, 4
    	la 	$a0, str_mm2
    	syscall
    
    	la 	$t0, mm2_result
    	l.s 	$f12, 0($t0)
    	li 	$v0, 2
    	syscall
    
    	li 	$v0, 4
    	la 	$a0, str_nova_linha
    	syscall
    	
    	jr $ra
    	
# Fim da sub-rotina EXIBIR RESULTADO

# Se n for igual a 0 irá dar erro
# Divisão por 0
erro:
	li	$v0, 4
	la	$a0, error
	syscall
	li	$v0, 10
	syscall