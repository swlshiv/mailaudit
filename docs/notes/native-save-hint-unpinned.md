# No test pins the VoiceOver reason on a disabled native Save

`OrphanedModel.saveReason` has a test. Nothing proves that the composer in `native/Manifest/OrphanedView.swift` sets it as the hint, because XCUITest cannot read a hint.
