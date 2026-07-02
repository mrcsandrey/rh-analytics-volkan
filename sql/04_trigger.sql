-- ============================================================
-- PROJETO: Volkan Indústrias S.A. — People Analytics
-- ARQUIVO: 04_trigger.sql — Trigger de promoções
-- ============================================================
-- CONTEXTO:
-- Os dados históricos de promoções foram inseridos diretamente
-- via CSV (historico_cargos) para fins de simulação.
-- Esta trigger é implementada para uso em produção: toda vez
-- que o cargo de um funcionário for atualizado via UPDATE,
-- ela registra automaticamente a movimentação em historico_cargos
-- com os dados anteriores e posteriores à mudança.
-- ============================================================


-- ============================================================
-- PARTE 1 — Função que a trigger executa
-- ============================================================
-- OLD: valores da linha ANTES do UPDATE
-- NEW: valores da linha DEPOIS do UPDATE
-- A função só dispara o INSERT se o cargo realmente mudou
-- ============================================================

CREATE OR REPLACE FUNCTION registrar_promocao()
RETURNS TRIGGER AS $$
BEGIN
    IF OLD.IDcargo <> NEW.IDcargo THEN

        INSERT INTO rh.historico_cargos (
            IDfuncionario,
            IDcargo_antigo,
            IDcargo_novo,
            salario_antigo,
            salario_novo,
            data_modificacao,
            motivo
        ) VALUES (
            OLD.IDfuncionario,
            OLD.IDcargo,
            NEW.IDcargo,
            OLD.salario,
            NEW.salario,
            CURRENT_DATE,
            'Atualização via sistema'
        );

        -- Notificação confirmando o registro (visível na aba Messages)
        -- % é um placeholder que recebe o valor após a vírgula
        RAISE NOTICE 'Promoção registrada no histórico — Funcionário: %', OLD.IDfuncionario;

    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;


-- ============================================================
-- PARTE 2 — Trigger que chama a função
-- ============================================================
-- Dispara APÓS o UPDATE, apenas quando a coluna IDcargo
-- for alterada. Executa uma vez por linha afetada (FOR EACH ROW)
-- ============================================================

CREATE TRIGGER trigger_promocao
AFTER UPDATE OF IDcargo ON rh.funcionarios
FOR EACH ROW
EXECUTE FUNCTION registrar_promocao();


-- ============================================================
-- TESTE — Simula uma promoção para validar a trigger
-- ============================================================
-- Execute os comandos abaixo para confirmar o funcionamento.
-- O UPDATE deve disparar a trigger e inserir em historico_cargos.
-- ============================================================

-- Promove o funcionário 1 para o cargo 4 com novo salário
UPDATE rh.funcionarios
SET IDcargo = 4, salario = 6000
WHERE IDfuncionario = 1;

-- Verifica se a trigger registrou a movimentação
SELECT *
FROM rh.historico_cargos
WHERE IDfuncionario = 1
ORDER BY data_modificacao DESC;
