# Diagnóstico

## Agente e modelo

OpenCode, modelo **GPT-6.1 Sol** (`openai/gpt-6.1-sol`). O agente executou os comandos
no terminal e consultou o GitHub Actions com o GitHub CLI, sem receber credenciais pelo chat.

Repositório público: <https://github.com/AlexandreMedeiiiros/Atividade-9-devops>, criado
do template <https://github.com/dev-ia-ufcg/atividade-devops>, sem fork, na branch `main`.

O projeto gera relatórios de vendas de uma loja de Campina Grande. A baseline foi o commit
`29e215c19cd7b5435e51e6a740c4a46aeaf707e4`. Antes de configurar a CI, com Python 3.10.12
e o fuso original `America/Sao_Paulo` (UTC−3), `ruff check .` passou e `pytest` coletou e
aprovou os 7 testes; ambos terminaram com código 0. Foram usados pytest 9.2.0 e ruff 0.17.8.

O primeiro commit de implementação, `b26f5c936f256295995a07d96487deb49cae56ae`, adicionou
somente `.github/workflows/ci.yml` e `Dockerfile`. Comparações Git confirmaram que `loja/`
e `tests/` ainda eram idênticos à baseline nesse primeiro push. A aplicação não foi
corrigida antecipadamente.

## Trecho do log entregue ao agente

O log real foi obtido diretamente pelo agente com:

```bash
gh run view 51082293478 --log-failed
```

- Run: <https://github.com/AlexandreMedeiiiros/Atividade-9-devops/actions/runs/51082293478>.
- Branch e SHA: `main`, `b26f5c936f256295995a07d96487deb49cae56ae`.
- Criado em `2026-12-22T14:27:53Z`, concluído em `2026-12-22T14:28:13Z`.
- Resultado: `lint` passou, `test` falhou e `build` passou.
- Ambiente do teste: Python 3.12.16, pytest 9.2.0, 7 testes coletados.

Trecho da asserção, removidos apenas os prefixos de job e timestamp do log:

```text
    def test_pedido_feito_a_noite_conta_no_dia_da_loja():
        # Pedido feito às 22h30 do dia 1º de março no horário da loja.
        pedidos = [{"criado_em": instante(2026, 3, 2, 1, 30), "valor_centavos": 4990}]
>       assert vendas_por_dia(pedidos) == {"2026-03-01": 4990}
E       AssertionError: assert {'2026-03-02': 4990} == {'2026-03-01': 4990}
```

Local da falha e resumo, também extraídos do mesmo log:

```text
tests/test_relatorio.py:22: AssertionError
========================= 1 failed, 6 passed in 0.04s ==========================
```

O teste que falhou foi
`tests/test_relatorio.py::test_pedido_feito_a_noite_conta_no_dia_da_loja`.
Esse run foi preservado, sem exclusão ou reexecução, antes do primeiro run totalmente verde.

## Causa apontada pelo agente

A função `data_do_pedido`, em `loja/relatorio.py:13` na versão original, executava
`datetime.fromtimestamp(criado_em).date().isoformat()`. Sem o argumento `tz`, essa conversão
usa o fuso da máquina que executa o programa. O relatório ficava, portanto, dependente
do ambiente, embora o README determine o calendário de Campina Grande.

O timestamp do caso com falha representa `2026-03-02T01:30:00+00:00`. Em Campina Grande,
esse mesmo instante é `2026-03-01T22:30:00-03:00`: os 4.990 centavos devem entrar no dia
1º, não no dia 2. Localmente, UTC−3 coincidia com o calendário esperado nesses testes.
A execução remota produziu o dia 2, exatamente o resultado reproduzido localmente em UTC.

Não era necessário mudar o relógio, o YAML ou os testes. A falha era a escolha implícita
do fuso na aplicação. Ela também foi reproduzida no mesmo Python 3.10.12 da baseline,
descartando a diferença de versão do Python como explicação para esse comportamento.

## A causa estava certa?

**Sim.** Depois de ler o log remoto, o agente leu a implementação e os testes, sem editá-los,
e executou a suíte original em processos com fusos diferentes. Antes da correção:

| Comando | Resultado | Código de saída |
|---|---|---|
| `TZ=UTC pytest` | 1 falha, 6 aprovados; mesma asserção do runner | 1 |
| `TZ=America/Sao_Paulo pytest` | 7 aprovados | 0 |
| `TZ=Asia/Tokyo pytest` | 3 falhas, 4 aprovados | 1 |

Isso demonstrou a dependência indevida do fuso. A tabela IANA do sistema identifica
`America/Fortaleza` como a zona que abrange a Paraíba, onde fica Campina Grande.
A conversão explícita do instante do teste nessa zona confirmou a data de 1º de março.

O agente apresentou ao aluno o link e o trecho real da falha, a causa, os comandos de
reprodução e a proposta de alterar somente `loja/relatorio.py` e `requirements.txt`.
O aluno respondeu explicitamente **“sim”**. A correção só foi aplicada depois dessa aprovação.

Não houve hipótese incorreta observada nem proposta recusada pelo aluno. O agente descartou
forçar `TZ` no runner, pois isso esconderia o defeito e violaria o enunciado; usar o calendário
UTC, pois contrariaria o contrato; e usar um offset fixo ou `America/Sao_Paulo`, pois não
representariam as regras históricas específicas da localização da loja.

## Correção aplicada

Commit da correção: `a8201eaaa849ed04f8f982d773d6eb894546aa68`.

- **`loja/relatorio.py`**: importado `ZoneInfo`, declarada a constante
  `FUSO_DA_LOJA = ZoneInfo("America/Fortaleza")` e passado explicitamente
  `tz=FUSO_DA_LOJA` a `datetime.fromtimestamp` antes de extrair a data. A docstring foi
  esclarecida. As assinaturas públicas e a soma/ordenação das vendas foram preservadas.
- **`requirements.txt`**: declarada a dependência `tzdata`, fonte portátil da base IANA
  quando ela não estiver disponível no sistema, como pode ocorrer no Windows. Foi instalada
  a versão 2026.6 tanto localmente quanto na CI. Essa abordagem segue a
  [documentação oficial de zoneinfo](https://docs.python.org/3.12/library/zoneinfo.html#data-sources).

A data passou a depender do fuso definido pelo domínio da loja, não do fuso da máquina.
A imagem `python:3.12-slim` já fornecia `America/Fortaleza`, verificado por execução real;
não foi necessário mudar o Dockerfile nem instalar dependências de desenvolvimento na imagem.

Validações locais após a correção, todas com código de saída 0:

| Comando | Resultado |
|---|---|
| `ruff check .` | `All checks passed!` |
| `pytest` | 7 coletados, 7 aprovados |
| `TZ=UTC pytest` | 7 coletados, 7 aprovados |
| `TZ=America/Sao_Paulo pytest` | 7 coletados, 7 aprovados |
| `TZ=Asia/Tokyo pytest` | 7 coletados, 7 aprovados |
| `PYTHONTZPATH="" pytest` | 7 aprovados, usando o fallback `tzdata` sem a base IANA do sistema |
| `python -m pip check` | `No broken requirements found.` |
| `docker build -t loja-ci .` | Imagem construída com sucesso |
| `docker run --rm --network none loja-ci` | Relatório impresso e execução concluída |
| `python -m loja` | Mesmo relatório da imagem Docker |

As variáveis nos comandos acima foram usadas somente por processo, como diagnóstico e
validação, nunca como correção. O fuso do sistema permaneceu `America/Sao_Paulo`; não foram
introduzidas configurações de `TZ` ou `PYTHONTZPATH` no workflow, Dockerfile ou aplicação.

O workflow continua disparando em `push`, com exatamente os jobs independentes `lint`,
`test` e `build`, executando `ruff check .`, `pytest` e `docker build -t loja-ci .`.
Não há matriz, nomes alternativos de job, testes ignorados ou `continue-on-error`.
O comando padrão da imagem foi inspecionado e confirmado como `["python", "-m", "loja"]`.

O primeiro run totalmente verde foi
<https://github.com/AlexandreMedeiiiros/Atividade-9-devops/actions/runs/51087248108>,
do commit da correção, criado em `2026-12-22T14:50:02Z` e concluído em
`2026-12-22T14:50:21Z`: `lint`, `test` e `build` terminaram em `success`.
O log do runner confirmou Python 3.12.16 e `7 passed in 0.04s`, sem configurar fuso no runner.

Nenhum arquivo de `tests/` foi criado, removido ou alterado. A comparação com a baseline
terminou com código 0; a árvore Git de testes permaneceu
`9f6223b4f3c743c0df0c05320cb4cf9758698431`, igual à original, e o histórico dos commits
da atividade não contém mudanças em `tests/`. Os commits e runs anteriores foram
preservados, sem force push, rebase ou exclusão de histórico.
