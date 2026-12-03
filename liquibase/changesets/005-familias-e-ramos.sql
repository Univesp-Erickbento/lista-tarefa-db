--liquibase formatted sql

--changeset matheusbento:005-familias-e-ramos
ALTER TABLE families
    ADD COLUMN IF NOT EXISTS endereco VARCHAR(255),
    ADD COLUMN IF NOT EXISTS codigo_convite VARCHAR(20),
    ADD COLUMN IF NOT EXISTS tipo VARCHAR(20) NOT NULL DEFAULT 'PRINCIPAL',
    ADD COLUMN IF NOT EXISTS parent_family_id UUID REFERENCES families(id);

UPDATE families
SET codigo_convite = upper(substr(replace(nome, ' ', ''), 1, 8)) || '-' || upper(substr(replace(id::text, '-', ''), 1, 6))
WHERE codigo_convite IS NULL;

ALTER TABLE families
    ALTER COLUMN codigo_convite SET NOT NULL,
    ADD CONSTRAINT uq_families_codigo_convite UNIQUE (codigo_convite),
    ADD CONSTRAINT chk_families_tipo CHECK (tipo IN ('PRINCIPAL', 'RAMO'));

CREATE TABLE IF NOT EXISTS family_members (
    family_id UUID NOT NULL REFERENCES families(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    papel VARCHAR(50),
    pode_gerenciar_tarefas BOOLEAN NOT NULL DEFAULT false,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (family_id, user_id)
);

INSERT INTO family_members (family_id, user_id, papel, pode_gerenciar_tarefas)
SELECT family_id, id, 'Membro', pode_gerenciar_tarefas
FROM users
ON CONFLICT (family_id, user_id) DO NOTHING;

CREATE INDEX IF NOT EXISTS idx_family_members_user ON family_members(user_id);
CREATE INDEX IF NOT EXISTS idx_families_parent ON families(parent_family_id);
--rollback DROP TABLE IF EXISTS family_members; ALTER TABLE families DROP CONSTRAINT IF EXISTS chk_families_tipo, DROP CONSTRAINT IF EXISTS uq_families_codigo_convite, DROP COLUMN IF EXISTS parent_family_id, DROP COLUMN IF EXISTS tipo, DROP COLUMN IF EXISTS codigo_convite, DROP COLUMN IF EXISTS endereco;
