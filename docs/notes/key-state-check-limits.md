# Limits of the source-scan checks

- `test/native-key-state.test.mjs` fails closed on any string in an `.onOpenURL` handler, so a log line there is a false alarm (decision `native-key-via-url-scheme`).
- `swiftCode` in `test/swift-code.mjs` does not follow a string nested in an interpolation, so a `//` inside one blanks the rest of its line (decision `native-key-via-url-scheme`).
