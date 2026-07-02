//
//  AuthGateView.swift
//  Merchant Log
//
//  Created by Aidan Hernandez Solis on 6/6/26.
//
//import SwiftUI
//import LocalAuthentication
//
//struct AuthGateView: View {
//    @Environment(\.scenePhase) private var scenePhase
//    @State private var isUnlocked   = false
//    @State private var errorMessage = ""
//    @State private var showError    = false
//
//    var body: some View {
//        Group {
//            if isUnlocked {
//                ContentView()
//            } else {
//                lockScreen
//            }
//        }
//        .onAppear { authenticate() }
//        .onChange(of: scenePhase) {
//            if scenePhase == .background {
//                isUnlocked = false
//            }
//        }
//    }
//
//    // ── Lock screen ───────────────────────────────────────────────────────────
//
//    private var lockScreen: some View {
//        VStack(spacing: 32) {
//            Spacer()
//
//            // App icon area
//            VStack(spacing: 16) {
//                ZStack {
//                    RoundedRectangle(cornerRadius: 24)
//                        .fill(Color.green.gradient)
//                        .frame(width: 90, height: 90)
//                    Image(systemName: "book.closed.fill")
//                        .font(.system(size: 40))
//                        .foregroundColor(.white)
//                }
//                Text("Merchant Log")
//                    .font(.title2)
//                    .fontWeight(.bold)
//                Text("Your data is protected")
//                    .font(.subheadline)
//                    .foregroundColor(.secondary)
//            }
//
//            Spacer()
//
//            // Unlock button
//            Button {
//                authenticate()
//            } label: {
//                HStack(spacing: 10) {
//                    Image(systemName: biometricIcon())
//                        .font(.title3)
//                    Text(biometricLabel())
//                        .fontWeight(.semibold)
//                }
//                .frame(maxWidth: .infinity)
//                .padding(.vertical, 16)
//                .background(Color.green)
//                .foregroundColor(.white)
//                .clipShape(RoundedRectangle(cornerRadius: 14))
//                .padding(.horizontal, 40)
//            }
//
//            // Passcode fallback
//            Button("Use Passcode") {
//                authenticateWithPasscode()
//            }
//            .font(.subheadline)
//            .foregroundColor(.secondary)
//            .padding(.bottom, 48)
//        }
//        .alert("Authentication Failed", isPresented: $showError) {
//            Button("Try Again") { authenticate() }
//            Button("Cancel", role: .cancel) {}
//        } message: {
//            Text(errorMessage)
//        }
//    }
//
//    // ── Authentication ────────────────────────────────────────────────────────
//
//    private func authenticate() {
//        let context  = LAContext()
//        var error: NSError?
//
//        guard context.canEvaluatePolicy(
//            .deviceOwnerAuthenticationWithBiometrics,
//            error: &error
//        ) else {
//            // Device has no biometrics — fall back to passcode
//            authenticateWithPasscode()
//            return
//        }
//
//        context.evaluatePolicy(
//            .deviceOwnerAuthenticationWithBiometrics,
//            localizedReason: "Unlock Merchant Log"
//        ) { success, authError in
//            DispatchQueue.main.async {
//                if success {
//                    isUnlocked = true
//                } else if let err = authError {
//                    // LAError.userFallback means they tapped "Enter Passcode"
//                    let laErr = err as? LAError
//                    if laErr?.code == .userFallback {
//                        authenticateWithPasscode()
//                    } else {
//                        errorMessage = err.localizedDescription
//                        showError    = true
//                    }
//                }
//            }
//        }
//    }
//
//    private func authenticateWithPasscode() {
//        let context = LAContext()
//        context.evaluatePolicy(
//            .deviceOwnerAuthentication,
//            localizedReason: "Unlock Merchant Log"
//        ) { success, error in
//            DispatchQueue.main.async {
//                if success {
//                    isUnlocked = true
//                } else if let err = error {
//                    errorMessage = err.localizedDescription
//                    showError    = true
//                }
//            }
//        }
//    }
//
//    // ── Helpers ───────────────────────────────────────────────────────────────
//
//    private func biometricIcon() -> String {
//        let context = LAContext()
//        _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
//        switch context.biometryType {
//        case .faceID:  return "faceid"
//        case .touchID: return "touchid"
//        default:       return "lock.fill"
//        }
//    }
//
//    private func biometricLabel() -> String {
//        let context = LAContext()
//        _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
//        switch context.biometryType {
//        case .faceID:  return "Unlock with Face ID"
//        case .touchID: return "Unlock with Touch ID"
//        default:       return "Unlock"
//        }
//    }
//}
