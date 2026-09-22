-- ============================================================================
-- Liquibase Formatted SQL Changelog - ajustes pós schema inicial
-- ============================================================================
--liquibase formatted sql

-- ----------------------------------------------------------------------------
-- Corrige task_history.task_id: antes tinha ON DELETE CASCADE, o que apagava
-- o próprio registro de auditoria "EXCLUIDA" junto com a tarefa excluída -
-- justamente o caso mais importante de manter rastreável. Agora o registro
-- de histórico sobrevive com task_id = NULL (os detalhes da tarefa já ficam
-- salvos no snapshot JSONB da coluna "detalhes", então nada se perde).
--changeset matheusbento:014-task-history-sobrevive-exclusao
ALTER TABLE task_history DROP CONSTRAINT task_history_task_id_fkey;
ALTER TABLE task_history ALTER COLUMN task_id DROP NOT NULL;
ALTER TABLE task_history
    ADD CONSTRAINT task_history_task_id_fkey
    FOREIGN KEY (task_id) REFERENCES tasks(id) ON DELETE SET NULL;
--rollback ALTER TABLE task_history DROP CONSTRAINT task_history_task_id_fkey;
--rollback ALTER TABLE task_history ALTER COLUMN task_id SET NOT NULL;
--rollback ALTER TABLE task_history ADD CONSTRAINT task_history_task_id_fkey FOREIGN KEY (task_id) REFERENCES tasks(id) ON DELETE CASCADE;
