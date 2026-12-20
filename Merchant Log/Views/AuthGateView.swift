//
//  AuthGateView.swift
//  Merchant Log
//
//  Locks the app behind Face ID / Touch ID, falling back to the device passcode.
//  The lock is optional: it is controlled by the "Require Face ID / passcode" switch
//  in Settings (stored under the "requireAuth" key).
//
//  Behaviour:
//    - On launch and whenever the app returns from the background, the lock screen
//      is shown and the system authentication prompt appears.
//    - While the app is inactive (app switcher), the lock screen covers the content
//      so balances are not visible in the snapshot.
//    - If the device has no passcode at all, there is nothing to authenticate with,
//      so the app opens instead of locking the owner out of their own records.
//  Requires NSFaceIDUsageDescription (set in the build settings).
//
//  Usage:  AuthGateView { ContentView() }
//

import SwiftUI
import LocalAuthentication

struct AuthGateView<Content: View>: View {
    @AppStorage("requireAuth") private var requireAuth: Bool = false
    @Environment(\.scenePhase) private var scenePhase

    @State private var isUnlocked: Bool        = false
    @State private var isAuthenticating: Bool  = false
    @State private var message: String?        = nil

    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        ZStack {
            content

            if requireAuth && (!isUnlocked || scenePhase != .active) {
                lockScreen
            }
        }
        .onAppear {
            if requireAuth && !isUnlocked { authenticate() }
        }
        .onChange(of: scenePhase) { _, phase in
            guard requireAuth else { return }
            if phase == .background {
                isUnlocked = false
            } else if phase == .active && !isUnlocked {
                authenticate()
            }
        }
        .onChange(of: requireAuth) { _, enabled in
            // Turning the lock on from Settings: the user is already inside the app.
            isUnlocked = enabled ? true : false
        }
    }

    private var lockScreen: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()
            VStack(spacing: 18) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 52))
                    .foregroundColor(.green)
                Text("Merchant Log")
                    .font(.title2)
                    .fontWeight(.semibold)
                Text("Locked")
                    .foregroundColor(.secondary)

                if let message {
                    Text(message)
                        .font(.footnote)
                        .foregroundColor(.red)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                }

                Button {
                    authenticate()
                } label: {
                    Label("Unlock", systemImage: "faceid")
                        .fontWeight(.semibold)
                        .padding(.horizontal, 28)
                        .padding(.vertical, 12)
                        .background(Color.green)
                        .foregroundColor(.white)
                        .clipShape(Capsule())
                }
            }
        }
    }

    private func authenticate() {
        guard !isAuthenticating else { return }
        isAuthenticating = true

        let context = LAContext()
        var error: NSError?
        // deviceOwnerAuthentication = biometrics first, device passcode as fallback.
        let policy = LAPolicy.deviceOwnerAuthentication

        guard context.canEvaluatePolicy(policy, error: &error) else {
            isAuthenticating = false
            message          = nil
            isUnlocked       = true
            return
        }

        context.evaluatePolicy(
            policy,
            localizedReason: String(localized: "Unlock Merchant Log")
        ) { success, authError in
            DispatchQueue.main.async {
                isAuthenticating = false
                if success {
                    isUnlocked = true
                    message    = nil
                } else {
                    message = authError?.localizedDescription
                }
            }
        }
    }
}

/// Small helper used by Settings before enabling the lock.
enum DeviceAuth {
    /// Output: true if the device can authenticate the owner (has a passcode set).
    static func isAvailable() -> Bool {
        var error: NSError?
        return LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: &error)
    }
}
