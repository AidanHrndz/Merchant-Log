//
//  PhotoPickerView.swift
//  Merchant Log
//
//  Photo field used in forms: choose from the library or take a new photo.
//  Inputs:
//    selectedImage       binding to the preview image (nil = no photo)
//    existingPath        relative path of the photo currently saved for this record
//    deleteFileOnRemove  true  = removing deletes the file right away (new records)
//                        false = leave the file; the caller deletes it when the user
//                                actually saves (edit screens, so Cancel keeps the old photo)
//    onPhotoSaved        called with the new relative path after a photo is stored
//    onPhotoRemoved      called when the user taps the remove button
//

import SwiftUI
import PhotosUI

struct PhotoPickerView: View {
    @Binding var selectedImage: UIImage?
    var existingPath: String?
    var deleteFileOnRemove: Bool = true
    var onPhotoSaved: (String) -> Void
    var onPhotoRemoved: (() -> Void)?

    @State private var pickerItem: PhotosPickerItem?
    @State private var showFullScreen: Bool = false
    @State private var showCamera: Bool     = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let image = selectedImage {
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
                    .buttonStyle(.borderless)
                    .padding(8)
                }
            } else {
                HStack(spacing: 10) {
                    PhotosPicker(selection: $pickerItem, matching: .images) {
                        pickerLabel(icon: "photo.on.rectangle", title: "Choose Photo")
                    }
                    .buttonStyle(.borderless)

                    if UIImagePickerController.isSourceTypeAvailable(.camera) {
                        Button {
                            showCamera = true
                        } label: {
                            pickerLabel(icon: "camera", title: "Take Photo")
                        }
                        .buttonStyle(.borderless)
                    }
                }
            }
        }
        .onChange(of: pickerItem) {
            let item = pickerItem
            Task {
                guard let item,
                      let data  = try? await item.loadTransferable(type: Data.self),
                      let image = UIImage(data: data) else { return }
                store(image)
            }
        }
        .fullScreenCover(isPresented: $showFullScreen) {
            if let image = selectedImage {
                fullScreenViewer(image: image)
            }
        }
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker { image in store(image) }
                .ignoresSafeArea()
        }
    }

    private func pickerLabel(icon: String, title: LocalizedStringKey) -> some View {
        HStack {
            Image(systemName: icon)
            Text(title)
        }
        .frame(maxWidth: .infinity)
        .padding(12)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .foregroundColor(.primary)
    }

    private func store(_ image: UIImage) {
        selectedImage = image
        if let path = PhotoService.shared.savePhoto(image) {
            onPhotoSaved(path)
        }
    }

    private func removePhoto() {
        if deleteFileOnRemove, let path = existingPath {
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
