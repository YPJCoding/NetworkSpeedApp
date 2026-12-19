import AppKit
import Combine
import Foundation
import NetworkSpeedCore
import os

@MainActor
final class NetworkSpeedModel: ObservableObject {
    @Published private var displayText = (upload: TrafficFormatter.speed(0), download: TrafficFormatter.speed(0))

    @Published var refreshInterval: Double {
        didSet {
            let valid = Self.allowedIntervals.contains(refreshInterval) ? refreshInterval : 1
            if valid != refreshInterval { refreshInterval = valid; return }
            UserDefaults.standard.set(refreshInterval, forKey: Keys.refreshInterval)
            if monitorTask != nil { restartMonitoring() }
        }
    }

    let loginItemManager = LoginItemManager()
    static let allowedIntervals: [Double] = [0.5, 1, 2, 5]

    private static let logger = Logger(subsystem: "io.github.ypjcoding.networkspeed", category: "sampling")

    private let trafficMonitor = NetworkTrafficMonitor()
    private var monitorTask: Task<Void, Never>?
    private var pathObserver: NetworkPathObserver?
    private var sleepWakeObserver: AnyCancellable?
    private var previousSnapshot: NetworkTrafficSnapshot?
    private var previousInstant: ContinuousClock.Instant?
    private var lastPathAvailability: Bool?
    private var consecutiveFailures = 0
    private var speedSmoother = NetworkSpeedSmoother()
    private let clock = ContinuousClock()

    init() {
        let storedInterval = UserDefaults.standard.double(forKey: Keys.refreshInterval)
        refreshInterval = Self.allowedIntervals.contains(storedInterval) ? storedInterval : 1
        UserDefaults.standard.removeObject(forKey: "lockedInterface")
        UserDefaults.standard.removeObject(forKey: "displayMode")
    }

    deinit {
        monitorTask?.cancel()
        pathObserver?.stop()
    }

    var uploadText: String { displayText.upload }
    var downloadText: String { displayText.download }

    func start() {
        guard monitorTask == nil else { return }
        pathObserver = NetworkPathObserver { [weak self] isAvailable in
            guard let self else { return }
            if let previous = self.lastPathAvailability, previous != isAvailable {
                self.resetBaseline()
            }
            self.lastPathAvailability = isAvailable
        }
        pathObserver?.start()
        let notifications = NSWorkspace.shared.notificationCenter
        sleepWakeObserver = notifications.publisher(for: NSWorkspace.willSleepNotification)
            .merge(with: notifications.publisher(for: NSWorkspace.didWakeNotification))
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.resetBaseline() }
        restartMonitoring()
    }

    func stop() {
        monitorTask?.cancel()
        monitorTask = nil
        pathObserver?.stop()
        pathObserver = nil
        lastPathAvailability = nil
        sleepWakeObserver?.cancel()
        sleepWakeObserver = nil
        consecutiveFailures = 0
        resetBaseline()
    }

    private func restartMonitoring() {
        monitorTask?.cancel()
        monitorTask = Task { [weak self] in
            while !Task.isCancelled {
                let interval: Double
                do {
                    guard let self else { return }
                    sample()
                    interval = refreshInterval
                }
                do {
                    try await Task.sleep(for: .seconds(interval))
                } catch {
                    break
                }
            }
        }
    }

    private func sample() {
        let now = clock.now
        do {
            let snapshot = try trafficMonitor.snapshot()
            let elapsed = previousInstant.map { Self.seconds($0.duration(to: now)) } ?? 0
            let maximumExpectedInterval = max(refreshInterval * 3, refreshInterval + 1)
            let calculation = NetworkSpeedCalculator.calculate(
                previous: previousSnapshot,
                current: snapshot,
                elapsed: elapsed,
                maximumExpectedInterval: maximumExpectedInterval
            )
            if calculation.hasValidSample {
                consecutiveFailures = 0
                let smoothedSpeed = speedSmoother.append(
                    calculation.speed,
                    duration: elapsed,
                    window: NetworkSpeedSmoother.window(for: refreshInterval)
                )
                publishSpeed(smoothedSpeed)
            } else if elapsed > maximumExpectedInterval {
                consecutiveFailures = 0
                speedSmoother.reset()
                publishSpeed(.zero)
            } else if elapsed > 0 {
                let smoothedSpeed = speedSmoother.append(
                    .zero,
                    duration: elapsed,
                    window: NetworkSpeedSmoother.window(for: refreshInterval)
                )
                publishSpeed(smoothedSpeed)
            }
            previousSnapshot = snapshot
            previousInstant = now
        } catch {
            previousSnapshot = nil
            previousInstant = nil
            consecutiveFailures += 1
            Self.logger.error("采样失败（连续 \(self.consecutiveFailures) 次）：\(error.localizedDescription, privacy: .public)")
            if consecutiveFailures >= 3 {
                speedSmoother.reset()
                publishSpeed(.zero)
            }
        }
    }

    private func publishSpeed(_ speed: NetworkSpeed) {
        let text = (
            upload: TrafficFormatter.speed(speed.uploadBytesPerSecond),
            download: TrafficFormatter.speed(speed.downloadBytesPerSecond)
        )
        guard text != displayText else { return }
        displayText = text
    }

    private func resetBaseline() {
        previousSnapshot = nil
        previousInstant = nil
        speedSmoother.reset()
        publishSpeed(.zero)
    }

    private static func seconds(_ duration: Duration) -> Double {
        let components = duration.components
        return Double(components.seconds) + Double(components.attoseconds) / 1_000_000_000_000_000_000
    }

    private enum Keys {
        static let refreshInterval = "refreshInterval"
    }
}
