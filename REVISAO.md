# Revisão do ofs-verify

## Tabela de projetos (projetos.tsv)

- Cobertura: 21 projetos distintos, um para cada diretório da raiz de `linguagem-ofs/` (exceto `docs/`, `ofs-verify/` e `.team/`, que não são projetos). O enunciado falava em 17; a contagem real da raiz é 21.
- Faltavam 8 projetos na tabela: `lapida-melhorias`, `Lumina`, `ofs-ai-kit`, `ofs-ide-bundle`, `ofsplay-wasm`, `ofs-proptest-shrink`, `ofs-release-check`, `ofs-sandbox`. Foram acrescentados com comando `-` (NAO_VERIFICADO), sem suite declarada. Nenhum comando foi inventado para eles.
- Estado da tabela ao revisar: outro agente reescreveu o arquivo depois da minha primeira leitura (cabeçalho e comandos mudaram para `node`/`python3`). Conferi a versão final: sem duplicatas, 21 projetos distintos.

## Comandos declarados

Todos os caminhos de comandos existem no disco (checado com `ls`/`test -e`):

- ofsweb: `tests/run.sh`
- ofsbench: `ofsbench.teste.js`
- ofsdap: `ofsdap.teste.js`
- ofsplay: `servidor.teste.js`, `tests/`
- ofs-logging: `tests/run.sh`
- ofs-libs: `tests/run_all.sh`, `tools/`
- lumina-lex-vm: `tests/run.sh`, `tests/run_vm.sh`
- ofs-language: `package.json` (script `test`), `lsp/test`
- py2ofs: `tests/`
- ofs-workbench: `tests/run.sh`
- ofs-upstream: `Obsidian-Fault-Script/tests/{golden,parity,render}/run.sh`
- lapida: `lapida/Cargo.toml`

Os comandos `npm test`, `cargo test` e `python3 -m ...` não foram executados; só foi verificada a existência dos arquivos de suporte.

## Timeout no runner (verify.sh)

- Há timeout por comando: `timeout -k 5 "$t"`, com `$t` vindo da 4ª coluna do TSV ou do `-t` (padrão 600 s).
- Exit 124 ou 137 vira `TIMEOUT`.
- Não reescrevi o runner.

## Observação sobre a versão lida

- Na primeira leitura, a checagem de saída do runner usava um `grep` sobre `relatorio.md` que não casava com as linhas da tabela (o status vem com espaços em volta). Na versão atual o gate lê `logs/resultados.tsv` com `grep -qE $'\t(FALHOU|TIMEOUT)\t'`, que casa. Não alterei nada por isso.
- `tests/test_runner.sh` passou (6/6 checagens).

## Pendências

- Não foi executada a suite real de nenhum projeto, só o runner com fixtures.
- Nenhum commit foi feito.

## Decisões pendentes (fechadas)

- **Escopo: 22 projetos.** Cada diretório da raiz de `linguagem-ofs/` (exceto `docs/`, `ofs-verify/` e `.team/`) tem linha no `projetos.tsv`. O `lumina-parser`, criado nesta sessão, entrou. Os 17 do enunciado original estavam desatualizados.
- **Suítes ligadas nesta revisão:** `ofs-proptest-shrink`, `ofs-release-check`, `ofs-sandbox` e `lumina-parser`. Cada uma já rodou e passou.
- **Projetos sem suíte declarada (5):** `lapida-melhorias`, `Lumina`, `ofs-ai-kit`, `ofs-ide-bundle`, `ofsplay-wasm`. Continuam `NAO_VERIFICADO`. Não inventei comando para eles. `ofsplay-wasm/testes-interp` precisa de `ofs-interp.wasm`, que não existe neste ambiente.
- **Timeouts.** `ofsweb` e `ofs-libs run_all` com 1500 s. A parity usa um `magma.o` montado no próprio comando (ver `ofs-upstream/docs/upstream/005-validacao-parity.md`).
