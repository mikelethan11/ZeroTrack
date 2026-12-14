import Foundation

let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
defer { try? FileManager.default.removeItem(at: folder) }

func fixture() -> RunInfo {
    RunInfo(id: UUID(), started: Date(), uptime: 100, venue: "Test", kart: "17",
            pocket: "Left", model: "test", os: "test", build: "1", battery: 0.75)
}

let meta = fixture()
let writer = try SessionLog(folder: folder, info: meta)
for i in 0..<600 {
    for name in Run.streams {
        let values: [Double] = name == "motion" ? [0, 0, 0, 0, 0, -1, 1, 0, 0, 0] : [0, 3, 4]
        try writer.append(Entry(type: name, t: Double(i) / 200, values: values))
    }
}
try writer.append(Entry(type: "background", t: 3))
try writer.finish(at: 3, wall: meta.started.addingTimeInterval(3), battery: 0.74)
let normal = try SessionLog.read(writer.url)
precondition(normal.complete && !normal.hasGaps && normal.backgroundCount == 1)
precondition(normal.rotation.count == 12 && normal.rotation.max() == 5)
precondition(normal.stats("gyro").peakAxis == 4 && normal.batteryEnd == 0.74)
precondition(abs(normal.stats("accel").effectiveRate(normal.duration) - 200) < 0.001)
try FileManager.default.removeItem(at: writer.url.appendingPathExtension("index"))
let rebuilt = try SessionLog.read(writer.url)
precondition(rebuilt.complete && rebuilt.stats("gyro").count == 600)

let partial = try SessionLog(folder: folder, info: fixture())
try partial.append(Entry(type: "gyro", t: 0.01, values: [1, 2, 3]))
try partial.flush()
let file = try FileHandle(forWritingTo: partial.url)
try file.seekToEnd()
try file.write(contentsOf: Data("{\"type\":".utf8))
try file.close()
let recovered = try SessionLog.read(partial.url)
precondition(!recovered.complete && recovered.hasGaps && !recovered.warnings.isEmpty)
precondition(recovered.stats("gyro").count == 1)

var missed = Run(info: fixture())
for t in [0.1, 0.2, 2.0, 1.9] {
    missed.accept(Entry(type: "accel", t: t, values: [1, 0, 0]))
}
missed.accept(Entry(type: "stop", t: 2, wall: missed.info.started.addingTimeInterval(10)))
precondition(missed.hasGaps && missed.stats("accel").nonIncreasing == 1)
precondition(missed.stats("accel").maxGap == 1.8)
precondition(missed.stats("accel").largestGap(missed.duration) > 7.99)
precondition(!missed.warnings.isEmpty)
print("Session tests passed: rates, gaps, stop, clock mismatch, lost index and interrupted file.")

if CommandLine.arguments.count == 2 {
    let destination = URL(fileURLWithPath: CommandLine.arguments[1])
    try Data(contentsOf: writer.url).write(to: destination, options: .atomic)
    try Data(contentsOf: partial.url).write(to: destination.appendingPathExtension("partial"), options: .atomic)
}
