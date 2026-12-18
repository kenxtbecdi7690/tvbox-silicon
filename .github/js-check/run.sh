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
[ -n "${FOCUS:-}" ] || xargs -a /tmp/sites.txt -d '\n' -P 6 -I{} bash -c 'one "$@"' _ {} > out/1-home.tsv
awk -F'\t' '{print $2}' out/1-home.tsv | sort | uniq -c > out/2-codes.txt
# Sites whose home page gave categories: their first category's first page, and a search.
python3 - > /tmp/deeper.txt <<'P'
import json, re
for line in open('out/1-home.tsv', encoding='utf-8'):
    key, code, text = line.rstrip('\n').split('\t', 2)
    m = re.search(r'"type_id":\s*"([^"]*)"', text)
    if code == '0' and m: print(key + '\t' + m.group(1))
P
two() {
  local key=$1 tid=$2 o c
  o=$(timeout 60 node Tools/yingxia-cli/bin/yingxia.mjs run "$SUB" "$key" category "$tid" --device iphone --timeout 30 --raw 2>&1); c=$?
  printf '%s\tcategory\t%s\t%s\n' "$key" "$c" "$(echo "$o" | tr '\n\t' '  ' | cut -c1-300)"
  o=$(timeout 60 node Tools/yingxia-cli/bin/yingxia.mjs run "$SUB" "$key" search 繁花 --device iphone --timeout 30 --raw 2>&1); c=$?
  printf '%s\tsearch\t%s\t%s\n' "$key" "$c" "$(echo "$o" | tr '\n\t' '  ' | cut -c1-300)"
}
export -f two
[ -n "${FOCUS:-}" ] || xargs -a /tmp/deeper.txt -d '\n' -P 6 -I{} bash -c 'two "${1%%	*}" "${1#*	}"' _ {} > out/3-deeper.tsv
awk -F'\t' '{print $2, $3}' out/3-deeper.tsv | sort | uniq -c > out/4-deeper-codes.txt; cat out/4-deeper-codes.txt
cat out/0-count.txt out/2-codes.txt
# The two sources whose address step gave nothing: their log, to see what the landing page answered.
for k in 'drpy_js_555电影[V2]' 'drpy_js_大米星球[V2]'; do
  echo "===== $k" >> out/5-focus.txt
  timeout 90 node Tools/yingxia-cli/bin/yingxia.mjs run "$SUB" "$k" category 1 --device iphone --timeout 40 --verbose 2>&1 | head -80 | cut -c1-400 >> out/5-focus.txt
done
