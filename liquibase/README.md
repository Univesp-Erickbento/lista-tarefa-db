# Changelog do banco — Lista de Tarefas

Repositório Liquibase do projeto. Contém apenas o **schema do banco**
(tabelas, tipos, triggers) — não é o código da aplicação Spring Boot.

## Estrutura

```
lista-tarefas-changelog/
├── .github/
│   └── workflows/
│       └── db-migrate.yml          # roda o Liquibase automaticamente
├── db.changelog-master.xml         # ponto de entrada, referencia os changesets em ordem
└── changesets/
    └── db.changelog-lista-tarefas.sql   # schema inicial (13 changesets, formato SQL)
```

## CI/CD — como o Liquibase roda automaticamente

O workflow `.github/workflows/db-migrate.yml` faz o seguinte:

- **Gatilho automático**: todo `push` na branch `main` que altere algo em
  `changesets/` ou no `db.changelog-master.xml` dispara o job
  `liquibase-update`, que roda `liquibase update` contra o banco.
- **Gatilho manual**: pela aba **Actions** do GitHub, você pode rodar o
  workflow manualmente digitando `sim` (roda update de novo, útil se
  precisar reaplicar) ou `rollback` (desfaz o último changeset aplicado —
  use com cautela, é irreversível se já tiver dados dependentes).
- Depois do `update`, um segundo step roda `liquibase history`, então o
  log do job sempre mostra quais changesets já foram aplicados e quando —
  fica registrado no histórico do Actions, não só no banco.

### Secrets necessários no repositório

Vá em **Settings → Secrets and variables → Actions** neste repositório e
cadastre:

| Secret | Valor |
|---|---|
| `DB_HOST` | IP público (ou DNS) da instância `ec2-database-lista-tarefas` |
| `DB_PORT` | `5432` (ou o valor que você definiu em `db_port` no tfvars) |
| `DB_NAME` | `tarefas_db` |
| `DB_USER` | `tarefas_app` |
| `DB_PASSWORD` | a senha definida em `db_password` no tfvars do banco |

### ⚠️ Sobre expor a porta do banco para o GitHub Actions

O runner do GitHub Actions roda fora da sua rede AWS, então ele precisa
alcançar o Postgres pela internet — a porta precisa estar acessível a
partir de fora. Duas opções, em ordem de segurança:

1. **Mais simples (atual)**: deixar `allowed_db_cidr = ["0.0.0.0/0"]` na
   stack `ec2-database`, como já está no `.tfvars` de exemplo. Funciona,
   mas expõe a porta do banco à internet — aceitável para
   desenvolvimento/estudo, não recomendado para produção real com dados
   sensíveis.
2. **Mais seguro**: usar um runner **self-hosted** dentro da própria VPC
   (uma EC2 pequena só para rodar jobs do Actions, sem IP público
   necessário) — o tráfego nunca sai da rede privada da AWS. Dá mais
   trabalho para configurar; posso montar isso depois se o projeto virar
   algo além de estudo/portfólio.

## Relação com o Liquibase que já roda no bootstrap da EC2

A stack `ec2-database` também roda o Liquibase uma vez, no primeiro boot
da instância (via `user_data`), clonando este mesmo repositório. Isso
continua útil só para o **schema inicial**, na hora de criar o banco do
zero. A partir daí, quem passa a controlar as mudanças de schema é este
workflow de CI/CD — rodar `update` duas vezes não é um problema (o
Liquibase pula changesets já aplicados, verificando pelo checksum), então
não há conflito entre as duas execuções.

## Publicando este repositório

```bash
cd lista-tarefas-changelog
git init
git add .
git commit -m "Schema inicial: users, tasks, task_templates, avaliação, stats"
git branch -M main
git remote add origin <URL_DO_SEU_REPOSITORIO_GIT>
git push -u origin main
```

Depois, cole essa mesma URL em `liquibase_repo_url` no `.tfvars` do banco.

## Testando localmente antes de subir na AWS (opcional, mas recomendado)

Se tiver Docker na sua máquina, dá pra validar o changelog sem precisar de
EC2 nenhuma:

```bash
docker run --rm -v "$(pwd):/liquibase/changelog" \
  -e POSTGRES_DB=teste -e POSTGRES_USER=teste -e POSTGRES_PASSWORD=teste \
  --network host \
  liquibase/liquibase:latest \
  --url=jdbc:postgresql://localhost:5432/teste \
  --username=teste --password=teste \
  --changeLogFile=changelog/db.changelog-master.xml \
  update
```

(supondo que você já tenha um Postgres local rodando na porta 5432 — ajuste
a `--url` conforme o seu ambiente)

## Adicionando uma nova mudança de schema no futuro

1. Crie um novo arquivo em `changesets/`, ex:
   `002-adiciona-campo-x.sql`
2. Adicione o cabeçalho `--liquibase formatted sql` e pelo menos um bloco
   `--changeset autor:id` com sua alteração e o `--rollback` correspondente
3. Adicione um novo `<include>` no `db.changelog-master.xml`, **depois** do
   já existente
4. Nunca edite um changeset que já rodou em produção — o Liquibase calcula
   um checksum de cada um; editar um já aplicado gera erro de
   "checksum mismatch" na próxima vez que rodar
