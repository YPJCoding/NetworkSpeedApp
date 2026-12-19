import Testing
@testable import NetworkSpeedCore

@Test func formatsTrafficSpeed() {
    #expect(TrafficFormatter.speed(0) == "0 KB/s")
    #expect(TrafficFormatter.speed(9 * 1024) == "0 KB/s")
    #expect(TrafficFormatter.speed(10 * 1024) == "10.0 KB/s")
    #expect(TrafficFormatter.speed(1024) == "0 KB/s")
    #expect(TrafficFormatter.speed(1024 * 1024) == "1.0 MB/s")
    #expect(TrafficFormatter.speed(512 * 1024 * 1024) == "512 MB/s")
    #expect(TrafficFormatter.speed(1024 * 1024 * 1024) == "1.0 GB/s")
    #expect(TrafficFormatter.speed(128 * 1024 * 1024 * 1024) == "128 GB/s")
}
