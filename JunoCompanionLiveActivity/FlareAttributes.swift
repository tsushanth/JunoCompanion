//
//  FlareAttributes.swift
//  JunoCompanionLiveActivity
//
//  Shared between host app and widget extension.
//
//  ContentState fields are calibrated for low-energy moments: only the
//  most recent symptom + how long since onset + a single tap-to-log
//  affordance. Everything else (history, trend graph, share) lives in the
//  app. The Lock Screen / Dynamic Island is the *low-effort* surface.
//

import ActivityKit

public struct FlareAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        public var dominantSymptomKind: String   // "pain", "fatigue", "brainFog"
        public var peakSeverity: Int             // 0..10
        public var hoursSinceOnset: Double
        public var lastEntryNote: String?
        /// Set when a scheduled med is due during the flare — surfaces it
        /// inline so the user doesn't have to switch apps.
        public var nextMedDueLabel: String?
        public var nextMedDueInMinutes: Int?

        public init(dominantSymptomKind: String, peakSeverity: Int,
                    hoursSinceOnset: Double, lastEntryNote: String?,
                    nextMedDueLabel: String?, nextMedDueInMinutes: Int?) {
            self.dominantSymptomKind = dominantSymptomKind
            self.peakSeverity = peakSeverity
            self.hoursSinceOnset = hoursSinceOnset
            self.lastEntryNote = lastEntryNote
            self.nextMedDueLabel = nextMedDueLabel
            self.nextMedDueInMinutes = nextMedDueInMinutes
        }
    }

    public var sessionId: String
    public init(sessionId: String) { self.sessionId = sessionId }
}
