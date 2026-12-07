<div align="center">

<img src="app/assets/images/tu-do-logo.png" alt="Logótipo do Tu Do" width="140">

# Tu Do.

**Tarefas, candidaturas e o teu tempo, num só sítio.**

[![CI](https://github.com/catmat111/ToDo/actions/workflows/ci.yml/badge.svg)](https://github.com/catmat111/ToDo/actions/workflows/ci.yml)
![Ruby](https://img.shields.io/badge/Ruby-3.4-CC342D?logo=ruby&logoColor=white)
![Rails](https://img.shields.io/badge/Rails-8.1-D30001?logo=rubyonrails&logoColor=white)
![Hotwire](https://img.shields.io/badge/Hotwire-Turbo%20%2B%20Stimulus-5CD8E5)
![SQLite](https://img.shields.io/badge/SQLite-dev-003B57?logo=sqlite&logoColor=white)
![PostgreSQL](https://img.shields.io/badge/PostgreSQL-produção-4169E1?logo=postgresql&logoColor=white)

[Funcionalidades](#-funcionalidades) ·
[Capturas](#-capturas-de-ecrã) ·
[Instalação](#-instalação) ·
[Configuração](#-configuração-opcional) ·
[Testes](#-testes-e-qualidade) ·
[Arquitetura](#-arquitetura)

<br>

<img src="docs/screenshots/hoje.png" alt="Página «Hoje» com as tarefas do dia e o backlog por etiqueta" width="900">

</div>

---

## 📖 Sobre o projeto

O **Tu Do** é uma aplicação web para organizar o dia a dia e a procura de emprego no mesmo lugar. Junta uma lista de tarefas, um calendário e um acompanhamento de candidaturas, para que uma entrevista, o prazo de um trabalho e a renda da casa apareçam lado a lado.

## ✨ Funcionalidades

### ✅ Tarefas

- Subtarefas, prioridades, etiquetas com cores e dependências entre tarefas
- Tarefas recorrentes (diárias, semanais, mensais ou anuais)
- Lembretes na aplicação ou por email
- Arrastar tarefas entre «Hoje» e o backlog de cada etiqueta
- Arquivo, duplicação e ações em massa

### 💬 Chat «post-it»

- Cria tarefas e eventos a partir de uma frase: `Ligar ao banco amanhã às 10h`
- Funciona com regras simples ou, opcionalmente, com um modelo de IA local ([Ollama](https://ollama.com))

### 📅 Calendário

- Vista mensal e semanal com tarefas e eventos
- Sincronização com o Google Calendar

### 💼 Emprego

- Candidaturas com estados e histórico de cada passo
- Pesquisas guardadas para LinkedIn, Indeed, ITjobs e outros sites
- Empresas e contactos de recrutadores
- Estatísticas: taxa de resposta, tempo médio até à resposta e candidaturas por mês
- Sugestões de *follow-up* quando não há resposta
- Importação do LinkedIn (ficheiro CSV ou API de portabilidade de dados da UE)
- Leitura das respostas das empresas a partir de uma etiqueta do Gmail (só leitura)

### 👤 Conta e extras

- Tema claro e escuro
- Pesquisa global (tecla `/`)
- Notificações e histórico de atividade
- Partilhas entre utilizadores
- Instalável como aplicação (PWA), com página offline

## 📸 Capturas de ecrã

> As imagens usam dados de demonstração.

| Tarefas | Calendário |
| :---: | :---: |
| <img src="docs/screenshots/tarefas.png" alt="Lista de tarefas"> | <img src="docs/screenshots/calendario.png" alt="Calendário mensal"> |
| **Candidaturas** | **Estatísticas** |
| <img src="docs/screenshots/candidaturas.png" alt="Lista de candidaturas"> | <img src="docs/screenshots/estatisticas.png" alt="Estatísticas das candidaturas"> |
| **Contactos** | **Modo escuro** |
| <img src="docs/screenshots/contactos.png" alt="Contactos de recrutadores"> | <img src="docs/screenshots/modo-escuro.png" alt="Página «Hoje» em modo escuro"> |

<details>
<summary><b>Ver o ecrã de entrada</b></summary>
<br>
<img src="docs/screenshots/login.png" alt="Ecrã de início de sessão" width="900">
</details>

## 🛠 Tecnologias

| Camada | Tecnologia |
| --- | --- |
| Linguagem e framework | Ruby 3.4, Rails 8.1 |
| Interface | Hotwire (Turbo e Stimulus), Import Maps, Propshaft, CSS próprio |
| Base de dados | SQLite em desenvolvimento, PostgreSQL em produção |
| Tarefas em segundo plano | Solid Queue |
| Cache e WebSockets | Solid Cache, Solid Cable |
| Autenticação | Autenticação nativa do Rails 8 (bcrypt) |
| Qualidade | Minitest, RuboCop, Brakeman, bundler-audit, GitHub Actions |
| Publicação | Docker, Kamal, Thruster |

## 🚀 Instalação

### Requisitos

- Ruby 3.4 (ver [`.ruby-version`](.ruby-version))
- SQLite 3
- Git

### Passos

```bash
# 1. Clonar o repositório
git clone https://github.com/catmat111/ToDo.git
cd ToDo

# 2. Instalar dependências e preparar a base de dados
bin/setup --skip-server

# 3. Carregar os dados de demonstração
bin/rails db:seed

# 4. Arrancar o servidor (inclui as tarefas em segundo plano)
bin/dev
```

Abre <http://localhost:3000> e entra com a conta de demonstração:

| Email | Password |
| --- | --- |
| `demo@todo.pt` | `password123` |

## ⚙ Configuração (opcional)

A aplicação funciona sem nada disto. Cada integração é ativada por variáveis de ambiente.

<details>
<summary><b>Google Calendar e Gmail</b></summary>
<br>

1. Cria um projeto na [Google Cloud Console](https://console.cloud.google.com/) e ativa as APIs do Calendar e do Gmail.
2. Cria credenciais OAuth com estes endereços de redirecionamento:
   - `http://localhost:3000/calendar_connection/callback`
   - `http://localhost:3000/mailbox_connection/callback`
3. Define as variáveis:

```bash
export GOOGLE_CLIENT_ID="..."
export GOOGLE_CLIENT_SECRET="..."
```

</details>

<details>
<summary><b>Assistente de IA local (Ollama)</b></summary>
<br>

Instala o [Ollama](https://ollama.com) e descarrega o modelo:

```bash
ollama pull qwen2.5:3b
```

Em desenvolvimento é usado automaticamente em `http://localhost:11434`. Para mudar o endereço ou o modelo, define `OLLAMA_URL` e `OLLAMA_MODEL`. O modelo corre na tua máquina e os dados não saem dela.

</details>

<details>
<summary><b>LinkedIn</b></summary>
<br>

Há duas formas de importar dados, ambas dentro da aplicação:

- **Ficheiro CSV** exportado do LinkedIn
- **API de portabilidade de dados** (União Europeia, Espaço Económico Europeu e Suíça), com um token gerado por ti

</details>

<details>
<summary><b>Email e produção</b></summary>
<br>

| Variável | Para que serve |
| --- | --- |
| `DATABASE_URL` | Ligação ao PostgreSQL |
| `APP_HOST` | Domínio da aplicação |
| `SMTP_ADDRESS`, `SMTP_PORT`, `SMTP_USERNAME`, `SMTP_PASSWORD` | Envio de email |
| `MAILER_FROM`, `MAILER_HOST` | Remetente e domínio dos links nos emails |
| `AR_ENCRYPTION_PRIMARY_KEY`, `AR_ENCRYPTION_DETERMINISTIC_KEY`, `AR_ENCRYPTION_KEY_DERIVATION_SALT` | Cifra dos tokens (em alternativa às credenciais do Rails) |

Em desenvolvimento, sem SMTP configurado, os emails ficam guardados em `tmp/mails/`.

</details>

## 🧪 Testes e qualidade

```bash
bin/rails test   # testes
bin/rubocop      # estilo de código
bin/brakeman     # análise de segurança
bin/ci           # tudo de uma vez
```

## 🏗 Arquitetura

```
app/
├── controllers/   # pedidos HTTP, sempre limitados ao utilizador atual
├── models/        # dados e validações
├── services/      # fluxos com vários passos
├── clients/       # APIs externas (Google, LinkedIn, Ollama)
├── jobs/          # trabalho em segundo plano
├── views/         # páginas (ERB)
└── javascript/    # controladores Stimulus
```

Para saber mais:

- [Guia do projeto](docs/GUIA.md): para que serve cada ficheiro
- [Arquitetura](docs/ARQUITETURA.md): camadas, domínios e segurança
- [Convenções](docs/CONVENTIONS.md): estilo e componentes visuais

## 🔒 Segurança

- Cada utilizador só acede aos seus próprios dados
- Tokens das integrações cifrados na base de dados
- Limites de tentativas no login, registo e recuperação de password
- CSP e HTTPS obrigatório em produção

## 👩‍💻 Autoria

Desenvolvido por **Catarina Matos** · [GitHub](https://github.com/catmat111)
