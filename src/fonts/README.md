# Locally bundled Neon Bento typography

Plus Jakarta Sans variable font: headings, labels, and controls. JetBrains Mono variable font: amounts, percentages, exchange rates, and dates. Both are bundled unchanged with their SIL Open Font License files.

Material Symbols Outlined: official Google Fonts icon-name subset, static outlined 24px / weight 400 configuration. Apache License 2.0; see ../licenses/Apache-2.0.txt. The Unicode codepoint mapping is in ../LedgerIcons.js. Existing financial records keep their stored icon names; their presentation maps to outlined symbols.

DesktopSymbols.ttf adds the reference design’s desktop glyphs. Its family is named Ledger Desktop Symbols to avoid collisions with the preserved mobile subset. DesktopIcons.js maps glyphs from this exact font’s ligature table rather than assuming codepoints from a different font revision. This desktop subset retains the Material Symbols Apache 2.0 notices. The shipped mobile font and glyph mapping are unchanged.

All fonts are compiled into the app and work entirely offline. There are no runtime font downloads.
