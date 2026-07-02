-- ============================================================
-- PROJETO: Volkan Indústrias S.A. — People Analytics
-- ARQUIVO: 03_queries.sql — Queries analíticas
-- ============================================================
-- CONTEXTO:
-- A diretoria da Volkan identificou três problemas após a
-- expansão de 2022: alto volume de contratações acompanhado
-- de desligamentos sem visibilidade, absenteísmo crescente
-- nas plantas e ausência de dados consolidados de headcount.
-- Este arquivo responde 8 perguntas de negócio usando SQL puro.
-- ============================================================


-- ============================================================
-- PERGUNTA 1 — Qual é a taxa de turnover por planta? (2023)
-- ============================================================
-- Fórmula: desligamentos / headcount médio × 100
-- Headcount médio = (headcount início + headcount fim) / 2
-- Período analisado: ano de 2023
-- ============================================================

SELECT
    p.unidade,
    hc_inicio.headcount_inicio,
    hc_fim.headcount_fim,
    desl.desligamentos_totais,
    ROUND(
        desl.desligamentos_totais * 100.0 /
        ((hc_inicio.headcount_inicio + hc_fim.headcount_fim) / 2.0)
    , 1) AS turnover_pct
FROM rh.plantas p
INNER JOIN (
    -- Headcount em 01/01/2023: admitidos antes dessa data que não saíram antes dela
    SELECT
        p.unidade,
        COUNT(f.IDfuncionario) AS headcount_inicio
    FROM rh.funcionarios f
    LEFT JOIN rh.desligamentos d ON f.IDfuncionario = d.IDfuncionario
    INNER JOIN rh.plantas p ON f.IDplanta = p.IDplanta
    WHERE f.admissao <= '2023-01-01'
      AND (d.data > '2023-01-01' OR d.data IS NULL)
    GROUP BY p.unidade
) AS hc_inicio ON p.unidade = hc_inicio.unidade
INNER JOIN (
    -- Headcount em 31/12/2023: admitidos antes dessa data que não saíram antes dela
    SELECT
        p.unidade,
        COUNT(f.IDfuncionario) AS headcount_fim
    FROM rh.funcionarios f
    LEFT JOIN rh.desligamentos d ON f.IDfuncionario = d.IDfuncionario
    INNER JOIN rh.plantas p ON f.IDplanta = p.IDplanta
    WHERE f.admissao <= '2023-12-31'
      AND (d.data > '2023-12-31' OR d.data IS NULL)
    GROUP BY p.unidade
) AS hc_fim ON p.unidade = hc_fim.unidade
INNER JOIN (
    -- Total de desligamentos ocorridos durante 2023
    SELECT
        p.unidade,
        COUNT(d.IDdesligamento) AS desligamentos_totais
    FROM rh.desligamentos d
    JOIN rh.funcionarios f ON d.IDfuncionario = f.IDfuncionario
    INNER JOIN rh.plantas p ON f.IDplanta = p.IDplanta
    WHERE d.data >= '2023-01-01' AND d.data <= '2023-12-31'
    GROUP BY p.unidade
) AS desl ON p.unidade = desl.unidade;


-- ============================================================
-- PERGUNTA 2 — O turnover é mais voluntário ou involuntário?
-- ============================================================
-- Turnover voluntário: funcionário pediu demissão
-- Turnover involuntário: empresa demitiu o funcionário
-- Alto turnover voluntário sinaliza problemas de clima,
-- salário ou liderança — a empresa perde por escolha do funcionário
-- ============================================================

SELECT
    tipo,
    COUNT(*) AS total_desligamentos,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 1) AS percentual
FROM rh.desligamentos
GROUP BY tipo;


-- ============================================================
-- PERGUNTA 3 — A empresa perde mais funcionários novos ou veteranos?
-- ============================================================
-- Critério: funcionário com menos de 1 ano de casa = novo
--           funcionário com 1 ano ou mais de casa = veterano
-- Tempo de casa calculado na data do desligamento
-- ============================================================

-- 3.1 Relatório individual: cada desligamento com seu perfil
SELECT
    f.nome,
    f.admissao,
    d.data AS data_desligamento,
    CASE WHEN (d.data - f.admissao) < 365 THEN 'novo'
         ELSE 'veterano'
    END AS perfil
FROM rh.funcionarios f
INNER JOIN rh.desligamentos d ON f.IDfuncionario = d.IDfuncionario;

-- 3.2 Visão consolidada: total e percentual por perfil e planta
SELECT
    p.unidade,
    CASE WHEN (d.data - f.admissao) < 365 THEN 'novo'
         ELSE 'veterano'
    END AS perfil,
    COUNT(*) AS total,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 1) AS percentual
FROM rh.funcionarios f
INNER JOIN rh.desligamentos d ON f.IDfuncionario = d.IDfuncionario
INNER JOIN rh.plantas p ON f.IDplanta = p.IDplanta
GROUP BY perfil, p.unidade
ORDER BY percentual DESC;


-- ============================================================
-- PERGUNTA 4 — Qual departamento tem maior absenteísmo?
-- ============================================================
-- Insight: em valores absolutos, Produção lidera o absenteísmo.
-- Mas quando normalizado por funcionário, o departamento
-- Administrativo apresenta a maior média de horas ausentes
-- per capita — problema que passaria despercebido em uma
-- análise simples de contagem.
-- ============================================================

SELECT
    d.departamento,
    COUNT(a.IDabsenteismo) AS qtd_registros,
    ROUND(SUM(EXTRACT(EPOCH FROM (a.dateend - a.datestart)) / 3600), 1) AS horas_ausentes,
    MAX(tf.total_funcionarios) AS total_funcionarios,
    ROUND(SUM(EXTRACT(EPOCH FROM (a.dateend - a.datestart)) / 3600) / MAX(tf.total_funcionarios), 1) AS horas_por_funcionario
FROM rh.absenteismo a
INNER JOIN rh.funcionarios f ON a.IDfuncionario = f.IDfuncionario
INNER JOIN rh.departamentos d ON f.IDdepartamento = d.IDdepartamento
INNER JOIN (
    -- Total de funcionários por departamento (independente do absenteismo)
			SELECT IDdepartamento, COUNT(*) AS total_funcionarios
			FROM rh.funcionarios
			GROUP BY IDdepartamento
) tf ON d.IDdepartamento = tf.IDdepartamento
GROUP BY d.departamento
ORDER BY horas_por_funcionario DESC;


-- ============================================================
-- PERGUNTA 5 — Como evoluiu o headcount após a expansão de 2022?
-- ============================================================
-- Mede o quadro de funcionários ativos no final de cada ano
-- Permite visualizar o crescimento acelerado da Planta PR
-- após sua inauguração em janeiro de 2022
-- ============================================================

SELECT
    p.unidade,
    hc22.hc_fim2022,
    hc23.hc_fim2023,
    hc24.hc_fim2024
FROM rh.plantas p
INNER JOIN (
		SELECT p.unidade, COUNT(f.IDfuncionario) AS hc_fim2022
		FROM rh.funcionarios f
		LEFT JOIN rh.desligamentos d ON f.IDfuncionario = d.IDfuncionario
		INNER JOIN rh.plantas p ON f.IDplanta = p.IDplanta
		WHERE f.admissao <= '2022-12-31'
		  AND (d.data > '2022-12-31' OR d.data IS NULL)
		GROUP BY p.unidade
			) AS hc22 ON p.unidade = hc22.unidade
INNER JOIN (
		SELECT p.unidade, COUNT(f.IDfuncionario) AS hc_fim2023
		FROM rh.funcionarios f
		LEFT JOIN rh.desligamentos d ON f.IDfuncionario = d.IDfuncionario
		INNER JOIN rh.plantas p ON f.IDplanta = p.IDplanta
		WHERE f.admissao <= '2023-12-31'
		  AND (d.data > '2023-12-31' OR d.data IS NULL)
		GROUP BY p.unidade
			) AS hc23 ON p.unidade = hc23.unidade
INNER JOIN (
		SELECT p.unidade, COUNT(f.IDfuncionario) AS hc_fim2024
		FROM rh.funcionarios f
		LEFT JOIN rh.desligamentos d ON f.IDfuncionario = d.IDfuncionario
		INNER JOIN rh.plantas p ON f.IDplanta = p.IDplanta
		WHERE f.admissao <= '2024-12-31'
		  AND (d.data > '2024-12-31' OR d.data IS NULL)
		GROUP BY p.unidade
			) AS hc24 ON p.unidade = hc24.unidade;


-- ============================================================
-- PERGUNTA 6 — Existe disparidade salarial entre plantas?
-- ============================================================

-- 6.1 Mapeamento: distribuição salarial por cargo e planta
--     Mostra quantidade de salários distintos, mínimo, máximo e média
SELECT
    p.nome,
    c.cargo,
    COUNT(DISTINCT f.salario) AS qtd_salarios,
    MAX(f.salario)            AS maior_salario,
    MIN(f.salario)            AS menor_salario,
    ROUND(AVG(f.salario), 2)  AS medio_salario
FROM rh.cargos c
INNER JOIN rh.funcionarios f ON c.IDcargo = f.IDcargo
INNER JOIN rh.plantas p ON f.IDplanta = p.IDplanta
GROUP BY p.nome, c.cargo;

-- 6.2 Comparação direta: pivot manual com salário médio por planta
--     Permite identificar disparidade entre plantas na mesma linha
--     Técnica: CASE WHEN dentro de AVG para pivotar colunas
SELECT
    c.cargo,
    ROUND(AVG(CASE WHEN p.nome = 'Planta São Bernardo' THEN f.salario END), 2) AS salario_sp,
    ROUND(AVG(CASE WHEN p.nome = 'Planta Contagem'     THEN f.salario END), 2) AS salario_mg,
    ROUND(AVG(CASE WHEN p.nome = 'Planta Curitiba'     THEN f.salario END), 2) AS salario_pr
FROM rh.cargos c
INNER JOIN rh.funcionarios f ON c.IDcargo = f.IDcargo
INNER JOIN rh.plantas p ON f.IDplanta = p.IDplanta
GROUP BY c.cargo;


-- ============================================================
-- PERGUNTA 7 — Quanto tempo um funcionário leva para ser promovido?
-- ============================================================
-- Técnica: ROW_NUMBER() como window function para identificar
-- a primeira promoção de cada funcionário, evitando distorção
-- causada por múltiplas promoções no mesmo cálculo de média.
-- ============================================================

-- 7.1 Tempo médio até a PRIMEIRA promoção (a partir da admissão)
SELECT
    ROUND(AVG(sub.data_modificacao - f.admissao) / 365.0, 1) AS tempo_medio_1a_promocao_anos
FROM rh.funcionarios f
INNER JOIN (
    SELECT
        IDfuncionario,
        data_modificacao,
        ROW_NUMBER() OVER (
            PARTITION BY IDfuncionario
            ORDER BY data_modificacao ASC
        ) AS numero_promocao
    FROM rh.historico_cargos
) sub ON f.IDfuncionario = sub.IDfuncionario
WHERE sub.numero_promocao = 1;

-- 7.2 Tempo médio até promoções SUBSEQUENTES (segunda em diante)
--     Comparar 7.1 e 7.2 revela se o ritmo de crescimento
--     desacelera após a primeira promoção
SELECT
    ROUND(AVG(sub.data_modificacao - f.admissao) / 365.0, 1) AS tempo_medio_promocoes_seguintes_anos
FROM rh.funcionarios f
INNER JOIN (
    SELECT
        IDfuncionario,
        data_modificacao,
        ROW_NUMBER() OVER (
            PARTITION BY IDfuncionario
            ORDER BY data_modificacao ASC
        ) AS numero_promocao
    FROM rh.historico_cargos
) sub ON f.IDfuncionario = sub.IDfuncionario
WHERE sub.numero_promocao > 1;


-- ============================================================
-- PERGUNTA 8 — Qual o perfil de absenteísmo por turno?
-- ============================================================
-- Insight: o turno D (comercial) lidera horas ausentes per capita.
-- Hipótese: concentra cargos analíticos e de gestão com rotina
-- mais sedentária, tendendo a mais atestados e consultas médicas.
-- Também é o turno com maior volume de funcionários (509).
-- ============================================================

SELECT
    t.turno,
    COUNT(a.IDabsenteismo) AS qtd_registros,
    ROUND(SUM(EXTRACT(EPOCH FROM (a.dateend - a.datestart)) / 3600), 1) AS horas_ausentes,
    MAX(tf.total_funcionarios) AS total_funcionarios,
    ROUND(SUM(EXTRACT(EPOCH FROM (a.dateend - a.datestart)) / 3600)
          / MAX(tf.total_funcionarios), 1) AS horas_por_funcionario,
    MODE() WITHIN GROUP (ORDER BY a.tipo_falta) AS tipo_falta_predominante
FROM rh.absenteismo a
INNER JOIN rh.funcionarios f ON a.IDfuncionario = f.IDfuncionario
INNER JOIN rh.turnos t ON f.IDturno = t.IDturno
INNER JOIN (
			SELECT IDturno, COUNT(*) AS total_funcionarios
			FROM rh.funcionarios
			GROUP BY IDturno
			) tf ON t.IDturno = tf.IDturno
GROUP BY t.turno
ORDER BY horas_por_funcionario DESC;
