// Ayham PS2 - Objective-C facade over the Play! PS2 emulation core.
// This header is pure Objective-C so that Swift can import it through the bridging header.
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// PS2 pad buttons. Values are internal; the .mm maps them to PS2::CControllerInfo.
typedef NS_ENUM(NSInteger, AyhamButton) {
	AyhamButtonCross, AyhamButtonCircle, AyhamButtonSquare, AyhamButtonTriangle,
	AyhamButtonL1, AyhamButtonR1, AyhamButtonL2, AyhamButtonR2,
	AyhamButtonL3, AyhamButtonR3,
	AyhamButtonStart, AyhamButtonSelect,
	AyhamButtonDpadUp, AyhamButtonDpadDown, AyhamButtonDpadLeft, AyhamButtonDpadRight,
};

typedef NS_ENUM(NSInteger, AyhamAxis) {
	AyhamAxisLeftX, AyhamAxisLeftY, AyhamAxisRightX, AyhamAxisRightY,
};

@interface AyhamGameInfo : NSObject
@property(nonatomic, copy) NSString* path;
@property(nonatomic, copy) NSString* title;
@property(nonatomic, copy) NSString* discId;
@property(nonatomic, copy) NSString* coverURL;
@property(nonatomic, copy) NSString* overview;
/// nil when the game was never launched.
@property(nonatomic, strong, nullable) NSDate* lastPlayed;
@property(nonatomic, assign) BOOL isDiscImage;
@end

@interface AyhamStats : NSObject
/// Frames actually presented by the renderer per second ("rendering FPS").
@property(nonatomic, assign) double renderFPS;
/// Emulated PS2 video frames per second (VM vblanks).
@property(nonatomic, assign) double emulatedFPS;
/// emulatedFPS relative to the nominal 59.94 Hz of an NTSC console, in percent ("emulation speed").
@property(nonatomic, assign) double emulationSpeedPercent;
/// Average GS draw calls per rendered frame.
@property(nonatomic, assign) NSInteger drawCallsPerFrame;
@end

/// UIView whose backing layer matches the selected graphics backend (OpenGL ES or Metal/Vulkan).
@interface AyhamRenderView : UIView
/// Called once, when the view is in a window and has a non-empty size (the engine needs a laid out layer).
@property(nonatomic, copy, nullable) void (^readyHandler)(void);
@end

@interface AyhamEngine : NSObject

/// Call once at launch: registers preferences and (on iOS) starts the debugger-attach simulation used for JIT.
+ (void)bootstrap;
/// YES when the OS currently allows run-time code generation (a debugger is attached to this process).
+ (BOOL)jitEnabled;

#pragma mark Library
+ (NSString*)gamesDirectory;
/// Directory mounted by the engine as "rom0:" (optional system files - see docs).
+ (NSString*)systemFilesDirectory;
/// Scans app storage, purges missing files, fetches titles/covers (network) and returns all games.
+ (void)scanLibraryWithCompletion:(void (^)(NSArray<AyhamGameInfo*>* games))completion;
/// Reads the games already in the database without scanning.
+ (NSArray<AyhamGameInfo*>*)cachedGames;
+ (BOOL)registerGameAtPath:(NSString*)path;
+ (void)forgetGameAtPath:(NSString*)path;
+ (BOOL)isSupportedGamePath:(NSString*)path;

#pragma mark Session
+ (BOOL)isRunning;
/// Boots a game (disc image or ELF) on the given view. Returns NO if a session is already running or boot failed.
+ (BOOL)startGameAtPath:(NSString*)path onView:(AyhamRenderView*)view;
+ (void)pause;
+ (void)resume;
+ (void)stop;

+ (void)setButton:(AyhamButton)button pressed:(BOOL)pressed;
+ (void)setAxis:(AyhamAxis)axis value:(float)value;

+ (AyhamStats*)sampleStats;

#pragma mark Save states
+ (BOOL)hasStateForGamePath:(NSString*)path slot:(NSInteger)slot;
+ (void)saveStateForGamePath:(NSString*)path slot:(NSInteger)slot completion:(void (^)(BOOL ok))completion;
+ (void)loadStateForGamePath:(NSString*)path slot:(NSInteger)slot completion:(void (^)(BOOL ok))completion;

#pragma mark Engine preferences (keys are the Play! preference names, see Settings.swift)
+ (NSInteger)integerForKey:(NSString*)key;
+ (void)setInteger:(NSInteger)value forKey:(NSString*)key;
+ (BOOL)boolForKey:(NSString*)key;
+ (void)setBool:(BOOL)value forKey:(NSString*)key;
+ (void)savePreferences;
/// YES when this build includes the Vulkan (MoltenVK) renderer.
+ (BOOL)vulkanAvailable;

@end

NS_ASSUME_NONNULL_END
