#!/usr/bin/env bash
# Teste do proprio runner: fixture que passa, fixture que falha, fixture que estoura o timeout e projeto sem suite.
set -u
here="$(cd "$(dirname "$0")/.." && pwd)"
out="$(mktemp -d)"; trap 'rm -rf "$out"' EXIT
bash "$here/verify.sh" -c "$here/tests/fixtures/projetos.tsv" -r "$here/tests/fixtures" -o "$out" -t 10 >/dev/null
rc=$?
fail=0
check() { if eval "$2"; then echo "PASS $1"; else echo "FAIL $1"; fail=1; fi; }
check "runner sai com 1 quando ha falha" "[ $rc -eq 1 ]"
check "fixture que passa = PASSOU" "grep -q '^passa	passa	bash run.sh	PASSOU' '$out/logs/resultados.tsv'"
check "fixture que falha = FALHOU" "grep -q '	FALHOU	1	' '$out/logs/resultados.tsv' && grep -q 'ERRO: esperado 2' '$out/relatorio.md'"
check "fixture lenta = TIMEOUT" "grep -q '	TIMEOUT	124	' '$out/logs/resultados.tsv'"
check "sem suite = NAO_VERIFICADO" "grep -q 'sem-suite.*NAO_VERIFICADO' '$out/relatorio.md' && grep -q '\"sem-suite\".*NÃO VERIFICADO\|sem-suite.*NÃO VERIFICADO' '$out/relatorio.md'"
check "json valido" "python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); assert d[\"resumo\"][\"falharam\"]==2 and d[\"resumo\"][\"nao_verificado\"]==1' '$out/relatorio.json'"
exit $fail
