-- ============================================================
-- PROJETO: Volkan Indústrias S.A. — People Analytics
-- DESCRIÇÃO: Schema e estrutura de tabelas do setor de RH
-- SGBD: PostgreSQL 18
-- AUTOR: Marcos Andrey
-- DATA: 02/07/2026
-- ============================================================
-- CONTEXTO:
-- A Volkan é uma indústria fictícia de autopeças com sede em
-- São Bernardo do Campo (SP) e unidades em MG e PR.
-- Este banco centraliza os dados de RH para responder
-- perguntas de negócio sobre turnover, absenteísmo,
-- evolução de headcount e crescimento de carreira.
-- ============================================================

-- ATENÇÃO: Execute CREATE DATABASE em uma conexão separada
-- apontada para o banco padrão (postgres), depois conecte
-- ao banco volkan antes de executar o restante do script.

CREATE DATABASE volkan;

-- ============================================================
-- SCHEMA
-- ============================================================
-- Todas as tabelas do projeto ficam no schema 'rh',
-- separando os objetos de RH de outros domínios futuros.

CREATE SCHEMA rh;

-- ============================================================
-- TABELAS DE DOMÍNIO (sem dependências externas)
-- Criadas primeiro por serem referenciadas pelas demais.
-- ============================================================

-- Unidades industriais da Volkan
-- SP: sede (fundação 1998) | MG: 2005 | PR: 2022 (expansão)
CREATE TABLE rh.plantas (
    IDplanta  SERIAL      PRIMARY KEY,
    unidade   CHAR(2)     NOT NULL,       -- sigla do estado: SP, MG, PR
    nome      VARCHAR(100) NOT NULL,      -- nome completo da unidade
    abertura  DATE        NOT NULL        -- data de inauguração da planta
);

-- ─────────────────────────────────────────────────────────────

-- Departamentos existentes nas plantas
-- Ex: Produção, Qualidade, Manutenção, TI, RH...
CREATE TABLE rh.departamentos (
    IDdepartamento  SERIAL      PRIMARY KEY,
    departamento    VARCHAR(30) NOT NULL
);

-- ─────────────────────────────────────────────────────────────

-- Cargos disponíveis, vinculados a um departamento
-- Hierarquia: Operador → Técnico → Analista → Supervisor → Coordenador → Gerente → Diretor
CREATE TABLE rh.cargos (
    IDcargo        SERIAL       PRIMARY KEY,
    cargo          VARCHAR(100) NOT NULL,
    IDdepartamento INT          NOT NULL   -- departamento ao qual o cargo pertence
);

ALTER TABLE rh.cargos
ADD CONSTRAINT FK_departamentos_cargos
FOREIGN KEY (IDdepartamento) REFERENCES rh.departamentos(IDdepartamento);

-- ─────────────────────────────────────────────────────────────

-- Turnos de trabalho
-- A (06h-14h), B (14h-22h), C (22h-06h): rotativos nas plantas
-- D (08h-18h): horário comercial para cargos analíticos e de gestão
CREATE TABLE rh.turnos (
    IDturno SERIAL   PRIMARY KEY,
    turno   CHAR(1)  NOT NULL,   -- identificador: A, B, C ou D
    entrada TIME     NOT NULL,   -- horário de início do turno
    saida   TIME     NOT NULL    -- horário de fim do turno
);

-- ============================================================
-- TABELA CENTRAL
-- ============================================================

-- Registro de todos os colaboradores da Volkan
-- Tabela principal do modelo — referenciada por todas as demais
CREATE TABLE rh.funcionarios (
    IDfuncionario  SERIAL        PRIMARY KEY,
    nome           VARCHAR(100)  NOT NULL,
    sexo           CHAR(1)       NOT NULL,    -- 'M' ou 'F'
    IDplanta       INT           NOT NULL,    -- unidade onde trabalha
    IDdepartamento INT           NOT NULL,    -- departamento atual
    IDcargo        INT           NOT NULL,    -- cargo atual
    IDturno        INT           NULL,        -- turno de trabalho
    salario        NUMERIC(10,2) NOT NULL,    -- salário atual em R$
    admissao       DATE          NOT NULL,    -- data de entrada na empresa
    status         VARCHAR(10)   NOT NULL     -- 'ativo' ou 'inativo'
);

-- Restrição: sexo deve ser M ou F
ALTER TABLE rh.funcionarios
ADD CONSTRAINT CK_sexo
CHECK (sexo IN ('F', 'M'));

-- Restrição: status deve ser ativo ou inativo
ALTER TABLE rh.funcionarios
ADD CONSTRAINT CK_status
CHECK (status IN ('ativo', 'inativo'));

-- Relacionamentos com tabelas de domínio
ALTER TABLE rh.funcionarios
ADD CONSTRAINT FK_planta_funcionarios
FOREIGN KEY (IDplanta) REFERENCES rh.plantas(IDplanta);

ALTER TABLE rh.funcionarios
ADD CONSTRAINT FK_departamento_funcionarios
FOREIGN KEY (IDdepartamento) REFERENCES rh.departamentos(IDdepartamento);

ALTER TABLE rh.funcionarios
ADD CONSTRAINT FK_turnos_funcionarios
FOREIGN KEY (IDturno) REFERENCES rh.turnos(IDturno);

ALTER TABLE rh.funcionarios
ADD CONSTRAINT FK_cargo_funcionarios
FOREIGN KEY (IDcargo) REFERENCES rh.cargos(IDcargo);

-- ============================================================
-- TABELAS DE MOVIMENTAÇÃO (dependem de rh.funcionarios)
-- ============================================================

-- Registro de desligamentos
-- Captura data, tipo (voluntário/involuntário) e motivo de saída
-- Usado para cálculo de turnover e análise de evasão
CREATE TABLE rh.desligamentos (
    IDdesligamento  SERIAL       PRIMARY KEY,
    IDfuncionario   INT          NOT NULL,
    data            DATE         NOT NULL,    -- data efetiva do desligamento
    tipo            VARCHAR(15)  NOT NULL,    -- 'voluntario' ou 'involuntario'
    motivo          VARCHAR(100)              -- descrição do motivo (opcional)
);

ALTER TABLE rh.desligamentos
ADD CONSTRAINT FK_funcionarios_desligamentos
FOREIGN KEY (IDfuncionario) REFERENCES rh.funcionarios(IDfuncionario);

-- Restrição: tipo deve ser voluntario ou involuntario
ALTER TABLE rh.desligamentos
ADD CONSTRAINT CK_tipo
CHECK (tipo IN ('voluntario', 'involuntario'));

-- ─────────────────────────────────────────────────────────────

-- Registro de ocorrências de absenteísmo
-- Cobre: faltas, atrasos, atestados e saídas antecipadas
-- datestart/dateend permitem calcular horas ausentes por período
CREATE TABLE rh.absenteismo (
    IDabsenteismo  SERIAL       PRIMARY KEY,
    IDfuncionario  INT          NOT NULL,
    tipo_falta     VARCHAR(100) NOT NULL,    -- ex: Atestado médico, Atraso, Falta injustificada
    motivo         VARCHAR(100) NOT NULL,    -- ex: Doença, Trânsito, Consulta médica
    datestart      TIMESTAMP    NOT NULL,    -- início da ausência (data + hora)
    dateend        TIMESTAMP    NOT NULL,    -- fim da ausência (data + hora)
    justificada    BOOLEAN      NOT NULL     -- true = justificada | false = não justificada
);

ALTER TABLE rh.absenteismo
ADD CONSTRAINT FK_funcionario_absenteismo
FOREIGN KEY (IDfuncionario) REFERENCES rh.funcionarios(IDfuncionario);

-- ─────────────────────────────────────────────────────────────

-- Histórico de promoções e mudanças de cargo
-- Registra cargo anterior, cargo novo e variação salarial
-- Populado via INSERT direto (dados históricos) e via trigger (produção)
CREATE TABLE rh.historico_cargos (
    IDhistorico       SERIAL        PRIMARY KEY,
    IDfuncionario     INT           NOT NULL,
    IDcargo_antigo    INT           NOT NULL,    -- cargo antes da promoção
    IDcargo_novo      INT           NOT NULL,    -- cargo após a promoção
    salario_antigo    NUMERIC(10,2) NOT NULL,    -- salário antes da promoção
    salario_novo      NUMERIC(10,2) NOT NULL,    -- salário após a promoção
    data_modificacao  DATE          NOT NULL,    -- data em que a promoção ocorreu
    motivo            VARCHAR(100)               -- ex: Promoção por mérito, Avaliação de desempenho
);

ALTER TABLE rh.historico_cargos
ADD CONSTRAINT FK_funcionario_historico
FOREIGN KEY (IDfuncionario) REFERENCES rh.funcionarios(IDfuncionario);

ALTER TABLE rh.historico_cargos
ADD CONSTRAINT FK_cargo_antigo
FOREIGN KEY (IDcargo_antigo) REFERENCES rh.cargos(IDcargo);

ALTER TABLE rh.historico_cargos
ADD CONSTRAINT FK_cargo_novo
FOREIGN KEY (IDcargo_novo) REFERENCES rh.cargos(IDcargo);
