#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C
base_dir="$(cd "$(dirname "$0")/.." && pwd)"
cd "$base_dir"
min_bp="${1:-500}"
case "$min_bp" in
  ''|*[!0-9]*) printf 'ERROR: use un umbral entero no negativo\n' >&2; exit 2 ;;
esac
for cmd in awk sort comm grep sed; do
  command -v "$cmd" >/dev/null || { printf 'Falta: %s\n' "$cmd" >&2; exit 2; }
done
[[ -s datos/muestras.tsv && -s datos/secuencias.fasta ]] || {
  printf 'ERROR: faltan archivos de entrada\n' >&2; exit 2;
}
mkdir -p resultados
printf 'Inicio: %s\nUmbral: %s bp\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$min_bp" > resultados/ejecucion.log
awk -F '\t' -v m="$min_bp" 'NR==1 || ($3>=m && $4=="pass")' \
  datos/muestras.tsv > resultados/seleccion.tsv
awk -F '\t' 'NR>1 {print $1}' resultados/seleccion.tsv |
  sort -u > resultados/ids_tsv.txt
awk '/^>/ {sub(/^>/,""); split($0,a,/ /); print a[1]}' \
  datos/secuencias.fasta | sort -u > resultados/ids_fasta.txt
comm -12 resultados/ids_tsv.txt resultados/ids_fasta.txt > resultados/ids_comunes.txt
comm -23 resultados/ids_tsv.txt resultados/ids_fasta.txt > resultados/ids_faltantes.txt
awk 'FILENAME==ARGV[1] {ids[$1]=1; next}
     /^>/ {id=$1; sub(/^>/,"",id); keep=(id in ids)}
     keep {print}' resultados/ids_comunes.txt datos/secuencias.fasta \
  > resultados/seleccion.fasta
awk 'BEGIN {OFS="\t"; print "id","longitud_bp"}
     /^>/ {if(id!="") print id,n; id=$1; sub(/^>/,"",id); n=0; next}
     {gsub(/[[:space:]]/,""); n+=length($0)}
     END {if(id!="") print id,n}' resultados/seleccion.fasta \
  > resultados/longitudes.tsv
sed 's/\r$//' datos/ids_windows.txt > resultados/ids_limpios.txt
printf 'lote\tsecuencias\n' > resultados/resumen_lotes.tsv
for archivo in datos/fasta/*.fasta; do
  [[ -f "$archivo" ]] || continue
  n="$(awk '/^>/ {n++} END {print n+0}' "$archivo")"
  printf '%s\t%s\n' "$(basename "$archivo")" "$n" >> resultados/resumen_lotes.tsv
done
for f in ids_tsv ids_comunes ids_faltantes; do
  n="$(wc -l < "resultados/${f}.txt" | tr -d ' ')"
  printf '%s=%s\n' "$f" "$n" >> resultados/ejecucion.log
done
printf 'Fin: %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" >> resultados/ejecucion.log
printf 'Proceso completado. Revise resultados/ y ejecucion.log\n'
