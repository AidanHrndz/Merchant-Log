//
//  PhotoViewer.swift
//  Merchant Log
//
//  Full-screen photo viewer opened by tapping any thumbnail.
//  Input:  relative photo path (as stored in the database).
//  Gestures: pinch to zoom (1x-5x), double-tap to toggle zoom.
//  Use with:  .fullScreenCover(item: $photoToView) { PhotoViewer(path: $0.path) }
//

import SwiftUI

/// Identifiable wrapper so a photo path can drive `.fullScreenCover(item:)`.
struct PhotoRef: Identifiable {
    let path: String
    var id: String { path }
}

struct PhotoViewer: View {
    let path: String
    @Environment(\.dismiss) private var dismiss
    @State private var scale: CGFloat     = 1
    @State private var lastScale: CGFloat = 1

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()

            if let image = PhotoService.shared.loadPhoto(relativePath: path) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .scaleEffect(scale)
                    .gesture(
                        MagnificationGesture()
                            .onChanged { value in
                                scale = max(1, min(lastScale * value, 5))
                            }
                            .onEnded { _ in
                                lastScale = scale
                            }
                    )
                    .onTapGesture(count: 2) {
                        withAnimation {
                            scale     = scale > 1 ? 1 : 2.5
                            lastScale = scale
                        }
                    }
            } else {
                Text("Photo not found")
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.title)
                    .foregroundColor(.white)
                    .padding()
            }
        }
    }
}
