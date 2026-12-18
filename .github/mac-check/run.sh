#!/bin/bash
# after = the changes, before = main's files. Every stage has its own limit, and what there is so far is pushed as it goes.
set -uo pipefail
mkdir -p build/PictureQA /tmp/qa /tmp/www out; cp .github/mac-check/www/* /tmp/www/; cp .github/mac-check/www/*.epub /tmp/qa/
cp .github/mac-check/project.yml build/PictureQA/
say() { echo "$(date +%H:%M:%S) $*" >> out/2-run.txt; }
keep() {
  ( export GIT_INDEX_FILE="$PWD/.git/keep-index" GIT_AUTHOR_NAME=ci GIT_AUTHOR_EMAIL=ci@localhost GIT_COMMITTER_NAME=ci GIT_COMMITTER_EMAIL=ci@localhost
    rm -f "$GIT_INDEX_FILE"; git add -f out && c=$(git commit-tree "$(git write-tree)" -m "So far") && git push -fq origin "$c:refs/heads/ci/mac-pics-result" ) >/dev/null 2>&1 </dev/null
}
limit() { perl -e 'setpgrp(0,0); my $t=shift; my $p=fork; if(!$p){exec @ARGV} $SIG{ALRM}=sub{kill "TERM",$p; sleep 5; kill "KILL",$p; exit 124}; alarm $t; waitpid $p,0; exit($?>>8)' "$@"; }
command -v xcodegen >/dev/null || brew install --quiet xcodegen > /dev/null 2>&1
xcodegen generate --spec build/PictureQA/project.yml > build/xcodegen.log 2>&1; say "xcodegen $?"
xcrun simctl list devices available | grep -E '^--|iPhone|iPad' > out/3-devices.txt
NEW=$(xcrun simctl list devices available | awk '/^-- iOS 27.2/{on=1;next} /^--/{on=0} on')
ID=$(echo "$NEW" | grep -E 'iPhone 17 \(' | head -1 | grep -oE '[0-9A-F-]{36}'); SMALL=$(echo "$NEW" | grep 'iPhone 17e' | head -1 | grep -oE '[0-9A-F-]{36}'); PAD=$(echo "$NEW" | grep iPad | grep -v mini | head -1 | grep -oE '[0-9A-F-]{36}')
[ -n "$PAD" ] || PAD=$(xcrun simctl list devices available | grep iPad | grep -v mini | head -1 | grep -oE '[0-9A-F-]{36}')
say "iphone $ID small $SMALL ipad $PAD"; keep
nohup python3 -m http.server 8777 --bind 127.0.0.1 --directory /tmp/www </dev/null >/dev/null 2>&1 & WEB=$!
nohup python3 -c 'import socket
s=socket.socket(); s.setsockopt(socket.SOL_SOCKET,socket.SO_REUSEADDR,1); s.bind(("127.0.0.1",8778)); s.listen(64); kept=[]
while True: kept.append(s.accept())' </dev/null >/dev/null 2>&1 & SLOW=$!
# What the build is doing, every two minutes.
( while sleep 120; do { date +%H:%M:%S; ls -la build/*.log | awk '{print $5,$9}'; tail -c 600 "$(ls -t build/*.log | head -1)"; echo; ps -Ao pcpu,etime,comm -r | head -8; uptime; } > out/progress.txt 2>&1; keep; done ) </dev/null >/dev/null 2>&1 & BEAT=$!
nohup python3 Scripts/dlna-renderer.py 'QA 客厅电视' 49321 "$PWD/out/renderer.log" </dev/null >/dev/null 2>&1 & TV=$!
trap 'kill $TV $WEB $SLOW $BEAT 2>/dev/null; xcrun simctl shutdown all >/dev/null 2>&1' EXIT
run() { # name test device
  rm -f /tmp/qa/pressing
  ( n=0; while [ $n -lt 14 ]; do if [ -f /tmp/qa/pressing ]; then xcrun simctl io "$3" screenshot "out/$1/press-$n.png" >/dev/null 2>&1; n=$((n+1)); fi; sleep 0.25; done ) </dev/null >/dev/null 2>&1 & SNAP=$!
  rm -f /tmp/qa/recording
  # While the test holds /tmp/qa/recording, the screen is filmed: a transition too quick for screenshots.
  ( rec=""; i=0; while [ $i -lt 2400 ]; do
      if [ -f /tmp/qa/recording ] && [ -z "$rec" ]; then python3 -c 'import os,signal,sys; signal.signal(signal.SIGINT, signal.SIG_DFL); os.execvp(sys.argv[1], sys.argv[1:])' xcrun simctl io "$3" recordVideo --codec h264 --force "out/$1/$2.mov" </dev/null >/dev/null 2>&1 & rec=$!; fi
      if [ ! -f /tmp/qa/recording ] && [ -n "$rec" ]; then kill -INT $rec; wait $rec; rec=""; fi
      sleep 0.1; i=$((i+1)); done ) </dev/null >/dev/null 2>&1 & REC=$!
  xcrun simctl uninstall "$3" com.tvbox.yingxia.qa.pictures >/dev/null 2>&1
  limit 1200 xcodebuild -project build/PictureQA/PictureQA.xcodeproj -scheme PictureQA -destination "platform=iOS Simulator,id=$3" \
    -derivedDataPath build/PictureQA/dd -only-testing:"PictureQATests/PictureTests/$2" -collect-test-diagnostics never ARCHS=arm64 CODE_SIGNING_ALLOWED=NO test-without-building > "build/$1-$2.log" 2>&1 </dev/null
  c=$?; kill $SNAP 2>/dev/null; sleep 3; kill $REC 2>/dev/null; say "$1 $2: $c passed $(grep -cE "Test Case.*passed" "build/$1-$2.log")"; grep -v '^objc' "build/$1-$2.log" | grep -E 'error:|crash|QA edit' | cut -c1-220 | head -14 >> out/2-run.txt
  for f in out/$1/*.png; do [ -f "$f" ] && [ "$(sips -g pixelHeight "$f" | awk '/pixelHeight/{print $2}')" -gt 1000 ] && sips -Z 1000 "$f" >/dev/null; done; keep
}
go() { # name
  mkdir -p "out/$1"; echo "$PWD/out/$1" > /tmp/qa/folder.txt; say "$1 build starts"
  limit 2700 xcodebuild -project build/PictureQA/PictureQA.xcodeproj -scheme PictureQA -destination 'generic/platform=iOS Simulator' \
    -derivedDataPath build/PictureQA/dd -skipPackagePluginValidation -skipMacroValidation ARCHS=arm64 ONLY_ACTIVE_ARCH=NO CODE_SIGNING_ALLOWED=NO COMPILER_INDEX_STORE_ENABLE=NO build-for-testing > "build/$1.log" 2>&1 </dev/null
  code=$?; say "$1 build: $code"; [ $code = 0 ] || { { grep -E 'error:|Undefined|ld: |referenced from' "build/$1.log" | sort | uniq -c | sort -rn | head -60; tail -25 "build/$1.log"; } | cut -c1-400 >> out/2-run.txt; keep; return 1; }
  limit 240 xcrun simctl bootstatus "$ID" -b > /dev/null 2>&1; say "booted $ID"; sleep 60
  for t in testWatchNowSwipe testUpNextJump testMoreEditTabBar testCopyVideoAddress testTagsAlways; do
    run "$1" "$t" "$ID"; grep -q "Test Case.*passed" "build/$1-$t.log" || { say "again"; run "$1" "$t" "$ID"; }
  done
  xcrun simctl shutdown "$ID"
  for m in out/$1/*.mov; do [ -f "$m" ] && swift .github/mac-check/frames.swift "$m" >> out/9-frames.txt 2>&1; done; keep
  # The tour once, with the changes.
}
every() { :; }
every; go after || exit 1
cp .github/mac-check/base/*.swift App/
every; go before
