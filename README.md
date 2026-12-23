# File Converter

Convert documents, spreadsheets, presentations and audio from the right-click menu in Files. Right-click a file, open **Convert To**, and pick a format. Only the conversions that make sense for that file are offered.

![File Converter](preview.gif)

## Supported conversions

| Right-click a… | Convert To offers |
|---|---|
| Word document (`.docx`) | Markdown, PDF, Word 97–2003 (`.doc`), OpenDocument Text (`.odt`), Rich Text (`.rtf`), Plain Text (`.txt`), Web Page (`.html`) |
| Word 97–2003 document (`.doc`) | Word (`.docx`), Markdown, PDF, OpenDocument Text (`.odt`), Rich Text, Plain Text, Web Page |
| OpenDocument Text (`.odt`) | Word (`.docx`), Markdown, PDF, Word 97–2003 (`.doc`), Rich Text, Plain Text, Web Page |
| Rich Text (`.rtf`) | Word (`.docx`), Markdown, PDF, OpenDocument Text (`.odt`) |
| Markdown (`.md`) | Word (`.docx`), PDF, Web Page (`.html`) |
| Excel workbook (`.xlsx`) | CSV, PDF, Excel 97–2003 (`.xls`), OpenDocument Sheet (`.ods`), Web Page (`.html`) |
| Excel 97–2003 workbook (`.xls`) | Excel (`.xlsx`), CSV, PDF, OpenDocument Sheet (`.ods`), Web Page |
| OpenDocument Sheet (`.ods`) | Excel (`.xlsx`), CSV, PDF, Excel 97–2003 (`.xls`), Web Page |
| CSV (`.csv`) | Excel (`.xlsx`) |
| PowerPoint (`.pptx`) | PDF, PowerPoint 97–2003 (`.ppt`), OpenDocument Presentation (`.odp`) |
| PowerPoint 97–2003 (`.ppt`) | PowerPoint (`.pptx`), PDF, OpenDocument Presentation (`.odp`) |
| OpenDocument Presentation (`.odp`) | PowerPoint (`.pptx`), PDF, PowerPoint 97–2003 (`.ppt`) |
| MP3, FLAC, WAV, M4A | each of the others, plus OGG Vorbis and Opus |
| OGG (`.ogg`, `.oga`) and Opus (`.opus`) | MP3, FLAC, WAV, M4A, OGG Vorbis, Opus |
| Any video | MP3 or M4A, sound only |

Audio is encoded as:

| Format | Setting |
|---|---|
| MP3 | LAME VBR, quality 2 (about 190 kbps) |
| M4A | AAC, 256 kbps |
| OGG | Vorbis, quality 6 |
| Opus | 160 kbps |
| FLAC, WAV | lossless; WAV keeps 24-bit sources at 24 bits |

- **Saved next to the original.** `Report.docx` becomes `Report.pdf` in the same folder, and the original is kept.
- **Nothing is overwritten.** If `Report.pdf` already exists, the new file is `Report-2.pdf`.
- **One CSV per sheet.** A workbook with several sheets becomes `Budget-Income.csv`, `Budget-Expenses.csv` and so on; one with a single sheet becomes `Budget.csv`. CSV files are written and read as UTF-8 with commas.
- **Several files at once.** Select files of the same type and convert them together. The menu only appears when every selected file is the same type, and never on folders.
- **Works while LibreOffice is open.** Conversions run in the background with a LibreOffice profile of their own.
- **Tags and cover art come along.** Title, artist, album and the rest carry over between audio formats, and cover art carries over into MP3, FLAC and M4A. A video's sound is taken as it is when it's already MP3 or AAC, so M4A from most videos loses nothing.
- **Web pages are one file.** Pictures in a document are put inside the `.html` rather than beside it. A page whose pictures pass 25 MB each or 50 MB together is refused with a message instead.
- **Ogg and Opus share a menu.** Files can't tell the two apart by name, so both appear in the list; picking the format a file already has does nothing and says so.
- Converting a lossy file (MP3, M4A, OGG, Opus) to FLAC or WAV doesn't bring back quality it already lost; it's there for apps that only take those formats.

## Requirements

- Omarchy with Files (Folio), tested on Folio 0.8.7
- LibreOffice (`libreoffice-fresh`), `ffmpeg` and `jq`, all part of a standard Omarchy install

## Install

```bash
omarchy plugin add https://github.com/ahmedhass349/omarchy-file-converter
omarchy plugin enable io.github.ahmedhass349.file-converter
```

Then press F5 in Files, or reopen it, and right-click a file.

## Remove

```bash
omarchy plugin disable io.github.ahmedhass349.file-converter
omarchy plugin remove io.github.ahmedhass349.file-converter
```

Disabling takes Convert To out of Files; press F5 in Files, or reopen it, to see it go. Nothing is left behind.

## How it works

- Files reads its plugins from `~/.local/share/folio/plugins`, not from Omarchy's plugin folder. `Service.qml` is a headless shell service: when File Converter is enabled it runs `bin/folio-plugin install`, which copies the `folio/file-converter/` folder to `~/.local/share/folio/plugins/file-converter` with a marker file. No configuration file is edited.
- When the service stops, `bin/folio-plugin remove` deletes that copy only if File Converter is no longer enabled in `~/.config/omarchy/shell.json`, so a shell reload or logout leaves it in place. A folder there without the marker is never replaced or deleted.
- `folio/file-converter/manifest.json` adds a Convert To submenu for each file type. `folio/file-converter/convert` checks every selected file first, then runs `soffice --headless --convert-to` (documents) or `ffmpeg` (audio) into a hidden folder beside each file, and moves the result into place under a name that isn't taken.
- ffmpeg is only allowed to read the selected file itself, and only as one of the media formats above, so a playlist or list file renamed to `.mp3` can't make it open other files or anything on the network.

## Tests

```bash
tests/convert.sh        # every conversion, naming and safety rules, against real files
tests/folio-plugin.sh   # install and remove, and the Omarchy manifest
```

## License

MIT
