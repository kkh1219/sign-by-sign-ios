import SwiftUI
import SignBySignCore

struct PhotoZoomView: View {
    let card: SignCard
    let photoURL: (PhotoReference) -> URL?
    let onClose: () -> Void

    @State private var zoom = PhotoZoomState()
    @State private var pinchFactor: CGFloat = 1
    @State private var dragOffset: CGSize = .zero

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .background(.white.opacity(0.18), in: Circle())
                }
                .accessibilityLabel(Text("common.close"))
                .accessibilityIdentifier("zoom.close")
                Spacer()
                Text(card.korean)
                    .koreanSpeech(card.korean)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Spacer()
                Color.clear.frame(width: 44, height: 44)
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)

            GeometryReader { geometry in
                if let url = photoURL(card.photo), let image = StudyPhotoCache.image(at: url) {
                    let viewport = PhotoViewport(
                        width: Double(geometry.size.width), height: Double(geometry.size.height),
                        imageWidth: Double(image.size.width), imageHeight: Double(image.size.height)
                    )
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(width: geometry.size.width, height: geometry.size.height)
                        .scaleEffect(zoom.scale * Double(pinchFactor))
                        .offset(x: zoom.x + dragOffset.width, y: zoom.y + dragOffset.height)
                        .contentShape(Rectangle())
                        .gesture(MagnificationGesture()
                            .onChanged { pinchFactor = $0 }
                            .onEnded { value in
                                zoom = zoom.zoom(to: zoom.scale * Double(value), in: viewport)
                                pinchFactor = 1
                            })
                        .simultaneousGesture(DragGesture(minimumDistance: 8)
                            .onChanged { dragOffset = $0.translation }
                            .onEnded { value in
                                zoom = zoom.pan(byX: Double(value.translation.width),
                                                y: Double(value.translation.height), in: viewport)
                                dragOffset = .zero
                            })
                        .clipped()
                        .accessibilityLabel(Text("zoom.photo"))
                        .accessibilityIdentifier("zoom.photo")
                        .onChange(of: geometry.size) { _ in
                            zoom = zoom.zoom(to: zoom.scale, in: viewport)
                        }
                    controls(viewport: viewport)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                } else {
                    Text("study.photoUnavailable")
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .background(Color.black.ignoresSafeArea())
    }

    private func controls(viewport: PhotoViewport) -> some View {
        HStack(spacing: 16) {
            control("minus.magnifyingglass", id: "zoom.out") {
                zoom = zoom.zoom(to: zoom.scale - 0.5, in: viewport)
            }
            Text("\(Int(zoom.scale * 100))%")
                .font(.caption.weight(.bold))
                .foregroundStyle(.white)
                .frame(minWidth: 52)
                .accessibilityIdentifier("zoom.scale")
            control("plus.magnifyingglass", id: "zoom.in") {
                zoom = zoom.zoom(to: zoom.scale + 0.5, in: viewport)
            }
            control("arrow.uturn.backward", id: "zoom.reset") {
                zoom = PhotoZoomState()
            }
        }
        .padding(10)
        .background(.black.opacity(0.72), in: Capsule())
        .padding(.bottom, 22)
    }

    private func control(_ symbol: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.headline)
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
        }
        .accessibilityLabel(Text(LocalizedStringKey(id)))
        .accessibilityIdentifier(id)
    }
}
