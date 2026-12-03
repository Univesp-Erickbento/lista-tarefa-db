-- ============================================================================
-- Liquibase Formatted SQL Changelog - Tokens de redefinição/definição de senha
-- ============================================================================
-- Adicione como changesets/004-password-reset-tokens.sql e inclua no
-- db.changelog-master.xml, depois dos includes já existentes:
--   <include file="changesets/004-password-reset-tokens.sql" relativeToChangelogFile="true"/>
-- ============================================================================
--liquibase formatted sql

-- ----------------------------------------------------------------------------
-- Serve para os dois fluxos: "esqueci minha senha" E "ainda não defini minha
-- senha" (quando o admin cadastra alguém sem senha) - mecanicamente é a
-- mesma operação: gerar um link com token, validar, deixar definir a senha.
--
-- Nunca guardamos o token em texto puro - só o hash (SHA-256). Mesmo se o
-- banco vazar, ninguém consegue usar os tokens só com o que está aqui.
--changeset matheusbento:019-tabela-password-reset-tokens
CREATE TABLE password_reset_tokens (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id     UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    token_hash  VARCHAR(128) NOT NULL UNIQUE,
    expires_at  TIMESTAMPTZ NOT NULL,
    used_at     TIMESTAMPTZ,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_password_reset_tokens_user ON password_reset_tokens(user_id);
CREATE INDEX idx_password_reset_tokens_hash ON password_reset_tokens(token_hash);
--rollback DROP TABLE password_reset_tokens;
