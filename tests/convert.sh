#!/bin/bash
# Tests for the File Converter Files (Folio) plugin. Runs the plugin's command the way
# Folio does (selected paths as arguments, the chosen format in FOLIO_TARGET)
# against real files, and checks what lands beside them.
set -uo pipefail

here=$(cd "$(dirname "$0")" && pwd)
plugin="$here/../folio/file-converter"
cmd="$plugin/convert"

work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
export XDG_CACHE_HOME="$work/cache"

pass=0 fail=0
ok()  { pass=$((pass + 1)); printf '  ok   %s\n' "$1"; }
bad() { fail=$((fail + 1)); printf '  FAIL %s\n' "$1"; [[ -n "${2:-}" ]] && printf '       %s\n' "$2"; }

run() { # run <target> <files...>  -> sets out, rc
  out=$(cd "$plugin" && FOLIO_PLUGIN_DIR="$plugin" FOLIO_TARGET="$1" "$cmd" "${@:2}" 2>"$work/stderr")
  rc=$?
}

mime() { file -b --mime-type -- "$1"; }

expect_file() { # expect_file <name> <path> <mime-substring>
  if [[ -f "$2" ]] && [[ "$(mime "$2")" == *"$3"* ]]; then ok "$1"
  else bad "$1" "missing or wrong type: $2 ($( [[ -f "$2" ]] && mime "$2" || echo none))"; fi
}

# --- fixtures -------------------------------------------------------------
fx="$work/fixtures"; mkdir -p "$fx"
printf '# Title\n\nSome **bold** text.\n\n| a | b |\n|---|---|\n| 1 | 2 |\n' > "$fx/notes.md"
printf 'name,city\nAhmed,Cairo\nZoë,Zürich\n' > "$fx/people.csv"
cat > "$fx/book.fods" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<office:document xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" xmlns:table="urn:oasis:names:tc:opendocument:xmlns:table:1.0" xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0" office:version="1.2" office:mimetype="application/vnd.oasis.opendocument.spreadsheet">
<office:body><office:spreadsheet>
<table:table table:name="Sales"><table:table-row><table:table-cell><text:p>a</text:p></table:table-cell><table:table-cell><text:p>b</text:p></table:table-cell></table:table-row></table:table>
<table:table table:name="Costs"><table:table-row><table:table-cell><text:p>x</text:p></table:table-cell></table:table-row></table:table>
</office:spreadsheet></office:body></office:document>
EOF
# A text document with a picture in it, and a two-slide presentation.
ffmpeg -loglevel error -f lavfi -i color=c=red:s=16x16 -frames:v 1 "$work/dot.png"
cat > "$fx/pic.fodt" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<office:document xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0" xmlns:draw="urn:oasis:names:tc:opendocument:xmlns:drawing:1.0" xmlns:svg="urn:oasis:names:tc:opendocument:xmlns:svg-compatible:1.0" office:version="1.2" office:mimetype="application/vnd.oasis.opendocument.text">
<office:body><office:text><text:p>Hello picture<draw:frame draw:name="p" text:anchor-type="as-char" svg:width="1cm" svg:height="1cm"><draw:image><office:binary-data>$(base64 -w0 "$work/dot.png")</office:binary-data></draw:image></draw:frame></text:p></office:text></office:body></office:document>
EOF
cat > "$fx/deck.fodp" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<office:document xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" xmlns:draw="urn:oasis:names:tc:opendocument:xmlns:drawing:1.0" xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0" xmlns:svg="urn:oasis:names:tc:opendocument:xmlns:svg-compatible:1.0" office:version="1.2" office:mimetype="application/vnd.oasis.opendocument.presentation">
<office:body><office:presentation>
<draw:page draw:name="One"><draw:frame svg:x="2cm" svg:y="2cm" svg:width="20cm" svg:height="3cm"><draw:text-box><text:p>Slide one</text:p></draw:text-box></draw:frame></draw:page>
<draw:page draw:name="Two"><draw:frame svg:x="2cm" svg:y="2cm" svg:width="20cm" svg:height="3cm"><draw:text-box><text:p>Slide two</text:p></draw:text-box></draw:frame></draw:page>
</office:presentation></office:body></office:document>
EOF
# A spreadsheet with a picture on its sheet; LibreOffice writes such
# pictures beside the HTML, whatever EmbedImages says.
cat > "$fx/pic book.fods" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<office:document xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" xmlns:table="urn:oasis:names:tc:opendocument:xmlns:table:1.0" xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0" xmlns:draw="urn:oasis:names:tc:opendocument:xmlns:drawing:1.0" xmlns:svg="urn:oasis:names:tc:opendocument:xmlns:svg-compatible:1.0" office:version="1.2" office:mimetype="application/vnd.oasis.opendocument.spreadsheet">
<office:body><office:spreadsheet><table:table table:name="Pic"><table:shapes><draw:frame draw:name="p" svg:x="1cm" svg:y="1cm" svg:width="2cm" svg:height="2cm"><draw:image><office:binary-data>$(base64 -w0 "$work/dot.png")</office:binary-data></draw:image></draw:frame></table:shapes>
<table:table-row><table:table-cell><text:p>with a picture</text:p></table:table-cell></table:table-row></table:table></office:spreadsheet></office:body></office:document>
EOF
prof="-env:UserInstallation=file://$work/fixture-profile"
( cd "$fx" && soffice "$prof" --headless --convert-to docx notes.md >/dev/null 2>&1 \
  && soffice "$prof" --headless --convert-to xlsx book.fods >/dev/null 2>&1 \
  && soffice "$prof" --headless --convert-to docx pic.fodt >/dev/null 2>&1 \
  && soffice "$prof" --headless --convert-to xlsx "pic book.fods" >/dev/null 2>&1 \
  && soffice "$prof" --headless --convert-to rtf notes.docx >/dev/null 2>&1 \
  && soffice "$prof" --headless --convert-to pptx deck.fodp >/dev/null 2>&1 \
  && soffice "$prof" --headless --convert-to "ppt:MS PowerPoint 97" deck.pptx >/dev/null 2>&1 \
  && soffice "$prof" --headless --convert-to odp deck.pptx >/dev/null 2>&1 ) \
  || { echo "could not build fixtures"; exit 1; }

# Two seconds of tone, tagged, with cover art where the format holds it;
# a 24-bit FLAC; a short video with sound and one without.
a=(ffmpeg -loglevel error -y)
tags=(-metadata title="Test Tone" -metadata artist="File Converter")
"${a[@]}" -f lavfi -i color=c=blue:s=64x64 -frames:v 1 "$work/cover.png"
"${a[@]}" -f lavfi -i "sine=f=440:d=2" -i "$work/cover.png" -map 0 -map 1 -c:a flac -c:v copy \
  -disposition:v attached_pic "${tags[@]}" "$fx/tone.flac"
"${a[@]}" -f lavfi -i "sine=f=440:d=2" -i "$work/cover.png" -map 0 -map 1 -c:a libmp3lame -c:v copy \
  -disposition:v attached_pic "${tags[@]}" "$fx/tone.mp3"
"${a[@]}" -f lavfi -i "sine=f=440:d=2" -c:a pcm_s16le "${tags[@]}" "$fx/tone.wav"
"${a[@]}" -f lavfi -i "sine=f=440:d=2" -c:a libvorbis "${tags[@]}" "$fx/tone.ogg"
"${a[@]}" -f lavfi -i "sine=f=440:d=2" -c:a libopus "${tags[@]}" "$fx/tone.opus"
"${a[@]}" -f lavfi -i "sine=f=440:d=2" -c:a aac "${tags[@]}" "$fx/tone.m4a"
"${a[@]}" -f lavfi -i "sine=f=440:d=2" -c:a flac -sample_fmt s32 "$fx/deep.flac"
"${a[@]}" -f lavfi -i testsrc=s=160x120:d=2 -f lavfi -i "sine=f=440:d=2" -c:v mpeg4 -c:a aac \
  -shortest "$fx/clip.mp4"
"${a[@]}" -f lavfi -i testsrc=s=160x120:d=2 -c:v mpeg4 "$fx/silent.mp4"
for f in tone.flac tone.mp3 tone.wav tone.ogg tone.opus tone.m4a deep.flac clip.mp4 silent.mp4; do
  [[ -s "$fx/$f" ]] || { echo "could not build fixture $f"; exit 1; }
done

fresh() { # fresh <fixture> -> path of a copy in its own folder
  local d; d=$(mktemp -d "$work/case.XXXX"); cp -- "$fx/$1" "$d/"; printf '%s/%s' "$d" "$1"
}

# --- manifest -------------------------------------------------------------
echo "manifest"
if jq -e '.folio == 1' "$plugin/manifest.json" >/dev/null 2>&1; then ok "manifest is valid JSON for folio 1"
else bad "manifest is valid JSON for folio 1"; fi
ids=$(jq -r '.actions[].targets[].id' "$plugin/manifest.json" | sort -u | tr '\n' ' ')
for t in $ids; do
  run "$t"  # no files: must fail because of the files, not the target
  if grep -q "Unsupported target" "$work/stderr"; then bad "script knows target $t"; else ok "script knows target $t"; fi
done
dups=$(jq -r '.actions[] | [.targets[].id] | group_by(.) | map(select(length > 1)) | length' "$plugin/manifest.json" | sort -u)
[[ "$dups" == "0" ]] && ok "no duplicate targets in an action" || bad "no duplicate targets in an action"
jq -e '.actions[] | select(.files != true)' "$plugin/manifest.json" >/dev/null \
  && bad "every action is files-only" || ok "every action is files-only"
jq -r '.actions[].label, .actions[].busy, .actions[].targets[].name' "$plugin/manifest.json" | sort -u > "$work/labels"
missing=$(while read -r l; do jq -e --arg l "$l" 'has($l)' "$plugin/i18n/en.json" >/dev/null || echo "$l"; done < "$work/labels")
[[ -z "$missing" ]] && ok "en.json lists every label" || bad "en.json lists every label" "$missing"

# --- documents ------------------------------------------------------------
echo "documents"
f=$(fresh notes.docx); run md "$f"
expect_file "docx -> md" "${f%.docx}.md" "text/"
grep -q "bold" "${f%.docx}.md" 2>/dev/null && ok "docx -> md keeps the text" || bad "docx -> md keeps the text"
f=$(fresh notes.docx); run pdf "$f";  expect_file "docx -> pdf" "${f%.docx}.pdf" "application/pdf"
f=$(fresh notes.docx); run odt "$f";  expect_file "docx -> odt" "${f%.docx}.odt" "opendocument.text"
f=$(fresh notes.docx); run doc "$f";  expect_file "docx -> doc" "${f%.docx}.doc" "msword"
f=$(fresh notes.md);   run docx "$f"; expect_file "md -> docx" "${f%.md}.docx" "wordprocessingml"
f=$(fresh notes.md);   run pdf "$f";  expect_file "md -> pdf" "${f%.md}.pdf" "application/pdf"
grep -q '"notice"' <<<"$out" && ok "success prints a notice" || bad "success prints a notice" "$out"

f=$(fresh notes.docx); run rtf "$f";  expect_file "docx -> rtf" "${f%.docx}.rtf" "rtf"
f=$(fresh notes.docx); run txt "$f";  expect_file "docx -> txt" "${f%.docx}.txt" "text/plain"
grep -q "bold" "${f%.docx}.txt" 2>/dev/null && ok "docx -> txt keeps the text" || bad "docx -> txt keeps the text"
[[ "$(head -c3 "${f%.docx}.txt" | od -An -tx1 | tr -d ' ')" != "efbbbf" ]] \
  && ok "txt has no byte-order mark" || bad "txt has no byte-order mark"
f=$(fresh pic.docx); run html "$f"; d=$(dirname "$f")
expect_file "docx -> html" "${f%.docx}.html" "text/html"
[[ $(ls "$d" | wc -l) == 2 ]] && grep -q 'data:image' "${f%.docx}.html" 2>/dev/null \
  && ok "html keeps pictures inside the one file" || bad "html keeps pictures inside the one file" "$(ls "$d")"
grep -q '"Converted."' <<<"$out" && ok "html says Converted." || bad "html says Converted." "$out"
f=$(fresh notes.rtf); run docx "$f"; expect_file "rtf -> docx" "${f%.rtf}.docx" "wordprocessingml"
f=$(fresh notes.rtf); run md "$f";   expect_file "rtf -> md" "${f%.rtf}.md" "text/"
f=$(fresh notes.rtf); run pdf "$f";  expect_file "rtf -> pdf" "${f%.rtf}.pdf" "application/pdf"
f=$(fresh notes.rtf); run odt "$f";  expect_file "rtf -> odt" "${f%.rtf}.odt" "opendocument.text"
f=$(fresh notes.md);  run html "$f"; expect_file "md -> html" "${f%.md}.html" "text/html"
grep -q "<table" "${f%.md}.html" 2>/dev/null && ok "md -> html keeps the table" || bad "md -> html keeps the table"

# --- presentations --------------------------------------------------------
echo "presentations"
f=$(fresh deck.pptx); run pdf "$f"; expect_file "pptx -> pdf" "${f%.pptx}.pdf" "application/pdf"
pdfinfo "${f%.pptx}.pdf" 2>/dev/null | grep -q "Pages: *2" && ok "pptx -> pdf has every slide" || bad "pptx -> pdf has every slide"
f=$(fresh deck.pptx); run ppt "$f"; expect_file "pptx -> ppt" "${f%.pptx}.ppt" "ms-powerpoint"
f=$(fresh deck.pptx); run odp "$f"; expect_file "pptx -> odp" "${f%.pptx}.odp" "opendocument.presentation"
f=$(fresh deck.ppt);  run pptx "$f"; expect_file "ppt -> pptx" "${f%.ppt}.pptx" "presentationml"
f=$(fresh deck.ppt);  run pdf "$f";  expect_file "ppt -> pdf" "${f%.ppt}.pdf" "application/pdf"
f=$(fresh deck.odp);  run pptx "$f"; expect_file "odp -> pptx" "${f%.odp}.pptx" "presentationml"
f=$(fresh deck.odp);  run ppt "$f";  expect_file "odp -> ppt" "${f%.odp}.ppt" "ms-powerpoint"

# --- spreadsheets ---------------------------------------------------------
echo "spreadsheets"
f=$(fresh people.csv); run xlsx "$f"; expect_file "csv -> xlsx" "${f%.csv}.xlsx" "spreadsheetml"
back=$(dirname "$f")/back; mkdir "$back"; cp "${f%.csv}.xlsx" "$back/"
run csv "$back/people.xlsx"
expect_file "single-sheet xlsx -> one csv named after the file" "$back/people.csv" "text/"
grep -q "Zürich" "$back/people.csv" 2>/dev/null && ok "csv round trip keeps UTF-8" || bad "csv round trip keeps UTF-8"
f=$(fresh book.xlsx); run csv "$f"; d=$(dirname "$f")
expect_file "multi-sheet xlsx -> csv per sheet (Sales)" "$d/book-Sales.csv" "text/"
expect_file "multi-sheet xlsx -> csv per sheet (Costs)" "$d/book-Costs.csv" "text/"
f=$(fresh book.xlsx); run pdf "$f";  expect_file "xlsx -> pdf" "${f%.xlsx}.pdf" "application/pdf"
f=$(fresh book.xlsx); run ods "$f";  expect_file "xlsx -> ods" "${f%.xlsx}.ods" "opendocument.spreadsheet"
f=$(fresh book.xlsx); run xls "$f";  expect_file "xlsx -> xls" "${f%.xlsx}.xls" "ms-excel"

f=$(fresh book.xlsx); run html "$f"
expect_file "xlsx -> html" "${f%.xlsx}.html" "text/html"
grep -q "Sales" "${f%.xlsx}.html" 2>/dev/null && grep -q "Costs" "${f%.xlsx}.html" \
  && ok "xlsx -> html has every sheet" || bad "xlsx -> html has every sheet"
f=$(fresh "pic book.xlsx"); run html "$f"; d=$(dirname "$f")
[[ $(ls "$d" | wc -l) == 2 ]] && grep -q 'src="data:image/' "$d/pic book.html" 2>/dev/null \
  && ok "xlsx -> html keeps pictures inside the one file" || bad "xlsx -> html keeps pictures inside the one file" "$(ls "$d")"
grep -q '"Converted."' <<<"$out" && ok "xlsx with a picture -> html says Converted." || bad "xlsx with a picture -> html says Converted." "$out"
# Pictures past the size limits (lowered here) stop the page with a clear
# error rather than building it in memory.
for limit in FILE_CONVERTER_PICTURE_LIMIT FILE_CONVERTER_PICTURES_LIMIT; do
  f=$(fresh "pic book.xlsx"); d=$(dirname "$f")
  declare -x "$limit=100"; run html "$f"; unset "$limit"
  [[ $rc -ne 0 && $(ls -A "$d" | wc -l) == 1 ]] && grep -q "too big to make into one web page" <<<"$out" \
    && ok "pictures past $limit are refused, leaving nothing" || bad "pictures past $limit are refused, leaving nothing" "$out | $(ls -A "$d")"
done

# --- audio ----------------------------------------------------------------
echo "audio"
codec() { ffprobe -v error -select_streams a:0 -show_entries stream=codec_name -of default=nw=1:nk=1 -- "$1" 2>/dev/null; }
title() { # the title tag, wherever the format keeps it
  local t; t=$(ffprobe -v error -show_entries format_tags=title -of default=nw=1:nk=1 -- "$1" 2>/dev/null)
  [[ -n "$t" ]] || t=$(ffprobe -v error -select_streams a:0 -show_entries stream_tags=title -of default=nw=1:nk=1 -- "$1" 2>/dev/null)
  printf '%s' "$t"
}
cover() { ffprobe -v error -select_streams v -show_entries stream_disposition=attached_pic -of default=nw=1:nk=1 -- "$1" 2>/dev/null | grep -q 1; }
seconds() { ffprobe -v error -show_entries format=duration -of default=nw=1:nk=1 -- "$1" 2>/dev/null | cut -d. -f1; }
declare -A want=([mp3]=mp3 [flac]=flac [wav]=pcm_s16le [ogg]=vorbis [opus]=opus [m4a]=aac)
for src in mp3 flac wav ogg opus m4a; do
  for t in mp3 flac wav ogg opus m4a; do
    [[ $t == "$src" ]] && continue
    f=$(fresh "tone.$src"); run "$t" "$f"; o="${f%.*}.$t"
    if [[ $rc == 0 && "$(codec "$o")" == "${want[$t]}" && "$(seconds "$o")" == 2 ]]; then ok "$src -> $t"
    else bad "$src -> $t" "rc=$rc codec=$(codec "$o") seconds=$(seconds "$o") $(tail -c 300 "$work/stderr")"; fi
    [[ "$(title "$o")" == "Test Tone" ]] && ok "$src -> $t keeps the tags" || bad "$src -> $t keeps the tags" "title=$(title "$o")"
  done
done
for t in mp3 flac m4a; do
  src=flac; [[ $t == flac ]] && src=mp3
  f=$(fresh "tone.$src"); run "$t" "$f"
  cover "${f%.*}.$t" && ok "$src -> $t keeps the cover art" || bad "$src -> $t keeps the cover art" "$(tail -c 300 "$work/stderr")"
done
f=$(fresh tone.flac); run ogg "$f"
[[ "$(codec "${f%.*}.ogg")" == vorbis ]] && ok "cover art is left out where it doesn't fit (flac -> ogg)" \
  || bad "cover art is left out where it doesn't fit (flac -> ogg)"
f=$(fresh deep.flac); run wav "$f"
[[ "$(codec "${f%.*}.wav")" == pcm_s24le ]] && ok "24-bit flac -> 24-bit wav" || bad "24-bit flac -> 24-bit wav" "$(codec "${f%.*}.wav")"
f=$(fresh tone.ogg); run ogg "$f"
[[ $rc -ne 0 ]] && grep -q "already" <<<"$out" && ok "ogg -> ogg says it's already that format" \
  || bad "ogg -> ogg says it's already that format" "$out"
f=$(fresh tone.opus); run opus "$f"
[[ $rc -ne 0 && ! -e "${f%.opus}-2.opus" ]] && ok "opus -> opus writes nothing" || bad "opus -> opus writes nothing"

f=$(fresh clip.mp4); run mp3 "$f"; o="${f%.mp4}.mp3"
[[ "$(codec "$o")" == mp3 ]] && ! ffprobe -v error -select_streams v -show_entries stream=index -of csv=p=0 "$o" | grep -q . \
  && ok "video -> mp3, sound only" || bad "video -> mp3, sound only" "$(tail -c 300 "$work/stderr")"
f=$(fresh clip.mp4); run m4a "$f"; o="${f%.mp4}.m4a"
[[ "$(codec "$o")" == aac ]] && ! ffprobe -v error -select_streams v -show_entries stream=index -of csv=p=0 "$o" | grep -q . \
  && ok "video -> m4a, sound only" || bad "video -> m4a, sound only"
f=$(fresh silent.mp4); run mp3 "$f"
[[ $rc -ne 0 && ! -e "${f%.mp4}.mp3" ]] && grep -q "no sound" <<<"$out" \
  && ok "a video without sound is refused" || bad "a video without sound is refused" "$out"
[[ -z "$(find "$(dirname "$f")" -name '.convert.*')" ]] && ok "refusing leaves no temp folder" || bad "refusing leaves no temp folder"
f=$(fresh tone.mp3); run pdf "$f"
[[ $rc -ne 0 ]] && ok "refuses mp3 -> pdf" || bad "refuses mp3 -> pdf"
d=$(mktemp -d "$work/case.XXXX"); cp "$fx/tone.mp3" "$d/a.mp3"; cp "$fx/tone.mp3" "$d/b.mp3"
run flac "$d/a.mp3" "$d/b.mp3"
[[ -f "$d/a.flac" && -f "$d/b.flac" ]] && grep -q '"Converted %1 files."' <<<"$out" \
  && ok "converts several audio files at once" || bad "converts several audio files at once" "$out"
d=$(mktemp -d "$work/case.XXXX"); cp "$fx/tone.mp3" "$d/-my song 'live'.mp3"
run wav "$d/-my song 'live'.mp3"; [[ "$(codec "$d/-my song 'live'.wav")" == pcm_s16le ]] \
  && ok "handles odd audio file names" || bad "handles odd audio file names" "$(cat "$work/stderr")"

# A playlist or concat list wearing a media file's name must not get ffmpeg
# to read other files (or anything off the network).
d=$(mktemp -d "$work/case.XXXX"); cp "$fx/tone.mp3" "$d/real.mp3"
printf '#EXTM3U\n#EXT-X-TARGETDURATION:2\n#EXTINF:2,\nreal.mp3\n#EXT-X-ENDLIST\n' > "$d/list.mp3"
printf "ffconcat version 1.0\nfile 'real.mp3'\n" > "$d/cat.m4a"
cp "$d/list.mp3" "$d/movie.mkv"
for pair in "list.mp3 wav" "cat.m4a mp3" "movie.mkv mp3"; do
  set -- $pair; run "$2" "$d/$1"
  [[ $rc -ne 0 && ! -e "$d/${1%.*}.$2" ]] && ok "a playlist named $1 is refused" || bad "a playlist named $1 is refused" "$out"
done
set --

# --- safety ---------------------------------------------------------------
echo "safety"
f=$(fresh notes.docx); d=$(dirname "$f"); echo "keep me" > "$d/notes.md"
run md "$f"
[[ "$(cat "$d/notes.md")" == "keep me" ]] && ok "never overwrites an existing file" || bad "never overwrites an existing file"
expect_file "writes notes-2.md instead" "$d/notes-2.md" "text/"
[[ -f "$f" ]] && ok "keeps the original" || bad "keeps the original"
[[ -z "$(find "$d" -name '.convert.*')" ]] && ok "leaves no temp folder" || bad "leaves no temp folder"

f=$(fresh people.csv); run md "$f"
[[ $rc -ne 0 ]] && ok "refuses a conversion that doesn't fit the file (csv -> md)" || bad "refuses csv -> md"
[[ ! -e "${f%.csv}.md" ]] && ok "writes nothing when refusing" || bad "writes nothing when refusing"

run bogus "$fx/notes.md"
[[ $rc -ne 0 ]] && ok "rejects an unknown target" || bad "rejects an unknown target"

d=$(mktemp -d "$work/case.XXXX"); cp "$fx/notes.md" "$d/my notes 'v2'.md"
run docx "$d/my notes 'v2'.md"; expect_file "handles spaces and quotes in names" "$d/my notes 'v2'.docx" "wordprocessingml"

d=$(mktemp -d "$work/case.XXXX"); cp "$fx/notes.md" "$d/a.md"; cp "$fx/notes.md" "$d/b.md"
run docx "$d/a.md" "$d/b.md"
[[ -f "$d/a.docx" && -f "$d/b.docx" ]] && ok "converts several files at once" || bad "converts several files at once"
grep -q '"Converted %1 files."' <<<"$out" && ok "reports the count for several" || bad "reports the count for several" "$out"

echo
echo "$pass passed, $fail failed"
(( fail == 0 ))
