//
//  VoiceLogRecognizer.swift
//  JunoCompanion
//
//  On-device speech recognition for "log how I'm feeling" — the low-effort
//  symptom entry path. Parses the transcript with a small set of rules to
//  pull out kind + severity, so the user gets a structured entry from a
//  single spoken sentence.
//
//  Production-grade variant would route the transcript through Juno's
//  existing Claude pipeline so the model handles negation, multi-symptom
//  utterances, and emotional valence. The on-device parser here is a
//  fast-path that works even with no network — important during a flare.
//

import Foundation
import Speech
import AVFoundation
import Observation

@MainActor
@Observable
final class VoiceLogRecognizer {

    private(set) var transcript: String = ""
    private(set) var isListening: Bool = false
    private(set) var errorMessage: String?
    /// Final parsed result — surfaces to the UI when listening stops.
    private(set) var lastParsed: ParsedLog?

    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private let engine = AVAudioEngine()

    func requestPermission() async -> Bool {
        await withCheckedContinuation { cont in
            SFSpeechRecognizer.requestAuthorization { status in
                cont.resume(returning: status == .authorized)
            }
        }
    }

    func startListening() {
        guard !isListening else { return }
        transcript = ""
        errorMessage = nil
        lastParsed = nil

        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: .spokenAudio,
                                    options: [.duckOthers, .defaultToSpeaker])
            try session.setActive(true, options: .notifyOthersOnDeactivation)
        } catch {
            errorMessage = "Audio session: \(error.localizedDescription)"
            return
        }

        let req = SFSpeechAudioBufferRecognitionRequest()
        req.shouldReportPartialResults = true
        if recognizer?.supportsOnDeviceRecognition == true {
            req.requiresOnDeviceRecognition = true
        }
        self.request = req

        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buf, _ in
            self?.request?.append(buf)
        }
        engine.prepare()
        do { try engine.start() } catch {
            errorMessage = "Mic start: \(error.localizedDescription)"
            return
        }

        task = recognizer?.recognitionTask(with: req) { [weak self] result, error in
            Task { @MainActor in
                if let result {
                    self?.transcript = result.bestTranscription.formattedString
                    if result.isFinal {
                        self?.lastParsed = ParsedLog.parse(self?.transcript ?? "")
                        self?.stopListening()
                    }
                }
                if let error {
                    self?.errorMessage = error.localizedDescription
                    self?.stopListening()
                }
            }
        }
        isListening = true
    }

    func stopListening() {
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        task?.cancel()
        request = nil
        task = nil
        if isListening, lastParsed == nil, !transcript.isEmpty {
            lastParsed = ParsedLog.parse(transcript)
        }
        isListening = false
    }
}

/// Naive structured-output of a spoken sentence. Real impl routes to Claude.
struct ParsedLog: Hashable {
    let kind: SymptomKind
    let severity: Int
    let note: String

    static func parse(_ raw: String) -> ParsedLog {
        let lower = raw.lowercased()

        // Severity — look for "N out of 10" first, then bare digits 1-10.
        var severity = 5
        if let outOfMatch = lower.range(of: #"(\d{1,2})\s*(?:out of|of|\/)\s*10"#,
                                        options: .regularExpression),
           let n = Int(lower[outOfMatch].split(separator: " ").first ?? "") {
            severity = min(10, max(0, n))
        } else if let digitMatch = lower.range(of: #"\b(10|[0-9])\b"#,
                                               options: .regularExpression),
                  let n = Int(lower[digitMatch]) {
            severity = n
        } else {
            // Word-level severity fallback
            for (words, level) in Self.severityWords {
                if words.contains(where: { lower.contains($0) }) { severity = level; break }
            }
        }

        // Kind — first matching keyword wins.
        var kind: SymptomKind = .mood
        for (k, keywords) in Self.kindKeywords {
            if keywords.contains(where: { lower.contains($0) }) {
                kind = k
                break
            }
        }
        return ParsedLog(kind: kind, severity: severity, note: raw)
    }

    private static let severityWords: [(Set<String>, Int)] = [
        (["unbearable", "ten out of ten", "worst"], 10),
        (["awful", "terrible", "really bad"], 9),
        (["really painful", "very bad", "intense"], 8),
        (["bad", "rough"], 7),
        (["moderate", "medium"], 5),
        (["mild", "light"], 3),
        (["barely", "tiny", "minor"], 2),
    ]

    private static let kindKeywords: [(SymptomKind, [String])] = [
        (.pain, ["pain", "hurt", "aching", "sore"]),
        (.fatigue, ["tired", "exhausted", "drained", "fatigue", "wiped"]),
        (.nausea, ["nausea", "queasy", "sick to my stomach"]),
        (.brainFog, ["fog", "foggy", "brain fog", "can't think", "forgot"]),
        (.joint, ["joint", "stiff", "knees", "wrists"]),
        (.gi, ["stomach", "gut", "bloated", "bathroom"]),
        (.headache, ["headache", "migraine", "head"]),
        (.mood, ["sad", "low", "anxious", "mood", "depressed", "scared"]),
    ]
}
