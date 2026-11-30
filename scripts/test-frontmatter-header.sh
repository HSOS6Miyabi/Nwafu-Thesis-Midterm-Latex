#!/usr/bin/env bash
# Verify odd and even running headers on multi-page tables of contents.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

for type in master doctor; do
  for sided in oneside twoside; do
    work="$tmp/$type-$sided"
    mkdir -p "$work/styles" "$work/fonts"
    cp "$root/styles/midterm-header.tex" "$work/styles/"
    cp "$root/fonts/font-setup.tex" "$work/fonts/"
    cat > "$work/main.tex" <<TEX
\documentclass[type=$type,$sided]{nwafuthesis}
\input{fonts/font-setup.tex}
\nwafuset{style={auto-make-cover=false,font=none,cjk-font=none}}
\input{styles/midterm-header.tex}
\begin{document}
\begin{titlepage}
\thispagestyle{empty}
HeaderTestCover
\end{titlepage}
\makefront
\newcount\MidtermTestTocEntry
\MidtermTestTocEntry=0
\loop\ifnum\MidtermTestTocEntry<95
  \advance\MidtermTestTocEntry by 1
  \addcontentsline{toc}{section}{目录排版条目\the\MidtermTestTocEntry}
\repeat
\mainmatter
\chapter{示例章节}
HeaderBody
\end{document}
TEX
    for pass in 1 2; do
      if ! (cd "$work" && xelatex -interaction=nonstopmode -halt-on-error main.tex >"build-$pass.log" 2>&1); then
        tail -80 "$work/build-$pass.log" >&2
        exit 1
      fi
    done
    if [[ "$type" == master ]]; then
      expected='西北农林科技大学硕士进展报告'
    else
      expected='西北农林科技大学博士进展报告'
    fi
    python3 "$root/scripts/check-running-headers.py" "$work/main.pdf" "$expected" contents
    echo "PASS: $type-$sided"
  done
done
