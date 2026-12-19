import Darwin
import Foundation

enum NetworkTrafficMonitorError: LocalizedError {
    case sizeQueryFailed(Int32)
    case readFailed(Int32)
    case malformedMessage

    var errorDescription: String? {
        switch self {
        case .sizeQueryFailed(let code): "无法查询网络接口数据大小（errno: \(code)）"
        case .readFailed(let code): "无法读取网络接口数据（errno: \(code)）"
        case .malformedMessage: "系统返回了无效的网络接口消息"
        }
    }
}

package struct NetworkTrafficMonitor: Sendable {
    package init() {}

    package func snapshot() throws -> NetworkTrafficSnapshot {
        var mib: [Int32] = [CTL_NET, PF_ROUTE, 0, 0, NET_RT_IFLIST2, 0]

        var attemptsRemaining = 3
        while true {
            attemptsRemaining -= 1
            var byteCount = 0
            if sysctl(&mib, u_int(mib.count), nil, &byteCount, nil, 0) != 0 {
                let error = errno
                if error == ENOMEM, attemptsRemaining > 0 { continue }
                throw NetworkTrafficMonitorError.sizeQueryFailed(error)
            }
            guard byteCount > 0 else { return NetworkTrafficSnapshot(interfaces: [:]) }

            var buffer = [UInt8](repeating: 0, count: byteCount)
            let readError = buffer.withUnsafeMutableBytes { rawBuffer in
                sysctl(&mib, u_int(mib.count), rawBuffer.baseAddress, &byteCount, nil, 0) == 0 ? 0 : errno
            }
            if readError == ENOMEM, attemptsRemaining > 0 { continue }
            guard readError == 0 else { throw NetworkTrafficMonitorError.readFailed(readError) }
            guard (0...buffer.count).contains(byteCount) else { throw NetworkTrafficMonitorError.malformedMessage }

            buffer.removeLast(buffer.count - byteCount)
            return try Self.parse(buffer, interfaceName: Self.interfaceName)
        }
    }

    static func parse(_ buffer: [UInt8], interfaceName: (UInt16) -> String?) throws -> NetworkTrafficSnapshot {
        var interfaces: [String: InterfaceTraffic] = [:]
        var offset = 0
        let commonHeaderSize = MemoryLayout<UInt16>.size + 2 * MemoryLayout<UInt8>.size
        while offset < buffer.count {
            let remaining = buffer.count - offset
            guard remaining >= commonHeaderSize else {
                throw NetworkTrafficMonitorError.malformedMessage
            }

            let messageLength: Int = buffer.withUnsafeBytes {
                Int($0.loadUnaligned(fromByteOffset: offset, as: UInt16.self))
            }
            let messageType = buffer[offset + 3]
            guard messageLength >= commonHeaderSize, messageLength <= remaining else {
                throw NetworkTrafficMonitorError.malformedMessage
            }

            if Int32(messageType) == RTM_IFINFO2 {
                guard messageLength >= MemoryLayout<if_msghdr2>.size else {
                    throw NetworkTrafficMonitorError.malformedMessage
                }
                let header: if_msghdr2 = buffer.withUnsafeBytes {
                    $0.loadUnaligned(fromByteOffset: offset, as: if_msghdr2.self)
                }
                if let name = interfaceName(header.ifm_index),
                   NetworkInterfacePolicy.isPhysical(name),
                   (header.ifm_flags & IFF_LOOPBACK) == 0 {
                    interfaces[name] = InterfaceTraffic(
                        name: name,
                        receivedBytes: UInt64(header.ifm_data.ifi_ibytes),
                        sentBytes: UInt64(header.ifm_data.ifi_obytes),
                        isUp: (header.ifm_flags & IFF_UP) != 0,
                        isRunning: (header.ifm_flags & IFF_RUNNING) != 0
                    )
                }
            }
            offset += messageLength
        }
        return NetworkTrafficSnapshot(interfaces: interfaces)
    }

    private static func interfaceName(index: UInt16) -> String? {
        var name = [CChar](repeating: 0, count: Int(IF_NAMESIZE))
        guard if_indextoname(UInt32(index), &name) != nil else { return nil }
        let bytes = name.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
        return String(decoding: bytes, as: UTF8.self)
    }
}
