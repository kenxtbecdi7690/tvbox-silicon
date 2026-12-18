#!/bin/bash
# Loads every drpy2 site of a public TVBox subscription in the app's QuickJS bridge (as the iPhone does) and asks it for
# its home page. Adult sites are left out by name. One line per site: key, exit code, the first of the answer.
set -uo pipefail
mkdir -p out; SUB=/tmp/gao/js.json
python3 - "$SUB" > /tmp/sites.txt <<'P'
import json, re, sys
d = json.load(open(sys.argv[1]))
adult = re.compile(r'18|av|AV|成人|福利|色|黄|午夜|伦理|情|撸|91|麻豆|porn|黑料|吃瓜|涩|骚|美女|写真|禁|裸|激|偷|约|妹|鸭|狼|草|性|xx|XX|jav|JAV|hentai|里番|绅士|本子', re.I)
for s in d['sites']:
    if 'drpy2' in str(s.get('api', '')) and not adult.search(s.get('name', '') + s.get('key', '') + str(s.get('ext', ''))):
        print(s['key'])
P
echo "$(wc -l < /tmp/sites.txt) sites" | tee out/0-count.txt
one() {
  local key=$1 o
  o=$(timeout 60 node Tools/yingxia-cli/bin/yingxia.mjs run "$SUB" "$key" home --device iphone --timeout 30 --raw 2>&1); local c=$?
  printf '%s\t%s\t%s\n' "$key" "$c" "$(echo "$o" | tr '\n\t' '  ' | cut -c1-400)"
}
export -f one; export SUB
xargs -a /tmp/sites.txt -d '\n' -P 6 -I{} bash -c 'one "$@"' _ {} > out/1-home.tsv
awk -F'\t' '{print $2}' out/1-home.tsv | sort | uniq -c > out/2-codes.txt
cat out/0-count.txt out/2-codes.txt
