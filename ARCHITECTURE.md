# How a tap becomes text

1. KeyLayout computes frames for the current layer. KeyboardView draws those frames and uses the same rectangles for nearest-key hit testing. It commits an earlier pending tap when a second finger lands.
2. KeyboardViewController receives a KeyAction. It reads the host field through UITextDocumentProxy and owns the active layer, capitalization and field preferences.
3. For a delimiter, TypingEngine asks SuggestionEngine for an allowed replacement. AutoFix runs first, then the supplementary lexicon. Spelling guesses appear only in the suggestion bar.
4. The controller applies a TypingEdit by deleting characters and inserting text. It refreshes the bar from the resulting context.

## State that spans taps

TypingEngine remembers the last automatic edit. Undo requires the inserted suffix to still be present. Backspace drops the delimiter and suppresses the same fix on immediate recommit. The bar's Undo keeps the delimiter. A second consecutive space within 0.5 seconds can insert a period when TextContext permits it.

Cursor movement, external text or selection changes and keyboard appearance reset transient edit state. Verify host callbacks on device when changing these paths.

## Emoji and storage

The extension decodes the bundled catalog off the main thread and filters by supported emoji version. If the panel is already open when loading finishes, the controller reloads it. Search prioritizes shortcode matches and uses usage scores to break ties.

Extension defaults store tone choices and up to 64 emoji usage scores with a seven-day half-life. Tapping a misspelled original word explicitly teaches UITextChecker. The setup app reads the enabled keyboard list and keeps its test text in view state.
