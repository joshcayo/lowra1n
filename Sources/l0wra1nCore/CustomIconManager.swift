//
//  CustomIconManager.swift
//  l0wra1nCore
//
//  Custom app icon creation with square crop, per-app backup, and restore
//

import Foundation
import UIKit
import UniformTypeIdentifiers

// MARK: - Custom Icon Models

public struct CustomIcon: Codable, Sendable, Hashable, Identifiable {
    public let id: String              // bundleID
    public let bundleID: String
    public let displayName: String
    public let originalIconData: Data? // Backup of original
    public let customIconData: Data?   // User's custom icon
    public let createdAt: Date
    public let updatedAt: Date
    public var isCustom: Bool { customIconData != nil }

    public init(bundleID: String, displayName: String, originalIconData: Data? = nil, customIconData: Data? = nil) {
        self.id = bundleID
        self.bundleID = bundleID
        self.displayName = displayName
        self.originalIconData = originalIconData
        self.customIconData = customIconData
        self.createdAt = Date()
        self.updatedAt = Date()
    }

    public func updatingCustomIcon(_ data: Data) -> CustomIcon {
        var copy = self
        copy.customIconData = data
        copy.updatedAt = Date()
        return copy
    }

    public func clearingCustomIcon() -> CustomIcon {
        var copy = self
        copy.customIconData = nil
        copy.updatedAt = Date()
        return copy
    }
}

public struct IconLayoutBackup: Codable, Sendable {
    public let timestamp: Date
    public let iconStatePlist: Data
    public let iconCacheBackup: [String: Data] // filename -> data
    public let customIcons: [CustomIcon]
}

// MARK: - Custom Icon Manager

@MainActor
public final class CustomIconManager: Sendable, ObservableObject {
    public static let shared = CustomIconManager()

    @Published public private(set) var customIcons: [String: CustomIcon] = [:] // bundleID -> CustomIcon
    @Published public private(set) var isProcessing = false
    @Published public var lastError: String?

    private let springBoardFS = SpringBoardFS.shared
    private let fileManager = FileManager.default
    private let customIconsDirectory: URL
    private let backupsDirectory: URL

    private init() {
        let docs = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first!
        self.customIconsDirectory = docs.appendingPathComponent("CustomIcons", isDirectory: true)
        self.backupsDirectory = docs.appendingPathComponent("IconBackups", isDirectory: true)

        try? fileManager.createDirectory(at: customIconsDirectory, withIntermediateDirectories: true)
        try? fileManager.createDirectory(at: backupsDirectory, withIntermediateDirectories: true)

        loadCustomIcons()
    }

    // MARK: - Public API

    /// Load all custom icons from disk
    public func loadCustomIcons() {
        let metaURL = customIconsDirectory.appendingPathComponent("custom_icons.json")
        guard let data = try? Data(contentsOf: metaURL),
              let icons = try? JSONDecoder().decode([CustomIcon].self, from: data) else { return }

        customIcons = Dictionary(uniqueKeysWithValues: icons.map { ($0.bundleID, $0) })
    }

    /// Save custom icons metadata
    private func saveCustomIcons() {
        let metaURL = customIconsDirectory.appendingPathComponent("custom_icons.json")
        let icons = Array(customIcons.values).sorted { $0.displayName < $1.displayName }
        try? JSONEncoder().encode(icons).write(to: metaURL)
    }

    /// Get all installed apps with their current icons (for picker UI)
    public func getInstalledApps() async throws -> [AppIconInfo] {
        try await springBoardFS.prepare()

        let cacheURL = try springBoardFS.iconCacheURL
        let fm = fileManager

        guard fm.fileExists(atPath: cacheURL.path) else {
            throw CustomIconError.iconCacheNotFound
        }

        let contents = try fm.contentsOfDirectory(at: cacheURL, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)
        let iconFiles = contents.filter { $0.pathExtension.lowercased() == "png" }

        var apps: [AppIconInfo] = []

        for iconURL in iconFiles {
            let filename = iconURL.lastPathComponent
            let bundleID = SpringBoardFS.bundleIDFromIconCacheFilename(filename) ?? filename

            // Try to get display name from app's Info.plist
            let displayName = await getAppDisplayName(bundleID: bundleID) ?? bundleID

            let originalData = try? Data(contentsOf: iconURL)
            let custom = customIcons[bundleID]

            apps.append(AppIconInfo(
                bundleID: bundleID,
                displayName: displayName,
                originalIconData: originalData,
                customIcon: custom,
                iconCacheFilename: filename
            ))
        }

        return apps.sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
    }

    /// Get app display name from its bundle
    private func getAppDisplayName(bundleID: String) async -> String? {
        // Try to find app container and read Info.plist
        let containersURL = URL(fileURLWithPath: "/var/mobile/Containers/Data/Application")
        let fm = fileManager

        guard let containerDirs = try? fm.contentsOfDirectory(at: containersURL, includingPropertiesForKeys: nil) else { return nil }

        for container in containerDirs {
            let bundlePath = container.appendingPathComponent("Bundle")
            if fm.fileExists(atPath: bundlePath.path) {
                // This is a .app bundle - check Info.plist
                let infoPlist = bundlePath.appendingPathComponent("Info.plist")
                if let data = try? Data(contentsOf: infoPlist),
                   let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
                   let id = plist["CFBundleIdentifier"] as? String,
                   id == bundleID {
                    return plist["CFBundleDisplayName"] as? String ?? plist["CFBundleName"] as? String
                }
            }
        }
        return nil
    }

    /// Create custom icon from image data (auto-crop to square, resize to 120x120)
    public func createCustomIcon(from imageData: Data, forBundleID bundleID: String, displayName: String) async throws -> CustomIcon {
        isProcessing = true
        lastError = nil
        defer { isProcessing = false }

        // 1. Process image: crop to square, resize to 120x120 (iPhone 14 @2x)
        let processedData = try await processIconImage(imageData)

        // 2. Backup original if not already backed up
        var originalData: Data? = nil
        if customIcons[bundleID]?.originalIconData == nil {
            originalData = try await backupOriginalIcon(bundleID: bundleID)
        } else {
            originalData = customIcons[bundleID]?.originalIconData
        }

        // 3. Save custom icon to disk
        let iconURL = customIconsDirectory.appendingPathComponent("\(bundleID).png")
        try processedData.write(to: iconURL, options: .atomic)

        // 4. Apply to SpringBoard IconCache
        try await springBoardFS.writeIcon(processedData, forBundleID: bundleID, scale: 2)
        try await springBoardFS.writeIcon(processedData, forBundleID: bundleID, scale: 3)

        // 5. Update metadata
        let customIcon = CustomIcon(
            bundleID: bundleID,
            displayName: displayName,
            originalIconData: originalData,
            customIconData: processedData
        )
        customIcons[bundleID] = customIcon
        saveCustomIcons()

        return customIcon
    }

    /// Restore original icon for a single app
    public func restoreOriginalIcon(bundleID: String) async throws {
        guard let customIcon = customIcons[bundleID],
              let originalData = customIcon.originalIconData else {
            throw CustomIconError.noBackupFound
        }

        isProcessing = true
        defer { isProcessing = false }

        // Write original back to SpringBoard
        try await springBoardFS.writeIcon(originalData, forBundleID: bundleID, scale: 2)
        try await springBoardFS.writeIcon(originalData, forBundleID: bundleID, scale: 3)

        // Remove custom icon file
        let iconURL = customIconsDirectory.appendingPathComponent("\(bundleID).png")
        try? fileManager.removeItem(at: iconURL)

        // Update metadata
        customIcons[bundleID] = customIcon.clearingCustomIcon()
        saveCustomIcons()
    }

    /// Restore ALL original icons (full layout restore)
    public func restoreAllOriginalIcons() async throws {
        isProcessing = true
        defer { isProcessing = false }

        for (bundleID, customIcon) in customIcons where customIcon.isCustom {
            if let originalData = customIcon.originalIconData {
                try await springBoardFS.writeIcon(originalData, forBundleID: bundleID, scale: 2)
                try await springBoardFS.writeIcon(originalData, forBundleID: bundleID, scale: 3)
            }
            let iconURL = customIconsDirectory.appendingPathComponent("\(bundleID).png")
            try? fileManager.removeItem(at: iconURL)
        }

        // Clear all custom icons
        customIcons = customIcons.mapValues { $0.clearingCustomIcon() }
        saveCustomIcons()
    }

    /// Create full backup (IconState.plist + IconCache + custom icons metadata)
    public func createFullBackup() async throws -> URL {
        let timestamp = Date()
        let backupDir = backupsDirectory.appendingPathComponent("Backup_\(Int(timestamp.timeIntervalSince1970))")
        try fileManager.createDirectory(at: backupDir, withIntermediateDirectories: true)

        // 1. Backup IconState.plist
        let iconStateData = try await readIconStateData()
        let iconStateURL = backupDir.appendingPathComponent("IconState.plist")
        try iconStateData.write(to: iconStateURL)

        // 2. Backup entire IconCache
        let iconCacheURL = try springBoardFS.iconCacheURL
        let iconCacheBackupDir = backupDir.appendingPathComponent("IconCache")
        try fileManager.copyItem(at: iconCacheURL, to: iconCacheBackupDir)

        // 3. Save custom icons metadata
        let icons = Array(customIcons.values)
        let metaData = try JSONEncoder().encode(icons)
        let metaURL = backupDir.appendingPathComponent("custom_icons.json")
        try metaData.write(to: metaURL)

        // 4. Create backup manifest
        let manifest = IconLayoutBackup(
            timestamp: timestamp,
            iconStatePlist: iconStateData,
            iconCacheBackup: [:], // Not storing all in memory
            customIcons: icons
        )
        let manifestURL = backupDir.appendingPathComponent("manifest.json")
        try JSONEncoder().encode(manifest).write(to: manifestURL)

        return backupDir
    }

    /// Restore from full backup
    public func restoreFromBackup(_ backupDir: URL) async throws {
        isProcessing = true
        defer { isProcessing = false }

        // 1. Restore IconState.plist
        let iconStateURL = backupDir.appendingPathComponent("IconState.plist")
        if fileManager.fileExists(atPath: iconStateURL.path) {
            let data = try Data(contentsOf: iconStateURL)
            try await writeIconStateData(data)
        }

        // 2. Restore IconCache
        let iconCacheBackupDir = backupDir.appendingPathComponent("IconCache")
        let iconCacheURL = try springBoardFS.iconCacheURL
        if fileManager.fileExists(atPath: iconCacheBackupDir.path) {
            try? fileManager.removeItem(at: iconCacheURL)
            try fileManager.copyItem(at: iconCacheBackupDir, to: iconCacheURL)
        }

        // 3. Restore custom icons metadata
        let metaURL = backupDir.appendingPathComponent("custom_icons.json")
        if let data = try? Data(contentsOf: metaURL),
           let icons = try? JSONDecoder().decode([CustomIcon].self, from: data) {
            customIcons = Dictionary(uniqueKeysWithValues: icons.map { ($0.bundleID, $0) })
            saveCustomIcons()
        }

        // 4. Respring
        await springBoardFS.respring()
    }

    /// List available backups
    public func listBackups() -> [BackupInfo] {
        guard let contents = try? fileManager.contentsOfDirectory(at: backupsDirectory, includingPropertiesForKeys: [.creationDateKey, .fileSizeKey]) else { return [] }

        return contents.compactMap { url in
            guard url.hasDirectoryPath else { return nil }
            let manifestURL = url.appendingPathComponent("manifest.json")
            guard let data = try? Data(contentsOf: manifestURL),
                  let manifest = try? JSONDecoder().decode(IconLayoutBackup.self, from: data) else { return nil }

            let attrs = try? fileManager.attributesOfItem(atPath: url.path)
            let size = attrs?[.size] as? Int64 ?? 0

            return BackupInfo(
                url: url,
                name: url.lastPathComponent,
                timestamp: manifest.timestamp,
                customIconCount: manifest.customIcons.filter { $0.isCustom }.count,
                size: size
            )
        }.sorted { $0.timestamp > $1.timestamp }
    }

    /// Delete a backup
    public func deleteBackup(_ backup: BackupInfo) throws {
        try fileManager.removeItem(at: backup.url)
    }

    // MARK: - Image Processing

    /// Crop image to square (center), resize to 120x120, return PNG data
    private func processIconImage(_ data: Data) async throws -> Data {
        return try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                guard let sourceImage = UIImage(data: data) else {
                    continuation.resume(throwing: CustomIconError.invalidImage)
                    return
                }

                // Crop to square (center)
                let size = min(sourceImage.size.width, sourceImage.size.height)
                let x = (sourceImage.size.width - size) / 2
                let y = (sourceImage.size.height - size) / 2
                let cropRect = CGRect(x: x, y: y, width: size, height: size)

                guard let cgImage = sourceImage.cgImage?.cropping(to: cropRect) else {
                    continuation.resume(throwing: CustomIconError.cropFailed)
                    return
                }
                let squareImage = UIImage(cgImage: cgImage, scale: sourceImage.scale, orientation: sourceImage.imageOrientation)

                // Resize to 120x120 (iPhone 14 @2x icon size)
                let targetSize = CGSize(width: 120, height: 120)
                let renderer = UIGraphicsImageRenderer(size: targetSize)
                let resizedImage = renderer.image { _ in
                    squareImage.draw(in: CGRect(origin: .zero, size: targetSize))
                }

                guard let pngData = resizedImage.pngData() else {
                    continuation.resume(throwing: CustomIconError.pngConversionFailed)
                    return
                }

                continuation.resume(returning: pngData)
            }
        }
    }

    /// Backup original icon from SpringBoard IconCache
    private func backupOriginalIcon(bundleID: String) async throws -> Data? {
        let filename = SpringBoardFS.iconCacheFilename(bundleID: bundleID, scale: 2)
        return try? await springBoardFS.readIcon(named: filename)
    }

    // MARK: - IconState.plist Direct Access

    private func readIconStateData() async throws -> Data {
        let stateURL = try springBoardFS.iconStateURL
        return try Data(contentsOf: stateURL)
    }

    private func writeIconStateData(_ data: Data) async throws {
        let stateURL = try springBoardFS.iconStateURL
        let fm = fileManager

        // Backup current
        if fm.fileExists(atPath: stateURL.path) {
            let backupURL = stateURL.deletingLastPathComponent().appendingPathComponent(".IconState.plist.pre_restore")
            try? fm.copyItem(at: stateURL, to: backupURL)
        }

        try data.write(to: stateURL, options: .atomic)
    }
}

// MARK: - Supporting Types

public struct AppIconInfo: Sendable, Identifiable, Hashable {
    public let id = UUID()
    public let bundleID: String
    public let displayName: String
    public let originalIconData: Data?
    public let customIcon: CustomIcon?
    public let iconCacheFilename: String

    public var hasCustomIcon: Bool { customIcon?.isCustom == true }
    public var currentIconData: Data? { customIcon?.customIconData ?? originalIconData }
}

public struct BackupInfo: Sendable, Identifiable, Hashable {
    public let id = UUID()
    public let url: URL
    public let name: String
    public let timestamp: Date
    public let customIconCount: Int
    public let size: Int64
}

public enum CustomIconError: Error, LocalizedError, Sendable {
    case iconCacheNotFound
    case invalidImage
    case cropFailed
    case pngConversionFailed
    case noBackupFound
    case backupNotFound
    case restoreFailed(String)

    public var errorDescription: String? {
        switch self {
        case .iconCacheNotFound: return "SpringBoard IconCache not accessible"
        case .invalidImage: return "Invalid image data"
        case .cropFailed: return "Failed to crop image to square"
        case .pngConversionFailed: return "Failed to convert to PNG"
        case .noBackupFound: return "No original icon backup found"
        case .backupNotFound: return "Backup not found"
        case .restoreFailed(let msg): return "Restore failed: \(msg)"
        }
    }
}