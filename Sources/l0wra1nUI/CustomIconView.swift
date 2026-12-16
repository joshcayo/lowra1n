//
//  CustomIconView.swift
//  l0wra1nUI
//
//  Custom App Icon Creator with square crop, per-app backup/restore
//

import SwiftUI
import PhotosUI
import l0wra1nCore

// MARK: - Custom Icon Creator (Main Tab)

struct CustomIconCreatorView: View {
    @EnvironmentObject var customIconManager: CustomIconManager
    @EnvironmentObject var springBoardFS: SpringBoardFS

    @State private var apps: [AppIconInfo] = []
    @State private var searchText = ""
    @State private var showImagePicker = false
    @State private var selectedApp: AppIconInfo?
    @State private var pickerItem: PhotosPickerItem?
    @State private var isLoading = false
    @State private var showError: String?

    var filteredApps: [AppIconInfo] {
        if searchText.isEmpty { return apps }
        return apps.filter { $0.displayName.localizedCaseInsensitiveContains(searchText) }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // Header
                LeatherPanel(stitchEdges: [.top, .leading, .trailing]) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Custom App Icons")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundColor(.textOnLeather)

                        Text("Tap an app → pick photo → auto-crop to square → apply. Original backed up automatically.")
                            .font(.system(size: 13))
                            .foregroundColor(.textSubtle)

                        // Search
                        HStack {
                            Image(systemName: "magnifyingglass")
                                .foregroundColor(.textSubtle)
                            TextField("Search apps...", text: $searchText)
                                .font(.system(size: 15))
                                .foregroundColor(.paperText)
                        }
                        .padding(12)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(Gradients2009.paperBackground)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8)
                                        .stroke(Color.black.opacity(0.2), lineWidth: 1)
                                )
                        )
                    }
                }
                .padding(.horizontal, 16)

                // Apps Grid
                if isLoading {
                    VStack(spacing: 16) {
                        ActivityIndicator2009(size: 32)
                        Text("Loading apps...")
                            .font(.system(size: 15))
                            .foregroundColor(.textSubtle)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 60)
                } else if filteredApps.isEmpty {
                    LeatherPanel(stitchEdges: .all) {
                        VStack(spacing: 16) {
                            Image(systemName: "square.grid.3x3")
                                .font(.system(size: 48))
                                .foregroundColor(.textOnLeather.opacity(0.4))
                            Text("No apps found")
                                .font(.system(size: 17, weight: .medium))
                                .foregroundColor(.textOnLeather)
                            Text("Pull to refresh or check sandbox escape")
                                .font(.system(size: 14))
                                .foregroundColor(.textSubtle)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 40)
                    }
                    .padding(.horizontal, 16)
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 16)], spacing: 16) {
                        ForEach(filteredApps) { app in
                            CustomIconAppCard(app: app) {
                                selectedApp = app
                                showImagePicker = true
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                }

                // Bulk Actions
                LeatherPanel(stitchEdges: [.leading, .trailing, .bottom]) {
                    VStack(spacing: 12) {
                        Divider().background(Color.black.opacity(0.2))

                        HStack(spacing: 12) {
                            Button(action: { Task { await restoreAll() } }) {
                                Label("Restore All", systemImage: "arrow.uturn.backward.circle")
                                    .font(.system(size: 15, weight: .semibold))
                            }
                            .classicRedButton()
                            .disabled(customIconManager.customIcons.values.filter { $0.isCustom }.isEmpty)

                            Button(action: { Task { await createFullBackup() } }) {
                                Label("Full Backup", systemImage: "externaldrive.badge.plus")
                                    .font(.system(size: 15, weight: .semibold))
                            }
                            .classicBlueButton()
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(.horizontal, 16)

                Spacer(minLength: 100)
            }
            .padding(.top, 16)
        }
        .refreshable {
            await loadApps()
        }
        .task {
            await loadApps()
        }
        .photosPicker(isPresented: $showImagePicker, selection: $pickerItem, matching: .images)
        .onChange(of: pickerItem) { _, newItem in
            guard let item = newItem, let app = selectedApp else { return }
            Task {
                do {
                    let data = try await item.loadTransferable(type: Data.self)
                    if let data = data {
                        try await customIconManager.createCustomIcon(from: data, forBundleID: app.bundleID, displayName: app.displayName)
                        await loadApps()
                    }
                } catch {
                    showError = error.localizedDescription
                }
                pickerItem = nil
            }
        }
        .alert("Error", isPresented: .constant(showError != nil), presenting: showError) { _ in
            Button("OK") { showError = nil }
        } message: { error in
            Text(error)
        }
    }

    private func loadApps() async {
        isLoading = true
        defer { isLoading = false }
        do {
            apps = try await customIconManager.getInstalledApps()
        } catch {
            showError = "Failed to load apps: \(error.localizedDescription)"
        }
    }

    private func restoreAll() async {
        do {
            try await customIconManager.restoreAllOriginalIcons()
            await loadApps()
        } catch {
            showError = "Restore all failed: \(error.localizedDescription)"
        }
    }

    private func createFullBackup() async {
        do {
            let url = try await customIconManager.createFullBackup()
            showError = "Backup created: \(url.lastPathComponent)"
        } catch {
            showError = "Backup failed: \(error.localizedDescription)"
        }
    }
}

// MARK: - App Card in Grid

struct CustomIconAppCard: View {
    let app: AppIconInfo
    let action: () -> Void

    @State private var isPressed = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 10) {
                ZStack {
                    // Icon display
                    RoundedRectangle(cornerRadius: 18)
                        .fill(Gradients2009.glossyButton)
                        .frame(width: 80, height: 80)
                        .overlay(
                            RoundedRectangle(cornerRadius: 18)
                                .stroke(Color.white.opacity(0.3), lineWidth: 1)
                        )
                        .shadow(color: .black.opacity(0.3), radius: isPressed ? 1 : 4, x: 0, y: isPressed ? 1 : 2)

                    if let data = app.currentIconData, let uiImage = UIImage(data: data) {
                        Image(uiImage: uiImage)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 52, height: 52)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                    } else {
                        Image(systemName: "app.fill")
                            .font(.system(size: 28))
                            .foregroundColor(.textOnMetal.opacity(0.5))
                    }

                    // Custom badge
                    if app.hasCustomIcon {
                        VStack {
                            HStack {
                                Spacer()
                                Circle()
                                    .fill(Color.classicBlue)
                                    .frame(width: 18, height: 18)
                                    .overlay(
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 10, weight: .bold))
                                            .foregroundColor(.white)
                                    )
                                    .offset(x: 4, y: -4)
                            }
                            Spacer()
                        }
                    }
                }
                .scaleEffect(isPressed ? 0.92 : 1.0)

                VStack(spacing: 2) {
                    Text(app.displayName)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.textOnLeather)
                        .lineLimit(1)

                    Text(app.hasCustomIcon ? "Custom" : "Original")
                        .font(.system(size: 10))
                        .foregroundColor(app.hasCustomIcon ? .classicBlue : .textSubtle)
                }
                .frame(width: 90)
            }
        }
        .buttonStyle(PlainButtonStyle())
        .onLongPressGesture(minimumDuration: 0, maximumDistance: .infinity,
                            pressing: { pressing in isPressed = pressing },
                            perform: {})
        .animation(.easeOut(duration: 0.08), value: isPressed)
        .contextMenu {
            if app.hasCustomIcon {
                Button(action: { Task { await restoreSingle(app) } }) {
                    Label("Restore Original", systemImage: "arrow.uturn.backward")
                }
            }
            Button(action: { action() }) {
                Label("Change Icon", systemImage: "photo")
            }
        }
    }

    private func restoreSingle(_ app: AppIconInfo) async {
        do {
            try await CustomIconManager.shared.restoreOriginalIcon(bundleID: app.bundleID)
        } catch {
            // Error handled by manager
        }
    }
}

// MARK: - Backups Management View

struct BackupsManagementView: View {
    @EnvironmentObject var customIconManager: CustomIconManager

    @State private var backups: [BackupInfo] = []
    @State private var backupToDelete: BackupInfo?
    @State private var backupToRestore: BackupInfo?
    @State private var showError: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // Header
                LeatherPanel(stitchEdges: [.top, .leading, .trailing]) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Icon Layout Backups")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundColor(.textOnLeather)
                            Spacer()
                            Button(action: { Task { await refreshBackups() } }) {
                                Image(systemName: "arrow.clockwise")
                                    .font(.system(size: 20))
                                    .foregroundColor(.textOnMetal)
                            }
                        }

                        Text("Full backups include IconState.plist (layout), IconCache (all icons), and custom icon metadata.")
                            .font(.system(size: 13))
                            .foregroundColor(.textSubtle)
                    }
                }
                .padding(.horizontal, 16)

                // Backup List
                if backups.isEmpty {
                    LeatherPanel(stitchEdges: .all) {
                        VStack(spacing: 16) {
                            Image(systemName: "externaldrive")
                                .font(.system(size: 48))
                                .foregroundColor(.textOnLeather.opacity(0.4))
                            Text("No backups yet")
                                .font(.system(size: 17, weight: .medium))
                                .foregroundColor(.textOnLeather)
                            Text("Create one from Custom Icons tab → Full Backup")
                                .font(.system(size: 14))
                                .foregroundColor(.textSubtle)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 40)
                    }
                    .padding(.horizontal, 16)
                } else {
                    LazyVStack(spacing: 12) {
                        ForEach(backups) { backup in
                            BackupRow(backup: backup) {
                                backupToRestore = backup
                            } onDelete: {
                                backupToDelete = backup
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                }

                Spacer(minLength: 100)
            }
            .padding(.top, 16)
        }
        .task { await refreshBackups() }
        .alert("Restore Backup", isPresented: .constant(backupToRestore != nil), presenting: backupToRestore) { backup in
            Button("Restore", role: .destructive) {
                Task { await restoreBackup(backup) }
            }
            Button("Cancel") { backupToRestore = nil }
        } message: { backup in
            Text("Restore full layout from \(backup.name)? This will replace all icons and layout. Current state will be lost.")
        }
        .alert("Delete Backup", isPresented: .constant(backupToDelete != nil), presenting: backupToDelete) { backup in
            Button("Delete", role: .destructive) {
                try? customIconManager.deleteBackup(backup)
                backupToDelete = nil
                Task { await refreshBackups() }
            }
            Button("Cancel") { backupToDelete = nil }
        } message: { backup in
            Text("Delete \(backup.name) permanently?")
        }
        .alert("Error", isPresented: .constant(showError != nil), presenting: showError) { _ in
            Button("OK") { showError = nil }
        } message: { error in
            Text(error)
        }
    }

    private func refreshBackups() async {
        backups = customIconManager.listBackups()
    }

    private func restoreBackup(_ backup: BackupInfo) async {
        do {
            try await customIconManager.restoreFromBackup(backup.url)
            await refreshBackups()
        } catch {
            showError = "Restore failed: \(error.localizedDescription)"
        }
    }
}

struct BackupRow: View {
    let backup: BackupInfo
    let onRestore: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Gradients2009.glossyButton)
                    .frame(width: 50, height: 50)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.white.opacity(0.3), lineWidth: 1)
                    )
                Image(systemName: "externaldrive.fill")
                    .font(.system(size: 22))
                    .foregroundColor(.classicBlue)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(backup.name.replacingOccurrences(of: "Backup_", with: "Backup "))
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.textOnLeather)

                HStack(spacing: 12) {
                    Label(backup.timestamp.formatted(date: .abbreviated, time: .shortened), systemImage: "clock")
                    Label("\(backup.customIconCount) custom icons", systemImage: "photo.on.rectangle")
                    Label(ByteCountFormatter.string(fromByteCount: backup.size, countStyle: .file), systemImage: "doc")
                }
                .font(.system(size: 11))
                .foregroundColor(.textSubtle)
            }

            Spacer()

            HStack(spacing: 8) {
                Button(action: onRestore) {
                    Image(systemName: "arrow.uturn.backward.circle")
                        .font(.system(size: 22))
                        .foregroundColor(.classicBlue)
                }
                .buttonStyle(PlainButtonStyle())

                Button(action: onDelete) {
                    Image(systemName: "trash.circle")
                        .font(.system(size: 22))
                        .foregroundColor(.classicRed)
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 12)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Gradients2009.leatherBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Color.black.opacity(0.2), lineWidth: 0.5)
                )
        )
        .modifier(LeatherTexture(intensity: 0.5))
    }
}

// MARK: - Tab Integration (add to ContentView)

// Add this as a new tab in ContentView's TabBar2009:
// ("Custom Icons", "photo.badge.plus"),
//
// And in TabView:
//
// CustomIconCreatorView()
//     .tag(4)
// BackupsManagementView()
//     .tag(5)