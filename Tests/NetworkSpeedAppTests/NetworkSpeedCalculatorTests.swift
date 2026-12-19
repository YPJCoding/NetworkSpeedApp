import Foundation
import Testing
@testable import NetworkSpeedCore

struct NetworkSpeedCalculatorTests {
    private func interface(
        _ name: String,
        received: UInt64,
        sent: UInt64,
        up: Bool = true,
        running: Bool = true
    ) -> InterfaceTraffic {
        InterfaceTraffic(name: name, receivedBytes: received, sentBytes: sent, isUp: up, isRunning: running)
    }

    private func snapshot(_ interfaces: InterfaceTraffic...) -> NetworkTrafficSnapshot {
        NetworkTrafficSnapshot(interfaces: Dictionary(uniqueKeysWithValues: interfaces.map { ($0.name, $0) }))
    }

    private func calculate(
        previous: NetworkTrafficSnapshot?,
        current: NetworkTrafficSnapshot,
        elapsed: TimeInterval = 1
    ) -> TrafficCalculation {
        NetworkSpeedCalculator.calculate(
            previous: previous,
            current: current,
            elapsed: elapsed,
            maximumExpectedInterval: 3
        )
    }

    @Test func firstSample() {
        let result = calculate(previous: nil, current: snapshot(interface("en0", received: 100, sent: 50)))
        #expect(!result.hasValidSample)
        #expect(result.speed == .zero)
    }

    @Test func actualElapsedTime() {
        let result = calculate(
            previous: snapshot(interface("en0", received: 1_000, sent: 2_000)),
            current: snapshot(interface("en0", received: 5_000, sent: 3_000)),
            elapsed: 2
        )
        #expect(result.speed.downloadBytesPerSecond == 2_000)
        #expect(result.speed.uploadBytesPerSecond == 500)
        #expect(result.receivedDelta == 4_000)
        #expect(result.sentDelta == 1_000)
    }

    @Test func counterBeyondFourGiB() {
        let base = UInt64(UInt32.max) + 10_000
        let result = calculate(
            previous: snapshot(interface("en0", received: base, sent: base)),
            current: snapshot(interface("en0", received: base + 8_000, sent: base + 4_000))
        )
        #expect(result.receivedDelta == 8_000)
        #expect(result.sentDelta == 4_000)
    }

    @Test func counterReset() {
        let result = calculate(
            previous: snapshot(interface("en0", received: 10_000, sent: 20_000)),
            current: snapshot(interface("en0", received: 100, sent: 200))
        )
        #expect(!result.hasValidSample)
        #expect(result.speed == .zero)

        let unaffected = calculate(
            previous: snapshot(
                interface("en0", received: 10_000, sent: 10_000),
                interface("en1", received: 1_000, sent: 1_000)
            ),
            current: snapshot(
                interface("en0", received: 100, sent: 100),
                interface("en1", received: 1_500, sent: 1_300)
            )
        )
        #expect(unaffected.receivedDelta == 500)
        #expect(unaffected.sentDelta == 300)
    }

    @Test func aggregatesAllPhysicalInterfaces() {
        let previous = snapshot(
            interface("en0", received: 1_000, sent: 2_000),
            interface("en1", received: 10_000, sent: 20_000)
        )
        let current = snapshot(
            interface("en0", received: 5_000, sent: 3_000),
            interface("en1", received: 11_000, sent: 22_000)
        )
        let result = calculate(previous: previous, current: current)
        #expect(result.receivedDelta == 5_000)
        #expect(result.sentDelta == 3_000)
        #expect(result.speed.downloadBytesPerSecond == 5_000)
        #expect(result.speed.uploadBytesPerSecond == 3_000)
    }

    @Test func ignoresTunnelAndVirtualInterfaces() {
        let previous = snapshot(
            interface("en0", received: 1_000, sent: 1_000),
            interface("utun3", received: 50_000, sent: 40_000),
            interface("lo0", received: 80_000, sent: 80_000),
            interface("bridge100", received: 90_000, sent: 90_000)
        )
        let current = snapshot(
            interface("en0", received: 2_000, sent: 1_500),
            interface("utun3", received: 5_050_000, sent: 4_040_000),
            interface("lo0", received: 8_080_000, sent: 8_080_000),
            interface("bridge100", received: 9_090_000, sent: 9_090_000)
        )
        let result = calculate(previous: previous, current: current)
        #expect(result.receivedDelta == 1_000)
        #expect(result.sentDelta == 500)
        #expect(!NetworkInterfacePolicy.isPhysical("utun3"))
        #expect(!NetworkInterfacePolicy.isPhysical("bridge100"))
    }

    @Test func newAndInactiveInterfaces() {
        let newlyAdded = calculate(
            previous: snapshot(interface("en0", received: 100, sent: 100)),
            current: snapshot(
                interface("en0", received: 200, sent: 200),
                interface("en1", received: 9_000, sent: 9_000)
            )
        )
        #expect(newlyAdded.receivedDelta == 100)

        let inactive = calculate(
            previous: snapshot(interface("en0", received: 100, sent: 100)),
            current: snapshot(interface("en0", received: 200, sent: 200, running: false))
        )
        #expect(!inactive.hasValidSample)

        let onlyTunnel = calculate(
            previous: snapshot(interface("utun3", received: 100, sent: 100)),
            current: snapshot(interface("utun3", received: 200, sent: 200))
        )
        #expect(!onlyTunnel.hasValidSample)
    }

    @Test(arguments: [0.0, 0.01, 5.0])
    func invalidIntervals(elapsed: TimeInterval) {
        let result = calculate(
            previous: snapshot(interface("en0", received: 100, sent: 100)),
            current: snapshot(interface("en0", received: 200, sent: 200)),
            elapsed: elapsed
        )
        #expect(!result.hasValidSample)
    }
}
