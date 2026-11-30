#!/usr/bin/env bash
# Verify chapter titles and report names on odd and even pages.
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
    cp "$root/latexmkrc" "$work/"
    cat >"$work/main.tex" <<TEX
\documentclass[type=$type,$sided]{nwafuthesis}
\input{fonts/font-setup.tex}
\nwafuset{style={auto-make-cover=false,font=none,cjk-font=none,bib-resource={references.bib}}}
\input{styles/midterm-header.tex}
\begin{document}
\mainmatter
\chapter{研究背景}
\section{背景分析}
HeaderAlphaFirst
\newpage
\subsection{既有研究}
HeaderAlphaSecond
\newpage
\section{问题分析}
HeaderAlphaThird
\chapter[研究方案]{研究方案与实施步骤}
\section{方法选择}
HeaderBetaFirst
\newpage
HeaderBetaSecond
\newpage
\subsection{实施步骤}
HeaderBetaThird
\chapter*{补充说明}
HeaderUnnumberedFirst
\newpage
HeaderUnnumberedSecond
\newpage
HeaderUnnumberedThird
\bibmatter*
\nocite{*}
\printbibliography
\appendix
\chapter{补充方法}
HeaderAppendixFirst
\newpage
HeaderAppendixSecond
\newpage
HeaderAppendixThird
\backmatter
\chapter{致谢}
HeaderBackmatterFirst
\newpage
HeaderBackmatterSecond
\newpage
HeaderBackmatterThird
\end{document}
TEX
    python3 - "$work/references.bib" <<'PY'
from pathlib import Path
import sys

entries = []
for index in range(40):
    entries.append(f"""@book{{reference{index},
  author = {{Sample, Alice}},
  title = {{HeaderReference{index:02d}: Research methods and practical applications
    for the analysis of scientific data and the preparation of academic reports}},
  year = {{2024}},
  location = {{Example City}},
  publisher = {{Example Research Press}}
}}""")
Path(sys.argv[1]).write_text("\n".join(entries), encoding="utf-8")
PY
    if ! (cd "$work" && latexmk -xelatex main.tex >build.log 2>&1); then
      tail -100 "$work/build.log" >&2
      exit 1
    fi
    if [[ "$type" == master ]]; then
      expected="西北农林科技大学硕士进展报告"
    else
      expected="西北农林科技大学博士进展报告"
    fi
    python3 "$root/scripts/check-running-headers.py" "$work/main.pdf" "$expected" body
    echo "PASS: $type-$sided"
  done
done
