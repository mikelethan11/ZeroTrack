import CoreMotion
import SwiftUI
import UIKit

// Core Motion delivers all four streams on one serial queue. Only small
// snapshots cross to the main thread, never a UI update per sample.
final class Recorder: ObservableObject {
    @Published private(set) var current: Run?
    @Published private(set) var sessions: [Run] = []
    @Published private(set) var saving = false
    @Published var problem: String?

    private let manager = CMMotionManager()
    private let queue: OperationQueue = {
        let queue = OperationQueue()
        queue.maxConcurrentOperationCount = 1
        queue.qualityOfService = .userInitiated
        return queue
    }()
    private let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Sessions", isDirectory: true)
    private var timer: Timer?
    private var log: SessionLog? // capture queue only
    private var previousIdleSetting = false

    init() {
        UIDevice.current.isBatteryMonitoringEnabled = true
        reload()
    }

    private var battery: Double? {
        let value = UIDevice.current.batteryLevel
        return value < 0 ? nil : Double(value)
    }

    private var model: String {
        var system = utsname()
        uname(&system)
        return withUnsafeBytes(of: &system.machine) { bytes in
            String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
        }
    }

    func url(_ run: Run) -> URL { folder.appendingPathComponent(run.filename) }

    private func reload() {
        queue.addOperation { [self] in
            do {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
                var items: [Run] = []
                var unreadable = 0
                for file in files where file.pathExtension == "jsonl" {
                    do { items.append(try SessionLog.read(file)) }
                    catch { unreadable += 1 }
                }
                let sorted = items.sorted { $0.info.started > $1.info.started }
                let skipped = unreadable
                DispatchQueue.main.async {
                    self.sessions = sorted
                    if skipped > 0 { self.problem = "\(skipped) unreadable log(s). Check the Sessions folder in Files." }
                }
            } catch {
                DispatchQueue.main.async { self.problem = error.localizedDescription }
            }
        }
    }

    func start(venue: String, kart: String, pocket: String) {
        guard current == nil, !saving else { return }
        guard manager.isAccelerometerAvailable, manager.isGyroAvailable else {
            problem = "This device needs an accelerometer and gyroscope. Use a physical iPhone."
            return
        }
        let device = UIDevice.current
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "dev"
        let info = RunInfo(id: UUID(), started: Date(), uptime: ProcessInfo.processInfo.systemUptime,
                           venue: venue, kart: kart, pocket: pocket, model: model,
                           os: device.systemVersion, build: build, battery: battery)
        let writer: SessionLog
        do { writer = try SessionLog(folder: folder, info: info) }
        catch { problem = "Unable to start recording. \(error.localizedDescription)"; return }
        current = writer.run
        previousIdleSetting = UIApplication.shared.isIdleTimerDisabled
        UIApplication.shared.isIdleTimerDisabled = true
        queue.addOperation { self.log = writer }
        let interval = 1.0 / Double(info.requestedHz)
        manager.accelerometerUpdateInterval = interval
        manager.gyroUpdateInterval = interval
        manager.magnetometerUpdateInterval = interval
        manager.deviceMotionUpdateInterval = interval

        manager.startAccelerometerUpdates(to: queue) { [weak self] sample, error in
            if let sample {
                let a = sample.acceleration
                self?.record("accel", sample.timestamp, [a.x, a.y, a.z], info)
            } else { self?.sensorError("accel", error, info) }
        }
        manager.startGyroUpdates(to: queue) { [weak self] sample, error in
            if let sample {
                let r = sample.rotationRate
                self?.record("gyro", sample.timestamp, [r.x, r.y, r.z], info)
            } else { self?.sensorError("gyro", error, info) }
        }
        if manager.isMagnetometerAvailable {
            manager.startMagnetometerUpdates(to: queue) { [weak self] sample, error in
                if let sample {
                    let m = sample.magneticField
                    self?.record("mag", sample.timestamp, [m.x, m.y, m.z], info)
                } else { self?.sensorError("mag", error, info) }
            }
        } else { event("warning", note: "Magnetometer unavailable.") }
        if manager.isDeviceMotionAvailable {
            manager.startDeviceMotionUpdates(using: .xArbitraryZVertical, to: queue) { [weak self] sample, error in
                if let sample {
                    let u = sample.userAcceleration
                    let g = sample.gravity
                    let q = sample.attitude.quaternion
                    self?.record("motion", sample.timestamp,
                                 [u.x, u.y, u.z, g.x, g.y, g.z, q.w, q.x, q.y, q.z], info)
                } else { self?.sensorError("motion", error, info) }
            }
        } else { event("warning", note: "Fused motion unavailable.") }

        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.snapshot()
        }
    }

    private func snapshot() {
        queue.addOperation { [self] in
            guard let writer = log else { return }
            let snapshot = writer.run
            let elapsed = ProcessInfo.processInfo.systemUptime - snapshot.info.uptime
            DispatchQueue.main.async {
                guard self.current?.id == snapshot.id, !self.saving else { return }
                self.current = snapshot
                if elapsed > 6 && (snapshot.stats("accel").count == 0 || snapshot.stats("gyro").count == 0) {
                    self.problem = "A required sensor did not start. Check Motion & Fitness access in Settings."
                    self.stop()
                }
            }
        }
    }

    private func record(_ name: String, _ stamp: Double, _ values: [Double], _ info: RunInfo) {
        let t = stamp - info.uptime
        guard t >= 0 else { return } // discard samples cached before Record
        write(Entry(type: name, t: t, values: values), info.id)
    }

    private func sensorError(_ name: String, _ error: Error?, _ info: RunInfo) {
        let reason = "\(name) — \(error?.localizedDescription ?? "No sample")"
        guard log?.run.warnings.contains(reason) == false else { return }
        write(Entry(type: "warning", t: ProcessInfo.processInfo.systemUptime - info.uptime, note: reason), info.id)
    }

    private func write(_ row: Entry, _ id: UUID, flush: Bool = false) {
        guard let writer = log, writer.run.id == id else { return }
        do {
            try writer.append(row)
            if flush { try writer.flush() }
        } catch {
            log = nil
            DispatchQueue.main.async {
                self.problem = "Storage error. Only saved samples can be recovered. \(error.localizedDescription)"
                self.stop()
            }
        }
    }

    func event(_ type: String, note: String? = nil) {
        guard let info = current?.info, !saving else { return }
        let row = Entry(type: type, t: ProcessInfo.processInfo.systemUptime - info.uptime,
                        note: note, wall: Date(), battery: battery)
        queue.addOperation { self.write(row, info.id, flush: true) }
    }

    func stop() {
        guard let info = current?.info, !saving else { return }
        saving = true
        timer?.invalidate()
        timer = nil
        manager.stopAccelerometerUpdates()
        manager.stopGyroUpdates()
        manager.stopMagnetometerUpdates()
        manager.stopDeviceMotionUpdates()
        UIApplication.shared.isIdleTimerDisabled = previousIdleSetting
        let elapsed = ProcessInfo.processInfo.systemUptime - info.uptime
        let date = Date()
        let finalBattery = battery
        queue.addOperation { [self] in
            do { try log?.finish(at: elapsed, wall: date, battery: finalBattery) }
            catch { DispatchQueue.main.async { self.problem = "Check saved data. \(error.localizedDescription)" } }
            log = nil
            DispatchQueue.main.async {
                self.current = nil
                self.saving = false
                self.reload()
            }
        }
    }
}
