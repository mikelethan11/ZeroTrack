import Foundation

struct RunInfo: Codable {
    let id: UUID
    let started: Date
    let uptime: Double
    let venue: String
    let kart: String
    let pocket: String
    let model: String
    let os: String
    let build: String
    let battery: Double?
    var schema = 1
    var requestedHz = 200
}

struct Entry: Codable {
    var type: String
    var t: Double
    var values: [Double]? = nil
    var info: RunInfo? = nil
    var note: String? = nil
    var wall: Date? = nil
    var battery: Double? = nil
}

struct StreamStats: Codable {
    var count = 0
    var first = 0.0
    var last = 0.0
    var maxGap = 0.0
    var nonIncreasing = 0
    var peakAxis = 0.0

    mutating func add(_ time: Double, _ values: [Double]) {
        if count == 0 {
            first = time
        } else {
            if time <= last { nonIncreasing += 1 }
            maxGap = max(maxGap, time - last)
        }
        last = max(time, last)
        count += 1
        for value in values.prefix(3) { peakAxis = max(peakAxis, abs(value)) }
    }

    func effectiveRate(_ duration: Double) -> Double {
        duration > 0 ? Double(count) / duration : 0
    }

    func largestGap(_ duration: Double) -> Double {
        count == 0 ? duration : max(first, maxGap, duration - last)
    }
}

struct Run: Identifiable, Codable {
    static let streams = ["accel", "gyro", "mag", "motion"]
    var info: RunInfo
    var id: UUID { info.id }
    var duration = 0.0
    var streams: [String: StreamStats] = [:]
    var complete = false
    var batteryEnd: Double?
    var warnings: [String] = []
    var backgroundCount = 0
    // Peak rotation in each quarter-second bin for a lightweight overview.
    var rotation: [Double] = []
    var filename: String { "ZeroTrack-\(id.uuidString).jsonl" }

    func stats(_ name: String) -> StreamStats { streams[name] ?? StreamStats() }

    var hasGaps: Bool {
        ["accel", "gyro"].contains { name in
            let s = stats(name)
            return s.count < 2 || s.nonIncreasing > 0 || s.largestGap(duration) > 0.25
        }
    }

    mutating func accept(_ entry: Entry) {
        duration = max(duration, entry.t)
        if let values = entry.values, Self.streams.contains(entry.type) {
            streams[entry.type, default: StreamStats()].add(entry.t, values)
            if entry.type == "gyro", values.count == 3, entry.t >= 0, entry.t < 86400 {
                let i = Int(entry.t * 4)
                if rotation.count <= i {
                    rotation.append(contentsOf: repeatElement(0.0, count: i + 1 - rotation.count))
                }
                let magnitude = sqrt(values.reduce(0.0) { $0 + $1 * $1 })
                rotation[i] = max(rotation[i], magnitude)
            }
        }
        if entry.type == "background" { backgroundCount += 1 }
        if entry.type == "warning", let note = entry.note, !warnings.contains(note) {
            warnings.append(note)
        }
        if entry.type == "stop" {
            complete = true
            batteryEnd = entry.battery
            if let wall = entry.wall {
                let elapsed = wall.timeIntervalSince(info.started)
                if abs(elapsed - entry.t) > 1 {
                    warnings.append("Clock mismatch. Check for time lost during screen lock.")
                }
                duration = max(duration, elapsed)
            }
        }
    }
}

// All access to a log, including its summary, is serialized by the capture queue.
final class SessionLog {
    private let file: FileHandle
    private let encoder = JSONEncoder()
    private var buffer = Data()
    private var lastFlush = 0.0
    private(set) var run: Run
    let url: URL

    init(folder: URL, info: RunInfo) throws {
        let initial = Run(info: info)
        run = initial
        url = folder.appendingPathComponent(initial.filename)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data().write(to: url, options: .withoutOverwriting)
        #if os(iOS)
        try FileManager.default.setAttributes([.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
                                              ofItemAtPath: url.path)
        #endif
        file = try FileHandle(forWritingTo: url)
        try append(Entry(type: "start", t: 0, info: info, wall: info.started))
        try flush()
    }

    func append(_ row: Entry) throws {
        guard !run.complete else { throw CocoaError(.fileWriteUnknown) }
        let encoded = try encoder.encode(row)
        buffer.append(encoded)
        buffer.append(10)
        run.accept(row)
        if row.t - lastFlush >= 1 || buffer.count > 128 * 1024 {
            try flush()
        }
    }

    func flush() throws {
        if !buffer.isEmpty {
            try file.write(contentsOf: buffer)
            buffer.removeAll(keepingCapacity: true)
        }
        try file.synchronize()
        lastFlush = run.duration
    }

    func finish(at time: Double, wall: Date, battery: Double?) throws {
        try append(Entry(type: "stop", t: time, wall: wall, battery: battery))
        try flush()
        try file.close()
        Self.saveIndex(run, at: url)
    }

    private static func saveIndex(_ run: Run, at url: URL) {
        // The index is disposable. Raw rows remain authoritative.
        try? JSONEncoder().encode(run).write(to: url.appendingPathExtension("index"), options: .atomic)
    }

    static func read(_ url: URL) throws -> Run {
        let decoder = JSONDecoder()
        if let data = try? Data(contentsOf: url.appendingPathExtension("index")),
           let cached = try? decoder.decode(Run.self, from: data), cached.filename == url.lastPathComponent {
            return cached
        }
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var tail = Data()
        var result: Run?
        while let chunk = try handle.read(upToCount: 64 * 1024), !chunk.isEmpty {
            tail.append(chunk)
            while let end = tail.firstIndex(of: 10) {
                let row = try decoder.decode(Entry.self, from: tail[..<end])
                if result == nil {
                    guard row.type == "start", let info = row.info else { throw CocoaError(.fileReadCorruptFile) }
                    result = Run(info: info)
                }
                result?.accept(row)
                tail.removeSubrange(tail.startIndex...end)
            }
        }
        guard var recovered = result, recovered.filename == url.lastPathComponent else {
            throw CocoaError(.fileReadCorruptFile)
        }
        if !tail.isEmpty { recovered.warnings.append("Incomplete final line ignored.") }
        saveIndex(recovered, at: url)
        return recovered
    }
}
