# 🏭 Volkan Indústrias S.A. — People Analytics com SQL

> *"Precisão que move o Brasil"*

Projeto de análise de dados com foco em **RH & People Analytics**, desenvolvido inteiramente em SQL puro sobre uma empresa industrial fictícia de autopeças.

---

## 📌 Contexto

A **Volkan Indústrias S.A.** é uma fabricante de autopeças com sede em São Bernardo do Campo (SP) e unidades em Contagem (MG) e Curitiba (PR). Após uma expansão acelerada entre 2022 e 2023 — que incluiu a abertura da terceira planta e um crescimento de 30% no quadro de funcionários —, a diretoria identificou três problemas críticos:

- Alto volume de contratações acompanhado de desligamentos sem visibilidade
- Absenteísmo crescente nas plantas, sem rastreamento por área ou turno
- Ausência de dados consolidados de headcount e crescimento de carreira

**Fui contratado como Analista de Dados para estruturar o banco de RH e responder essas perguntas.**

---

## 🗂️ Estrutura do Projeto

```
rh-analytics-volkan/
│
├── sql/
│   ├── 01_ddl.sql        # Criação do banco, schema e tabelas
│   ├── 02_carga.sql      # Importação dos dados via COPY
│   ├── 03_queries.sql    # 8 perguntas de negócio respondidas em SQL
│   └── 04_trigger.sql    # Trigger de registro automático de promoções
│
├── dados/
│   ├── plantas.csv
│   ├── departamentos.csv
│   ├── cargos.csv
│   ├── turnos.csv
│   ├── funcionarios.csv
│   └── historico_cargos.csv
│
└── README.md
```

---

## 🏗️ Modelagem do Banco de Dados

O banco foi projetado no schema `rh` com 8 tabelas relacionadas:

| Tabela | Descrição |
|---|---|
| `rh.plantas` | Unidades industriais (SP, MG, PR) |
| `rh.departamentos` | Departamentos: Produção, Qualidade, Manutenção... |
| `rh.cargos` | Hierarquia de cargos por departamento |
| `rh.turnos` | Turnos A, B, C (rotativos) e D (comercial) |
| `rh.funcionarios` | Tabela central com 1.400 colaboradores |
| `rh.desligamentos` | Registro de saídas com tipo e motivo |
| `rh.absenteismo` | Ocorrências de faltas, atrasos e atestados |
| `rh.historico_cargos` | Histórico de promoções e variações salariais |

### Decisões de modelagem

- **Schema `rh`** para isolar os objetos do domínio de RH de outros domínios futuros
- **Turnos por cargo** em vez de por departamento — reflete a realidade industrial onde cargos analíticos e de gestão operam em horário comercial independente do departamento
- **`historico_cargos` populado via INSERT direto** nos dados históricos; **trigger ativa em produção** para capturar futuras promoções automaticamente
- **`status` em `funcionarios`** para consultas rápidas de headcount atual, complementado pelas datas em `desligamentos` para análises históricas precisas

---

## 📊 Perguntas de Negócio

### 1. Qual é a taxa de turnover por planta?

Calculada com a fórmula padrão de mercado:

```
Turnover = (Desligamentos / Headcount médio) × 100
Headcount médio = (Headcount início + Headcount fim) / 2
```

**Técnicas:** Subqueries no FROM, LEFT JOIN para preservar funcionários sem desligamento, cálculo de headcount em data histórica específica.

---

### 2. O turnover é mais voluntário ou involuntário?

Proporção entre pedidos de demissão e demissões pela empresa, com percentual sobre o total.

**Técnica:** Window function `SUM() OVER()` para calcular percentual sem subquery adicional.

---

### 3. A empresa perde mais funcionários novos ou veteranos?

Critério: menos de 1 ano de casa = novo | 1 ano ou mais = veterano. Tempo calculado na data do desligamento.

**Técnicas:** `CASE WHEN` para classificação condicional, duas visões complementares — individual e consolidada por planta.

---

### 4. Qual departamento tem maior absenteísmo?

Análise em duas camadas:
- **Volume absoluto:** contagem de ocorrências e total de horas ausentes
- **Per capita:** horas ausentes por funcionário — métrica normalizada que revela problemas ocultos em departamentos menores

> 💡 **Insight:** Em valores absolutos, Produção lidera. Mas normalizado por funcionário, o departamento Administrativo apresenta a maior média per capita — problema que passaria despercebido em uma análise de contagem simples.

**Técnicas:** `EXTRACT(EPOCH FROM ...)` para calcular horas entre timestamps, subquery no FROM para contagem independente de funcionários por departamento, `MAX()` para evitar multiplicação de valor constante em GROUP BY.

---

### 5. Como evoluiu o headcount após a expansão de 2022?

Comparativo do quadro ativo no final de cada ano (2022, 2023, 2024) por planta.

> 💡 **Insight:** A Planta PR cresceu 185% em dois anos — de 105 para 300 funcionários.

**Técnica:** Três subqueries paralelas com datas de referência diferentes, unidas via JOIN à tabela de plantas.

---

### 6. Existe disparidade salarial entre plantas para o mesmo cargo?

Duas visões complementares:
- **6.1 Mapeamento:** distribuição salarial detalhada por cargo e planta
- **6.2 Comparação direta:** pivot manual com salário médio lado a lado entre as três plantas

> 💡 **Insight:** Gerente de RH apresenta variação de até R$ 2.300 entre plantas — a maior disparidade identificada.

**Técnica:** `CASE WHEN` dentro de `AVG()` para pivot manual sem função nativa de pivot — técnica universal compatível com qualquer SGBD.

---

### 7. Quanto tempo um funcionário leva para ser promovido?

Duas métricas distintas:
- **7.1** Tempo médio da admissão até a **primeira** promoção
- **7.2** Tempo médio da admissão até promoções **subsequentes**

**Técnica:** `ROW_NUMBER() OVER (PARTITION BY IDfuncionario ORDER BY data_modificacao)` para numerar promoções por funcionário e filtrar apenas a primeira via subquery — necessário pois `WHERE` não pode filtrar window functions diretamente.

---

### 8. Qual o perfil de absenteísmo por turno?

Compara volume de ocorrências, horas ausentes per capita e tipo de falta predominante entre os turnos A, B, C e D.

> 💡 **Insight:** O turno D (comercial) lidera em horas ausentes per capita, concentrando cargos analíticos e de gestão com maior propensão a consultas médicas e atestados.

**Técnica:** `MODE() WITHIN GROUP (ORDER BY ...)` para identificar o valor mais frequente por grupo — equivalente estatístico da moda.

---

## ⚙️ Trigger de Promoções

Implementada para uso em produção: registra automaticamente em `historico_cargos` toda vez que o cargo de um funcionário é atualizado via `UPDATE`.

```sql
-- Dispara APÓS UPDATE na coluna IDcargo
CREATE TRIGGER trigger_promocao
AFTER UPDATE OF IDcargo ON rh.funcionarios
FOR EACH ROW
EXECUTE FUNCTION registrar_promocao();
```

> **Nota técnica:** Os dados históricos foram inseridos diretamente via CSV para fins de simulação. A trigger foi criada após a carga inicial para evitar conflitos — decisão intencional que diferencia ambiente de carga de ambiente produtivo.

---

## 🛠️ Tecnologias

| Tecnologia | Uso |
|---|---|
| **PostgreSQL 18** | SGBD principal — modelagem, carga e análise |
| **pgAdmin** | Interface gráfica para execução dos scripts |

| **SQL** | DDL, DML, queries analíticas e trigger |

---

## 📁 Como reproduzir

```bash
# 1. Clone o repositório
git clone https://github.com/SEU_USUARIO/rh-analytics-volkan.git

# 2. Crie o banco no PostgreSQL
# Execute CREATE DATABASE volkan; em uma conexão ao banco postgres

# 3. Conecte ao banco volkan e execute os scripts na ordem:
# 01_ddl.sql → 02_carga.sql → 03_queries.sql → 04_trigger.sql
```

> ⚠️ Ajuste os caminhos dos arquivos CSV em `02_carga.sql` para o seu ambiente antes de executar.

---

## 👤 Autor

**Marcos Andrey**  
Analista de Dados | SQL · Power BI · Python  
[LinkedIn](https://www.linkedin.com/in/marcos-andrey-0779132a5/) · [GitHub](https://github.com/mrcsandrey)
