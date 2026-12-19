import Darwin
import Testing
@testable import NetworkSpeedCore

struct NetworkTrafficMonitorTests {
    private func message(index: UInt16 = 1, flags: Int32 = IFF_UP | IFF_RUNNING) -> [UInt8] {
        var header = if_msghdr2()
        header.ifm_msglen = UInt16(MemoryLayout<if_msghdr2>.size)
        header.ifm_version = UInt8(RTM_VERSION)
        header.ifm_type = UInt8(RTM_IFINFO2)
        header.ifm_index = index
        header.ifm_flags = flags
        header.ifm_data.ifi_ibytes = 5_000_000_000
        header.ifm_data.ifi_obytes = 6_000_000_000
        return withUnsafeBytes(of: &header) { Array($0) }
    }

    @Test func parsesInterfaceInfoAfterUnrelatedMessage() throws {
        var length: UInt16 = 5
        let prefix = withUnsafeBytes(of: &length) { Array($0) } + [UInt8(RTM_VERSION), UInt8(RTM_NEWADDR), 0]
        let result = try NetworkTrafficMonitor.parse(prefix + message() + message(index: 2, flags: IFF_UP)) {
            $0 == 1 ? "en0" : "en1"
        }
        #expect(result.interfaces == [
            "en0": InterfaceTraffic(name: "en0", receivedBytes: 5_000_000_000, sentBytes: 6_000_000_000,
                                    isUp: true, isRunning: true),
            "en1": InterfaceTraffic(name: "en1", receivedBytes: 5_000_000_000, sentBytes: 6_000_000_000,
                                    isUp: true, isRunning: false)
        ])
    }

    @Test func keepsOnlyResolvedPhysicalNonLoopbackInterfaces() throws {
        let buffer = message() + message(index: 2) + message(index: 3, flags: IFF_LOOPBACK) + message(index: 4)
        let names: [UInt16: String] = [1: "en0", 2: "utun0", 3: "en1"]
        let result = try NetworkTrafficMonitor.parse(buffer) { names[$0] }
        #expect(Set(result.interfaces.keys) == ["en0"])
        #expect(result.interfaces.values.allSatisfy { $0.isPhysical })
    }

    @Test func acceptsEmptyBuffer() throws {
        let result = try NetworkTrafficMonitor.parse([]) { _ in nil }
        #expect(result.interfaces.isEmpty)
    }

    @Test func rejectsTruncatedMessages() {
        let valid = message()
        for buffer in [Array(valid.prefix(3)), Array(valid.dropLast()), valid + [0]] {
            #expect(throws: NetworkTrafficMonitorError.self) {
                try NetworkTrafficMonitor.parse(buffer) { _ in nil }
            }
        }
    }

    @Test(arguments: [UInt16(0), 3, 4])
    func rejectsInvalidInterfaceInfoLengths(length: UInt16) {
        var length = length
        let buffer = withUnsafeBytes(of: &length) { Array($0) } + [UInt8(RTM_VERSION), UInt8(RTM_IFINFO2)]
        #expect(throws: NetworkTrafficMonitorError.self) {
            try NetworkTrafficMonitor.parse(buffer) { _ in nil }
        }
    }
}
