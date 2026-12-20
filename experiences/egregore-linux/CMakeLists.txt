# SPDX-License-Identifier: GPL-3.0-or-later
cmake_minimum_required(VERSION 3.24)
project(Egregore LANGUAGES CXX)
set(CMAKE_CXX_STANDARD 20)
set(CMAKE_AUTOMOC ON)
find_package(Qt6 6.4 REQUIRED COMPONENTS Core Gui Widgets Qml Network Concurrent)
find_package(Qt6Keychain REQUIRED)
find_package(OpenSSL 3 REQUIRED COMPONENTS Crypto)
get_filename_component(repo "${CMAKE_CURRENT_SOURCE_DIR}/../.." ABSOLUTE)
set(src "${repo}/src")
set(bridge_sources
    ${src}/core/repository/MockTrainerRepository.cpp
    ${src}/core/input/TextEntryController.cpp
    ${src}/features/device/ControlsDashboard.cpp
    ${src}/platform/sdk/PlatformHost.cpp ${src}/platform/sdk/SdkNetworkPort.h
    ${src}/platform/storage/EncryptedCredentials.cpp ${src}/platform/storage/KeychainRequest.cpp
    ${src}/features/trainer/TrainerController.cpp ${src}/features/trainer/OutfitController.cpp
    ${src}/features/trainer/AvatarAssets.cpp ${src}/features/trainer/AvatarWearables.cpp
    ${src}/features/accounts/BackendAccount.cpp ${src}/features/accounts/BackendAutomatic.cpp
    ${src}/features/accounts/BackendCommerce.cpp ${src}/features/accounts/BackendOutfits.cpp
    ${src}/features/accounts/BackendBazaar.cpp ${src}/features/accounts/BackendPrizes.cpp
    ${src}/features/accounts/MarketCheckout.cpp)
set(bridge_libs Qt6::Widgets Qt6::Gui Qt6::Qml Qt6::Network Qt6::Concurrent Qt6Keychain::Qt6Keychain OpenSSL::Crypto)
add_executable(egregore main.cpp ${bridge_sources})
target_include_directories(egregore PRIVATE ${src})
target_link_libraries(egregore PRIVATE ${bridge_libs})
if(CMAKE_SYSTEM_NAME STREQUAL "Linux")
    # Godot deliberately runs without LD_LIBRARY_PATH. Its optional speech
    # child uses the same bundled QtKeychain as the desktop host.
    set_target_properties(egregore PROPERTIES BUILD_RPATH "$ORIGIN/lib" INSTALL_RPATH "$ORIGIN/lib")
endif()
if(BUILD_TESTING)
    enable_testing()
    add_executable(egregore_offline_test tests/offline_pilot.cpp ${bridge_sources})
    target_include_directories(egregore_offline_test PRIVATE ${src})
    target_link_libraries(egregore_offline_test PRIVATE ${bridge_libs})
    add_test(NAME offline_pilot COMMAND egregore_offline_test)
endif()
qt_add_resources(egregore skin PREFIX "/avatar-sdk" BASE ${repo}/sdk/qt FILES
    ${repo}/sdk/qt/humanoid-v1.bin ${repo}/sdk/qt/shoulders-v1.bin)
add_executable(egregore_avatar_pack ${repo}/tools/AvatarPack.cpp)
target_link_libraries(egregore_avatar_pack PRIVATE Qt6::Core OpenSSL::Crypto)
file(STRINGS updates/build.txt egregore_build LIMIT_COUNT 1)
set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS updates/build.txt)
add_executable(egregore-launcher updates/launcher.cpp)
target_compile_definitions(egregore-launcher PRIVATE EGREGORE_BUILD=${egregore_build})
target_link_libraries(egregore-launcher PRIVATE Qt6::Widgets Qt6::Network OpenSSL::Crypto)
if(WIN32)
    target_sources(egregore PRIVATE windows/icon.rc)
    target_sources(egregore-launcher PRIVATE windows/icon.rc)
    set_target_properties(egregore egregore-launcher PROPERTIES WIN32_EXECUTABLE TRUE)
endif()
