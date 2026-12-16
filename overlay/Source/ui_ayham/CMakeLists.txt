cmake_minimum_required(VERSION 3.18)

set(CMAKE_MODULE_PATH
	${CMAKE_CURRENT_SOURCE_DIR}/../../deps/Dependencies/cmake-modules
	${CMAKE_MODULE_PATH}
)
include(Header)

project(AyhamPS2UI LANGUAGES C Swift)

# Ayham PS2 front-end. Lives in Source/ui_ayham of the Play! tree (copied there by scripts/apply_overlay.sh)
# and replaces Play!'s UIKit front-end (Source/ui_ios) while re-using its renderer glue files.
set(PLAY_UI_IOS ${CMAKE_CURRENT_SOURCE_DIR}/../ui_ios)

# ---- Optional Vulkan (MoltenVK) renderer; OpenGL ES is always available -------------------------
set(USE_GSH_VULKAN OFF)
find_package(Vulkan)
if(Vulkan_FOUND)
	set(USE_GSH_VULKAN ON)
	message("Ayham PS2: building with Vulkan (MoltenVK) support.")
else()
	message("Ayham PS2: building WITHOUT Vulkan; OpenGL ES renderer only.")
endif()

if(NOT TARGET PlayCore)
	add_subdirectory(${CMAKE_CURRENT_SOURCE_DIR}/../ ${CMAKE_CURRENT_BINARY_DIR}/Source)
endif()
list(APPEND UI_PROJECT_LIBS PlayCore)

if(NOT TARGET gsh_opengl)
	add_subdirectory(${CMAKE_CURRENT_SOURCE_DIR}/../gs/GSH_OpenGL ${CMAKE_CURRENT_BINARY_DIR}/gs/GSH_OpenGL)
endif()
list(INSERT UI_PROJECT_LIBS 0 gsh_opengl)

if(USE_GSH_VULKAN)
	if(NOT TARGET gsh_vulkan)
		add_subdirectory(${CMAKE_CURRENT_SOURCE_DIR}/../gs/GSH_Vulkan ${CMAKE_CURRENT_BINARY_DIR}/gs/GSH_Vulkan)
	endif()
	list(INSERT UI_PROJECT_LIBS 0 gsh_vulkan)
	list(APPEND UI_DEFINITIONS HAS_GSH_VULKAN=1)
endif()

if(NOT TARGET sh_openal)
	add_subdirectory(${CMAKE_CURRENT_SOURCE_DIR}/../sound/SH_OpenAL ${CMAKE_CURRENT_BINARY_DIR}/SH_OpenAL)
endif()
list(APPEND UI_PROJECT_LIBS sh_openal)

if(NOT TARGET ui_shared)
	add_subdirectory(${CMAKE_CURRENT_SOURCE_DIR}/../ui_shared ${CMAKE_CURRENT_BINARY_DIR}/ui_shared)
endif()
list(APPEND UI_PROJECT_LIBS ui_shared)

find_library(UIKIT_LIBRARY NAMES UIKit)
find_library(COREGRAPHICS_LIBRARY NAMES CoreGraphics)
find_library(GAMECONTROLLER_LIBRARY NAMES GameController)
find_library(QUARTZCORE_LIBRARY NAMES QuartzCore)
find_library(IMAGEIO_LIBRARY NAMES ImageIO)
find_library(SWIFTUI_LIBRARY NAMES SwiftUI)
find_library(UNIFORMTYPES_LIBRARY NAMES UniformTypeIdentifiers)

# ---- Sources ----------------------------------------------------------------------------------
set(AYHAM_OBJC_SOURCES
	AyhamEngine.mm
	AyhamEngine.h
	AyhamBridgingHeader.h
	${PLAY_UI_IOS}/DebuggerSimulator.cpp
	${PLAY_UI_IOS}/GSH_OpenGLiOS.cpp
)
if(USE_GSH_VULKAN)
	list(APPEND AYHAM_OBJC_SOURCES ${PLAY_UI_IOS}/GSH_VulkaniOS.cpp)
endif()

file(GLOB AYHAM_SWIFT_SOURCES ${CMAKE_CURRENT_SOURCE_DIR}/Swift/*.swift)

set(AYHAM_RESOURCES
	${CMAKE_CURRENT_SOURCE_DIR}/Swift/Resources/icon@2x.png
	${CMAKE_CURRENT_SOURCE_DIR}/Swift/Resources/en.lproj/Localizable.strings
	${CMAKE_CURRENT_SOURCE_DIR}/Swift/Resources/ar.lproj/Localizable.strings
	${CMAKE_CURRENT_SOURCE_DIR}/../../GameConfig.xml
)
set_source_files_properties(${CMAKE_CURRENT_SOURCE_DIR}/Swift/Resources/en.lproj/Localizable.strings
	PROPERTIES MACOSX_PACKAGE_LOCATION Resources/en.lproj)
set_source_files_properties(${CMAKE_CURRENT_SOURCE_DIR}/Swift/Resources/ar.lproj/Localizable.strings
	PROPERTIES MACOSX_PACKAGE_LOCATION Resources/ar.lproj)

add_executable(AyhamPS2 MACOSX_BUNDLE ${AYHAM_OBJC_SOURCES} ${AYHAM_SWIFT_SOURCES} ${AYHAM_RESOURCES})

# Same flags Play!'s own iOS target uses for its C++/ObjC++ files.
target_compile_options(AyhamPS2 PRIVATE $<$<NOT:$<COMPILE_LANGUAGE:Swift>>:-x objective-c++ -fobjc-arc>)
target_include_directories(AyhamPS2 PRIVATE ${PLAY_UI_IOS} ${CMAKE_CURRENT_SOURCE_DIR}/../app_shared)

target_link_libraries(AyhamPS2
	${UIKIT_LIBRARY} ${COREGRAPHICS_LIBRARY} ${GAMECONTROLLER_LIBRARY} ${QUARTZCORE_LIBRARY}
	${IMAGEIO_LIBRARY} ${SWIFTUI_LIBRARY} ${UNIFORMTYPES_LIBRARY}
	${UI_PROJECT_LIBS} "-ObjC -lsqlite3 -framework OpenAL")
target_compile_definitions(AyhamPS2 PRIVATE ${UI_DEFINITIONS})

string(TIMESTAMP DATE "%Y-%m-%d")
set_target_properties(AyhamPS2 PROPERTIES
	MACOSX_BUNDLE_INFO_STRING "Ayham PS2"
	MACOSX_BUNDLE_GUI_IDENTIFIER "com.ayham.ps2"
	MACOSX_BUNDLE_BUNDLE_NAME "Ayham PS2"
	MACOSX_BUNDLE_SHORT_VERSION_STRING "1.0"
	MACOSX_BUNDLE_BUNDLE_VERSION ${DATE}
	MACOSX_BUNDLE_INFO_PLIST "${CMAKE_CURRENT_SOURCE_DIR}/Info.plist.in"
	XCODE_ATTRIBUTE_TARGETED_DEVICE_FAMILY "1,2"
	XCODE_ATTRIBUTE_IPHONEOS_DEPLOYMENT_TARGET "16.0"
	XCODE_ATTRIBUTE_SWIFT_VERSION "5.0"
	XCODE_ATTRIBUTE_SWIFT_OBJC_BRIDGING_HEADER "${CMAKE_CURRENT_SOURCE_DIR}/AyhamBridgingHeader.h"
	XCODE_ATTRIBUTE_PRODUCT_BUNDLE_IDENTIFIER "com.ayham.ps2"
	XCODE_ATTRIBUTE_CODE_SIGNING_ALLOWED "NO"
	XCODE_ATTRIBUTE_CODE_SIGNING_REQUIRED "NO"
	XCODE_ATTRIBUTE_ENABLE_BITCODE "NO"
	RESOURCE "${AYHAM_RESOURCES}"
)

if(USE_GSH_VULKAN)
	set_target_properties(AyhamPS2 PROPERTIES
		XCODE_EMBED_FRAMEWORKS "$ENV{VULKAN_SDK}/lib/MoltenVK.xcframework"
		XCODE_EMBED_FRAMEWORKS_CODE_SIGN_ON_COPY TRUE
	)
endif()
