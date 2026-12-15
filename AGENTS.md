# Working on Kezar

- Keep key drawing and hit testing on the same geometry. Language predictions must never change hit areas.
- Keep spelling corrections opt-in. Formatting and user shortcuts can run on commit. Preserve immediate undo and respect field settings.
- Keep typed text on device. Avoid logging text or adding network access. Leave RequestsOpenAccess off.
- Keep edit decisions in Core and proxy calls in Keyboard. Add a regression test for changes to typing rules.
- Edit project.yml for target changes. Regenerate with `xcodegen generate` after adding Swift files. Generated project and plist files are ignored.
- Run `bash scripts/test-ios.sh` after generation. Use [TESTING.md](TESTING.md) for device checks and state which checks ran.
- Commit with the identity the original checkout resolves to (`git config user.name` and `git config user.email` there). In a separate clone, copy both before the first commit rather than falling back to a global default.
