# Publishing checklist

- Update `pubspec.yaml` version and description.
- Update `CHANGELOG.md` for the release.
- Run `flutter test` and resolve failures.
- Ensure `README.md` reflects current APIs and examples.
- Verify `LICENSE` is correct.
- Tag the release in git and push.
- Run `dart pub publish --dry-run`.
- Publish with `dart pub publish`.
