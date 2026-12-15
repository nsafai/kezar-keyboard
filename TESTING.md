# Verification

From the repository root with Xcode, an installed iPhone simulator and XcodeGen available, run

```sh
xcodegen generate
bash scripts/test-ios.sh
```

The script selects an available iPhone and runs the KezarKeyboard scheme. CoreTests exercises the plain Swift logic. Use a device for host callbacks and real touch handling.

## Device regression checklist

Enable Kezar in Settings. Try the app's test field and Notes with no Full Access.

| Action | Expected result |
| --- | --- |
| Type `teh` mid-sentence and press space | Spelling stays unchanged |
| Type `dont`, space, backspace, space | First commit adds the apostrophe, second leaves it out |
| Type `dont!` and tap Undo | Original word and punctuation remain |
| Press space twice quickly after a word, then repeat with a one-second pause | Only the rapid pair inserts a period |
| Press space, move to another word ending in a space, then press space | No automatic period |
| Switch fields after a fix, then delete after an identical suffix | Only the last character is deleted |
| Type `:taco:`, `:+1:`, `:-1:` and `7:30` | Three emoji, time unchanged |
| Open emoji immediately on first launch | Grid fills without reopening |
| Overlap two taps, double-tap shift, hold an accented key and slide on space | Press order, caps lock, accents and cursor movement work |
| Try portrait and landscape, with VoiceOver on | Key positions match touches and symbol keys have spoken names |
