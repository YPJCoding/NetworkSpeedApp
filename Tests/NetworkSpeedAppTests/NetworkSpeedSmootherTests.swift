import Testing
@testable import NetworkSpeedCore

struct NetworkSpeedSmootherTests {
    private let active = NetworkSpeed(downloadBytesPerSecond: 1_000, uploadBytesPerSecond: 400)

    @Test func zeroGapSmoothing() {
        var smoother = NetworkSpeedSmoother()
        let firstSample = smoother.append(active, duration: 1, window: 2)
        #expect(firstSample == active)

        let afterOneIdleSample = smoother.append(.zero, duration: 1, window: 3)
        #expect(afterOneIdleSample.downloadBytesPerSecond == 500)
        #expect(afterOneIdleSample.uploadBytesPerSecond == 200)

        let afterTwoIdleSamples = smoother.append(.zero, duration: 1, window: 3)
        #expect(afterTwoIdleSamples.downloadBytesPerSecond > 0)
        let afterThreeIdleSamples = smoother.append(.zero, duration: 1, window: 3)
        #expect(afterThreeIdleSamples == .zero)
    }

    @Test func smoothsAcrossFiveSecondSamples() {
        var smoother = NetworkSpeedSmoother()
        let window = NetworkSpeedSmoother.window(for: 5)
        let firstSample = smoother.append(active, duration: 5, window: window)
        let oneIdleSample = smoother.append(.zero, duration: 5, window: window)
        let twoIdleSamples = smoother.append(.zero, duration: 5, window: window)

        #expect(firstSample == active)
        #expect(oneIdleSample == NetworkSpeed(downloadBytesPerSecond: 500, uploadBytesPerSecond: 200))
        #expect(twoIdleSamples == .zero)
    }
}
