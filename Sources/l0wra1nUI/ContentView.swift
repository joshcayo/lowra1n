//
//  ContentView.swift
//  l0wra1nUI
//
//  Main app view - 2009 skeuomorphic home screen
//

import SwiftUI
import l0wra1nCore

struct ContentView: View {
    @EnvironmentObject var iconPackManager: IconPackManager
    @EnvironmentObject var springBoardFS: SpringBoardFS
    @EnvironmentObject var customIconManager: CustomIconManager

    @State private var selectedTab = 0
    @State private var showBackupAlert = false
    @State private var showError: String? = nil

    var body: some View {
        ZStack {
            // Leather background
            Gradients2009.leatherBackground
                .modifier(LeatherTexture(intensity: 1.0))
                .ignoresSafeArea()

            VStack(spacing: 0) {
                // Navigation bar
                NavigationBar2009(
                    title: { Text("l0wra1n").font(.system(size: 22, weight: .bold)) },
                    leading: {
                        Button(action: { showBackupAlert = true }) {
                            Image(systemName: "arrow.uturn.backward.circle")
                                .font(.system(size: 22, weight: .medium))
                                .foregroundColor(.textOnMetal)
                        }
                    },
                    trailing: {
                        Button(action: { Task { await iconPackManager.refreshManifest() } }) {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 22, weight: .medium))
                                .foregroundColor(.textOnMetal)
                        }
                        .disabled(iconPackManager.isLoading)
                    }
                )

                // Tab bar (iPhone OS 2/3 style)
                TabBar2009(selectedIndex: $selectedTab, tabs: [
                    ("Themes", "square.grid.2x2.fill"),
                    ("Wallpapers", "photo.fill"),
                    ("Custom Icons", "photo.badge.plus"),
                    ("Backups", "externaldrive.fill"),
                    ("Packs", "cube.box.fill"),
                    ("Settings", "gearshape.fill")
                ])

                // Tab content
                TabView(selection: $selectedTab) {
                    ThemesTabView()
                        .tag(0)
                    WallpapersTabView()
                        .tag(1)
                    CustomIconCreatorView()
                        .tag(2)
                    BackupsManagementView()
                        .tag(3)
                    PacksTabView()
                        .tag(4)
                    SettingsTabView()
                        .tag(5)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
            }
        }
        .alert("Backup & Restore", isPresented: $showBackupAlert) {
            Button("Create Backup") { Task { await createBackup() } }
            Button("Restore Backup") { Task { await restoreBackup() } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Backup your current SpringBoard icons, wallpapers, and layout before applying themes.")
        }
        .alert("Error", isPresented: .constant(showError != nil), presenting: showError) { _ in
            Button("OK") { showError = nil }
        } message: { error in
            Text(error)
        }
        .onChange(of: iconPackManager.lastError) { _, newError in
            if let error = newError { showError = error }
        }
    }

    private func createBackup() async {
        do {
            let backupURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
                .appendingPathComponent("l0wra1n_Backup_\(Date().timeIntervalSince1970)")
            try await springBoardFS.backup(to: backupURL)
            showError = "Backup created at \(backupURL.lastPathComponent)"
        } catch {
            showError = "Backup failed: \(error.localizedDescription)"
        }
    }

    private func restoreBackup() async {
        // Would show a file picker - simplified for now
        showError = "Restore: implement file picker for backup selection"
    }
}

// MARK: - 2009 Style Tab Bar

struct TabBar2009: View {
    @Binding var selectedIndex: Int
    let tabs: [(String, String)] // (title, systemImage)

    var body: some View {
        HStack(spacing: 0) {
            ForEach(tabs.indices, id: \.self) { index in
                let (title, icon) = tabs[index]
                let isSelected = selectedIndex == index

                Button(action: { selectedIndex = index }) {
                    VStack(spacing: 2) {
                        Image(systemName: icon)
                            .font(.system(size: 22, weight: isSelected ? .semibold : .medium))
                            .foregroundColor(isSelected ? .classicBlue : .textOnMetal.opacity(0.6))
                            .shadow(color: isSelected ? .classicBlueGlow : .clear, radius: isSelected ? 4 : 0)

                        Text(title)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(isSelected ? .classicBlue : .textOnMetal.opacity(0.5))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
                .background(
                    isSelected ?
                    LinearGradient(
                        colors: [Color.white.opacity(0.15), Color.clear],
                        startPoint: .top, endPoint: .bottom
                    ) : LinearGradient(colors: [Color.clear], startPoint: .top, endPoint: .bottom)
                )
            }
        }
        .frame(height: 49)
        .brushedMetal()
        .overlay(
            Rectangle().fill(Color.black.opacity(0.3)).frame(height: 0.5),
            alignment: .top
        )
        .overlay(
            Rectangle().fill(Color.white.opacity(0.2)).frame(height: 0.5),
            alignment: .bottom
        )
    }
}

// MARK: - Themes Tab (Icon Packs)

struct ThemesTabView: View {
    @EnvironmentObject var iconPackManager: IconPackManager
    @EnvironmentObject var springBoardFS: SpringBoardFS

    @State private var showApplyConfirm = false
    @State private var packToApply: InstalledPack?

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // Section: Installed Packs
                if !iconPackManager.installedPacks.isEmpty {
                    LeatherPanel(stitchEdges: [.top, .leading, .trailing]) {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Installed Themes")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundColor(.textOnLeather)

                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 16)], spacing: 16) {
                                ForEach(Array(iconPackManager.installedPacks.values).sorted { $0.name < $1.name }) { pack in
                                    InstalledThemeCard(pack: pack) {
                                        packToApply = pack
                                        showApplyConfirm = true
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                }

                // Section: Available Packs (from manifest)
                if !iconPackManager.availablePacks.isEmpty {
                    LeatherPanel(stitchEdges: .all) {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text("Available Packs")
                                    .font(.system(size: 18, weight: .bold))
                                    .foregroundColor(.textOnLeather)
                                Spacer()
                                if iconPackManager.isLoading {
                                    ActivityIndicator2009(size: 16)
                                }
                            }

                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 16)], spacing: 16) {
                                ForEach(iconPackManager.availablePacks) { pack in
                                    AvailableThemeCard(pack: pack) {
                                        Task {
                                            do {
                                                try await iconPackManager.installPack(pack) { progress in
                                                    // Could show progress per card
                                                }
                                            } catch {
                                                iconPackManager.lastError = error.localizedDescription
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                }

                // Empty state
                if iconPackManager.installedPacks.isEmpty && iconPackManager.availablePacks.isEmpty {
                    LeatherPanel(stitchEdges: .all) {
                        VStack(spacing: 16) {
                            Image(systemName: "paintbrush.pointed")
                                .font(.system(size: 48))
                                .foregroundColor(.textOnLeather.opacity(0.4))
                            Text("No themes yet")
                                .font(.system(size: 17, weight: .medium))
                                .foregroundColor(.textOnLeather)
                            Text("Pull to refresh or add a manifest URL in Settings")
                                .font(.system(size: 14))
                                .foregroundColor(.textSubtle)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 40)
                    }
                    .padding(.horizontal, 16)
                }

                Spacer(minLength: 100)
            }
            .padding(.top, 16)
        }
        .refreshable {
            await iconPackManager.refreshManifest()
        }
        .alert("Apply Theme", isPresented: $showApplyConfirm, presenting: packToApply) { pack in
            Button("Apply") {
                Task {
                    do {
                        try await iconPackManager.applyPack(id: pack.id, springBoardFS: springBoardFS)
                    } catch {
                        iconPackManager.lastError = "Apply failed: \(error.localizedDescription)"
                    }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: { pack in
            Text("Apply '\(pack.name)'? This will replace your current icons and wallpapers. A backup is recommended.")
        }
    }
}

struct InstalledThemeCard: View {
    let pack: InstalledPack
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 16)
                        .fill(Gradients2009.glossyButton)
                        .frame(width: 72, height: 72)
                        .overlay(
                            RoundedRectangle(cornerRadius: 16)
                                .stroke(Color.white.opacity(0.3), lineWidth: 1)
                        )
                        .shadow(color: .black.opacity(0.3), radius: 3, x: 0, y: 2)

                    Image(systemName: "cube.box.fill")
                        .font(.system(size: 28))
                        .foregroundColor(.classicBlue)
                }

                VStack(spacing: 2) {
                    Text(pack.name)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.textOnLeather)
                        .lineLimit(1)

                    Text("\(pack.iconCount) icons, \(pack.wallpaperCount) walls")
                        .font(.system(size: 10))
                        .foregroundColor(.textSubtle)
                }
                .frame(width: 90)
            }
        }
        .buttonStyle(PlainButtonStyle())
    }
}

struct AvailableThemeCard: View {
    let pack: IconPack
    let action: () -> Void

    @State private var isInstalling = false

    var body: some View {
        Button(action: { if !isInstalling { action() } }) {
            VStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 16)
                        .fill(Gradients2009.glossyButton)
                        .frame(width: 100, height: 100)
                        .overlay(
                            RoundedRectangle(cornerRadius: 16)
                                .stroke(Color.white.opacity(0.3), lineWidth: 1)
                        )
                        .shadow(color: .black.opacity(0.3), radius: 3, x: 0, y: 2)

                    if isInstalling {
                        ActivityIndicator2009(size: 30)
                    } else {
                        Image(systemName: "icloud.and.arrow.down")
                            .font(.system(size: 30))
                            .foregroundColor(.classicBlue)
                    }
                }

                VStack(spacing: 2) {
                    Text(pack.name)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.textOnLeather)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)

                    Text("by \(pack.author) • v\(pack.version)")
                        .font(.system(size: 10))
                        .foregroundColor(.textSubtle)
                        .lineLimit(1)

                    if let size = pack.size {
                        Text(ByteCountFormatter.string(fromByteCount: size, countStyle: .file))
                            .font(.system(size: 10))
                            .foregroundColor(.textSubtle)
                    }
                }
                .frame(width: 120)
            }
        }
        .buttonStyle(PlainButtonStyle())
        .disabled(isInstalling)
        .onReceive(NotificationCenter.default.publisher(for: .init("packInstallStart_\(pack.id)"))) { _ in
            isInstalling = true
        }
        .onReceive(NotificationCenter.default.publisher(for: .init("packInstallEnd_\(pack.id)"))) { _ in
            isInstalling = false
        }
    }
}

// MARK: - Wallpapers Tab

struct WallpapersTabView: View {
    @EnvironmentObject var springBoardFS: SpringBoardFS

    @State private var wallpapers: [Wallpaper] = []
    @State private var isLoading = false
    @State private var showSetOptions = false
    @State private var selectedWallpaper: Wallpaper?
    @State private var setTarget = SpringBoardFS.WallpaperTarget.both
    @State private var showWallpaperTypePicker = false
    @State private var pickedImageData: Data?
    @State private var pickedVideoData: Data?
    @State private var showError: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // Current wallpapers
                LeatherPanel(stitchEdges: [.top, .leading, .trailing]) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Current Wallpapers")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(.textOnLeather)

                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 16)], spacing: 16) {
                            ForEach(wallpapers) { wp in
                                WallpaperCard(wallpaper: wp) {
                                    selectedWallpaper = wp
                                    showSetOptions = true
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)

                // Add custom wallpaper (GoldenNugget-style)
                LeatherPanel(stitchEdges: .all) {
                    VStack(spacing: 16) {
                        Text("Set New Wallpaper")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(.textOnLeather)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        // Type picker
                        Picker("Type", selection: $showWallpaperTypePicker) {
                            Text("Static Image").tag(false)
                            Text("Live Photo").tag(true)
                        }
                        .pickerStyle(.segmented)
                        .padding(.horizontal, 4)

                        // Photo/Video pickers
                        VStack(spacing: 12) {
                            PhotosPicker(selection: $pickedImageData, matching: .images, photoLibrary: .shared()) {
                                HStack {
                                    Image(systemName: "photo.on.rectangle")
                                        .font(.system(size: 22))
                                        .foregroundColor(.classicBlue)
                                    Text(showWallpaperTypePicker ? "Select Live Photo (HEIC + MOV)" : "Select Image")
                                        .font(.system(size: 17, weight: .medium))
                                        .foregroundColor(.textOnLeather)
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundColor(.textSubtle)
                                }
                                .padding(.vertical, 12)
                                .padding(.horizontal, 16)
                                .background(
                                    RoundedRectangle(cornerRadius: 10)
                                        .fill(Gradients2009.glossyButton)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 10)
                                                .stroke(Color.white.opacity(0.2), lineWidth: 1)
                                        )
                                )
                            }

                            if showWallpaperTypePicker {
                                PhotosPicker(selection: $pickedVideoData, matching: .videos, photoLibrary: .shared()) {
                                    HStack {
                                        Image(systemName: "video.fill")
                                            .font(.system(size: 22))
                                            .foregroundColor(.classicBlue)
                                        Text("Select Video Component (MOV)")
                                            .font(.system(size: 17, weight: .medium))
                                            .foregroundColor(.textOnLeather)
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundColor(.textSubtle)
                                    }
                                    .padding(.vertical, 12)
                                    .padding(.horizontal, 16)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10)
                                            .fill(Gradients2009.glossyButton)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 10)
                                                    .stroke(Color.white.opacity(0.2), lineWidth: 1)
                                            )
                                    )
                                }
                            }

                            // Video wallpaper option
                            PhotosPicker(selection: $pickedVideoData, matching: .videos, photoLibrary: .shared()) {
                                HStack {
                                    Image(systemName: "film.fill")
                                        .font(.system(size: 22))
                                        .foregroundColor(.classicBlue)
                                    Text("Set Video Wallpaper (Looping)")
                                        .font(.system(size: 17, weight: .medium))
                                        .foregroundColor(.textOnLeather)
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundColor(.textSubtle)
                                }
                                .padding(.vertical, 12)
                                .padding(.horizontal, 16)
                                .background(
                                    RoundedRectangle(cornerRadius: 10)
                                        .fill(Gradients2009.glossyButton)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 10)
                                                .stroke(Color.white.opacity(0.2), lineWidth: 1)
                                        )
                                )
                            }
                        }

                        // Target selector
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Target")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(.textOnLeather)
                            Picker("Target", selection: $setTarget) {
                                Text("Lock Screen").tag(SpringBoardFS.WallpaperTarget.lock)
                                Text("Home Screen").tag(SpringBoardFS.WallpaperTarget.home)
                                Text("Both").tag(SpringBoardFS.WallpaperTarget.both)
                            }
                            .pickerStyle(.segmented)
                        }
                        .padding(.top, 8)

                        // Apply button
                        Button(action: { Task { await applySelectedWallpaper() } }) {
                            Text("Apply Wallpaper")
                                .font(.system(size: 17, weight: .semibold))
                                .frame(maxWidth: .infinity)
                        }
                        .classicBlueButton()
                        .disabled(pickedImageData == nil && pickedVideoData == nil)
                    }
                }
                .padding(.horizontal, 16)

                Spacer(minLength: 100)
            }
            .padding(.top, 16)
        }
        .task {
            await loadWallpapers()
        }
        .refreshable {
            await loadWallpapers()
        }
        .actionSheet(isPresented: $showSetOptions, presenting: selectedWallpaper) { wp in
            ActionSheet(
                title: Text("Set '\(wp.name)' as"),
                buttons: [
                    .default(Text("Home Screen")) { Task { await setExistingWallpaper(wp, target: .home) } },
                    .default(Text("Lock Screen")) { Task { await setExistingWallpaper(wp, target: .lock) } },
                    .default(Text("Both")) { Task { await setExistingWallpaper(wp, target: .both) } },
                    .cancel()
                ]
            )
        }
        .alert("Error", isPresented: .constant(showError != nil), presenting: showError) { _ in
            Button("OK") { showError = nil }
        } message: { error in
            Text(error)
        }
    }

    private func loadWallpapers() async {
        isLoading = true
        defer { isLoading = false }
        do {
            wallpapers = try await springBoardFS.listWallpapers()
        } catch {
            // Ignore - might not have access yet
        }
    }

    private func applySelectedWallpaper() async {
        do {
            if showWallpaperTypePicker, let imageData = pickedImageData, let videoData = pickedVideoData {
                // Live Photo
                try await springBoardFS.setWallpaper(
                    .livePhoto(imageData: imageData, videoData: videoData),
                    target: setTarget,
                    options: .init(perspectiveZoom: true)
                )
            } else if let imageData = pickedImageData {
                // Static image
                try await springBoardFS.setWallpaper(
                    .staticImage(imageData),
                    target: setTarget,
                    options: .init(perspectiveZoom: true)
                )
            } else if let videoData = pickedVideoData {
                // Video wallpaper
                try await springBoardFS.setWallpaper(
                    .video(videoData),
                    target: setTarget,
                    options: .init(perspectiveZoom: false)
                )
            }
            await springBoardFS.respring()
            pickedImageData = nil
            pickedVideoData = nil
        } catch {
            showError = "Failed to set wallpaper: \(error.localizedDescription)"
        }
    }

    private func setExistingWallpaper(_ wp: Wallpaper, target: SpringBoardFS.WallpaperTarget) async {
        do {
            let data = try Data(contentsOf: wp.url)
            try await springBoardFS.setWallpaper(
                .staticImage(data),
                target: target,
                options: .init(perspectiveZoom: true)
            )
            await springBoardFS.respring()
        } catch {
            showError = "Failed to set wallpaper: \(error.localizedDescription)"
        }
    }
}

struct WallpaperCard: View {
    let wallpaper: Wallpaper
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color.black.opacity(0.3))
                        .aspectRatio(9/16, contentMode: .fit)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Color.white.opacity(0.2), lineWidth: 1)
                        )
                        .shadow(color: .black.opacity(0.3), radius: 3, x: 0, y: 2)

                    // Thumbnail would go here - simplified
                    Image(systemName: wallpaper.isLivePhoto ? "livephoto" : "photo")
                        .font(.system(size: 32))
                        .foregroundColor(.textOnLeather.opacity(0.5))
                }

                Text(wallpaper.name)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.textOnLeather)
                    .lineLimit(1)
            }
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - Packs Tab (Manage Installed)

struct PacksTabView: View {
    @EnvironmentObject var iconPackManager: IconPackManager

    @State private var packToDelete: InstalledPack?

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                if !iconPackManager.installedPacks.isEmpty {
                    LeatherPanel(stitchEdges: .all) {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Installed Packs")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundColor(.textOnLeather)

                            ForEach(Array(iconPackManager.installedPacks.values).sorted { $0.name < $1.name }) { pack in
                                PackManagementRow(pack: pack) {
                                    packToDelete = pack
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                } else {
                    LeatherPanel(stitchEdges: .all) {
                        VStack(spacing: 16) {
                            Image(systemName: "cube.box")
                                .font(.system(size: 48))
                                .foregroundColor(.textOnLeather.opacity(0.4))
                            Text("No packs installed")
                                .font(.system(size: 17, weight: .medium))
                                .foregroundColor(.textOnLeather)
                            Text("Download packs from the Themes tab")
                                .font(.system(size: 14))
                                .foregroundColor(.textSubtle)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 40)
                    }
                    .padding(.horizontal, 16)
                }

                Spacer(minLength: 100)
            }
            .padding(.top, 16)
        }
        .alert("Delete Pack", isPresented: .constant(packToDelete != nil), presenting: packToDelete) { pack in
            Button("Delete", role: .destructive) {
                Task {
                    try? await iconPackManager.uninstallPack(id: pack.id)
                    packToDelete = nil
                }
            }
            Button("Cancel") { packToDelete = nil }
        } message: { pack in
            Text("Remove '\(pack.name)'? This cannot be undone.")
        }
    }
}

struct PackManagementRow: View {
    let pack: InstalledPack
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
                Image(systemName: "cube.box.fill")
                    .font(.system(size: 22))
                    .foregroundColor(.classicBlue)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(pack.name)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.textOnLeather)
                Text("\(pack.iconCount) icons • \(pack.wallpaperCount) wallpapers • v\(pack.version)")
                    .font(.system(size: 12))
                    .foregroundColor(.textSubtle)
            }

            Spacer()

            Button(action: onDelete) {
                Image(systemName: "trash")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundColor(.classicRed)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PlainButtonStyle())
        }
        .padding(.vertical, 8)
        .overlay(
            Rectangle().fill(Color.black.opacity(0.1)).frame(height: 0.5),
            alignment: .bottom
        )
    }
}

// MARK: - Settings Tab

struct SettingsTabView: View {
    @EnvironmentObject var iconPackManager: IconPackManager
    @EnvironmentObject var springBoardFS: SpringBoardFS

    @State private var manifestURL = "https://raw.githubusercontent.com/YOUR_REPO/l0wra1n-manifest/main/ThemeManifest.json"
    @State private var showManifestSaved = false

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // Manifest URL
                LeatherPanel(stitchEdges: [.top, .leading, .trailing]) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Theme Manifest")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(.textOnLeather)

                        Text("URL to fetch available icon packs")
                            .font(.system(size: 13))
                            .foregroundColor(.textSubtle)

                        TextField("Manifest URL", text: $manifestURL)
                            .font(.system(size: 14))
                            .foregroundColor(.paperText)
                            .padding(12)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(Gradients2009.paperBackground)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8)
                                            .stroke(Color.black.opacity(0.2), lineWidth: 1)
                                    )
                            )

                        Button("Save & Refresh") {
                            iconPackManager.manifestURL = manifestURL
                            Task { await iconPackManager.refreshManifest() }
                            showManifestSaved = true
                        }
                        .classicBlueButton()
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(.horizontal, 16)

                // Sandbox escape status
                LeatherPanel(stitchEdges: .all) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Sandbox Escape")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(.textOnLeather)

                        HStack {
                            Image(systemName: "checkmark.shield.fill")
                                .font(.system(size: 20))
                                .foregroundColor(.classicBlue)
                            Text("hotd0g (iOS 15–27.3 RC)")
                                .font(.system(size: 15))
                                .foregroundColor(.textOnLeather)
                            Spacer()
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(.green)
                        }

                        Text("Access to /var/mobile/Library/SpringBoard for icon cache & wallpaper modification")
                            .font(.system(size: 13))
                            .foregroundColor(.textSubtle)
                    }
                }
                .padding(.horizontal, 16)

                // Backup/Restore
                LeatherPanel(stitchEdges: .all) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Backup & Restore")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(.textOnLeather)

                        GlossyCell {
                            HStack {
                                Image(systemName: "externaldrive.badge.plus")
                                    .foregroundColor(.classicBlue)
                                Text("Create Backup")
                                    .foregroundColor(.textOnLeather)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .foregroundColor(.textSubtle)
                            }
                        } action: {
                            Task {
                                let backupURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
                                    .appendingPathComponent("l0wra1n_Backup_\(Date().timeIntervalSince1970)")
                                try? await springBoardFS.backup(to: backupURL)
                            }
                        }

                        GlossyCell {
                            HStack {
                                Image(systemName: "externaldrive.badge.minus")
                                    .foregroundColor(.classicBlue)
                                Text("Restore Backup")
                                    .foregroundColor(.textOnLeather)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .foregroundColor(.textSubtle)
                            }
                        } action: {
                            // File picker
                        }
                    }
                }
                .padding(.horizontal, 16)

                // About
                LeatherPanel(stitchEdges: [.leading, .trailing, .bottom]) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("About l0wra1n")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(.textOnLeather)

                        Text("iOS customization tool using hotd0g sandbox escape")
                            .font(.system(size: 14))
                            .foregroundColor(.textSubtle)

                        Text("Based on research by lostfnm (hotd0g) and forcequitOS (worse_query)")
                            .font(.system(size: 12))
                            .foregroundColor(.textSubtle.opacity(0.8))

                        Text("GPL-3.0 • Not a jailbreak • Userspace only")
                            .font(.system(size: 11))
                            .foregroundColor(.textSubtle.opacity(0.6))
                    }
                }
                .padding(.horizontal, 16)

                Spacer(minLength: 100)
            }
            .padding(.top, 16)
        }
        .alert("Saved", isPresented: $showManifestSaved) {
            Button("OK") {}
        } message: {
            Text("Manifest URL updated. Refreshing...")
        }
    }
}