// Cassette — Music client for Subsonic/OpenSubsonic servers
// Copyright (C) 2026 Mathieu Dubart
// Licensed under the Mozilla Public License 2.0.
// See LICENSE file in the project root for full license information.

import SwiftUI

struct ServerFormView: View {
    @Bindable var viewModel: OnboardingViewModel
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case serverURL, username, password
    }

    var body: some View {
        Form {
            Section("Server") {
                TextField(
                    text: $viewModel.serverURL,
                    prompt: Text(verbatim: "https://music.example.com")
                ) {
                    Text("Server URL")
                }
                .textContentType(.URL)
                .autocorrectionDisabled()
                .focused($focusedField, equals: .serverURL)
                #if os(iOS)
                .textInputAutocapitalization(.never)
                .keyboardType(.URL)
                #endif
                invalidURLHint
                httpWarning
            }

            Section("Credentials") {
                TextField("Username", text: $viewModel.username)
                    .textContentType(.username)
                    .autocorrectionDisabled()
                    .focused($focusedField, equals: .username)
                    #if os(iOS)
                    .textInputAutocapitalization(.never)
                    #endif
                SecureField("Password", text: $viewModel.password)
                    .textContentType(.password)
                    .focused($focusedField, equals: .password)
            }

            errorSection

            customHeadersSection
        }
        .formStyle(.grouped)
        .defaultFocus($focusedField, .serverURL)
        .disabled(viewModel.isLoading)
        .navigationTitle("Add Server")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            connectButton
        }
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
        }
        #else
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }
            ToolbarItem(placement: .confirmationAction) {
                connectToolbarButton
                    .keyboardShortcut(.defaultAction)
            }
        }
        #endif
    }

    private var connectButton: some View {
        Button {
            Task { await viewModel.addServer() }
        } label: {
            if viewModel.isLoading {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("Connecting…")
                }
                .frame(maxWidth: .infinity)
            } else {
                Text("Connect & Save")
                    .frame(maxWidth: .infinity)
            }
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .disabled(viewModel.isLoading || !viewModel.canSubmit)
        .padding(.horizontal)
        .padding(.vertical, CassetteSpacing.m)
        .background(.regularMaterial)
    }

    #if os(macOS)
    private var connectToolbarButton: some View {
        Button {
            Task { await viewModel.addServer() }
        } label: {
            if viewModel.isLoading {
                ProgressView()
                    .controlSize(.small)
            } else {
                Text("Connect")
            }
        }
        .disabled(viewModel.isLoading || !viewModel.canSubmit)
    }
    #endif

    // MARK: - Error / warning helpers

    @ViewBuilder
    private var httpWarning: some View {
        if viewModel.isHTTP {
            Label("Unencrypted connection — make sure you are on a trusted network.", systemImage: "exclamationmark.triangle")
                .font(.footnote)
                .foregroundStyle(.orange)
        }
    }

    @ViewBuilder
    private var invalidURLHint: some View {
        if case .invalidURL = viewModel.connectionError {
            Text("Enter a valid URL, including http:// or https://")
                .font(.footnote)
                .foregroundStyle(.red)
        }
    }

    @ViewBuilder
    private var errorSection: some View {
        if let error = viewModel.connectionError, error != .invalidURL {
            Section {
                ConnectionErrorView(error: error)
                    .padding(.vertical, CassetteSpacing.xs)
            }
        }
    }

    private var customHeadersSection: some View {
        Section {
            DisclosureGroup("Custom Headers") {
                ForEach($viewModel.customHeaders) { $header in
                    CustomHeaderRowView(
                        key: $header.key,
                        value: $header.value,
                        onRemove: { viewModel.removeCustomHeader(id: header.id) }
                    )
                }
                Button(action: viewModel.addCustomHeader) {
                    Label("Add Header", systemImage: "plus")
                }
            }
        } footer: {
            Text("Optional headers sent with every request — useful for Cloudflare Access or other reverse-proxy authentication.")
                .font(.footnote)
        }
    }

}

// MARK: - CustomHeaderRowView

struct CustomHeaderRowView: View {
    @Binding var key: String
    @Binding var value: String
    let onRemove: () -> Void

    @State private var isRevealed: Bool = false
    @State private var justCopied: Bool = false
    @State private var copyFeedbackTask: Task<Void, Never>?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Header name")
                .font(.caption)
                .foregroundStyle(.secondary)
            TextField("e.g. CF-Access-Client-Id", text: $key)
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
                #if os(iOS)
                .textInputAutocapitalization(.never)
                #endif

            Text("Value")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.top, CassetteSpacing.xs)
            HStack(spacing: 0) {
                valueField
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Button {
                    isRevealed.toggle()
                } label: {
                    Image(systemName: isRevealed ? "eye.slash" : "eye")
                        .foregroundStyle(isRevealed ? CassetteColors.accent : CassetteColors.textTertiary)
                        .contentTransition(.symbolEffect(.replace))
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .animation(.easeInOut(duration: 0.15), value: isRevealed)

                Button {
                    copyValueToClipboard()
                } label: {
                    Image(systemName: justCopied ? "checkmark" : "doc.on.doc")
                        .foregroundStyle(value.isEmpty ? CassetteColors.textTertiary : CassetteColors.accent)
                        .contentTransition(.symbolEffect(.replace))
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .disabled(value.isEmpty)
                .animation(.easeInOut(duration: 0.15), value: justCopied)

                Button(role: .destructive) {
                    onRemove()
                } label: {
                    Image(systemName: "minus.circle.fill")
                        .foregroundStyle(.red)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
            }

            if !key.isEmpty && !HeaderValidator.isValidName(key) {
                Text("Name '\(key)' contains characters not allowed by RFC 7230.")
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
            if !value.isEmpty && !HeaderValidator.isValidValue(value) {
                Text("Value contains CR, LF, or NUL — not allowed in HTTP headers.")
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
        }
        .labelsHidden()
        .padding(.vertical, CassetteSpacing.xs)
        .onDisappear {
            isRevealed = false
            copyFeedbackTask?.cancel()
        }
    }

    @ViewBuilder
    private var valueField: some View {
        if isRevealed {
            TextField("Value", text: $value)
                #if os(iOS)
                .textInputAutocapitalization(.never)
                #endif
        } else {
            SecureField("Value", text: $value)
        }
    }

    private func copyValueToClipboard() {
        PlatformPasteboard.copy(value)
        copyFeedbackTask?.cancel()
        justCopied = true
        copyFeedbackTask = Task {
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled else { return }
            justCopied = false
        }
    }
}
