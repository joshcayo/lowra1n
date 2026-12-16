//
//  WallpaperBridge.m
//  l0wra1nCore
//
//  GoldenNugget-style wallpaper setting via SBWallpaperController
//  Dynamically loads private SpringBoard framework at runtime
//

#import "WallpaperBridge.h"
#import <objc/runtime.h>
#import <dlfcn.h>

// MARK: - Private API Constants

NSString *const kWallpaperOptionIsLivePhoto = @"SBWallpaperOptionIsLivePhoto";
NSString *const kWallpaperOptionIsVideo = @"SBWallpaperOptionIsVideo";
NSString *const kWallpaperOptionPerspectiveZoom = @"SBWallpaperOptionPerspectiveZoom";
NSString *const kWallpaperOptionDarkModeVariant = @"SBWallpaperOptionDarkModeVariant";
NSString *const kWallpaperOptionIsDepthEffect = @"SBWallpaperOptionIsDepthEffect";

// MARK: - Dynamic Class Loading

static Class SBWallpaperControllerClass = nil;
static id (*SBWallpaperControllerSharedInstance)(void) = nil;
static BOOL (*SBWallpaperControllerSetWallpaperData)(id, SEL, NSData *, NSInteger, NSDictionary *, NSError **) = nil;
static NSDictionary *(*SBWallpaperControllerCurrentWallpaperInfo)(id, SEL, NSInteger, NSError **) = nil;
static BOOL (*SBWallpaperControllerRemoveWallpaper)(id, SEL, NSInteger, NSError **) = nil;

static dispatch_once_t loadOnceToken = 0;

static void LoadSBWallpaperController() {
    // Try to load SpringBoard framework
    void *springBoardHandle = dlopen("/System/Library/PrivateFrameworks/SpringBoard.framework/SpringBoard", RTLD_LAZY);
    if (!springBoardHandle) {
        // Fallback: try UIKit (sometimes has it)
        springBoardHandle = dlopen("/System/Library/Frameworks/UIKit.framework/UIKit", RTLD_LAZY);
    }
    if (!springBoardHandle) {
        NSLog(@"[WallpaperBridge] Failed to load SpringBoard/UIKit framework");
        return;
    }

    // Get the class
    SBWallpaperControllerClass = (Class)dlsym(springBoardHandle, "OBJC_CLASS_$_SBWallpaperController");
    if (!SBWallpaperControllerClass) {
        // Try alternative naming
        SBWallpaperControllerClass = NSClassFromString(@"SBWallpaperController");
    }
    if (!SBWallpaperControllerClass) {
        NSLog(@"[WallpaperBridge] SBWallpaperController class not found");
        return;
    }

    // Get sharedInstance method
    SEL sharedInstanceSel = sel_registerName("sharedInstance");
    if ([SBWallpaperControllerClass respondsToSelector:sharedInstanceSel]) {
        SBWallpaperControllerSharedInstance = (id (*)(void))[SBWallpaperControllerClass methodForSelector:sharedInstanceSel];
    }

    // Get setWallpaperData:forDeskType:options:error:
    SEL setWallpaperSel = sel_registerName("setWallpaperData:forDeskType:options:error:");
    if ([SBWallpaperControllerClass respondsToSelector:setWallpaperSel]) {
        SBWallpaperControllerSetWallpaperData = (BOOL (*)(id, SEL, NSData *, NSInteger, NSDictionary *, NSError **))
            [SBWallpaperControllerClass methodForSelector:setWallpaperSel];
    }

    // Get currentWallpaperInfoForDeskType:error:
    SEL currentInfoSel = sel_registerName("currentWallpaperInfoForDeskType:error:");
    if ([SBWallpaperControllerClass respondsToSelector:currentInfoSel]) {
        SBWallpaperControllerCurrentWallpaperInfo = (NSDictionary *(*)(id, SEL, NSInteger, NSError **))
            [SBWallpaperControllerClass methodForSelector:currentInfoSel];
    }

    // Get removeWallpaperForDeskType:error:
    SEL removeSel = sel_registerName("removeWallpaperForDeskType:error:");
    if ([SBWallpaperControllerClass respondsToSelector:removeSel]) {
        SBWallpaperControllerRemoveWallpaper = (BOOL (*)(id, SEL, NSInteger, NSError **))
            [SBWallpaperControllerClass methodForSelector:removeSel];
    }

    NSLog(@"[WallpaperBridge] SBWallpaperController loaded successfully");
}

// MARK: - Implementation

@implementation WallpaperBridge

+ (instancetype)sharedInstance {
    static WallpaperBridge *shared = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[self alloc] init];
    });
    return shared;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        dispatch_once(&loadOnceToken, LoadSBWallpaperController);
    }
    return self;
}

+ (BOOL)isSupported {
    dispatch_once(&loadOnceToken, LoadSBWallpaperController);
    return SBWallpaperControllerClass != nil && SBWallpaperControllerSharedInstance != nil;
}

- (id)sharedController {
    if (!SBWallpaperControllerSharedInstance) return nil;
    return SBWallpaperControllerSharedInstance();
}

- (BOOL)setStaticWallpaper:(NSData *)imageData
                forTarget:(WallpaperTarget)target
                  options:(NSDictionary *)options
                    error:(NSError * _Nullable *)error {

    id controller = [self sharedController];
    if (!controller || !SBWallpaperControllerSetWallpaperData) {
        if (error) *error = [NSError errorWithDomain:@"WallpaperBridge" code:1
            userInfo:@{NSLocalizedDescriptionKey: @"SBWallpaperController not available"}];
        return NO;
    }

    // Ensure options dict is mutable
    NSMutableDictionary *finalOptions = [options mutableCopy] ?: [NSMutableDictionary dictionary];
    finalOptions[kWallpaperOptionIsLivePhoto] = @NO;
    finalOptions[kWallpaperOptionIsVideo] = @NO;

    return SBWallpaperControllerSetWallpaperData(controller, @selector(setWallpaperData:forDeskType:options:error:),
                                                  imageData, target, finalOptions, error);
}

- (BOOL)setLivePhotoWallpaperWithImageData:(NSData *)heicData
                                    videoData:(NSData *)movData
                                   forTarget:(WallpaperTarget)target
                                     options:(NSDictionary *)options
                                       error:(NSError * _Nullable *)error {

    id controller = [self sharedController];
    if (!controller || !SBWallpaperControllerSetWallpaperData) {
        if (error) *error = [NSError errorWithDomain:@"WallpaperBridge" code:1
            userInfo:@{NSLocalizedDescriptionKey: @"SBWallpaperController not available"}];
        return NO;
    }

    // For Live Photos, SpringBoard expects a special composite format
    // GoldenNugget approach: write both files to temp, then call with composite data
    // We'll create the proper Live Photo container format

    NSMutableDictionary *finalOptions = [options mutableCopy] ?: [NSMutableDictionary dictionary];
    finalOptions[kWallpaperOptionIsLivePhoto] = @YES;
    finalOptions[kWallpaperOptionIsVideo] = @NO;

    // The private API expects a specific archive format for Live Photos
    // We need to create a PHLivePhoto-compatible data representation
    NSData *livePhotoData = [self createLivePhotoArchiveWithImageData:heicData videoData:movData];
    if (!livePhotoData) {
        if (error) *error = [NSError errorWithDomain:@"WallpaperBridge" code:2
            userInfo:@{NSLocalizedDescriptionKey: @"Failed to create Live Photo archive"}];
        return NO;
    }

    return SBWallpaperControllerSetWallpaperData(controller, @selector(setWallpaperData:forDeskType:options:error:),
                                                  livePhotoData, target, finalOptions, error);
}

- (BOOL)setVideoWallpaper:(NSData *)videoData
               forTarget:(WallpaperTarget)target
                 options:(NSDictionary *)options
                   error:(NSError * _Nullable *)error {

    id controller = [self sharedController];
    if (!controller || !SBWallpaperControllerSetWallpaperData) {
        if (error) *error = [NSError errorWithDomain:@"WallpaperBridge" code:1
            userInfo:@{NSLocalizedDescriptionKey: @"SBWallpaperController not available"}];
        return NO;
    }

    NSMutableDictionary *finalOptions = [options mutableCopy] ?: [NSMutableDictionary dictionary];
    finalOptions[kWallpaperOptionIsLivePhoto] = @NO;
    finalOptions[kWallpaperOptionIsVideo] = @YES;

    return SBWallpaperControllerSetWallpaperData(controller, @selector(setWallpaperData:forDeskType:options:error:),
                                                  videoData, target, finalOptions, error);
}

- (NSDictionary * _Nullable)currentWallpaperInfoForTarget:(WallpaperTarget)target error:(NSError * _Nullable *)error {
    id controller = [self sharedController];
    if (!controller || !SBWallpaperControllerCurrentWallpaperInfo) {
        if (error) *error = [NSError errorWithDomain:@"WallpaperBridge" code:3
            userInfo:@{NSLocalizedDescriptionKey: @"SBWallpaperController not available"}];
        return nil;
    }
    return SBWallpaperControllerCurrentWallpaperInfo(controller, @selector(currentWallpaperInfoForDeskType:error:), target, error);
}

- (BOOL)removeWallpaperForTarget:(WallpaperTarget)target error:(NSError * _Nullable *)error {
    id controller = [self sharedController];
    if (!controller || !SBWallpaperControllerRemoveWallpaper) {
        if (error) *error = [NSError errorWithDomain:@"WallpaperBridge" code:4
            userInfo:@{NSLocalizedDescriptionKey: @"SBWallpaperController not available"}];
        return NO;
    }
    return SBWallpaperControllerRemoveWallpaper(controller, @selector(removeWallpaperForDeskType:error:), target, error);
}

// MARK: - Live Photo Archive Creation

- (NSData * _Nullable)createLivePhotoArchiveWithImageData:(NSData *)heicData videoData:(NSData *)movData {
    // GoldenNugget creates a specific archive format that SpringBoard expects
    // This is a simplified version - the real format is more complex

    // Write both files to a temporary directory with proper structure
    NSString *tempDir = NSTemporaryDirectory();
    NSString *uuid = [[NSUUID UUID] UUIDString];
    NSString *livePhotoDir = [tempDir stringByAppendingPathComponent:uuid];

    NSFileManager *fm = [NSFileManager defaultManager];
    if (![fm createDirectoryAtPath:livePhotoDir withIntermediateDirectories:YES attributes:nil error:nil]) {
        return nil;
    }

    // Write HEIC (photo component)
    NSString *heicPath = [livePhotoDir stringByAppendingPathComponent:@"IMG.heic"];
    if (![heicData writeToFile:heicPath atomically:YES]) {
        return nil;
    }

    // Write MOV (video component)
    NSString *movPath = [livePhotoDir stringByAppendingPathComponent:@"IMG.mov"];
    if (![movData writeToFile:movPath atomically:YES]) {
        return nil;
    }

    // Create the archive data SpringBoard expects
    // This is a simplified version - real implementation uses PHAssetResource
    // For now, return the HEIC data with Live Photo flag (SpringBoard may handle it)
    // TODO: Implement proper Live Photo archive format

    return heicData; // Fallback - may not work for true Live Photo
}

@end