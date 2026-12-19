import AppKit
import Testing
@testable import NetworkSpeedApp

@Test @MainActor func rendersMenuBarIcon() {
    let image = MenuBarIconRenderer.twoLine(upload: "1.2 MB/s", download: "8.5 MB/s")
    #expect(image.size == NSSize(width: 61, height: 22))
    #expect(image.isTemplate)
    #expect(image.tiffRepresentation != nil)
}
