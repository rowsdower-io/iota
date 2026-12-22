# Iota

![Iota](docs/screenshots/iota-omarchy.png)

Practice QWERTY touch typing with verses from the public-domain [Berean Standard Bible](https://bereanbible.com/bsb.txt), guided by an animated keyboard and two-hand finger placement diagram.

## What it does

- Bundles all 66 books (31,086 non-empty verses) of the Berean Standard Bible with normalized QWERTY punctuation for instant offline practice, starting on **John 1:1** by default.
- Highlights mistyped characters in red and requires `Backspace` to fix them before completing a verse, just like normal typing.
- Animates finger placement at the bottom: color-coded finger zones, home-row resting indicators (`A S D F` / `J K L ;`), animated reach trails from home row to the next key, opposite-hand Shift hints, key press/error feedback, and a two-hand diagram lifting the active finger(s).
- Supports multiple passwordless user profiles (for families and classrooms), each with their own place in scripture, practice mode, daily verse goal, and progress history.
- Includes a Progress Dashboard (`Ctrl+G`) graphing WPM over time, accuracy over time, daily verses typed (last 14 days with a goal line), day streaks, and recent completed verses.
- Tracks live WPM, accuracy, completed verse count, and saves progress atomically (`QSaveFile`).
- Includes six practice modes (Scripture, Short Verses, Home Row Focus, Smooth Flow, Punctuation & Capitals, Psalms & Proverbs) plus a Book & Chapter picker.
- Follows the Omarchy desktop theme (light and dark), Hyprland corner rounding, and language live.

## Keyboard shortcuts

| Key | Action |
| --- | --- |
| Any printable key | Type the next character |
| `Backspace` | Step back one character |
| `Enter` | Advance to the next verse after completing one |
| `Tab` | Restart the current verse |
| `Ctrl+U` | Switch or add user (passwordless) |
| `Ctrl+G` | Show progress and graphs |
| `Ctrl+N` / `Ctrl+Right` | Next verse |
| `Ctrl+P` / `Ctrl+Left` | Previous verse |
| `Ctrl+R` | Random verse |
| `Ctrl+B` | Choose passage (book and chapter) |
| `Ctrl+M` | Switch practice mode |
| `F1` / `Ctrl+?` | Show or hide the shortcuts |
| `Ctrl+Q` | Quit |

## Build and test

```bash
bin/build
bin/test
cmake --install build --prefix ~/.local
```

## License

MIT. Scripture text is the public-domain Berean Standard Bible (BereanBible.com).
