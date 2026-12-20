//
//  ClientAvatar.swift
//  Merchant Log
//
//  Round avatar: the client's profile photo if they have one, otherwise their initials.
//  Inputs:  name, photoPath (relative path from the database, may be nil), tint, size.
//  Output:  a circular view of width/height `size`.
//

import SwiftUI

struct ClientAvatar: View {
    let name: String
    let photoPath: String?
    var tint: Color = .green
    var size: CGFloat = 46

    var body: some View {
        ZStack {
            if let path = photoPath, !path.isEmpty,
               let image = PhotoService.shared.thumbnail(relativePath: path, size: size * 3) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Circle().fill(tint.opacity(0.15))
                Text(initials)
                    .font(.system(size: size * 0.35, weight: .semibold))
                    .foregroundColor(tint)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
    }

    private var initials: String {
        let parts = name.split(separator: " ")
        switch parts.count {
        case 0:  return "?"
        case 1:  return String(parts[0].prefix(1)).uppercased()
        default: return (String(parts[0].prefix(1)) + String(parts[1].prefix(1))).uppercased()
        }
    }
}
