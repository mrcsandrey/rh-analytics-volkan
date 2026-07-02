-- ============================================================
-- PROJETO: Volkan Indústrias S.A. — People Analytics
-- ARQUIVO: 02_carga.sql — Importação dos dados via COPY
-- ============================================================
-- INSTRUÇÕES:
-- 1. Ajuste o caminho dos arquivos CSV para o seu ambiente
-- 2. Execute na ordem abaixo — respeita as dependências de FK
-- 3. O comando COPY requer que o PostgreSQL tenha acesso
--    ao caminho informado (use caminho absoluto)
-- ============================================================

-- Ordem de importação:
-- plantas → departamentos → cargos → turnos
-- → funcionarios → desligamentos → absenteismo → historico_cargos

COPY rh.plantas (IDplanta, unidade, nome, abertura)
FROM E'C:\\volkan\\dados\\plantas.csv'
DELIMITER ',' CSV HEADER;

COPY rh.departamentos (IDdepartamento, departamento)
FROM E'C:\\volkan\\dados\\departamentos.csv'
DELIMITER ',' CSV HEADER;

COPY rh.cargos (IDcargo, cargo, IDdepartamento)
FROM E'C:\\volkan\\dados\\cargos.csv'
DELIMITER ',' CSV HEADER;

COPY rh.turnos (IDturno, turno, entrada, saida)
FROM E'C:\\volkan\\dados\\turnos.csv'
DELIMITER ',' CSV HEADER;

COPY rh.funcionarios (IDfuncionario, nome, sexo, IDplanta, IDdepartamento, IDcargo, IDturno, salario, admissao, status)
FROM E'C:\\volkan\\dados\\funcionarios.csv'
DELIMITER ',' CSV HEADER;

COPY rh.desligamentos (IDdesligamento, IDfuncionario, data, tipo, motivo)
FROM E'C:\\volkan\\dados\\desligamentos.csv'
DELIMITER ',' CSV HEADER;

COPY rh.absenteismo (IDabsenteismo, IDfuncionario, tipo_falta, motivo, datestart, dateend, justificada)
FROM E'C:\\volkan\\dados\\absenteismo.csv'
DELIMITER ',' CSV HEADER;

COPY rh.historico_cargos (IDhistorico, IDfuncionario, IDcargo_antigo, IDcargo_novo, salario_antigo, salario_novo, data_modificacao, motivo)
FROM E'C:\\volkan\\dados\\historico_cargos.csv'
DELIMITER ',' CSV HEADER;

-- ============================================================
-- Após importar historico_cargos, corrija a sequence do SERIAL
-- para que a trigger consiga inserir novos registros sem conflito
-- ============================================================
SELECT setval(
    pg_get_serial_sequence('rh.historico_cargos', 'idhistorico'),
    (SELECT MAX(IDhistorico) FROM rh.historico_cargos)
);
