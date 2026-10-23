import PhotosUI
import SignBySignCore
import SignBySignDesignSystem
import SwiftUI
import UIKit

struct CaptureView: View {
    @Environment(\.openURL) private var openURL
    let theme: SignTheme
    let beginCameraCapture: BeginCameraCapture
    let preparePhoto: PreparePersonalPhoto
    let onDraftPrepared: (PersonalPhotoDraft) -> Void

    @State private var selectedItem: PhotosPickerItem?
    @State private var isImporting = false
    @State private var isOpeningCamera = false
    @State private var isPreparing = false
    @State private var cameraPresented = false
    @State private var cameraRequestID = 0
    @State private var importID = UUID()
    @State private var errorKey: String?
    @State private var cameraDenied = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                introContent
            }
            .padding(.horizontal, SignMetrics.horizontalInset)
            .padding(.top, 24)
            .padding(.bottom, 28)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .task(id: cameraRequestID) {
            guard cameraRequestID > 0 else { return }
            let requestedID = cameraRequestID
            let outcome = await beginCameraCapture.execute()
            guard !Task.isCancelled, requestedID == cameraRequestID else { return }
            isOpeningCamera = false
            switch outcome {
            case .ready: cameraPresented = true
            case .unavailable: errorKey = "capture.cameraUnavailable"
            case .denied:
                cameraDenied = true
                errorKey = "capture.cameraDenied"
            }
        }
        .onChange(of: selectedItem) { item in
            guard let item else { return }
            importPhoto(item)
        }
        .fullScreenCover(isPresented: $cameraPresented) {
            SystemCameraPicker(onPhoto: { data in
                cameraPresented = false
                prepare(data)
            }, onFailure: {
                cameraPresented = false
                errorKey = "capture.photoError"
            }, onCancel: {
                cameraPresented = false
            })
            .ignoresSafeArea()
        }
        .onDisappear {
            cameraRequestID += 1
            importID = UUID()
            selectedItem = nil
            isOpeningCamera = false
            isImporting = false
            isPreparing = false
            cameraDenied = false
            errorKey = nil
        }
    }

    private var introContent: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("capture.eyebrow")
                .font(SignType.caption)
                .foregroundStyle(theme.selectedText.color)
            Text("capture.title")
                .font(SignType.title)
                .accessibilityIdentifier("capture.title")
            Text("capture.intro")
                .font(SignType.body)
                .foregroundStyle(theme.muted.color)
            VStack(spacing: 12) {
                Image(systemName: "camera.viewfinder")
                    .font(.system(size: 48, weight: .light))
                    .foregroundStyle(theme.primaryStart.color)
                Text("capture.heroTitle").font(SignType.heading)
                Text("capture.heroBody")
                    .font(SignType.body)
                    .foregroundStyle(theme.muted.color)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 36)
            .background(theme.surface.color, in: RoundedRectangle(cornerRadius: 24))
            .overlay(RoundedRectangle(cornerRadius: 24)
                .strokeBorder(theme.cardBorder.color))

            VStack(alignment: .leading, spacing: 12) {
                step("1", "capture.stepPhoto")
                step("2", "capture.stepCheck")
                step("3", "capture.stepSave")
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.secondaryFill.color, in: RoundedRectangle(cornerRadius: 18))

            if isOpeningCamera || isImporting || isPreparing {
                ProgressView().frame(maxWidth: .infinity)
                    .accessibilityIdentifier("capture.loading")
            }
            if let errorKey {
                errorText(errorKey)
                photoPicker
            }
            if cameraDenied {
                SignSecondaryButton("capture.openSettings", theme: theme) {
                    guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
                    openURL(url)
                }
                .accessibilityIdentifier("capture.openSettings")
            }
            SignPrimaryButton("capture.takePhoto", theme: theme) { startCamera() }
                .disabled(isOpeningCamera || isImporting || isPreparing)
                .accessibilityIdentifier("capture.takePhoto")
            if errorKey == nil { photoPicker }
        }
    }

    private var photoPicker: some View {
        PhotosPicker(selection: $selectedItem, matching: .images, photoLibrary: .shared()) {
            Text("capture.choosePhoto")
                .font(SignType.label)
                .foregroundStyle(theme.secondaryText.color)
                .frame(maxWidth: .infinity, minHeight: SignMetrics.minimumTapTarget)
                .background(theme.secondaryFill.color, in: Capsule())
                .overlay(Capsule().strokeBorder(theme.secondaryBorder.color))
        }
        .buttonStyle(SignPressStyle())
        .disabled(isOpeningCamera || isImporting || isPreparing)
        .accessibilityIdentifier("capture.choosePhoto")
    }

    private func step(_ number: String, _ title: LocalizedStringKey) -> some View {
        HStack(spacing: 12) {
            Text(number)
                .font(SignType.label)
                .foregroundStyle(theme.primaryText.color)
                .frame(width: 28, height: 28)
                .background(theme.primaryStart.color, in: Circle())
            Text(title).font(SignType.body)
        }
    }

    private func errorText(_ key: String) -> some View {
        Text(LocalizedStringKey(key))
            .font(SignType.body)
            .foregroundStyle(theme.reviewIcon.color)
            .accessibilityIdentifier("capture.error")
    }

    private func startCamera() {
        guard !isOpeningCamera && !isPreparing else { return }
        errorKey = nil
        cameraDenied = false
        isOpeningCamera = true
        cameraRequestID += 1
    }

    private func importPhoto(_ item: PhotosPickerItem) {
        let requestID = UUID()
        importID = requestID
        isImporting = true
        errorKey = nil
        Task { @MainActor in
            do {
                guard let data = try await item.loadTransferable(type: Data.self),
                      importID == requestID else {
                    if importID == requestID {
                        errorKey = "capture.photoError"
                        isImporting = false
                    }
                    return
                }
                selectedItem = nil
                isImporting = false
                prepare(data)
            } catch {
                if importID == requestID { errorKey = "capture.photoError" }
            }
            if importID == requestID { selectedItem = nil; isImporting = false }
        }
    }

    private func prepare(_ data: Data) {
        let requestID = UUID()
        importID = requestID
        isPreparing = true
        Task { @MainActor in
            do {
                let draft = try await preparePhoto.execute(data)
                guard importID == requestID else {
                    // The user left Capture while the file was being prepared.
                    try? await preparePhoto.discard(draft)
                    return
                }
                onDraftPrepared(draft)
            } catch {
                if importID == requestID { errorKey = "capture.photoError" }
            }
            if importID == requestID { isPreparing = false }
        }
    }
}
