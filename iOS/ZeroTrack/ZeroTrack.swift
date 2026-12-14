import SwiftUI

private let paper = Color(white: 0.965)
private let ink = Color(white: 0.057)
private let slate = Color(white: 0.116)
private let muted = Color(white: 0.72)

private func clock(_ seconds: Double) -> String {
    let n = max(0, Int(seconds))
    return String(format: "%02d:%02d", n / 60, n % 60)
}

private func percent(_ amount: Double?) -> String {
    guard let amount else { return "—" }
    return "\(Int((amount * 100).rounded()))%"
}

private extension View {
    func card() -> some View {
        self.padding(18)
            .background(slate, in: RoundedRectangle(cornerRadius: 22))
            .overlay(RoundedRectangle(cornerRadius: 22).stroke(.white.opacity(0.06)))
    }

    func action(_ color: Color = paper) -> some View {
        self.font(.headline).foregroundStyle(ink).frame(maxWidth: .infinity, minHeight: 58)
            .background(color, in: RoundedRectangle(cornerRadius: 18))
    }
}

@main
struct ZeroTrack: App {
    @StateObject private var recorder = Recorder()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            Dashboard()
                .environmentObject(recorder)
                .preferredColorScheme(.dark)
                .tint(paper)
                .alert("Recorder", isPresented: Binding(get: { recorder.problem != nil },
                                                       set: { if !$0 { recorder.problem = nil } })) {
                    Button("OK") { recorder.problem = nil }
                } message: { Text(recorder.problem ?? "") }
        }
        .onChange(of: phase) { _, value in
            switch value {
            case .active: recorder.event("active")
            case .inactive: recorder.event("inactive")
            case .background: recorder.event("background")
            @unknown default: break
            }
        }
    }
}

private struct Dashboard: View {
    @EnvironmentObject var recorder: Recorder
    @AppStorage("venue") private var venue = "K1 Speed · Carlsbad"
    @AppStorage("kart") private var kart = ""
    @AppStorage("pocket") private var pocket = "Right"
    @State private var setup = false
    @State private var shield = false
    @State private var confirmStop = false
    @State private var all = false
    #if SCREENSHOTS && targetEnvironment(simulator)
    @State private var showReview = false
    @State private var presented = false
    #endif

    var body: some View {
        NavigationStack {
            ZStack {
                ink.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        brand
                        if let run = recorder.current {
                            recording(run)
                        } else {
                            ready
                            history
                        }
                    }
                    .padding(.horizontal, 19).padding(.bottom, 32)
                }
                .scrollIndicators(.hidden)
                if shield && recorder.current != nil {
                    PocketShield { shield = false; recorder.event("unshield") }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .statusBarHidden(shield)
            .persistentSystemOverlays(shield ? .hidden : .automatic)
            .onChange(of: recorder.current?.id) { _, new in
                if new == nil { shield = false }
            }
            #if SCREENSHOTS && targetEnvironment(simulator)
            .navigationDestination(isPresented: $showReview) {
                if let item = recorder.sessions.first {
                    RunDetails(run: item, url: recorder.url(item))
                }
            }
            .onAppear {
                guard !presented else { return }
                presented = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    let flags = ProcessInfo.processInfo.arguments
                    setup = flags.contains("preview-Setup")
                    shield = flags.contains("preview-Pocket")
                    showReview = flags.contains("preview-Review")
                }
            }
            #endif
            .sheet(isPresented: $setup) {
                NavigationStack {
                    Form {
                        TextField("Track or test name", text: $venue)
                        TextField("Kart number (optional)", text: $kart).keyboardType(.numberPad)
                        Picker("Pocket", selection: $pocket) {
                            Text("Left").tag("Left")
                            Text("Right").tag("Right")
                            Text("Other").tag("Other")
                        }
                        Text("Keep the phone snug. Leave it still for a few seconds before moving and after parking.")
                            .font(.callout).foregroundStyle(muted)
                    }
                    .navigationTitle("Session setup")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        Button("Done") {
                            venue = venue.trimmingCharacters(in: .whitespacesAndNewlines)
                            if venue.isEmpty { venue = "Bench test" }
                            setup = false
                        }
                    }
                }.presentationDetents([.medium, .large])
            }
            .confirmationDialog("Finish this recording?", isPresented: $confirmStop, titleVisibility: .visible) {
                Button("Finish and save") { recorder.stop() }
                Button("Keep recording", role: .cancel) {}
            }
        }
    }

    private var brand: some View {
        HStack(spacing: 10) {
            Image("Wordmark")
                .resizable().scaledToFit()
                .frame(maxWidth: 182, maxHeight: 33, alignment: .leading)
                .accessibilityLabel("ZeroTrack")
            Spacer()
            if recorder.current == nil {
                Label("GPS off", systemImage: "location.slash").font(.caption.bold()).foregroundStyle(muted)
            } else {
                Label("LIVE", systemImage: "circle.fill").font(.caption.bold()).foregroundStyle(paper)
            }
        }
        .font(.title2.weight(.heavy)).padding(.top, 12)
    }

    private var ready: some View {
        VStack(spacing: 18) {
            Button { setup = true } label: {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("NEXT SESSION").font(.caption.bold()).tracking(1.6).foregroundStyle(muted)
                        Spacer()
                        Image(systemName: "slider.horizontal.3").foregroundStyle(muted)
                    }
                    Text(venue.isEmpty ? "Bench test" : venue).font(.title2.bold()).multilineTextAlignment(.leading)
                    Text("\(kart.isEmpty ? "No kart selected" : "Kart #\(kart)")  ·  \(pocket) pocket")
                        .font(.subheadline).foregroundStyle(muted)
                    CircuitArt().frame(height: 151).padding(.top, 6)
                    Text("Illustrative circuit").font(.caption2).foregroundStyle(muted)
                }.card()
            }.buttonStyle(.plain).accessibilityHint("Edit session setup")
            Button {
                recorder.start(venue: venue.isEmpty ? "Bench test" : venue, kart: kart, pocket: pocket)
            } label: {
                Label("Start recording", systemImage: "record.circle.fill").action()
            }
            Text("Start before you move. Use Pocket mode to keep the recorder awake.")
                .font(.subheadline).foregroundStyle(muted).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func recording(_ run: Run) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(run.info.venue).font(.headline).foregroundStyle(muted)
            TimelineView(.periodic(from: .now, by: 1)) { context in
                Text(clock(context.date.timeIntervalSince(run.info.started)))
                    .font(.system(size: 74, weight: .semibold, design: .rounded))
                    .monospacedDigit().minimumScaleFactor(0.5).lineLimit(1)
            }
            Trace(values: Array(run.rotation.suffix(120)), live: true).card()
            SensorList(run: run).card()
            Button {
                recorder.event("shield")
                shield = true
            } label: { Label("Pocket mode", systemImage: "moon.fill").action() }
            Text("Leave the app open. The lock button can suspend sensors. Wait a few seconds after parking before stopping.")
                .font(.footnote).foregroundStyle(muted)
            Button { confirmStop = true } label: {
                Label(recorder.saving ? "Saving…" : "Stop recording", systemImage: "stop.fill")
                    .action(Color(white: 0.78))
            }.disabled(recorder.saving)
        }
    }

    private var history: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                Text("Sessions").font(.title3.bold())
                Spacer()
                if recorder.sessions.count > 3 {
                    Button(all ? "Show fewer" : "All \(recorder.sessions.count)") { all.toggle() }
                }
            }
            if recorder.sessions.isEmpty {
                Label("Record a short test to check both sensors and try sharing a file.", systemImage: "waveform.path.ecg")
                    .foregroundStyle(muted).font(.subheadline).card()
            }
            ForEach(recorder.sessions.prefix(all ? recorder.sessions.count : 3)) { item in
                NavigationLink {
                    RunDetails(run: item, url: recorder.url(item))
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(item.info.venue).font(.headline)
                            Text(item.info.started.formatted(date: .abbreviated, time: .shortened))
                                .font(.caption).foregroundStyle(muted)
                            RunStatus(run: item)
                        }
                        Spacer()
                        Text(clock(item.duration)).monospacedDigit().bold()
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(muted)
                    }.card()
                }.buttonStyle(.plain)
            }
        }
    }
}

private struct PocketShield: View {
    let unlock: () -> Void
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 30) {
                Label("Recording", systemImage: "record.circle").foregroundStyle(paper.opacity(0.6))
                Text("Hold to exit pocket mode").padding(24)
                    .foregroundStyle(.gray).overlay(Capsule().stroke(.gray.opacity(0.5)))
                    .contentShape(Capsule())
                    .onLongPressGesture(minimumDuration: 1.4, perform: unlock)
                    .accessibilityAddTraits(.isButton).accessibilityAction { unlock() }
            }
        }
    }
}

private struct RunStatus: View {
    let run: Run
    var body: some View {
        let ok = run.complete && !run.hasGaps && run.warnings.isEmpty
        let title = !run.complete ? "Interrupted" : (ok ? "Both sensors recorded" : "Check recording")
        Label(title, systemImage: ok ? "checkmark.circle" : "exclamationmark.triangle")
            .font(.caption.bold()).foregroundStyle(ok ? muted : paper)
    }
}

private struct RunDetails: View {
    let run: Run
    let url: URL
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(run.info.venue).font(.title.bold())
                Text(run.info.started.formatted(date: .long, time: .shortened)).foregroundStyle(muted)
                HStack {
                    Text(clock(run.duration)).font(.title.monospacedDigit().bold())
                    Spacer()
                    RunStatus(run: run)
                }
                if !run.complete {
                    Text("Only the saved portion is shown. The end of the session is unknown.").foregroundStyle(paper)
                }
                ShareLink(item: url) { Label("Export recording", systemImage: "square.and.arrow.up").action() }
                Trace(values: run.rotation, live: false).card()
                SensorList(run: run).card()
                VStack(alignment: .leading, spacing: 12) {
                    LabeledContent("Kart", value: run.info.kart.isEmpty ? "Unspecified" : run.info.kart)
                    LabeledContent("Pocket", value: run.info.pocket)
                    LabeledContent("Battery", value: "\(percent(run.info.battery)) → \(percent(run.batteryEnd))")
                    LabeledContent("Background entries", value: "\(run.backgroundCount)")
                    LabeledContent("Device", value: "\(run.info.model) · iOS \(run.info.os)")
                }.font(.subheadline).card()
                Text("Gaps include the start and end of the recording. An underlined gap means missing data, out-of-order samples or a gap over 250 ms. Export the log before reinstalling.")
                    .foregroundStyle(muted).font(.footnote)
            }.padding(18)
        }
        .background(ink).navigationTitle("Session").navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
    }
}

private struct SensorList: View {
    let run: Run
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Grid(alignment: .trailing, horizontalSpacing: 12, verticalSpacing: 13) {
                GridRow {
                    Text("Sensor").gridColumnAlignment(.leading)
                    Text("Samples")
                    Text("Rate")
                    Text("Max gap")
                }.font(.caption).foregroundStyle(muted)
                ForEach(Run.streams, id: \.self) { name in
                    let s = run.stats(name)
                    let gap = s.largestGap(run.duration)
                    let issue = gap > 0.25 || s.count < 2 || s.nonIncreasing > 0
                    GridRow {
                        Text(["gyro": "Gyro", "mag": "Mag", "accel": "Accel", "motion": "Motion"][name] ?? name)
                        Text("\(s.count)")
                        Text(String(format: "%.0f Hz", s.effectiveRate(run.duration)))
                        Text(s.count == 0 ? "—" : gap < 1 ? String(format: "%.0f ms", gap*1000) : String(format: "%.1f s", gap))
                            .foregroundStyle(issue ? paper : muted)
                            .fontWeight(issue ? .bold : .regular)
                            .underline(issue)
                    }
                }
            }
            .font(.subheadline.monospacedDigit()).minimumScaleFactor(0.65).lineLimit(1)
            .frame(maxWidth: .infinity)
            ForEach(run.warnings, id: \.self) { warning in Text(warning).font(.footnote).foregroundStyle(paper) }
        }
    }
}

private struct Trace: View {
    let values: [Double]
    let live: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Rotation").bold()
                Spacer()
                Text(live ? "Last 30 s" : "Full session").foregroundStyle(muted)
            }.font(.caption)
            Canvas { context, size in
                let n = max(1, min(values.count, Int(size.width / 3)))
                let maximum = max(1.0, values.max() ?? 0)
                for i in 0..<n {
                    let start = i * values.count / n
                    let end = (i+1) * values.count / n
                    let value = values[start..<end].max() ?? 0
                    let height = max(1.5, CGFloat(value / maximum) * size.height)
                    let w = size.width / CGFloat(n)
                    let rect = CGRect(x: CGFloat(i)*w, y: size.height-height, width: max(1, w-1), height: height)
                    context.fill(Path(roundedRect: rect, cornerRadius: 1), with: .color(value == 0 ? muted : paper))
                }
            }.frame(height: 62)
            Text(String(format: "Peak %.2f rad/s  ·  All phone axes", values.max() ?? 0))
                .font(.caption).foregroundStyle(muted)
        }
    }
}

// Original schematic artwork, never used for positioning.
private struct CircuitArt: View {
    var body: some View {
        Canvas { context, size in
            for i in stride(from: 0, to: Int(size.width), by: 14) {
                for j in stride(from: 0, to: Int(size.height), by: 14) {
                    context.fill(Path(ellipseIn: CGRect(x: CGFloat(i), y: CGFloat(j), width: 1.5, height: 1.5)),
                                 with: .color(.white.opacity(0.12)))
                }
            }
            let scale = min(size.width / 316, size.height / 151)
            context.translateBy(x: (size.width-316*scale)/2, y: (size.height-151*scale)/2)
            context.scaleBy(x: scale, y: scale)
            var p = Path()
            p.move(to: CGPoint(x: 46, y: 48))
            p.addLine(to: CGPoint(x: 251, y: 14))
            func turn(_ a: CGFloat, _ b: CGFloat, _ c: CGFloat, _ d: CGFloat, _ x: CGFloat, _ y: CGFloat) {
                p.addCurve(to: CGPoint(x:x,y:y), control1: CGPoint(x:a,y:b), control2: CGPoint(x:c,y:d))
            }
            turn(311,4,319,66,281,75)
            turn(245,84,247,36,219,50)
            turn(178,70,293,125,217,137)
            turn(158,145,173,67,135,79)
            turn(114,87,122,134,90,134)
            turn(49,134,107,68,70,80)
            turn(49,87,53,111,29,105)
            turn(0,97,10,54,46,48)
            for (width, color) in [(CGFloat(17), ink), (CGFloat(7), paper.opacity(0.16)), (CGFloat(3), paper)] {
                context.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
            }
            context.fill(Path(ellipseIn: CGRect(x: 150, y: 22, width: 15, height: 15)), with: .color(ink))
            context.fill(Path(ellipseIn: CGRect(x: 153, y: 25, width: 9, height: 9)), with: .color(paper))
        }.accessibilityHidden(true)
    }
}
