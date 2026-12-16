//
//  IconPackManager.swift
//  l0wra1nCore
//
//  Download, parse, and apply icon packs
//  Supports custom JSON manifest + ZIP format
//

import Foundation
import UniformTypeIdentifiers

// MARK: - Icon Pack Models

public struct IconPack: Codable, Sendable, Identifiable, Hashable {
    public let id: String
    public let name: String
    public let author: String
    public let version: String
    public let description: String?
    public let previewImageURL: String?
    public let icons: [String: String]      // bundleID -> filename in zip
    public let wallpapers: [String]         // filenames in zip
    public let downloadURL: String
    public let size: Int64?                 // bytes
    public let minIOSVersion: String?
    public let tags: [String]?

    public init(id: String, name: String, author: String, version: String,
                description: String? = nil, previewImageURL: String? = nil,
                icons: [String: String], wallpapers: [String] = [],
                downloadURL: String, size: Int64? = nil,
                minIOSVersion: String? = nil, tags: [String]? = nil) {
        self.id = id
        self.name = name
        self.author = author
        self.version = version
        self.description = description
        self.previewImageURL = previewImageURL
        self.icons = icons
        self.wallpapers = wallpapers
        self.downloadURL = downloadURL
        self.size = size
        self.minIOSVersion = minIOSVersion
        self.tags = tags
    }
}

public struct ThemeManifest: Codable, Sendable {
    public let packs: [IconPack]
    public let lastUpdated: Date
    public let version: Int

    public init(packs: [IconPack], lastUpdated: Date = Date(), version: Int = 1) {
        self.packs = packs
        self.lastUpdated = lastUpdated
        self.version = version
    }
}

// MARK: - Icon Pack Manager

@MainActor
public final class IconPackManager: Sendable, ObservableObject {
    public static let shared = IconPackManager()

    @Published public private(set) var availablePacks: [IconPack] = []
    @Published public private(set) var installedPacks: [String: InstalledPack] = [:]
    @Published public private(set) var isLoading = false
    @Published public var lastError: String?

    private let session = URLSession.shared
    private let fileManager = FileManager.default
    private let packsDirectory: URL
    private let manifestURL: String

    private init() {
        // Store packs in app's Documents directory
        let docs = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first!
        self.packsDirectory = docs.appendingPathComponent("IconPacks", isDirectory: true)

        // Default manifest URL - replace with your CDN/GitHub Pages
        self.manifestURL = "https://raw.githubusercontent.com/YOUR_REPO/l0wra1n-manifest/main/ThemeManifest.json"

        try? fileManager.createDirectory(at: packsDirectory, withIntermediateDirectories: true)
        loadInstalledPacks()
    }

    // MARK: - Manifest & Discovery

    /// Fetch and parse the remote theme manifest
    public func refreshManifest() async {
        isLoading = true
        lastError = nil
        defer { isLoading = false }

        guard let url = URL(string: manifestURL) else {
            lastError = "Invalid manifest URL"
            return
        }

        do {
            let (data, _) = try await session.data(from: url)
            let manifest = try JSONDecoder().decode(ThemeManifest.self, from: data)
            availablePacks = manifest.packs
        } catch {
            lastError = "Failed to fetch manifest: \(error.localizedDescription)"
        }
    }

    /// Load previously installed packs from disk
    private func loadInstalledPacks() {
        guard let contents = try? fileManager.contentsOfDirectory(at: packsDirectory, includingPropertiesForKeys: nil) else { return }

        for packDir in contents where packDir.hasDirectoryPath {
            let metaURL = packDir.appendingPathComponent("meta.json")
            if let data = try? Data(contentsOf: metaURL),
               let pack = try? JSONDecoder().decode(InstalledPack.self, from: data) {
                installedPacks[pack.id] = pack
            }
        }
    }

    // MARK: - Installation

    /// Download and install an icon pack
    public func installPack(_ pack: IconPack, progress: @escaping (Double) -> Void = { _ in }) async throws {
        lastError = nil

        // 1. Download ZIP
        guard let url = URL(string: pack.downloadURL) else {
            throw IconPackError.invalidDownloadURL
        }

        let (tempZipURL, _) = try await downloadWithProgress(from: url, progress: progress)

        // 2. Extract to pack directory
        let packDir = packsDirectory.appendingPathComponent(pack.id, isDirectory: true)
        try? fileManager.removeItem(at: packDir)
        try fileManager.createDirectory(at: packDir, withIntermediateDirectories: true)

        try await extractZIP(tempZipURL, to: packDir)

        // 3. Save metadata
        let installed = InstalledPack(
            id: pack.id,
            name: pack.name,
            author: pack.author,
            version: pack.version,
            installedDate: Date(),
            iconCount: pack.icons.count,
            wallpaperCount: pack.wallpapers.count,
            localPath: packDir.path
        )
        let metaURL = packDir.appendingPathComponent("meta.json")
        try JSONEncoder().encode(installed).write(to: metaURL)

        installedPacks[pack.id] = installed

        // Cleanup temp
        try? fileManager.removeItem(at: tempZipURL)
    }

    /// Uninstall a pack
    public func uninstallPack(id: String) async throws {
        guard let pack = installedPacks[id] else { throw IconPackError.packNotFound }
        let packDir = URL(fileURLWithPath: pack.localPath)
        try fileManager.removeItem(at: packDir)
        installedPacks.removeValue(forKey: id)
    }

    // MARK: - Application

    /// Apply an installed icon pack using SpringBoardFS
    public func applyPack(id: String, springBoardFS: SpringBoardFS) async throws {
        guard let pack = installedPacks[id] else { throw IconPackError.packNotFound }
        let packDir = URL(fileURLWithPath: pack.localPath)

        // Load the pack's icon manifest (icons.json inside pack)
        let iconsManifestURL = packDir.appendingPathComponent("icons.json")
        guard let data = try? Data(contentsOf: iconsManifestURL),
              let iconMap = try? JSONDecoder().decode([String: String].self, from: data) else {
            throw IconPackError.missingIconManifest
        }

        // Apply each icon
        for (bundleID, filename) in iconMap {
            let iconURL = packDir.appendingPathComponent("icons").appendingPathComponent(filename)
            guard fileManager.fileExists(atPath: iconURL.path) else { continue }

            let iconData = try Data(contentsOf: iconURL)
            try await springBoardFS.writeIcon(iconData, forBundleID: bundleID, scale: 2)
            try await springBoardFS.writeIcon(iconData, forBundleID: bundleID, scale: 3)
        }

        // Apply wallpapers if any
        let wallsDir = packDir.appendingPathComponent("wallpapers")
        if fileManager.fileExists(atPath: wallsDir.path) {
            let wallpapers = try fileManager.contentsOfDirectory(at: wallsDir, includingPropertiesForKeys: nil)
            for wallpaperURL in wallpapers {
                let data = try Data(contentsOf: wallpaperURL)
                let name = wallpaperURL.lastPathComponent
                if name.lowercased().contains("lock") {
                    try await springBoardFS.setLockWallpaper(data, filename: name)
                } else {
                    try await springBoardFS.setHomeWallpaper(data, filename: name)
                }
            }
        }

        // Respring to apply
        await springBoardFS.respring()
    }

    /// Revert to backup (restore original icons)
    public func revertPack(springBoardFS: SpringBoardFS) async throws {
        // SpringBoardFS.backup/restore handles this
        // For now, just respring - user should use backup/restore from UI
        await springBoardFS.respring()
    }

    // MARK: - Helpers

    private func downloadWithProgress(from url: URL, progress: @escaping (Double) -> Void) async throws -> (URL, URLResponse) {
        let tempURL = fileManager.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".zip")

        let delegate = ProgressDelegate(progressHandler: progress)
        let session = URLSession(configuration: .default, delegate: delegate, delegateQueue: nil)

        let (_, response) = try await session.downloadTask(with: url) { localURL, response, error in
            if let error = error { throw error }
            try? FileManager.default.moveItem(at: localURL!, to: tempURL)
        }.result.get()

        return (tempURL, response)
    }

    private func extractZIP(_ zipURL: URL, to destination: URL) async throws {
        // Use libarchive via Process (unzip) since Foundation has no ZIP support
        let process = Process()
        process.launchPath = "/usr/bin/unzip"
        process.arguments = ["-q", "-o", zipURL.path, "-d", destination.path]
        try process.run()
        process.waitUntilExit()

        guard process.terminationStatus == 0 else {
            throw IconPackError.extractionFailed
        }
    }
}

// MARK: - Supporting Types

private class ProgressDelegate: NSObject, URLSessionDownloadDelegate {
    let progressHandler: (Double) -> Void
    init(progressHandler: @escaping (Double) -> Void) { self.progressHandler = progressHandler }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                    didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        guard totalBytesExpectedToWrite > 0 else { return }
        progressHandler(Double(totalBytesWritten) / Double(totalBytesExpectedToWrite))
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                    didFinishDownloadingTo location: URL) {}
}

public struct InstalledPack: Codable, Sendable, Hashable {
    public let id: String
    public let name: String
    public let author: String
    public let version: String
    public let installedDate: Date
    public let iconCount: Int
    public let wallpaperCount: Int
    public let localPath: String
}

public enum IconPackError: Error, LocalizedError, Sendable {
    case invalidDownloadURL
    case packNotFound
    case missingIconManifest
    case extractionFailed
    case downloadFailed(String)
    case alreadyInstalled

    public var errorDescription: String? {
        switch self {
        case .invalidDownloadURL: return "Invalid download URL"
        case .packNotFound: return "Icon pack not found"
        case .missingIconManifest: return "Pack missing icons.json manifest"
        case .extractionFailed: return "Failed to extract ZIP archive"
        case .downloadFailed(let msg): return "Download failed: \(msg)"
        case .alreadyInstalled: return "Pack already installed"
        }
    }
}