//
//  WritingView.swift
//  AIEmotions
//
//  Today's prompts are generated once per day and persisted on `User`.
//  Only the current (first) prompt is shown — "shuffling" it permanently
//  removes it from today's set (no replacement), down to a floor of 1
//  that can't be discarded. Once all of today's shuffleable prompts are
//  gone (User.hasExhaustedTodaysShuffles) AND the profile is unlocked, a
//  once-a-day "Discover" option surfaces.
//
//  The user gets exactly one writing session per calendar day: tapping
//  "Done" (only enabled once the minimum length is met) surfaces a
//  save-or-publish choice, and either choice locks Write on the Home
//  screen until tomorrow — so this view dismisses itself right after.
//
//  Visual styling (Theme + hardCard "paper box") ported from the
//  "Writing" branch. The Camera button is also ported from there: it's
//  the VisionKit document scanner + Vision OCR pipeline (scan a written
//  page, transcribe it into the draft) rather than the previous
//  PhotosPicker photo-attach — a deliberate replacement, not an addition.
//

import SwiftUI
import SwiftData
import TipKit
import Translation
#if canImport(UIKit)
import UIKit
#endif

struct WritingView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.writingService) private var writingService
    @Bindable var user: User
    private let draft: Post?
    @State private var promptManager = PromptManager()

    @State private var draftText: String
    @State private var showConfirm = false
    @State private var showMinimumLengthError = false
    @State private var pendingPost: Post?
    @State private var pendingRequest: PublishWritingRequest?
    @State private var isPublishing = false
    @State private var publishingError: String?
    @State private var canRetryPublishing = true
    @State private var isWritingTipPresented = true

    @State private var showScanner = false
    @State private var isRecognizingText = false
    @State private var showScannerHint = true
    @State private var scannerHintTimerStarted = false
    @State private var scannerHintJiggle = false

    /// Test bed for translating the (always English, see `PromptManager`)
    /// generated prompt text into the device's language on the fly via
    /// Apple's Translation framework, rather than routing it through
    /// Localizable.xcstrings like the rest of the view's static strings.
    @State private var translatedPromptText: String?
    @State private var translationConfiguration: TranslationSession.Configuration?

    /// Minimum characters required before "Done" unlocks — keeps people
    /// from spamming empty/junk entries.
    private static let minimumCharacterCount = 10

    init(user: User, draft: Post? = nil) {
        self.user = user
        self.draft = draft
        _draftText = State(initialValue: draft?.textContent ?? "")
    }

    private var trimmedText: String {
        draftText.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    private var meetsMinimumLength: Bool {
        trimmedText.count >= Self.minimumCharacterCount
    }

    private var todaysPrompts: [PromptData] { user.todaysPrompts }
    private var currentPrompt: PromptData? {
        if let draft {
            return PromptData(
                id: draft.uniqueID,
                fullText: draft.promptFullText,
                verb: draft.promptVerb,
                emotionData: draft.promptEmotionData,
                coreEmotion: draft.promptCoreEmotion
            )
        }
        return todaysPrompts.first
    }

    private var showDiscoverOption: Bool {
        user.isEmotionProfileUnlocked && user.hasExhaustedTodaysShuffles && !user.hasUsedDiscoveryToday
    }

    @FocusState private var isInputActive: Bool

    var body: some View {
        NavigationStack {
            ZStack(alignment: .top) {
                Theme.background.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        header

                        if let currentPrompt {
                            promptHeader(currentPrompt)
                            textBox
                                .zIndex(1)
                            minimumLengthMessage
                            Spacer(minLength: 30)
                            doneButton
                        } else if promptManager.isGenerating {
                            ProgressView("Generating today's prompts…")
                                .frame(maxWidth: .infinity)
                                .padding(.top, 60)
                        }
                    }
                    .padding()
                }
                .onTapGesture {
                    isInputActive = false
                }

                if showConfirm, let currentPrompt {
                    confirmOverlay(prompt: currentPrompt)
                }

                writingTipOverlay
                    .zIndex(10)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(.hidden, for: .navigationBar)
            .fullScreenCover(isPresented: $showScanner) {
                DocumentScannerView(
                    onFinish: { images in
                        showScanner = false
                        recognizeText(from: images)
                    },
                    onCancel: {
                        showScanner = false
                    }
                )
                .ignoresSafeArea()
            }
            .task {
                guard draft == nil else { return }
                await promptManager.generateDailyPromptsIfNeeded(for: user)
            }
            .onChange(of: currentPrompt?.id, initial: true) { _, _ in
                translatedPromptText = nil
                guard currentPrompt != nil else {
                    translationConfiguration = nil
                    return
                }
                let sourceLanguage = Locale.Language(identifier: "en")
                guard Locale.current.language.languageCode != sourceLanguage.languageCode else {
                    translationConfiguration = nil
                    return
                }
                translationConfiguration = TranslationSession.Configuration(
                    source: sourceLanguage,
                    target: Locale.current.language
                )
            }
            .translationTask(translationConfiguration) { session in
                guard let fullText = currentPrompt?.fullText else { return }
                do {
                    let response = try await session.translate(fullText)
                    translatedPromptText = response.targetText
                } catch {
                    translatedPromptText = nil
                }
            }
        }
    }

    // MARK: - Sections

    private var header: some View {
        HStack {
            RoundBackButton { dismiss() }
            Spacer()
        }
    }

    private func promptHeader(_ prompt: PromptData) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(draft == nil ? "Here's something to get you started." : "Continue your draft.")
                .font(.system(size: 15))
                .foregroundStyle(Theme.ink)

            Text("\u{201C}\(translatedPromptText ?? displayedPromptText(prompt.fullText)).\u{201D}")
                .font(.system(size: 24, weight: .bold, design: .serif))
                .foregroundStyle(Theme.accent)

            if draft == nil {
                HStack(spacing: 10) {
                    Button {
                        promptManager.discardPrompt(prompt, for: user)
                    } label: {
                        HStack(spacing: 4) {
                            Text("Shuffle your prompt")
                                .underline()
                            Image(systemName: "shuffle")
                        }
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(todaysPrompts.count > 1 && !promptManager.isGenerating ? Theme.accent : Theme.inkMuted)
                    }
                    .disabled(todaysPrompts.count <= 1 || promptManager.isGenerating)

                    Text("(\(todaysPrompts.count)/3)")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.inkMuted)
                }

                if showDiscoverOption {
                    Button {
                        Task { await promptManager.generateDiscoveryPrompt(for: user) }
                    } label: {
                        Label("Discover a new emotion", systemImage: "sparkles")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                    }
                    .hardCard(cornerRadius: 16, shadowOffset: 3)
                    .disabled(promptManager.isGenerating)
                }

                if let error = promptManager.generationError {
                    Text(error)
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.inkMuted)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 4)
    }

    private var textBox: some View {
        RoundedRectangle(cornerRadius: 5)
            .fill(Theme.card)
            .overlay(RoundedRectangle(cornerRadius: 5).stroke(Theme.ink, lineWidth: 2))
            .frame(height: 260)
            .overlay(alignment: .topLeading) {
                ZStack(alignment: .topLeading) {
                    if draftText.isEmpty {
                        Text("Your creative writing goes here...")
                            .font(.custom("WaitingfortheSunrise", size: 24))
                            .foregroundStyle(Theme.ink.opacity(0.35))
                            .padding(.horizontal, 21)
                            .padding(.vertical, 24)
                            .allowsHitTesting(false)
                    }

                    TextEditor(text: $draftText)
                        .focused($isInputActive)
                        .disabled(isPublishing)
                        .font(.custom("WaitingfortheSunrise", size: 24))
                        .foregroundStyle(Theme.ink)
                        .scrollContentBackground(.hidden)
                        .padding(16)
                }
            }
            .overlay {
                if isRecognizingText {
                    ZStack {
                        Theme.card.opacity(0.9)
                        ProgressView("Reading your handwriting...")
                            .tint(Theme.ink)
                            .foregroundStyle(Theme.ink)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 5))
                }
            }
            .overlay(alignment: .bottomTrailing) {
                cameraButton
                    .offset(x: 4, y: 4)
                    .padding(10)
            }
            .overlay(alignment: .bottomTrailing) {
                if showScannerHint {
                    scannerHintBubble
                        .offset(x: -4, y: 62)
                        .transition(.scale(scale: 0.85).combined(with: .opacity))
                }
            }
            .padding(.bottom, 16)
    }

    private var cameraButton: some View {
        Button {
            showScanner = true
            withAnimation(.easeOut(duration: 0.3)) {
                showScannerHint = false
            }
        } label: {
            Image(systemName: "camera.fill")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Theme.card)
                .frame(width: 60, height: 60)
                .background(Circle().fill(Theme.ink))
                .overlay(Circle().stroke(Theme.accent, lineWidth: 2))
        }
        .shadow(color: .black.opacity(0.25), radius: 4, x: 0, y: 3)
        .disabled(isRecognizingText || isPublishing)
        .accessibilityLabel("Scan handwritten page")
    }

    private var scannerHintBubble: some View {
        let shape = SpeechBubbleTail()
        return Text("Turn handwritten writing into text!")
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Theme.ink)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: 160)
            .padding(.horizontal, 14)
            .padding(.top, 26)
            .padding(.bottom, 12)
            .background(
                ZStack {
                    shape.fill(Theme.ink).offset(x: 5, y: 5)
                    shape.fill(Theme.card)
                    shape.stroke(Theme.ink, lineWidth: 2)
                }
            )
            .rotationEffect(.degrees(scannerHintJiggle ? -2 : 2))
            .onAppear {
                guard !scannerHintTimerStarted else { return }
                scannerHintTimerStarted = true
                // Deferred a tick so this repeatForever animation starts in
                // its own transaction, not the one that's still inserting
                // the rest of the prompt block — otherwise that shared
                // transaction picks up this curve too, and the prompt quote
                // jiggles once on first appearance before ever animating on
                // its own.
                DispatchQueue.main.async {
                    withAnimation(.easeInOut(duration: 0.12).repeatForever(autoreverses: true)) {
                        scannerHintJiggle = true
                    }
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
                    withAnimation(.easeOut(duration: 0.3)) {
                        showScannerHint = false
                    }
                }
            }
    }

    private var writingTipOverlay: some View {
        TipView(
            WritingGuidanceTip(minimumCharacterCount: Self.minimumCharacterCount),
            isPresented: $isWritingTipPresented
        )
        .tipBackground(Theme.tipFill)
        .tipCornerRadius(12)
        .tipImageStyle(Theme.tipText)
        .foregroundStyle(Theme.tipText)
        .tint(Theme.tipText)
        .frame(maxWidth: 270)
        .scaleEffect(0.85, anchor: .topTrailing)
        .frame(maxWidth: .infinity, alignment: .trailing)
        .padding(.trailing, 12)
        .padding(.top, 12)
        .shadow(color: .black.opacity(0.2), radius: 8, x: 0, y: 4)
    }

    @ViewBuilder
    private var minimumLengthMessage: some View {
        if showMinimumLengthError && !meetsMinimumLength {
            Text("Keep writing! You haven't reached the minimum yet.")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.error)
        }
    }

    private var doneButton: some View {
        Button {
            if meetsMinimumLength {
                showConfirm = true
            } else {
                showMinimumLengthError = true
            }
        } label: {
            Text("Done")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
        }
        .hardCard()
        .disabled(isPublishing)
    }

    private func confirmOverlay(prompt: PromptData) -> some View {
        ZStack {
            Theme.overlay.ignoresSafeArea()
                .onTapGesture {
                    guard !isPublishing, pendingRequest == nil else { return }
                    showConfirm = false
                }

            VStack(spacing: 16) {
                Text(draft == nil ? "Save for later or publish now?" : "Keep editing later or publish now?")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.center)

                Text("Save it as a draft to continue later, or publish it to share it with other readers.")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.inkMuted)
                    .multilineTextAlignment(.center)

                if isPublishing {
                    ProgressView("Publishing…")
                        .tint(Theme.ink)
                        .foregroundStyle(Theme.ink)
                }

                if let publishingError {
                    Text(publishingError)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.error)
                        .multilineTextAlignment(.center)
                        .accessibilityLabel("Publishing failed. \(publishingError)")
                }

                HStack(spacing: 12) {
                    Button {
                        saveDraft(prompt: prompt)
                    } label: {
                        Text(pendingPost == nil ? "Save draft" : "Keep draft")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                    }
                    .hardCard(cornerRadius: 24, shadowOffset: 3)
                    .disabled(isPublishing)

                    Button {
                        publish(prompt: prompt)
                    } label: {
                        Text(pendingRequest == nil ? "Publish" : "Retry publish")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Theme.card)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                    }
                    .hardCard(fill: Theme.ink, cornerRadius: 24, shadowOffset: 3)
                    .disabled(isPublishing || !canRetryPublishing)
                }
            }
            .padding(22)
            .frame(maxWidth: 320)
            .hardCard(cornerRadius: 22)
        }
    }

    // MARK: - Actions

    private func saveDraft(prompt: PromptData) {
        if let pendingPost {
            pendingPost.update(text: draftText, photoData: pendingPost.attachedImageData)
        } else if let draft {
            draft.update(text: draftText, photoData: draft.attachedImageData)
        } else {
            Post.saveAsDraft(text: draftText, prompt: prompt, photoData: nil, for: user, in: modelContext)
        }
        dismiss()
    }

    private func publish(prompt: PromptData) {
        guard !isPublishing else { return }

        let post: Post
        let request: PublishWritingRequest

        if let pendingPost, let pendingRequest {
            post = pendingPost
            request = pendingRequest
        } else {
            if let draft {
                draft.update(text: draftText, photoData: draft.attachedImageData)
                post = draft
            } else {
                post = Post.saveAsDraft(
                    text: draftText,
                    prompt: prompt,
                    photoData: nil,
                    for: user,
                    in: modelContext
                )
            }

            request = PublishWritingRequest(
                clientWritingID: post.uniqueID,
                title: nil,
                fullText: post.textContent,
                prompt: .init(
                    verb: post.promptVerb,
                    fullText: post.promptFullText,
                    emotions: post.promptEmotions
                )
            )
            pendingPost = post
            pendingRequest = request
        }

        isPublishing = true
        publishingError = nil
        canRetryPublishing = true

        Task {
            do {
                let response = try await writingService.publish(request, deviceID: post.deviceID)
                guard response.clientWritingID == post.uniqueID else {
                    throw WritingServiceError.invalidResponse
                }
                post.remoteID = response.id
                post.publish(at: response.publishedAt)
                dismiss()
            } catch let error as WritingServiceError {
                publishingError = error.localizedDescription
                canRetryPublishing = error.canRetry
                isPublishing = false
            } catch {
                publishingError = String(localized: "Your writing couldn't be published. Please try again.")
                canRetryPublishing = true
                isPublishing = false
            }
        }
    }

    private func recognizeText(from images: [UIImage]) {
        guard !images.isEmpty else { return }
        isRecognizingText = true
        Task {
            let recognized = await TextRecognizer.recognizeText(in: images)
            isRecognizingText = false
            guard !recognized.isEmpty else { return }
            draftText = draftText.isEmpty ? recognized : draftText + "\n\n" + recognized
        }
    }
}

private struct WritingGuidanceTip: Tip {
    let minimumCharacterCount: Int

    var title: Text {
        Text("Make it yours")
    }

    var message: Text? {
        Text("Be creative. Be yourself. Write in any form you'd like, and reach a minimum of \(minimumCharacterCount) characters.")
            .font(.system(size: 11))
    }

    var image: Image? {
        Image(systemName: "lightbulb.fill")
    }

    var options: [any TipOption] {
        MaxDisplayCount(1)
        MaxDisplayDuration(6)
    }
}

/// A rounded-rect callout with a small triangular tail poking out of its
/// top edge (near the trailing side), pointing up at whatever it's
/// annotating — used for the camera scanner hint.
private struct SpeechBubbleTail: Shape {
    var cornerRadius: CGFloat = 5
    var tailSize: CGFloat = 12
    var tailInsetFromTrailing: CGFloat = 22

    func path(in rect: CGRect) -> Path {
        let bodyRect = CGRect(x: rect.minX, y: rect.minY + tailSize, width: rect.width, height: rect.height - tailSize)
        var path = Path(roundedRect: bodyRect, cornerRadius: cornerRadius)

        let tipX = bodyRect.maxX - tailInsetFromTrailing
        let halfBase = tailSize * 0.55
        var tail = Path()
        tail.move(to: CGPoint(x: tipX - halfBase, y: bodyRect.minY + 0.5))
        tail.addLine(to: CGPoint(x: tipX, y: rect.minY))
        tail.addLine(to: CGPoint(x: tipX + halfBase, y: bodyRect.minY + 0.5))
        tail.closeSubpath()
        path.addPath(tail)

        return path
    }
}

#Preview {
    let container = try! ModelContainer(
        for: User.self, Post.self,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true)
    )
    let user = User()
    container.mainContext.insert(user)
    return WritingView(user: user)
        .modelContainer(container)
}
