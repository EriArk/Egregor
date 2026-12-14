# SPDX-License-Identifier: GPL-3.0-or-later
cmake_minimum_required(VERSION 3.24)
project(Egregore LANGUAGES CXX)
set(CMAKE_CXX_STANDARD 20)
set(CMAKE_AUTOMOC ON)
find_package(Qt6 6.4 REQUIRED COMPONENTS Core Gui Qml Network Concurrent)
find_package(Qt6Keychain REQUIRED)
find_package(OpenSSL 3 REQUIRED COMPONENTS Crypto)
get_filename_component(repo "${CMAKE_CURRENT_SOURCE_DIR}/../.." ABSOLUTE)
set(src "${repo}/src")
add_executable(egregore main.cpp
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
target_include_directories(egregore PRIVATE ${src})
target_link_libraries(egregore PRIVATE Qt6::Gui Qt6::Qml Qt6::Network Qt6::Concurrent Qt6Keychain::Qt6Keychain OpenSSL::Crypto)
qt_add_resources(egregore skin PREFIX "/avatar-sdk" BASE ${repo}/sdk/qt FILES
    ${repo}/sdk/qt/humanoid-v1.bin ${repo}/sdk/qt/shoulders-v1.bin)
add_executable(egregore_avatar_pack ${repo}/tools/AvatarPack.cpp)
target_link_libraries(egregore_avatar_pack PRIVATE Qt6::Core OpenSSL::Crypto)
