// Ayham PS2 - bridge between SwiftUI and the Play! emulation core (BSD-2-Clause, (c) Jean-Philip Desjardins).
// Everything in here calls the real engine; there is no simulated emulation.
#import "AyhamEngine.h"
#import <QuartzCore/QuartzCore.h>
#import <OpenGLES/EAGL.h>

#include <atomic>
#include <unistd.h>
#include <chrono>
#include <functional>
#include <future>
#include <memory>
#include <string>

// DefaultAppConfig.h defines CAppConfig::GetBasePath() and must be included in exactly one translation unit.
#include "DefaultAppConfig.h"
#include "PathUtils.h"
#include "AppConfig.h"
#include "../PS2VM.h"
#include "../PS2VM_Preferences.h"
#include "../gs/GSHandler.h"
#include "../gs/GSH_OpenGL/GSH_OpenGL.h"
#include "PH_Generic.h"
#include "sound/SH_OpenAL/SH_OpenAL.h"
#include "../ui_shared/BootableUtils.h"
#include "../ui_shared/BootablesProcesses.h"
#include "../ui_shared/BootablesDbClient.h"
// Re-used unchanged from Play!'s own iOS front-end (same directory level: Source/ui_ios).
#include "GSH_OpenGLiOS.h"
#ifdef HAS_GSH_VULKAN
#include "GSH_VulkaniOS.h"
#endif
#include "DebuggerSimulator.h"
#include "PreferenceDefs.h"

extern "C" int csops(pid_t pid, unsigned int ops, void* useraddr, size_t usersize);
#define AYHAM_CS_OPS_STATUS 0
#define AYHAM_CS_DEBUGGED 0x10000000

#pragma mark - Globals

static CPS2VM* g_vm = nullptr;
static CGSHandler::NewFrameEvent::Connection g_gsFrameConnection;
static CPS2VM::NewFrameEvent::Connection g_vmFrameConnection;

static std::atomic<uint32_t> g_renderFrames{0};
static std::atomic<uint32_t> g_emuFrames{0};
static std::atomic<uint64_t> g_drawCalls{0};
static std::chrono::steady_clock::time_point g_lastSample;

static const double kNominalNtscHz = 59.94;

#pragma mark - Model objects

@implementation AyhamGameInfo
@end

@implementation AyhamStats
@end

#pragma mark - Render view

@implementation AyhamRenderView

+ (Class)layerClass
{
	auto handler = CAppConfig::GetInstance().GetPreferenceInteger(PREFERENCE_VIDEO_GS_HANDLER);
#ifdef HAS_GSH_VULKAN
	if(handler == PREFERENCE_VALUE_VIDEO_GS_HANDLER_VULKAN) return [CAMetalLayer class];
#endif
	return [CAEAGLLayer class];
}

- (instancetype)initWithFrame:(CGRect)frame
{
	self = [super initWithFrame:frame];
	if(self)
	{
		self.contentScaleFactor = [UIScreen mainScreen].scale;
		self.layer.opaque = YES;
		self.backgroundColor = [UIColor blackColor];
		if([self.layer isKindOfClass:[CAEAGLLayer class]])
		{
			((CAEAGLLayer*)self.layer).drawableProperties = @{
				kEAGLDrawablePropertyRetainedBacking : @NO,
				kEAGLDrawablePropertyColorFormat : kEAGLColorFormatRGBA8,
			};
		}
	}
	return self;
}

- (void)layoutSubviews
{
	[super layoutSubviews];
	if(self.readyHandler && self.window && !CGRectIsEmpty(self.bounds))
	{
		auto handler = self.readyHandler;
		self.readyHandler = nil;
		// Let the layer finish its first layout before the engine creates its drawable surface.
		dispatch_async(dispatch_get_main_queue(), handler);
	}
}

@end

#pragma mark - Helpers

static fs::path ToFsPath(NSString* s) { return fs::path([s fileSystemRepresentation]); }
static NSString* ToNS(const std::string& s) { return [NSString stringWithUTF8String:s.c_str()] ?: @""; }

static AyhamGameInfo* ConvertBootable(const BootablesDb::Bootable& b)
{
	auto info = [AyhamGameInfo new];
	info.path = ToNS(b.path.string());
	info.discId = ToNS(b.discId);
	info.title = b.title.empty() ? ToNS(b.path.stem().string()) : ToNS(b.title);
	info.coverURL = ToNS(b.coverUrl);
	info.overview = ToNS(b.overview);
	info.lastPlayed = b.lastBootedTime ? [NSDate dateWithTimeIntervalSince1970:(NSTimeInterval)b.lastBootedTime] : nil;
	info.isDiscImage = BootableUtils::IsBootableDiscImagePath(b.path);
	return info;
}

static fs::path StatePath(NSString* gamePath, NSInteger slot)
{
	auto dir = Framework::PathUtils::GetPersonalDataPath() / "AyhamStates";
	Framework::PathUtils::EnsurePathExists(dir);
	auto key = std::hash<std::string>()(std::string([gamePath fileSystemRepresentation]));
	return dir / (std::to_string(key) + "_slot" + std::to_string((long)slot) + ".vpsm");
}

static PS2::CControllerInfo::BUTTON MapButton(AyhamButton b)
{
	using C = PS2::CControllerInfo;
	switch(b)
	{
	case AyhamButtonCross: return C::CROSS;
	case AyhamButtonCircle: return C::CIRCLE;
	case AyhamButtonSquare: return C::SQUARE;
	case AyhamButtonTriangle: return C::TRIANGLE;
	case AyhamButtonL1: return C::L1;
	case AyhamButtonR1: return C::R1;
	case AyhamButtonL2: return C::L2;
	case AyhamButtonR2: return C::R2;
	case AyhamButtonL3: return C::L3;
	case AyhamButtonR3: return C::R3;
	case AyhamButtonStart: return C::START;
	case AyhamButtonSelect: return C::SELECT;
	case AyhamButtonDpadUp: return C::DPAD_UP;
	case AyhamButtonDpadDown: return C::DPAD_DOWN;
	case AyhamButtonDpadLeft: return C::DPAD_LEFT;
	case AyhamButtonDpadRight: return C::DPAD_RIGHT;
	}
	return C::CROSS;
}

static PS2::CControllerInfo::BUTTON MapAxis(AyhamAxis a)
{
	using C = PS2::CControllerInfo;
	switch(a)
	{
	case AyhamAxisLeftX: return C::ANALOG_LEFT_X;
	case AyhamAxisLeftY: return C::ANALOG_LEFT_Y;
	case AyhamAxisRightX: return C::ANALOG_RIGHT_X;
	case AyhamAxisRightY: return C::ANALOG_RIGHT_Y;
	}
	return C::ANALOG_LEFT_X;
}

#pragma mark - Engine

@implementation AyhamEngine

+ (void)bootstrap
{
	static dispatch_once_t once;
	dispatch_once(&once, ^{
		StartSimulateDebugger(); // Lets a JIT-enabled (development-signed) install behave as if a debugger is attached.

		auto& cfg = CAppConfig::GetInstance();
		cfg.RegisterPreferenceBoolean(PREFERENCE_UI_SHOWFPS, false);
		cfg.RegisterPreferenceBoolean(PREFERENCE_UI_SHOWVIRTUALPAD, true);
		cfg.RegisterPreferenceBoolean(PREFERENCE_AUDIO_ENABLEOUTPUT, true);
		cfg.RegisterPreferenceInteger(PREFERENCE_VIDEO_GS_HANDLER, PREFERENCE_VALUE_VIDEO_GS_HANDLER_OPENGL);
		cfg.RegisterPreferenceInteger(PREFERENCE_UI_VIRTUALPADOPACITY, 100);
		cfg.RegisterPreferenceBoolean(PREFERENCE_UI_HIDEVIRTUALPAD_CONTROLLER_CONNECTED, true);
		cfg.RegisterPreferenceBoolean(PREFERENCE_UI_VIRTUALPAD_HAPTICFEEDBACK, true);
		cfg.RegisterPreferenceBoolean(PREF_PS2_LIMIT_FRAMERATE, true);
		CGSH_OpenGL::RegisterPreferences();
		CGSHandler::RegisterPreferences();
	});
}

+ (BOOL)jitEnabled
{
	int flags = 0;
	if(csops(getpid(), AYHAM_CS_OPS_STATUS, &flags, sizeof(flags)) != 0) return NO;
	return (flags & AYHAM_CS_DEBUGGED) != 0;
}

#pragma mark Library

+ (NSString*)gamesDirectory
{
	return ToNS(Framework::PathUtils::GetPersonalDataPath().string());
}

+ (NSString*)systemFilesDirectory
{
	auto path = CAppConfig::GetInstance().GetPreferencePath(PREF_PS2_ROM0_DIRECTORY);
	Framework::PathUtils::EnsurePathExists(path);
	return ToNS(path.string());
}

+ (NSArray<AyhamGameInfo*>*)cachedGames
{
	NSMutableArray* result = [NSMutableArray array];
	for(const auto& b : BootablesDb::CClient::GetInstance().GetBootables(BootablesDb::CClient::SORT_METHOD_NONE))
	{
		[result addObject:ConvertBootable(b)];
	}
	return result;
}

+ (void)scanLibraryWithCompletion:(void (^)(NSArray<AyhamGameInfo*>*))completion
{
	dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
		ScanBootables(Framework::PathUtils::GetPersonalDataPath());
		for(const auto& dir : GetActiveBootableDirectories())
		{
			ScanBootables(dir, false);
		}
		PurgeInexistingFiles();
		FetchGameTitles(); // network (TheGamesDB); silently does nothing offline
		FetchGameCovers();
		auto games = [self cachedGames];
		dispatch_async(dispatch_get_main_queue(), ^{ completion(games); });
	});
}

+ (BOOL)isSupportedGamePath:(NSString*)path
{
	auto p = ToFsPath(path);
	return BootableUtils::IsBootableExecutablePath(p) || BootableUtils::IsBootableDiscImagePath(p);
}

+ (BOOL)registerGameAtPath:(NSString*)path
{
	return TryRegisterBootable(ToFsPath(path)) ? YES : NO;
}

+ (void)forgetGameAtPath:(NSString*)path
{
	BootablesDb::CClient::GetInstance().UnregisterBootable(ToFsPath(path));
}

#pragma mark Session

+ (BOOL)isRunning { return g_vm != nullptr; }

+ (BOOL)startGameAtPath:(NSString*)path onView:(AyhamRenderView*)view
{
	if(g_vm) return NO;
	auto bootablePath = ToFsPath(path);
	auto& cfg = CAppConfig::GetInstance();

	g_vm = new CPS2VM();
	g_vm->Initialize();

	@try
	{
		auto handlerId = cfg.GetPreferenceInteger(PREFERENCE_VIDEO_GS_HANDLER);
#ifdef HAS_GSH_VULKAN
		if(handlerId == PREFERENCE_VALUE_VIDEO_GS_HANDLER_VULKAN)
		{
			g_vm->CreateGSHandler(CGSH_VulkaniOS::GetFactoryFunction((CAMetalLayer*)view.layer));
		}
		else
#endif
		{
			g_vm->CreateGSHandler(CGSH_OpenGLiOS::GetFactoryFunction((CAEAGLLayer*)view.layer));
		}

		g_vm->CreatePadHandler(CPH_Generic::GetFactoryFunction());
		if(cfg.GetPreferenceBoolean(PREFERENCE_AUDIO_ENABLEOUTPUT))
		{
			g_vm->CreateSoundHandler(&CSH_OpenAL::HandlerFactory);
		}

		g_renderFrames = 0;
		g_emuFrames = 0;
		g_drawCalls = 0;
		g_lastSample = std::chrono::steady_clock::now();
		g_gsFrameConnection = g_vm->GetGSHandler()->OnNewFrame.Connect([](uint32 drawCalls) {
			g_renderFrames++;
			g_drawCalls += drawCalls;
		});
		g_vmFrameConnection = g_vm->OnNewFrame.Connect([]() { g_emuFrames++; });

		g_vm->Pause();
		g_vm->Reset();
		if(BootableUtils::IsBootableExecutablePath(bootablePath))
		{
			g_vm->m_ee->m_os->BootFromFile(bootablePath);
		}
		else
		{
			cfg.SetPreferencePath(PREF_PS2_CDROM0_PATH, bootablePath);
			g_vm->Reset();
			g_vm->m_ee->m_os->BootFromCDROM();
		}
		TryUpdateLastBootedTime(bootablePath);
		g_vm->Resume();
		return YES;
	}
	@catch(...)
	{
		[self stop];
		return NO;
	}
}

+ (void)pause { if(g_vm) g_vm->Pause(); }
+ (void)resume { if(g_vm) g_vm->Resume(); }

+ (void)stop
{
	if(!g_vm) return;
	g_vm->Pause();
	g_gsFrameConnection.reset();
	g_vmFrameConnection.reset();
	g_vm->Destroy();
	delete g_vm;
	g_vm = nullptr;
}

+ (void)setButton:(AyhamButton)button pressed:(BOOL)pressed
{
	if(!g_vm) return;
	if(auto pad = static_cast<CPH_Generic*>(g_vm->GetPadHandler()))
	{
		pad->SetButtonState(MapButton(button), pressed);
	}
}

+ (void)setAxis:(AyhamAxis)axis value:(float)value
{
	if(!g_vm) return;
	if(auto pad = static_cast<CPH_Generic*>(g_vm->GetPadHandler()))
	{
		pad->SetAxisState(MapAxis(axis), value);
	}
}

+ (AyhamStats*)sampleStats
{
	auto now = std::chrono::steady_clock::now();
	double seconds = std::chrono::duration<double>(now - g_lastSample).count();
	g_lastSample = now;
	auto stats = [AyhamStats new];
	if(seconds <= 0.0) return stats;
	uint32_t render = g_renderFrames.exchange(0);
	uint32_t emu = g_emuFrames.exchange(0);
	uint64_t dc = g_drawCalls.exchange(0);
	stats.renderFPS = render / seconds;
	stats.emulatedFPS = emu / seconds;
	stats.emulationSpeedPercent = (stats.emulatedFPS / kNominalNtscHz) * 100.0;
	stats.drawCallsPerFrame = render ? (NSInteger)(dc / render) : 0;
	return stats;
}

#pragma mark Save states

+ (BOOL)hasStateForGamePath:(NSString*)path slot:(NSInteger)slot
{
	return [[NSFileManager defaultManager] fileExistsAtPath:ToNS(StatePath(path, slot).string())];
}

+ (void)saveStateForGamePath:(NSString*)path slot:(NSInteger)slot completion:(void (^)(BOOL))completion
{
	if(!g_vm) { completion(NO); return; }
	auto future = std::make_shared<std::future<bool>>(g_vm->SaveState(StatePath(path, slot)));
	dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
		bool ok = future->get();
		dispatch_async(dispatch_get_main_queue(), ^{ completion(ok); });
	});
}

+ (void)loadStateForGamePath:(NSString*)path slot:(NSInteger)slot completion:(void (^)(BOOL))completion
{
	if(!g_vm || ![self hasStateForGamePath:path slot:slot]) { completion(NO); return; }
	auto future = std::make_shared<std::future<bool>>(g_vm->LoadState(StatePath(path, slot)));
	dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
		bool ok = future->get();
		dispatch_async(dispatch_get_main_queue(), ^{ completion(ok); });
	});
}

#pragma mark Preferences

+ (NSInteger)integerForKey:(NSString*)key { return CAppConfig::GetInstance().GetPreferenceInteger(key.UTF8String); }
+ (void)setInteger:(NSInteger)value forKey:(NSString*)key { CAppConfig::GetInstance().SetPreferenceInteger(key.UTF8String, (int)value); }
+ (BOOL)boolForKey:(NSString*)key { return CAppConfig::GetInstance().GetPreferenceBoolean(key.UTF8String); }
+ (void)setBool:(BOOL)value forKey:(NSString*)key { CAppConfig::GetInstance().SetPreferenceBoolean(key.UTF8String, value); }
+ (void)savePreferences { CAppConfig::GetInstance().Save(); }

+ (BOOL)vulkanAvailable
{
#ifdef HAS_GSH_VULKAN
	return YES;
#else
	return NO;
#endif
}

@end
