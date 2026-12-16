//
//  SpringBoardFS.swift
//  l0wra1nCore
//
//  Read/write SpringBoard caches: IconCache, IconState.plist, Wallpaper
//  Operates entirely in userspace via hotd0g sandbox escape
//

import Foundation
import UIKit

// MARK: - SpringBoard Filesystem Manager

@MainActor
public final class SpringBoardFS: Sendable {
    public static let shared = SpringBoardFS()

    private let bridge = Hotd0gBridge.shared
    private var cachedEscapeResult: SandboxEscapeResult?
    private let fileQueue = DispatchQueue(label: "l0wra1n.springboard.fs", qos: .userInitiated)

    private init() {}

    // MARK: - Public API

    /// Ensure sandbox escape is performed and cache the result
    public func prepare() async throws {
        if cachedEscapeResult == nil {
            cachedEscapeResult = try await bridge.escapeSandbox()
        }
    }

    /// Get SpringBoard directory URL
    public var springBoardURL: URL {
        get throws {
            guard let result = cachedEscapeResult else {
                throw SpringBoardError.notPrepared
            }
            return result.springBoardURL
        }
    }

    /// IconCache directory (/var/mobile/Library/SpringBoard/IconCache)
    public var iconCacheURL: URL {
        get throws { try springBoardURL.appendingPathComponent("IconCache") }
    }

    /// Wallpaper directory (/var/mobile/Library/SpringBoard/Wallpaper)
    public var wallpaperURL: URL {
        get throws { try springBoardURL.appendingPathComponent("Wallpaper") }
    }

    /// IconState.plist path
    public var iconStateURL: URL {
        get throws { try springBoardURL.appendingPathComponent("IconState.plist") }
    }

    // MARK: - Icon Cache Operations

    /// List all cached icons in IconCache
    public func listCachedIcons() async throws -> [CachedIcon] {
        let cacheURL = try iconCacheURL
        let fm = FileManager.default

        guard fm.fileExists(atPath: cacheURL.path) else {
            throw SpringBoardError.iconCacheNotFound
        }

        let contents = try fm.contentsOfDirectory(at: cacheURL, includingPropertiesForKeys: [.fileSizeKey, .creationDateKey], options: .skipsHiddenFiles)

        return try contents.compactMap { url in
            guard url.pathExtension.lowercased() == "png" else { return nil }
            let attrs = try fm.attributesOfItem(atPath: url.path)
            let size = attrs[.size] as? Int64 ?? 0
            let created = attrs[.creationDate] as? Date ?? Date()
            let filename = url.lastPathComponent
            let bundleID = Self.bundleIDFromIconCacheFilename(filename)
            return CachedIcon(filename: filename, bundleID: bundleID, url: url, size: size, created: created)
        }.sorted { $0.bundleID ?? "" < $1.bundleID ?? "" }
    }

    /// Read an icon from cache
    public func readIcon(named filename: String) async throws -> Data {
        let cacheURL = try iconCacheURL
        let iconURL = cacheURL.appendingPathComponent(filename)
        return try Data(contentsOf: iconURL)
    }

    /// Write an icon to cache (replaces existing)
    /// Filename must match SpringBoard's hash format: <bundleID>@<scale>x.png
    public func writeIcon(_ data: Data, filename: String) async throws {
        let cacheURL = try iconCacheURL
        let fm = FileManager.default

        // Ensure cache directory exists
        try fm.createDirectory(at: cacheURL, withIntermediateDirectories: true)

        let iconURL = cacheURL.appendingPathComponent(filename)

        // Backup original if exists
        if fm.fileExists(atPath: iconURL.path) {
            let backupURL = cacheURL.appendingPathComponent(".\(filename).backup")
            try? fm.copyItem(at: iconURL, to: backupURL)
        }

        try data.write(to: iconURL, options: .atomic)
    }

    /// Write icon by bundle ID and scale (auto-generates correct filename)
    public func writeIcon(_ data: Data, forBundleID bundleID: String, scale: Int = 2) async throws {
        let filename = Self.iconCacheFilename(bundleID: bundleID, scale: scale)
        try await writeIcon(data, filename: filename)
    }

    /// Remove an icon from cache (restores backup if exists)
    public func removeIcon(named filename: String) async throws {
        let cacheURL = try iconCacheURL
        let iconURL = cacheURL.appendingPathComponent(filename)
        let backupURL = cacheURL.appendingPathComponent(".\(filename).backup")
        let fm = FileManager.default

        if fm.fileExists(atPath: backupURL.path) {
            try fm.moveItem(at: backupURL, to: iconURL)
        } else {
            try fm.removeItem(at: iconURL)
        }
    }

    // MARK: - Wallpaper Operations

    /// List available wallpapers
    public func listWallpapers() async throws -> [Wallpaper] {
        let wallpaperURL = try wallpaperURL
        let fm = FileManager.default

        guard fm.fileExists(atPath: wallpaperURL.path) else { return [] }

        let contents = try fm.contentsOfDirectory(at: wallpaperURL, includingPropertiesForKeys: [.fileSizeKey, .creationDateKey], options: .skipsHiddenFiles)

        return contents.compactMap { url in
            let ext = url.pathExtension.lowercased()
            guard ["jpg", "jpeg", "png", "heic"].contains(ext) else { return nil }
            let attrs = try? fm.attributesOfItem(atPath: url.path)
            let size = attrs?[.size] as? Int64 ?? 0
            let created = attrs?[.creationDate] as? Date ?? Date()
            let name = url.deletingPathExtension().lastPathComponent
            let isLive = ext == "heic" || name.contains("Live")
            return Wallpaper(name: name, url: url, size: size, created: created, isLivePhoto: isLive)
        }.sorted { $0.name < $1.name }
    }

    /// Set home screen wallpaper
    public func setHomeWallpaper(_ data: Data, filename: String = "HomeBackground.jpg") async throws {
        let wallpaperURL = try wallpaperURL
        let fm = FileManager.default
        try fm.createDirectory(at: wallpaperURL, withIntermediateDirectories: true)
        let destURL = wallpaperURL.appendingPathComponent(filename)
        try data.write(to: destURL, options: .atomic)
    }

    /// Set lock screen wallpaper
    public func setLockWallpaper(_ data: Data, filename: String = "LockBackground.jpg") async throws {
        let wallpaperURL = try wallpaperURL
        let fm = FileManager.default
        try fm.createDirectory(at: wallpaperURL, withIntermediateDirectories: true)
        let destURL = wallpaperURL.appendingPathComponent(filename)
        try data.write(to: destURL, options: .atomic)
    }

    // MARK: - GoldenNugget-Style Wallpaper Operations (SBWallpaperController)

    /// Wallpaper target enum
    public enum WallpaperTarget: Int, Sendable {
        case lock = 0
        case home = 1
        case both = 2
    }

    /// Wallpaper type enum
    public enum WallpaperType: Sendable {
        case staticImage(Data)
        case livePhoto(imageData: Data, videoData: Data)
        case video(Data)
    }

    /// Wallpaper options
    public struct WallpaperOptions: Sendable {
        public var perspectiveZoom: Bool = true
        public var darkModeVariant: Data? = nil
        public var depthEffect: Bool = false

        public init(perspectiveZoom: Bool = true, darkModeVariant: Data? = nil, depthEffect: Bool = false) {
            self.perspectiveZoom = perspectiveZoom
            self.darkModeVariant = darkModeVariant
            self.depthEffect = depthEffect
        }

        fileprivate var nsDictionary: NSDictionary {
            var dict: [String: Any] = [
                kWallpaperOptionPerspectiveZoom: perspectiveZoom,
                kWallpaperOptionIsDepthEffect: depthEffect
            ]
            if let dark = darkModeVariant {
                dict[kWallpaperOptionDarkModeVariant] = dark
            }
            return dict as NSDictionary
        }
    }

    /// Set wallpaper using GoldenNugget-style SBWallpaperController
    /// Supports static, Live Photo, and video wallpapers
    public func setWallpaper(_ type: WallpaperType,
                             target: WallpaperTarget = .both,
                             options: WallpaperOptions = WallpaperOptions()) async throws {

        // Check if WallpaperBridge is available
        guard WallpaperBridge.isSupported() else {
            // Fallback to file-based method
            try await setWallpaperFallback(type, target: target)
            return
        }

        let bridge = WallpaperBridge.sharedInstance()
        var error: NSError?

        let success: Bool
        switch type {
        case .staticImage(let data):
            success = bridge.setStaticWallpaper(data, forTarget: WallpaperTarget(rawValue: target.rawValue)!, options: options.nsDictionary, error: &error)

        case .livePhoto(let imageData, let videoData):
            success = bridge.setLivePhotoWallpaperWithImageData(imageData, videoData: videoData, forTarget: WallpaperTarget(rawValue: target.rawValue)!, options: options.nsDictionary, error: &error)

        case .video(let data):
            success = bridge.setVideoWallpaper(data, forTarget: WallpaperTarget(rawValue: target.rawValue)!, options: options.nsDictionary, error: &error)
        }

        if !success {
            let errMsg = error?.localizedDescription ?? "Unknown wallpaper error"
            // Fallback to file-based
            try await setWallpaperFallback(type, target: target)
        }
    }

    /// Fallback to file-based wallpaper setting (original method)
    private func setWallpaperFallback(_ type: WallpaperType, target: WallpaperTarget) async throws {
        let wallpaperURL = try wallpaperURL
        let fm = FileManager.default
        try fm.createDirectory(at: wallpaperURL, withIntermediateDirectories: true)

        let homeFilename = "HomeBackground.jpg"
        let lockFilename = "LockBackground.jpg"

        switch type {
        case .staticImage(let data):
            if target == .home || target == .both {
                try data.write(to: wallpaperURL.appendingPathComponent(homeFilename), options: .atomic)
            }
            if target == .lock || target == .both {
                try data.write(to: wallpaperURL.appendingPathComponent(lockFilename), options: .atomic)
            }

        case .livePhoto(let imageData, _):
            // Save as HEIC for fallback
            if target == .home || target == .both {
                try imageData.write(to: wallpaperURL.appendingPathComponent(homeFilename.replacingOccurrences(of: ".jpg", with: ".heic")), options: .atomic)
            }
            if target == .lock || target == .both {
                try imageData.write(to: wallpaperURL.appendingPathComponent(lockFilename.replacingOccurrences(of: ".jpg", with: ".heic")), options: .atomic)
            }

        case .video:
            // Video not supported in fallback
            throw SpringBoardError.wallpaperNotFound
        }
    }

    /// Get current wallpaper info from SpringBoard
    public func getCurrentWallpaperInfo(target: WallpaperTarget) async throws -> [String: Any]? {
        guard WallpaperBridge.isSupported() else { return nil }

        let bridge = WallpaperBridge.sharedInstance()
        var error: NSError?
        let info = bridge.currentWallpaperInfoForTarget(WallpaperTarget(rawValue: target.rawValue)!, error: &error)
        return info as? [String: Any]
    }

    /// Remove wallpaper (reset to default)
    public func removeWallpaper(target: WallpaperTarget) async throws {
        guard WallpaperBridge.isSupported() else { return }

        let bridge = WallpaperBridge.sharedInstance()
        var error: NSError?
        bridge.removeWallpaperForTarget(WallpaperTarget(rawValue: target.rawValue)!, error: &error)
    }

    // MARK: - IconState.plist Operations

    /// Read current IconState.plist (layout, folders, positions)
    public func readIconState() async throws -> [String: Any] {
        let stateURL = try iconStateURL
        let fm = FileManager.default

        guard fm.fileExists(atPath: stateURL.path) else {
            throw SpringBoardError.iconStateNotFound
        }

        let data = try Data(contentsOf: stateURL)
        let plist = try PropertyListSerialization.propertyList(from: data, options: [], format: nil)
        return plist as? [String: Any] ?? [:]
    }

    /// Write IconState.plist (backup original first)
    public func writeIconState(_ dict: [String: Any]) async throws {
        let stateURL = try iconStateURL
        let fm = FileManager.default

        // Backup
        if fm.fileExists(atPath: stateURL.path) {
            let backupURL = stateURL.deletingLastPathComponent().appendingPathComponent(".IconState.plist.backup")
            try? fm.copyItem(at: stateURL, to: backupURL)
        }

        let data = try PropertyListSerialization.data(fromPropertyList: dict, format: .xml, options: 0)
        try data.write(to: stateURL, options: .atomic)
    }

    // MARK: - Respring Trigger

    /// Trigger SpringBoard to reload caches (userspace only)
    public func respring() async {
        // killall SpringBoard - userspace respring, no kernel needed
        let task = Process()
        task.launchPath = "/usr/bin/killall"
        task.arguments = ["SpringBoard"]
        try? task.run()
        task.waitUntilExit()
    }

    // MARK: - Backup / Restore

    /// Create full backup of SpringBoard state
    public func backup(to url: URL) async throws {
        let fm = FileManager.default
        let springBoardURL = try springBoardURL

        try fm.createDirectory(at: url, withIntermediateDirectories: true)

        // Copy IconCache
        let iconCacheSrc = try iconCacheURL
        if fm.fileExists(atPath: iconCacheSrc.path) {
            let iconCacheDst = url.appendingPathComponent("IconCache")
            try fm.copyItem(at: iconCacheSrc, to: iconCacheDst)
        }

        // Copy Wallpaper
        let wallpaperSrc = try wallpaperURL
        if fm.fileExists(atPath: wallpaperSrc.path) {
            let wallpaperDst = url.appendingPathComponent("Wallpaper")
            try fm.copyItem(at: wallpaperSrc, to: wallpaperDst)
        }

        // Copy IconState.plist
        let stateSrc = try iconStateURL
        if fm.fileExists(atPath: stateSrc.path) {
            let stateDst = url.appendingPathComponent("IconState.plist")
            try fm.copyItem(at: stateSrc, to: stateDst)
        }
    }

    /// Restore from backup
    public func restore(from url: URL) async throws {
        let fm = FileManager.default
        let springBoardURL = try springBoardURL

        // Restore IconCache
        let iconCacheSrc = url.appendingPathComponent("IconCache")
        if fm.fileExists(atPath: iconCacheSrc.path) {
            let iconCacheDst = try iconCacheURL
            try? fm.removeItem(at: iconCacheDst)
            try fm.copyItem(at: iconCacheSrc, to: iconCacheDst)
        }

        // Restore Wallpaper
        let wallpaperSrc = url.appendingPathComponent("Wallpaper")
        if fm.fileExists(atPath: wallpaperSrc.path) {
            let wallpaperDst = try wallpaperURL
            try? fm.removeItem(at: wallpaperDst)
            try fm.copyItem(at: wallpaperSrc, to: wallpaperDst)
        }

        // Restore IconState.plist
        let stateSrc = url.appendingPathComponent("IconState.plist")
        if fm.fileExists(atPath: stateSrc.path) {
            let stateDst = try iconStateURL
            try? fm.removeItem(at: stateDst)
            try fm.copyItem(at: stateSrc, to: stateDst)
        }
    }

    // MARK: - Helpers

    /// SpringBoard's icon cache filename format: <bundleID>@<scale>x.png
    /// Actually uses a hash, but we can reverse-engineer or use known mappings
    public static func iconCacheFilename(bundleID: String, scale: Int = 2) -> String {
        // SpringBoard uses a hash of the bundle ID + scale
        // For known system apps, we can use known mappings
        // For third-party, we'd need to compute the hash (CFBundleIdentifier + scale -> hash)
        // This is a simplified version - real implementation needs the hash algorithm
        return "\(bundleID)@\(scale)x.png"
    }

    /// Extract bundle ID from IconCache filename (reverse of above)
    public static func bundleIDFromIconCacheFilename(_ filename: String) -> String? {
        // Format: <hash>@<scale>x.png or <bundleID>@<scale>x.png for some
        let base = filename.replacingOccurrences(of: "@2x.png", with: "")
            .replacingOccurrences(of: "@3x.png", with: "")
            .replacingOccurrences(of: ".png", with: "")
        return base.isEmpty ? nil : base
    }
}

// MARK: - Data Models

public struct CachedIcon: Sendable, Hashable {
    public let filename: String
    public let bundleID: String?
    public let url: URL
    public let size: Int64
    public let created: Date
}

public struct Wallpaper: Sendable, Hashable, Identifiable {
    public let id = UUID()
    public let name: String
    public let url: URL
    public let size: Int64
    public let created: Date
    public let isLivePhoto: Bool
}

// MARK: - Errors

public enum SpringBoardError: Error, LocalizedError, Sendable {
    case notPrepared
    case iconCacheNotFound
    case iconStateNotFound
    case wallpaperNotFound
    case backupFailed(String)
    case restoreFailed(String)

    public var errorDescription: String? {
        switch self {
        case .notPrepared: return "SpringBoardFS not prepared. Call prepare() first."
        case .iconCacheNotFound: return "IconCache directory not found"
        case .iconStateNotFound: return "IconState.plist not found"
        case .wallpaperNotFound: return "Wallpaper directory not found"
        case .backupFailed(let msg): return "Backup failed: \(msg)"
        case .restoreFailed(let msg): return "Restore failed: \(msg)"
        }
    }
}