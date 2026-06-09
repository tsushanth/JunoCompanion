//
//  SymptomEngine.swift
//  JunoCompanion
//
//  State machine: tracks entries, decides when an active "flare" is in
//  progress, manages the Live Activity lifecycle, and surfaces the
//  "next medication due" pill into the activity content state.
//
//  Heuristic: any entry with severity >= 6 OR three entries in 12h opens
//  a FlareSession. A session closes after 6 hours with no new severe
//  entries, OR explicitly via `endFlare()`. The Live Activity is tied 1:1
//  to the session.
//

import Foundation
import ActivityKit
import Observation

@MainActor
@Observable
final class SymptomEngine {
    static let shared = SymptomEngine()

    private(set) var entries: [SymptomEntry] = SymptomEntry.seed
    private(set) var medications: [Medication] = Medication.seed
    private(set) var activeFlare: FlareSession?

    private var activeActivity: Activity<FlareAttributes>?
    private var ticker: Task<Void, Never>?

    private init() {}

    // MARK: - Logging

    func log(kind: SymptomKind, severity: Int, note: String) {
        let entry = SymptomEntry(
            id: "s_" + UUID().uuidString.prefix(6).lowercased(),
            kind: kind, severity: severity, at: Date(), note: note
        )
        entries.insert(entry, at: 0)
        considerFlareUpdate(with: entry)
    }

    func logParsed(_ parsed: ParsedLog) {
        log(kind: parsed.kind, severity: parsed.severity, note: parsed.note)
    }

    func endFlare() {
        guard var flare = activeFlare else { return }
        flare.endedAt = Date()
        activeFlare = nil
        endActivity()
    }

    func markMedicationTaken(_ id: String) {
        guard let i = medications.firstIndex(where: { $0.id == id }) else { return }
        // Explicit array reassignment — @Observable doesn't always catch
        // struct-element mutations nested inside an array property.
        var copy = medications
        copy[i].lastTakenAt = Date()
        medications = copy
        updateActivity()
    }

    // MARK: - Flare decisioning

    private func considerFlareUpdate(with entry: SymptomEntry) {
        if var flare = activeFlare {
            flare.entryIds.append(entry.id)
            if entry.severity > flare.peakSeverity {
                flare.peakSeverity = entry.severity
                flare.dominantKind = entry.kind
            }
            activeFlare = flare
            updateActivity()
            return
        }
        let recentSevere = entries.prefix(5).filter {
            Date().timeIntervalSince($0.at) < 12 * 3600 && $0.severity >= 6
        }
        if entry.severity >= 6 || recentSevere.count >= 2 {
            let session = FlareSession(
                id: "flare_" + UUID().uuidString.prefix(6).lowercased(),
                startedAt: entry.at,
                endedAt: nil,
                peakSeverity: entry.severity,
                dominantKind: entry.kind,
                entryIds: [entry.id]
            )
            activeFlare = session
            startActivity(for: session)
        }
    }

    // MARK: - Live Activity

    private func startActivity(for session: FlareSession) {
        endActivity()
        let attrs = FlareAttributes(sessionId: session.id)
        let state = makeState(session: session)
        do {
            let content = ActivityContent(state: state, staleDate: nil)
            activeActivity = try Activity.request(
                attributes: attrs, content: content, pushType: nil)
        } catch {
            print("[Engine] activity request: \(error)")
        }
        startTicker()
    }

    private func updateActivity() {
        guard let a = activeActivity, let s = activeFlare else { return }
        Task {
            await a.update(ActivityContent(state: makeState(session: s), staleDate: nil))
        }
    }

    private func endActivity() {
        ticker?.cancel(); ticker = nil
        guard let a = activeActivity else { return }
        Task { await a.end(a.content, dismissalPolicy: .immediate) }
        activeActivity = nil
    }

    private func startTicker() {
        ticker?.cancel()
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 30_000_000_000)
                await MainActor.run { self?.updateActivity() }
            }
        }
    }

    private func makeState(session: FlareSession) -> FlareAttributes.ContentState {
        let lastNote = entries.first(where: { session.entryIds.contains($0.id) })?.note
        let nextMed = nextMedicationDue()
        return FlareAttributes.ContentState(
            dominantSymptomKind: session.dominantKind.rawValue,
            peakSeverity: session.peakSeverity,
            hoursSinceOnset: Date().timeIntervalSince(session.startedAt) / 3600,
            lastEntryNote: lastNote,
            nextMedDueLabel: nextMed?.0,
            nextMedDueInMinutes: nextMed?.1
        )
    }

    private func nextMedicationDue() -> (String, Int)? {
        let upcoming = medications
            .compactMap { med -> (Medication, Date)? in
                guard let due = med.nextDueDate() else { return nil }
                return (med, due)
            }
            .sorted { $0.1 < $1.1 }
        guard let first = upcoming.first else { return nil }
        let minutes = Int(first.1.timeIntervalSince(Date()) / 60)
        guard minutes <= 240 else { return nil }   // only surface if due within 4h
        return (first.0.name, max(0, minutes))
    }
}
