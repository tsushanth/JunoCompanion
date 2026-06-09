//
//  JunoWidgetBundle.swift
//  JunoCompanionLiveActivity
//
//  - FlareLiveActivity: tracks the current flare on the Lock Screen / Dynamic Island
//  - TodayWidget: small/medium symptom-trend + next-med widget
//

import WidgetKit
import SwiftUI
import ActivityKit

@main
struct JunoWidgetBundle: WidgetBundle {
    var body: some Widget {
        TodayWidget()
        FlareLiveActivity()
    }
}

// MARK: - Today Widget

struct TodayEntry: TimelineEntry {
    let date: Date
    let highestSymptomLabel: String
    let highestSeverity: Int
    let nextMedName: String
    let nextMedInMinutes: Int

    static let preview = TodayEntry(
        date: Date(),
        highestSymptomLabel: "Pain",
        highestSeverity: 7,
        nextMedName: "Methyl B12",
        nextMedInMinutes: 95
    )
}

struct TodayProvider: TimelineProvider {
    func placeholder(in context: Context) -> TodayEntry { .preview }
    func getSnapshot(in context: Context, completion: @escaping (TodayEntry) -> Void) {
        completion(.preview)
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayEntry>) -> Void) {
        completion(Timeline(entries: [.preview], policy: .after(Date().addingTimeInterval(900))))
    }
}

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TodayWidget", provider: TodayProvider()) { entry in
            TodayWidgetView(entry: entry)
                .containerBackground(for: .widget) {
                    LinearGradient(colors: [Color(red: 0.34, green: 0.18, blue: 0.49),
                                            Color(red: 0.45, green: 0.27, blue: 0.62)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                }
        }
        .configurationDisplayName("Today")
        .description("Your highest symptom + next medication, at a glance.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}

struct TodayWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: TodayEntry

    var body: some View {
        switch family {
        case .systemMedium:         medium
        case .accessoryRectangular: rectangular
        default:                    small
        }
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(entry.highestSymptomLabel.uppercased())
                .font(.caption2.weight(.heavy))
                .tracking(1.5)
                .foregroundStyle(.white.opacity(0.7))
            Text("\(entry.highestSeverity)/10")
                .font(.system(size: 38, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
            Spacer(minLength: 0)
            HStack(spacing: 4) {
                Image(systemName: "pills.fill")
                Text(entry.nextMedName).lineLimit(1)
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(.white.opacity(0.85))
            Text("in \(entry.nextMedInMinutes)m")
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.white.opacity(0.6))
        }
    }

    private var medium: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.highestSymptomLabel.uppercased())
                    .font(.caption.weight(.heavy))
                    .tracking(2)
                    .foregroundStyle(.white.opacity(0.7))
                Text("\(entry.highestSeverity)/10")
                    .font(.system(size: 46, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                Text("NEXT MED")
                    .font(.caption2.weight(.heavy))
                    .tracking(1.5)
                    .foregroundStyle(.white.opacity(0.7))
                Text(entry.nextMedName)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text("in \(formatMinutes(entry.nextMedInMinutes))")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.white.opacity(0.85))
            }
        }
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(entry.highestSymptomLabel) \(entry.highestSeverity)/10")
                .font(.headline)
            Text("\(entry.nextMedName) in \(formatMinutes(entry.nextMedInMinutes))")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }

    private func formatMinutes(_ m: Int) -> String {
        if m < 60 { return "\(m)m" }
        return "\(m / 60)h \(m % 60)m"
    }
}

// MARK: - Flare Live Activity

struct FlareLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: FlareAttributes.self) { context in
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Circle().fill(severityColor(context.state.peakSeverity))
                        .frame(width: 10, height: 10)
                        .symbolEffect(.pulse, isActive: true)
                    Text(symptomLabel(context.state.dominantSymptomKind))
                        .font(.headline)
                        .foregroundStyle(.white)
                    Spacer()
                    Text("\(context.state.peakSeverity)/10")
                        .font(.title3.monospacedDigit().bold())
                        .foregroundStyle(severityColor(context.state.peakSeverity))
                }
                Text("Flare for \(formatHours(context.state.hoursSinceOnset))")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.white.opacity(0.65))
                if let note = context.state.lastEntryNote, !note.isEmpty {
                    Text("\u{201C}\(note)\u{201D}")
                        .font(.caption.italic())
                        .foregroundStyle(.white.opacity(0.7))
                        .lineLimit(2)
                }
                if let label = context.state.nextMedDueLabel,
                   let mins = context.state.nextMedDueInMinutes {
                    HStack(spacing: 6) {
                        Image(systemName: "pills.fill").foregroundStyle(.indigo)
                        Text("\(label) due in \(mins)m")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white)
                    }
                }
            }
            .padding()
            .activityBackgroundTint(Color.black.opacity(0.55))
            .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: "bolt.fill")
                        .foregroundStyle(severityColor(context.state.peakSeverity))
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text("\(context.state.peakSeverity)/10")
                        .font(.title3.monospacedDigit().bold())
                        .foregroundStyle(severityColor(context.state.peakSeverity))
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(symptomLabel(context.state.dominantSymptomKind))
                        .font(.headline)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        Text("Flare \(formatHours(context.state.hoursSinceOnset))")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                        Spacer()
                        if let label = context.state.nextMedDueLabel,
                           let mins = context.state.nextMedDueInMinutes {
                            Text("\(label) in \(mins)m")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.indigo)
                        }
                    }
                }
            } compactLeading: {
                Image(systemName: "bolt.fill")
                    .foregroundStyle(severityColor(context.state.peakSeverity))
            } compactTrailing: {
                Text("\(context.state.peakSeverity)")
                    .font(.caption2.monospacedDigit().bold())
                    .foregroundStyle(severityColor(context.state.peakSeverity))
            } minimal: {
                Image(systemName: "bolt.fill")
                    .foregroundStyle(severityColor(context.state.peakSeverity))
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

    private func symptomLabel(_ raw: String) -> String {
        switch raw {
        case "pain":     return "Pain"
        case "fatigue":  return "Fatigue"
        case "nausea":   return "Nausea"
        case "brainFog": return "Brain fog"
        case "joint":    return "Joint stiffness"
        case "gi":       return "GI"
        case "headache": return "Headache"
        case "mood":     return "Mood"
        default:         return raw.capitalized
        }
    }

    private func formatHours(_ h: Double) -> String {
        if h < 1 { return "\(Int(h * 60))m" }
        return String(format: "%.1fh", h)
    }
}
