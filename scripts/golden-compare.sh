#!/bin/zsh
# Hashes a golden run's outputs over GPP and compares them with the last release's hashes kept in goldens/.
#
#   scripts/golden-compare.sh <out-dir> [version]      (golden.sh calls it at the end; version: the bundle's)
#
# goldens/<version>/sha256.txt is committed: scripts/build-plugin.sh wipes dist/, and a release's golden folder with it.
# It lists the full sha256 of every PNG the plugin returned over GPP (<case>-gpp.png, decompose-*-gpp/*.png), by name
# relative to the out dir. The baseline is the highest released version (one with a v<version> tag) that has a list in
# goldens/. The run's list is written to goldens/<version>/ only when GOLDEN_PASSED=1 (golden.sh sets it when every case
# passed); a released version's list is never overwritten, an unreleased version's is replaced on every passing run.
# A hash that changes from one release to the next is reported, not failed: a new model changes the outputs on purpose.
# GOLDEN_STRICT=1 makes a difference fail.
set -uo pipefail
ROOT=${0:A:h:h}
OUT=${1:?out dir}; OUT=${OUT:A}
VERSION=${2:-$(python3 -c "import json,sys; print(json.load(open(sys.argv[1]))['version'])" $ROOT/dist/ming-image.gaeaplugin/Contents/Resources/manifest.json)}
LIST=$OUT/sha256.txt
(cd $OUT && shasum -a 256 *-gpp.png(N) decompose-*-gpp/*.png(N)) | sort -k2 > $LIST
(( $(wc -l < $LIST) > 0 )) || { print -u2 "no outputs over GPP in $OUT"; exit 1 }

released() { git -C $ROOT rev-parse -q --verify refs/tags/v$1 > /dev/null }
BASE=""; for v in $(ls $ROOT/goldens 2>/dev/null | sort -V); do released $v && BASE=$v; done
rc=0
if [[ -z $BASE ]]; then print "golden hashes: none kept in goldens/ to compare with"
else
  print "golden hashes against $BASE (goldens/$BASE/sha256.txt):"
  awk 'NR==FNR { base[$2] = $1; next }
       { if (!($2 in base)) { print "  new      " $2; n++ }
         else if (base[$2] != $1) { print "  differs  " $2 " (" substr(base[$2], 1, 16) "… → " substr($1, 1, 16) "…)"; d++ }
         else s++
         delete base[$2] }
       END { for (k in base) { print "  missing  " k; m++ }
             printf "== %d same, %d differ, %d new, %d missing\n", s, d, n, m
             exit (d + n + m > 0) }' $ROOT/goldens/$BASE/sha256.txt $LIST || rc=1
fi

if [[ ${GOLDEN_PASSED:-0} == 1 ]] && ! { released $VERSION && [[ -f $ROOT/goldens/$VERSION/sha256.txt ]] }; then
  mkdir -p $ROOT/goldens/$VERSION && cp $LIST $ROOT/goldens/$VERSION/sha256.txt
  print "kept goldens/$VERSION/sha256.txt ($(wc -l < $LIST | tr -d ' ') files): commit it with the release"
fi
(( rc == 0 )) || [[ ${GOLDEN_STRICT:-0} != 1 ]]
