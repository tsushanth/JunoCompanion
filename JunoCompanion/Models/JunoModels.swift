//
//  JunoModels.swift
//  JunoCompanion
//
//  Domain shapes for chronic-illness logging — symptom entries, flare
//  sessions, scheduled medications. Modeled on what Juno's app already
//  exposes per its App Store description (symptom + energy + pain logging,
//  Apple Health + Oura sync, medication tracking, AI conversation).
//

import Foundation
import SwiftUI

enum SymptomKind: String, Codable, CaseIterable, Identifiable {
    case pain, fatigue, nausea, brainFog, joint, gi, headache, mood

    var id: String { rawValue }

    var label: String {
        switch self {
        case .pain:     return "Pain"
        case .fatigue:  return "Fatigue"
        case .nausea:   return "Nausea"
        case .brainFog: return "Brain fog"
        case .joint:    return "Joint stiffness"
        case .gi:       return "GI"
        case .headache: return "Headache"
        case .mood:     return "Mood"
        }
    }

    var iconName: String {
        switch self {
        case .pain:     return "bolt.fill"
        case .fatigue:  return "battery.25percent"
        case .nausea:   return "stomach.fill"
        case .brainFog: return "brain.head.profile"
        case .joint:    return "figure.walk"
        case .gi:       return "drop.fill"
        case .headache: return "bandage.fill"
        case .mood:     return "face.smiling.fill"
        }
    }

    var color: Color {
        switch self {
        case .pain:     return .red
        case .fatigue:  return .gray
        case .nausea:   return .green
        case .brainFog: return .purple
        case .joint:    return .blue
        case .gi:       return .brown
        case .headache: return .orange
        case .mood:     return .pink
        }
    }
}

struct SymptomEntry: Identifiable, Codable, Hashable {
    let id: String
    let kind: SymptomKind
    /// 0..10 like the standard pain scale.
    let severity: Int
    let at: Date
    let note: String
}

/// A FlareSession is a multi-hour window of elevated symptoms. The Live
/// Activity is tied to one of these — when the user logs a severe symptom,
/// engine bumps the in-flight flare and pushes a Live Activity update.
struct FlareSession: Identifiable, Codable, Hashable {
    let id: String
    let startedAt: Date
    var endedAt: Date?
    var peakSeverity: Int
    var dominantKind: SymptomKind
    var entryIds: [String]

    var isActive: Bool { endedAt == nil }
}

struct Medication: Identifiable, Codable, Hashable {
    let id: String
    let name: String
    let dose: String           // "200mg"
    let scheduleHours: [Int]   // 24h clock: [8, 14, 20] for 3x/day
    var lastTakenAt: Date?

    func nextDueDate(after: Date = Date()) -> Date? {
        let cal = Calendar.current
        let today = cal.startOfDay(for: after)
        let candidates: [Date] = scheduleHours.flatMap { hour in
            (0...1).compactMap { dayOffset -> Date? in
                cal.date(byAdding: .hour, value: hour + dayOffset * 24, to: today)
            }
        }
        return candidates
            .filter { $0 > after }
            .sorted()
            .first
    }
}

// MARK: - Demo seed

extension SymptomEntry {
    static let seed: [SymptomEntry] = {
        let now = Date()
        return [
            SymptomEntry(id: "s1", kind: .pain, severity: 7,
                         at: now.addingTimeInterval(-900),
                         note: "burning across right side again"),
            SymptomEntry(id: "s2", kind: .fatigue, severity: 8,
                         at: now.addingTimeInterval(-3 * 3600),
                         note: "couldn't get out of bed til 11"),
            SymptomEntry(id: "s3", kind: .brainFog, severity: 6,
                         at: now.addingTimeInterval(-5 * 3600),
                         note: "forgot why I opened the fridge twice"),
            SymptomEntry(id: "s4", kind: .joint, severity: 5,
                         at: now.addingTimeInterval(-24 * 3600),
                         note: "wrists stiff in the morning"),
            SymptomEntry(id: "s5", kind: .mood, severity: 4,
                         at: now.addingTimeInterval(-26 * 3600),
                         note: "low — pacing better helped"),
        ]
    }()
}

extension Medication {
    static let seed: [Medication] = {
        let now = Date()
        let cal = Calendar.current
        let lastTaken8 = cal.date(bySettingHour: 8, minute: 0, second: 0, of: now)
        return [
            Medication(id: "m_ldn", name: "Low-dose naltrexone",
                       dose: "4.5mg", scheduleHours: [22],
                       lastTakenAt: cal.date(byAdding: .day, value: -1, to: now)?.addingTimeInterval(22 * 3600)),
            Medication(id: "m_mgly", name: "Magnesium glycinate",
                       dose: "400mg", scheduleHours: [21],
                       lastTakenAt: nil),
            Medication(id: "m_b12", name: "Methyl B12",
                       dose: "1000mcg", scheduleHours: [8],
                       lastTakenAt: lastTaken8),
        ]
    }()
}
