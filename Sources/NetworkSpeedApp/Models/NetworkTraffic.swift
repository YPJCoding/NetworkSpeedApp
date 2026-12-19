import Foundation

struct InterfaceTraffic: Sendable, Equatable {
    let name: String
    let receivedBytes: UInt64
    let sentBytes: UInt64
    let isUp: Bool
    let isRunning: Bool

    var isPhysical: Bool { NetworkInterfacePolicy.isPhysical(name) }
}

package struct NetworkTrafficSnapshot: Sendable, Equatable {
    let interfaces: [String: InterfaceTraffic]
}

package struct NetworkSpeed: Sendable, Equatable {
    package var downloadBytesPerSecond: Double
    package var uploadBytesPerSecond: Double

    package static let zero = NetworkSpeed(downloadBytesPerSecond: 0, uploadBytesPerSecond: 0)
}

package struct TrafficCalculation: Sendable, Equatable {
    package let speed: NetworkSpeed
    let receivedDelta: UInt64
    let sentDelta: UInt64
    package let hasValidSample: Bool
}
