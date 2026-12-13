#!/usr/bin/env bash
# ofs-verify: roda cada comando declarado em projetos.tsv e gera relatorio.md + relatorio.json.
# Uso: verify.sh [-c projetos.tsv] [-r RAIZ] [-o SAIDA] [-t SEGUNDOS]
# Formato do tsv: projeto<TAB>diretorio<TAB>comando[<TAB>timeout]   ("-" = sem suite -> NAO VERIFICADO)
set -u
here="$(cd "$(dirname "$0")" && pwd)"
cfg="$here/projetos.tsv"; raiz="$(cd "$here/.." && pwd)"; saida="$here"; tmo=600; so_relatorio=0
while getopts "c:r:o:t:R" opt; do
  case $opt in
    c) cfg="$OPTARG" ;;
    r) raiz="$(cd "$OPTARG" && pwd)" ;;
    o) saida="$OPTARG" ;;
    t) tmo="$OPTARG" ;;
    R) so_relatorio=1 ;;
    *) echo "uso: $0 [-c cfg] [-r raiz] [-o saida] [-t seg] [-R (so refaz o relatorio a partir dos logs)]" >&2; exit 2 ;;
  esac
done
mkdir -p "$saida/logs"
res="$saida/logs/resultados.tsv"

# classifica rc log tempo_limite -> "STATUS<TAB>primeira linha de erro"
classifica() {
  local rc="$1" log="$2" t="$3" st err
  if [[ $rc -eq 0 ]]; then printf 'PASSOU\t\n'; return; fi
  if [[ $rc -eq 124 ]]; then printf 'TIMEOUT\ttimeout apos %ss\n' "$t"; return; fi
  st=FALHOU
  if [[ $rc -gt 128 ]]; then err="encerrado por sinal $((rc-128)) (rc $rc)"
  else
    err=$(grep -E '✖|FAIL|not ok|Error|ERRO|erro:|error:|panicked|assert|esperado|expected|encontrad|not found|missing|ausente' "$log" 2>/dev/null \
          | grep -viE '✔|PASS|\.\.\. ok$|^ok:|\b0 (falhas|failed|fail|errors?)\b' | head -1 | tr '\t' ' ' | cut -c1-200)
    [[ -z "$err" ]] && err="saida $rc (sem linha de erro reconhecida)"
  fi
  printf '%s\t%s\n' "$st" "$err"
}

if [[ $so_relatorio -eq 0 ]]; then
: > "$res"
n=0
while IFS=$'\t' read -r proj dir cmd extra || [ -n "${proj:-}" ]; do
  [[ -z "${proj:-}" || "$proj" == \#* ]] && continue
  n=$((n+1))
  t="${extra:-$tmo}"
  if [[ "$cmd" == "-" ]]; then
    printf '%s\t%s\t-\tNAO_VERIFICADO\t0\t0.00\tsem suite declarada\n' "$proj" "$dir" >> "$res"; continue
  fi
  if [[ ! -d "$raiz/$dir" ]]; then
    printf '%s\t%s\t%s\tFALHOU\t1\t0.00\tdiretorio ausente: %s\n' "$proj" "$dir" "$cmd" "$raiz/$dir" >> "$res"; continue
  fi
  log="$saida/logs/$(printf '%02d' "$n")-$proj.log"
  ini=$(date +%s.%N)
  (cd "$raiz/$dir" && timeout -k 5 "$t" bash -c "$cmd") > "$log" 2>&1
  rc=$?
  secs=$(awk -v a="$ini" -v b="$(date +%s.%N)" 'BEGIN{printf "%.2f", b-a}')
  IFS=$'\t' read -r st err <<< "$(classifica "$rc" "$log" "$t")"
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$proj" "$dir" "$cmd" "$st" "$rc" "$secs" "$err" >> "$res"
  echo "[$st] $proj: $cmd (${secs}s)"
done < "$cfg"
else
  # -R: reaproveita rc e tempos de resultados.tsv e reclassifica o erro a partir dos logs salvos
  tmp="$res.tmp"; : > "$tmp"; k=0
  while IFS=$'\t' read -r proj dir cmd st rc secs err; do
    k=$((k+1))
    if [[ "$st" != NAO_VERIFICADO && "$cmd" != "-" && $rc -ne 0 ]]; then
      log="$saida/logs/$(printf '%02d' "$k")-$proj.log"
      if [[ -f "$log" ]]; then
        t=$(awk -v d="$tmo" 'BEGIN{print d}')
        IFS=$'\t' read -r st err <<< "$(classifica "$rc" "$log" "$t")"
      fi
    fi
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$proj" "$dir" "$cmd" "$st" "$rc" "$secs" "$err" >> "$tmp"
  done < "$res"
  mv "$tmp" "$res"
fi

gerado="$(date '+%Y-%m-%d %H:%M:%S')"
awk -F'\t' -v gerado="$gerado" -v raiz="$raiz" -v tmo="$tmo" -v md="$saida/relatorio.md" -v js="$saida/relatorio.json" '
function jesc(s) { gsub(/\\/, "\\\\", s); gsub(/"/, "\\\"", s); return s }
function mesc(s) { gsub(/\|/, "\\|", s); return s }
{
  r[NR] = $0
  p = $1
  if (!(p in idx)) { idx[p] = ++np; ord[np] = p; dir[p] = $2 }
  if ($4 != "NAO_VERIFICADO") { tot[p]++; gT++ }
  if ($4 == "PASSOU") { ok[p]++; gP++ }
  if ($4 == "FALHOU" || $4 == "TIMEOUT") { ko[p]++; gF++; if (err[p] == "") err[p] = $7 }
  if ($4 == "NAO_VERIFICADO") { gV++ }
  sec[p] += $6; gS += $6
}
END {
  for (i = 1; i <= np; i++) {
    p = ord[i]
    st[p] = (tot[p] == 0) ? "NÃO VERIFICADO" : (ko[p] > 0 ? "FALHOU" : "PASSOU")
  }
  # relatorio.md
  print "# Relatório ofs-verify" > md
  print "" > md
  print "- Gerado em: " gerado > md
  print "- Raiz: `" raiz "`" > md
  print "- Timeout padrão por comando: " tmo "s" > md
  print "- Unidade contada: comando declarado em `projetos.tsv` (uma linha = uma suite)." > md
  print "" > md
  print "## Resumo" > md
  print "" > md
  print "| Projetos | Comandos | Passaram | Falharam | NÃO VERIFICADO (linhas) | Tempo (s) |" > md
  print "|---|---|---|---|---|---|" > md
  printf "| %d | %d | %d | %d | %d | %.2f |\n", np, gT, gP, gF, gV, gS > md
  print "" > md
  print "## Por projeto" > md
  print "" > md
  print "| Projeto | Status | Total | Passaram | Falharam | Tempo (s) | Primeira linha de erro |" > md
  print "|---|---|---|---|---|---|---|" > md
  for (i = 1; i <= np; i++) { p = ord[i]
    printf "| %s | %s | %d | %d | %d | %.2f | %s |\n", p, st[p], tot[p]+0, ok[p]+0, ko[p]+0, sec[p], mesc(err[p]) > md
  }
  print "" > md
  print "## Projeto → comando" > md
  print "" > md
  print "| Projeto | Diretório | Comando | Status | Exit | Tempo (s) | Primeira linha de erro |" > md
  print "|---|---|---|---|---|---|---|" > md
  for (k = 1; k <= NR; k++) { split(r[k], f, "\t")
    printf "| %s | %s | `%s` | %s | %s | %s | %s |\n", f[1], f[2], f[3], f[4], f[5], f[6], mesc(f[7]) > md
  }
  close(md)
  # relatorio.json
  printf "{\n  \"gerado_em\": \"%s\",\n  \"raiz\": \"%s\",\n  \"timeout_s\": %s,\n", jesc(gerado), jesc(raiz), tmo > js
  printf "  \"resumo\": {\"projetos\": %d, \"comandos\": %d, \"passaram\": %d, \"falharam\": %d, \"nao_verificado\": %d, \"tempo_s\": %.2f},\n", np, gT, gP, gF, gV, gS > js
  print "  \"projetos\": [" > js
  for (i = 1; i <= np; i++) { p = ord[i]
    printf "    {\"nome\": \"%s\", \"status\": \"%s\", \"total\": %d, \"passaram\": %d, \"falharam\": %d, \"tempo_s\": %.2f, \"primeiro_erro\": \"%s\", \"comandos\": [", jesc(p), st[p], tot[p]+0, ok[p]+0, ko[p]+0, sec[p], jesc(err[p]) > js
    first = 1
    for (k = 1; k <= NR; k++) { split(r[k], f, "\t"); if (f[1] != p) continue
      printf "%s{\"comando\": \"%s\", \"status\": \"%s\", \"exit\": %s, \"tempo_s\": %s, \"primeiro_erro\": \"%s\"}", (first ? "" : ", "), jesc(f[3]), f[4], f[5], f[6], jesc(f[7]) > js
      first = 0
    }
    printf "]}%s\n", (i < np ? "," : "") > js
  }
  print "  ]\n}" > js
  close(js)
}' "$res"

echo "relatorio: $saida/relatorio.md e $saida/relatorio.json"
! grep -qE $'\t(FALHOU|TIMEOUT)\t' "$res"

