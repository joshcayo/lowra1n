//
//  WallpaperBridge.h
//  l0wra1nCore
//
//  GoldenNugget-style wallpaper setting via SBWallpaperController
//  Based on: https://github.com/GoldensHQ/GoldenNugget
//

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

// MARK: - Wallpaper Types

typedef NS_ENUM(NSInteger, WallpaperTarget) {
    WallpaperTargetLock = 0,
    WallpaperTargetHome = 1,
    WallpaperTargetBoth = 2
};

typedef NS_ENUM(NSInteger, WallpaperType) {
    WallpaperTypeStatic = 0,      // JPG/PNG
    WallpaperTypeLivePhoto = 1,   // HEIC + MOV pair
    WallpaperTypeVideo = 2        // MP4/MOV (looping)
};

// MARK: - Wallpaper Options Keys (matching SpringBoard private API)

extern NSString *const kWallpaperOptionIsLivePhoto;
extern NSString *const kWallpaperOptionIsVideo;
extern NSString *const kWallpaperOptionPerspectiveZoom;
extern NSString *const kWallpaperOptionDarkModeVariant;
extern NSString *const kWallpaperOptionIsDepthEffect;

// MARK: - Bridge Interface

@interface WallpaperBridge : NSObject

// Shared instance
+ (instancetype)sharedInstance;

// Set static wallpaper (JPG/PNG)
- (BOOL)setStaticWallpaper:(NSData *)imageData
                forTarget:(WallpaperTarget)target
                  options:(NSDictionary<NSString *, id> *)options
                    error:(NSError * _Nullable *)error;

// Set Live Photo wallpaper (HEIC + MOV pair)
- (BOOL)setLivePhotoWallpaperWithImageData:(NSData *)heicData
                                    videoData:(NSData *)movData
                                   forTarget:(WallpaperTarget)target
                                     options:(NSDictionary<NSString *, id> *)options
                                       error:(NSError * _Nullable *)error;

// Set video wallpaper (looping MP4/MOV)
- (BOOL)setVideoWallpaper:(NSData *)videoData
               forTarget:(WallpaperTarget)target
                 options:(NSDictionary<NSString *, id> *)options
                   error:(NSError * _Nullable *)error;

// Get current wallpaper info
- (NSDictionary * _Nullable)currentWallpaperInfoForTarget:(WallpaperTarget)target error:(NSError * _Nullable *)error;

// Remove wallpaper (reset to default)
- (BOOL)removeWallpaperForTarget:(WallpaperTarget)target error:(NSError * _Nullable *)error;

// Check if running on supported iOS
+ (BOOL)isSupported;

@end