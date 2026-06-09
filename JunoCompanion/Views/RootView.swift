//
//  RootView.swift
//  JunoCompanion
//
//  Single screen: demo intro → active flare card (when running) → big voice
//  log button → severity picker (manual fallback) → entry timeline → meds.
//  Everything calibrated for low-energy use: large tap targets, voice-first,
//  no nested navigation that forces scrolling.
//

import SwiftUI

struct RootView: View {
    @Environment(SymptomEngine.self) private var engine
    @Environment(VoiceLogRecognizer.self) private var recognizer
    @State private var manualSeverity: Int = 5
    @State private var manualKind: SymptomKind = .pain
    @State private var manualNote: String = ""
    @State private var showShareSheet = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                demoIntro
                if let flare = engine.activeFlare, flare.isActive {
                    flareCard(flare)
                }
                voiceLogButton
                if let parsed = recognizer.lastParsed {
                    parsedPreview(parsed)
                }
                manualLogger
                medsCard
                timeline
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .background(LinearGradient(
            colors: [Color(red: 0.16, green: 0.10, blue: 0.26),
                     Color(red: 0.10, green: 0.06, blue: 0.18)],
            startPoint: .top, endPoint: .bottom).ignoresSafeArea())
        .sheet(isPresented: $showShareSheet) {
            ShareSheet(items: [exportSummary()])
        }
    }

    // MARK: - Demo intro

    private var demoIntro: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "info.circle.fill").foregroundStyle(.indigo)
                Text("Demo: Juno iOS depth layer")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
            }
            Text("Tap the big mic and speak: \"pain is a seven\" or \"feeling really foggy.\" The on-device speech recognizer parses kind + severity. A severity ≥ 6 starts a flare Live Activity — lock the phone to see it. The Today widget surfaces highest symptom + next med due.")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.7))
        }
        .padding(14)
        .background(Color.indigo.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Flare card

    private func flareCard(_ flare: FlareSession) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Circle().fill(severityColor(flare.peakSeverity))
                    .frame(width: 10, height: 10)
                Text("Active flare").font(.headline).foregroundStyle(.white)
                Spacer()
                Text("\(flare.peakSeverity)/10")
                    .font(.title3.monospacedDigit().bold())
                    .foregroundStyle(severityColor(flare.peakSeverity))
            }
            HStack(spacing: 6) {
                Image(systemName: flare.dominantKind.iconName)
                    .foregroundStyle(flare.dominantKind.color)
                Text("\(flare.dominantKind.label) · \(formatHoursSince(flare.startedAt))")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.white.opacity(0.85))
            }
            HStack {
                Button {
                    engine.endFlare()
                } label: {
                    Label("End flare", systemImage: "checkmark.circle.fill")
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background(Color.white.opacity(0.1),
                                    in: RoundedRectangle(cornerRadius: 10))
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
                Button {
                    showShareSheet = true
                } label: {
                    Label("Share to care team", systemImage: "square.and.arrow.up")
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background(Color.indigo,
                                    in: RoundedRectangle(cornerRadius: 10))
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
            }
            .font(.subheadline.weight(.semibold))
        }
        .padding(14)
        .background(LinearGradient(
            colors: [Color.red.opacity(0.25), Color.red.opacity(0.12)],
            startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 14))
    }

    // MARK: - Voice

    private var voiceLogButton: some View {
        Button {
            handleMicTap()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: recognizer.isListening ? "waveform" : "mic.fill")
                    .symbolEffect(.variableColor.iterative, isActive: recognizer.isListening)
                Text(recognizer.isListening
                     ? (recognizer.transcript.isEmpty ? "Listening…" : recognizer.transcript)
                     : "Tell me how you're feeling")
                    .lineLimit(2)
            }
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 60)
            .padding(.horizontal, 16)
            .background(LinearGradient(
                colors: [.indigo, .purple.opacity(0.8)],
                startPoint: .leading, endPoint: .trailing),
                in: RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
    }

    private func parsedPreview(_ p: ParsedLog) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: p.kind.iconName).foregroundStyle(p.kind.color)
                Text(p.kind.label)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                Spacer()
                Text("\(p.severity)/10")
                    .font(.title3.monospacedDigit().bold())
                    .foregroundStyle(severityColor(p.severity))
            }
            Text("\u{201C}\(p.note)\u{201D}")
                .font(.caption.italic())
                .foregroundStyle(.white.opacity(0.65))
            HStack {
                Button {
                    engine.logParsed(p)
                } label: {
                    Label("Save", systemImage: "checkmark")
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .background(Color.green, in: RoundedRectangle(cornerRadius: 8))
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
            }
            .font(.subheadline.weight(.semibold))
        }
        .padding(12)
        .background(Color.white.opacity(0.06),
                    in: RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Manual logger

    private var manualLogger: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Or tap to log").font(.caption).foregroundStyle(.white.opacity(0.6))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(SymptomKind.allCases) { kind in
                        Button {
                            manualKind = kind
                        } label: {
                            VStack(spacing: 4) {
                                Image(systemName: kind.iconName)
                                    .foregroundStyle(manualKind == kind ? .white : kind.color)
                                Text(kind.label)
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.white)
                            }
                            .frame(width: 70, height: 60)
                            .background(
                                manualKind == kind ? kind.color : Color.white.opacity(0.07),
                                in: RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            HStack {
                Text("Severity").font(.caption).foregroundStyle(.white.opacity(0.65))
                Slider(value: Binding(
                    get: { Double(manualSeverity) },
                    set: { manualSeverity = Int($0) }),
                       in: 0...10, step: 1)
                    .tint(severityColor(manualSeverity))
                Text("\(manualSeverity)/10")
                    .font(.subheadline.monospacedDigit().bold())
                    .foregroundStyle(severityColor(manualSeverity))
                    .frame(width: 56)
            }
            Button {
                engine.log(kind: manualKind, severity: manualSeverity, note: manualNote)
                manualNote = ""
            } label: {
                Label("Log it", systemImage: "plus.circle.fill")
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(Color.indigo, in: RoundedRectangle(cornerRadius: 10))
                    .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
            .font(.subheadline.weight(.semibold))
        }
        .padding(14)
        .background(Color.white.opacity(0.05),
                    in: RoundedRectangle(cornerRadius: 14))
    }

    // MARK: - Meds

    private var medsCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Medications").font(.caption).foregroundStyle(.white.opacity(0.6))
            ForEach(engine.medications) { med in
                HStack(spacing: 10) {
                    Image(systemName: "pills.fill").foregroundStyle(.indigo)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(med.name) · \(med.dose)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                        Text(medSubtitle(med))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.white.opacity(0.6))
                    }
                    Spacer()
                    Button {
                        engine.markMedicationTaken(med.id)
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.title3)
                            Text("Taken")
                                .font(.caption.weight(.bold))
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.green, in: Capsule())
                        .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)
                }
                .padding(12)
                .background(Color.white.opacity(0.05),
                            in: RoundedRectangle(cornerRadius: 12))
            }
        }
    }

    private func medSubtitle(_ med: Medication) -> String {
        if let taken = med.lastTakenAt,
           Calendar.current.isDateInToday(taken) {
            return "Last taken " + taken.formatted(date: .omitted, time: .shortened)
        }
        if let due = med.nextDueDate() {
            return "Due " + due.formatted(date: .omitted, time: .shortened)
        }
        return "On demand"
    }

    // MARK: - Timeline

    private var timeline: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Today's log").font(.caption).foregroundStyle(.white.opacity(0.6))
            ForEach(engine.entries.prefix(10)) { e in
                HStack(spacing: 10) {
                    Image(systemName: e.kind.iconName)
                        .foregroundStyle(e.kind.color)
                        .frame(width: 22)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Text(e.kind.label)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                            Spacer()
                            Text("\(e.severity)/10")
                                .font(.caption.monospacedDigit().bold())
                                .foregroundStyle(severityColor(e.severity))
                        }
                        if !e.note.isEmpty {
                            Text(e.note).font(.caption).foregroundStyle(.white.opacity(0.65))
                                .lineLimit(2)
                        }
                        Text(e.at.formatted(.relative(presentation: .named)))
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.45))
                    }
                }
                .padding(12)
                .background(Color.white.opacity(0.05),
                            in: RoundedRectangle(cornerRadius: 12))
            }
        }
    }

    // MARK: - Helpers

    private func handleMicTap() {
        if recognizer.isListening {
            recognizer.stopListening()
        } else {
            Task {
                let ok = await recognizer.requestPermission()
                if ok { recognizer.startListening() }
            }
        }
    }

    private func severityColor(_ s: Int) -> Color {
        switch s {
        case 0...3:  return .green
        case 4...6:  return .yellow
        case 7...8:  return .orange
        default:     return .red
        }
    }

    private func formatHoursSince(_ d: Date) -> String {
        let h = Date().timeIntervalSince(d) / 3600
        if h < 1 { return "\(Int(h * 60))m" }
        return String(format: "%.1fh", h)
    }

    private func exportSummary() -> String {
        let recent = engine.entries.prefix(10).map { e in
            "• \(e.kind.label) \(e.severity)/10 — \(e.note) (\(e.at.formatted()))"
        }.joined(separator: "\n")
        let meds = engine.medications.map { m in
            "• \(m.name) \(m.dose) — last taken \(m.lastTakenAt?.formatted() ?? "—")"
        }.joined(separator: "\n")
        return """
        Juno — symptom export for care team

        Recent entries:
        \(recent)

        Medications:
        \(meds)
        """
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}
