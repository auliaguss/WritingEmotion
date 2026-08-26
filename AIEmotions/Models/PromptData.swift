//
//  PromptData.swift
//  AIEmotions
//
//  A single writing prompt: a short "Verb-ing + Object" phrase, tagged
//  with the emotion(s) it's meant to evoke. PromptManager holds three of
//  these at a time (see class diagram, 1 PromptManager -> 3 PromptData).
//
//  This is kept as a lightweight Codable struct rather than a SwiftData
//  @Model, since prompts are ephemeral/generated each session. The parts
//  worth keeping long-term (what was actually written from) are copied
//  onto the Post itself when the user saves a draft or publishes.
//

import Foundation

/// Looks up a prompt's display text in the localization catalog. Only the
/// fixed starter phrases in PromptManager.fallbackBatch have entries there —
/// a freshly model-generated `fullText` has no matching key, so this simply
/// returns it unchanged (generated prompts are deliberately left in
/// whatever language the model produced them in).
func displayedPromptText(_ fullText: String) -> String {
    Bundle.main.localizedString(forKey: fullText, value: fullText, table: nil)
}

struct PromptData: Identifiable, Codable, Hashable {
    let id: UUID
    var fullText: String
    var verb: String
    var emotionData: String
    
    // The new strict category for the backend math
    var coreEmotion: String

    /// Convenience: the emotion tags split out, lowercased & trimmed.
    var emotions: [String] {
        emotionData
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
            .filter { !$0.isEmpty }
    }

    // Updated init to require the new coreEmotion string
    init(id: UUID = UUID(), fullText: String, verb: String, emotionData: String, coreEmotion: String) {
        self.id = id
        self.fullText = fullText
        self.verb = verb
        self.emotionData = emotionData
        self.coreEmotion = coreEmotion
    }
}
