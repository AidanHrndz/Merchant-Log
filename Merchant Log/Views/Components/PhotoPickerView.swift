//
//  PhotoPickerView.swift
//  Merchant Log
//
//  Created by Aidan Hernandez Solis on 5/26/26.
//

import SwiftUI
import PhotosUI

struct PhotoPickerView: View {
    @Binding var selectedImage: UIImage?
    var existingPath: String?
    var onPhotoSaved: (String) -> Void
    var onPhotoRemoved: (() -> Void)?

    @State private var pickerItem: PhotosPickerItem?
    @State private var showFullScreen: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let image = selectedImage {
                // Show selected image with remove button
                ZStack(alignment: .topTrailing) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(height: 180)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .onTapGesture { showFullScreen = true }

                    Button {
                        removePhoto()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title2)
                            .foregroundColor(.white)
                            .shadow(radius: 2)
                    }
                    .padding(8)
                }
            } else {
                // Photo picker button
                PhotosPicker(selection: $pickerItem, matching: .images) {
                    HStack {
                        Image(systemName: "camera")
                        Text("Add Photo")
                    }
                    .frame(maxWidth: .infinity)
                    .padding(12)
                    .background(Color(.secondarySystemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .foregroundColor(.primary)
                }
            }
        }
        .onChange(of: pickerItem) {
            let item = pickerItem
            Task {
                guard let item,
                      let data  = try? await item.loadTransferable(type: Data.self),
                      let image = UIImage(data: data) else { return }
                selectedImage = image
                if let path = PhotoService.shared.savePhoto(image) {
                    onPhotoSaved(path)
                }
            }
        }
        .fullScreenCover(isPresented: $showFullScreen) {
            if let image = selectedImage {
                fullScreenViewer(image: image)
            }
        }
    }

    private func removePhoto() {
        if let path = existingPath {
            PhotoService.shared.deletePhoto(relativePath: path)
        }
        selectedImage = nil
        pickerItem    = nil
        onPhotoRemoved?()
    }

    private func fullScreenViewer(image: UIImage) -> some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .ignoresSafeArea()
            Button {
                showFullScreen = false
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.title)
                    .foregroundColor(.white)
                    .padding()
            }
        }
    }
}
