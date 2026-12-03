--liquibase formatted sql

--changeset matheusbento:006-task-template-parametros-historico splitStatements:false
ALTER TABLE task_templates
    ADD COLUMN IF NOT EXISTS codigo VARCHAR(50),
    ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT now();

UPDATE task_templates
SET codigo = 'TPL-' || upper(substr(replace(id::text, '-', ''), 1, 12))
WHERE codigo IS NULL;

CREATE UNIQUE INDEX IF NOT EXISTS uk_task_templates_family_codigo
    ON task_templates(family_id, codigo);

CREATE TABLE IF NOT EXISTS tarefas_parametros_historico (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tarefa_modelo_id UUID NOT NULL,
    versao INTEGER NOT NULL,
    titulo_anterior VARCHAR(150),
    titulo_novo VARCHAR(150),
    descricao_anterior TEXT,
    descricao_nova TEXT,
    pontos_anteriores INTEGER,
    pontos_novos INTEGER,
    alterado_por UUID,
    motivo_alteracao TEXT,
    data_alteracao TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT fk_param_hist_template
        FOREIGN KEY (tarefa_modelo_id)
        REFERENCES task_templates(id)
        ON DELETE CASCADE,
    CONSTRAINT fk_param_hist_user
        FOREIGN KEY (alterado_por)
        REFERENCES users(id)
        ON DELETE SET NULL,
    CONSTRAINT uq_param_hist_template_versao
        UNIQUE (tarefa_modelo_id, versao)
);

CREATE INDEX IF NOT EXISTS idx_param_hist_template
    ON tarefas_parametros_historico(tarefa_modelo_id);

CREATE OR REPLACE FUNCTION fn_auditar_parametros_tarefa()
RETURNS TRIGGER AS $$
DECLARE
    v_usuario UUID;
    v_motivo TEXT;
    v_versao INTEGER;
BEGIN
    IF NEW.titulo_padrao IS DISTINCT FROM OLD.titulo_padrao
       OR NEW.descricao_padrao IS DISTINCT FROM OLD.descricao_padrao
       OR NEW.pontos_padrao IS DISTINCT FROM OLD.pontos_padrao THEN

        BEGIN
            v_usuario := NULLIF(current_setting('app.current_user_id', true), '')::uuid;
        EXCEPTION WHEN invalid_text_representation THEN
            v_usuario := NULL;
        END;

        v_motivo := NULLIF(current_setting('app.motivo_alteracao', true), '');

        SELECT COALESCE(MAX(versao), 0) + 1
        INTO v_versao
        FROM tarefas_parametros_historico
        WHERE tarefa_modelo_id = NEW.id;

        INSERT INTO tarefas_parametros_historico
            (tarefa_modelo_id, versao, titulo_anterior, titulo_novo,
             descricao_anterior, descricao_nova,
             pontos_anteriores, pontos_novos,
             alterado_por, motivo_alteracao, data_alteracao)
        VALUES
            (NEW.id, v_versao, OLD.titulo_padrao, NEW.titulo_padrao,
             OLD.descricao_padrao, NEW.descricao_padrao,
             OLD.pontos_padrao, NEW.pontos_padrao,
             v_usuario, v_motivo, now());

        NEW.updated_at := now();
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_auditar_parametros_tarefa ON task_templates;
CREATE TRIGGER trg_auditar_parametros_tarefa
    BEFORE UPDATE ON task_templates
    FOR EACH ROW
    EXECUTE FUNCTION fn_auditar_parametros_tarefa();

--rollback DROP TRIGGER IF EXISTS trg_auditar_parametros_tarefa ON task_templates;
--rollback DROP FUNCTION IF EXISTS fn_auditar_parametros_tarefa();
--rollback DROP TABLE IF EXISTS tarefas_parametros_historico;
--rollback DROP INDEX IF EXISTS uk_task_templates_family_codigo;
--rollback ALTER TABLE task_templates DROP COLUMN IF EXISTS updated_at;
--rollback ALTER TABLE task_templates DROP COLUMN IF EXISTS codigo;
