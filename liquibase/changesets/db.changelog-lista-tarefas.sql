-- ============================================================================
-- Liquibase Formatted SQL Changelog - Lista de Tarefas
-- PostgreSQL 16+
-- ============================================================================
-- Este arquivo é reconhecido pelo Liquibase pela extensão .sql + o cabeçalho
-- abaixo. Cada bloco "--changeset autor:id" é um changeset independente,
-- rastreado na tabela DATABASECHANGELOG, com sua própria linha de rollback.
-- ============================================================================
--liquibase formatted sql

-- ----------------------------------------------------------------------------
--changeset matheusbento:001-extensao-pgcrypto
CREATE EXTENSION IF NOT EXISTS pgcrypto;
--rollback DROP EXTENSION IF EXISTS pgcrypto;

-- ----------------------------------------------------------------------------
--changeset matheusbento:002-tabela-families
CREATE TABLE families (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    nome        VARCHAR(120) NOT NULL,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);
--rollback DROP TABLE families;

-- ----------------------------------------------------------------------------
--changeset matheusbento:003-tabela-graus-parentesco
CREATE TABLE graus_parentesco (
    id          SMALLSERIAL PRIMARY KEY,
    nome        VARCHAR(50) NOT NULL UNIQUE,
    categoria   VARCHAR(20) NOT NULL CHECK (categoria IN ('DIRETO', 'AFINIDADE', 'SOCIOAFETIVO'))
);
--rollback DROP TABLE graus_parentesco;

-- ----------------------------------------------------------------------------
--changeset matheusbento:004-seed-graus-parentesco
INSERT INTO graus_parentesco (nome, categoria) VALUES
    ('Pai', 'DIRETO'), ('Mãe', 'DIRETO'), ('Filho', 'DIRETO'), ('Filha', 'DIRETO'),
    ('Irmão', 'DIRETO'), ('Irmã', 'DIRETO'), ('Avô', 'DIRETO'), ('Avó', 'DIRETO'),
    ('Neto', 'DIRETO'), ('Neta', 'DIRETO'), ('Bisavô', 'DIRETO'), ('Bisavó', 'DIRETO'),
    ('Bisneto', 'DIRETO'), ('Bisneta', 'DIRETO'), ('Tataravô', 'DIRETO'), ('Tataravó', 'DIRETO'),
    ('Tio', 'DIRETO'), ('Tia', 'DIRETO'), ('Sobrinho', 'DIRETO'), ('Sobrinha', 'DIRETO'),
    ('Primo', 'DIRETO'), ('Prima', 'DIRETO'), ('Tio-avô', 'DIRETO'), ('Tia-avó', 'DIRETO'),
    ('Cônjuge/Companheiro(a)', 'AFINIDADE'), ('Sogro', 'AFINIDADE'), ('Sogra', 'AFINIDADE'),
    ('Genro', 'AFINIDADE'), ('Nora', 'AFINIDADE'), ('Cunhado', 'AFINIDADE'), ('Cunhada', 'AFINIDADE'),
    ('Concunhado', 'AFINIDADE'), ('Concunhada', 'AFINIDADE'), ('Padrasto', 'AFINIDADE'),
    ('Madrasta', 'AFINIDADE'), ('Enteado', 'AFINIDADE'), ('Enteada', 'AFINIDADE'),
    ('Pai adotivo', 'SOCIOAFETIVO'), ('Mãe adotiva', 'SOCIOAFETIVO'), ('Padrinho', 'SOCIOAFETIVO'),
    ('Madrinha', 'SOCIOAFETIVO'), ('Afilhado', 'SOCIOAFETIVO'), ('Afilhada', 'SOCIOAFETIVO'),
    ('Responsável legal/Tutor', 'SOCIOAFETIVO'), ('Tutora', 'SOCIOAFETIVO'),
    ('Amigo(a) da família', 'SOCIOAFETIVO'), ('Outro', 'SOCIOAFETIVO');
--rollback DELETE FROM graus_parentesco;

-- ----------------------------------------------------------------------------
--changeset matheusbento:005-tabela-users
CREATE TABLE users (
    id                      UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    family_id               UUID NOT NULL REFERENCES families(id) ON DELETE CASCADE,
    nome                    VARCHAR(120) NOT NULL,
    email                   VARCHAR(160) UNIQUE,
    senha_hash              VARCHAR(255),
    grau_parentesco_id      SMALLINT NOT NULL REFERENCES graus_parentesco(id),
    pode_gerenciar_tarefas  BOOLEAN NOT NULL DEFAULT false,
    created_at              TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at              TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_users_family ON users(family_id);
--rollback DROP TABLE users;

-- ----------------------------------------------------------------------------
--changeset matheusbento:006-tabela-task-templates
CREATE TABLE task_templates (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    family_id           UUID NOT NULL REFERENCES families(id) ON DELETE CASCADE,
    titulo_padrao       VARCHAR(150) NOT NULL,
    descricao_padrao    TEXT,
    categoria           VARCHAR(50),
    pontos_padrao       INTEGER NOT NULL CHECK (pontos_padrao > 0),
    ativo               BOOLEAN NOT NULL DEFAULT true,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (family_id, titulo_padrao)
);
--rollback DROP TABLE task_templates;

-- ----------------------------------------------------------------------------
--changeset matheusbento:007-enums-status-avaliacao
CREATE TYPE task_status AS ENUM ('PENDENTE', 'EM_ANDAMENTO', 'CONCLUIDA', 'ATRASADA');
CREATE TYPE avaliacao_tipo AS ENUM ('EXCELENTE', 'BOM', 'REGULAR', 'INSUFICIENTE');
--rollback DROP TYPE avaliacao_tipo; DROP TYPE task_status;

-- ----------------------------------------------------------------------------
--changeset matheusbento:008-tabela-avaliacao-percentuais
CREATE TABLE avaliacao_percentuais (
    avaliacao   avaliacao_tipo PRIMARY KEY,
    percentual  NUMERIC(5,2) NOT NULL CHECK (percentual BETWEEN 0 AND 100),
    peso        SMALLINT NOT NULL CHECK (peso BETWEEN 1 AND 4)
);

INSERT INTO avaliacao_percentuais (avaliacao, percentual, peso) VALUES
    ('EXCELENTE', 100.00, 4),
    ('BOM', 75.00, 3),
    ('REGULAR', 40.00, 2),
    ('INSUFICIENTE', 10.00, 1);
--rollback DROP TABLE avaliacao_percentuais;

-- ----------------------------------------------------------------------------
--changeset matheusbento:009-tabela-tasks
CREATE TABLE tasks (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    task_template_id    UUID NOT NULL REFERENCES task_templates(id),
    family_id           UUID NOT NULL REFERENCES families(id) ON DELETE CASCADE,
    titulo              VARCHAR(150) NOT NULL,
    descricao           TEXT,
    horario             TIMESTAMPTZ NOT NULL,
    status              task_status NOT NULL DEFAULT 'PENDENTE',
    pontos              INTEGER NOT NULL CHECK (pontos > 0),
    avaliacao           avaliacao_tipo,
    pontos_ganhos       NUMERIC(6,2),
    assigned_to_id      UUID NOT NULL REFERENCES users(id),
    created_by_id       UUID NOT NULL REFERENCES users(id),
    avaliado_por_id     UUID REFERENCES users(id),
    avaliado_em         TIMESTAMPTZ,
    concluida_em        TIMESTAMPTZ,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT chk_avaliacao_requer_concluida
        CHECK (avaliacao IS NULL OR status = 'CONCLUIDA')
);

CREATE INDEX idx_tasks_assigned_status ON tasks(assigned_to_id, status);
CREATE INDEX idx_tasks_template ON tasks(task_template_id);
CREATE INDEX idx_tasks_family_horario ON tasks(family_id, horario);
--rollback DROP TABLE tasks;

-- ----------------------------------------------------------------------------
--changeset matheusbento:010-tabela-task-history
CREATE TABLE task_history (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    task_id         UUID NOT NULL REFERENCES tasks(id) ON DELETE CASCADE,
    changed_by_id   UUID NOT NULL REFERENCES users(id),
    tipo_alteracao  VARCHAR(20) NOT NULL
        CHECK (tipo_alteracao IN ('CRIADA', 'ALTERADA', 'EXCLUIDA', 'CONCLUIDA', 'AVALIADA')),
    detalhes        JSONB,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_task_history_task ON task_history(task_id);
--rollback DROP TABLE task_history;

-- ----------------------------------------------------------------------------
--changeset matheusbento:011-tabela-task-template-user-stats
CREATE TABLE task_template_user_stats (
    id                      UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    task_template_id        UUID NOT NULL REFERENCES task_templates(id) ON DELETE CASCADE,
    user_id                 UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    vezes_executada         INTEGER NOT NULL DEFAULT 0,
    pontos_acumulados       NUMERIC(8,2) NOT NULL DEFAULT 0,
    soma_pesos_avaliacao    INTEGER NOT NULL DEFAULT 0,
    ultima_execucao_em      TIMESTAMPTZ,
    UNIQUE (task_template_id, user_id)
);
--rollback DROP TABLE task_template_user_stats;

-- ----------------------------------------------------------------------------
-- splitStatements:false é necessário aqui: o corpo da função (entre $$ $$)
-- tem ponto-e-vírgula interno, e sem essa flag o Liquibase tentaria cortar
-- o changeset no primeiro ";" que encontrasse, quebrando a função.
--changeset matheusbento:012-trigger-updated-at splitStatements:false
CREATE OR REPLACE FUNCTION fn_set_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = now();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_users_updated_at
    BEFORE UPDATE ON users
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

CREATE TRIGGER trg_tasks_updated_at
    BEFORE UPDATE ON tasks
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
--rollback DROP TRIGGER IF EXISTS trg_tasks_updated_at ON tasks;
--rollback DROP TRIGGER IF EXISTS trg_users_updated_at ON users;
--rollback DROP FUNCTION IF EXISTS fn_set_updated_at();

-- ----------------------------------------------------------------------------
--changeset matheusbento:013-trigger-avaliacao-stats splitStatements:false
CREATE OR REPLACE FUNCTION fn_atualizar_stats_ao_avaliar()
RETURNS TRIGGER AS $$
DECLARE
    v_percentual NUMERIC(5,2);
    v_peso       SMALLINT;
BEGIN
    IF NEW.avaliacao IS NOT NULL AND OLD.avaliacao IS DISTINCT FROM NEW.avaliacao THEN

        SELECT percentual, peso INTO v_percentual, v_peso
        FROM avaliacao_percentuais
        WHERE avaliacao = NEW.avaliacao;

        NEW.pontos_ganhos := ROUND(NEW.pontos * v_percentual / 100.0, 2);
        NEW.avaliado_em   := COALESCE(NEW.avaliado_em, now());

        INSERT INTO task_template_user_stats
            (task_template_id, user_id, vezes_executada, pontos_acumulados, soma_pesos_avaliacao, ultima_execucao_em)
        VALUES
            (NEW.task_template_id, NEW.assigned_to_id, 1, NEW.pontos_ganhos, v_peso, now())
        ON CONFLICT (task_template_id, user_id) DO UPDATE SET
            vezes_executada       = task_template_user_stats.vezes_executada + 1,
            pontos_acumulados     = task_template_user_stats.pontos_acumulados + EXCLUDED.pontos_acumulados,
            soma_pesos_avaliacao  = task_template_user_stats.soma_pesos_avaliacao + EXCLUDED.soma_pesos_avaliacao,
            ultima_execucao_em    = now();

    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_tasks_avaliacao
    BEFORE UPDATE ON tasks
    FOR EACH ROW EXECUTE FUNCTION fn_atualizar_stats_ao_avaliar();
--rollback DROP TRIGGER IF EXISTS trg_tasks_avaliacao ON tasks;
--rollback DROP FUNCTION IF EXISTS fn_atualizar_stats_ao_avaliar();
