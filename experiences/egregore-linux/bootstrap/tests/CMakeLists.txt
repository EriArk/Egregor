# SPDX-License-Identifier: GPL-3.0-or-later
# Standalone tests for the shipping engine. This target is never installed.
cmake_minimum_required(VERSION 3.20)
project(EgregoreBootstrapVerification LANGUAGES CXX)
find_package(Qt6 6.4 REQUIRED COMPONENTS Core Network)
find_package(OpenSSL 3 REQUIRED COMPONENTS Crypto)
add_executable(egregore_engine_probe probe.cpp ../engine.cpp ../engine.h)
target_compile_features(egregore_engine_probe PRIVATE cxx_std_20)
target_compile_definitions(egregore_engine_probe PRIVATE EGREGORE_ENGINE_TEST)
target_link_libraries(egregore_engine_probe PRIVATE Qt6::Core Qt6::Network OpenSSL::Crypto)
if(CMAKE_SYSTEM_NAME STREQUAL "Linux" AND NOT CMAKE_CROSSCOMPILING)
    enable_testing()
    find_package(Python3 3.11 REQUIRED COMPONENTS Interpreter)
    add_test(NAME bootstrap_pack COMMAND "${Python3_EXECUTABLE}" -B
        "${CMAKE_CURRENT_SOURCE_DIR}/test_pack.py")
    add_test(NAME bootstrap_https COMMAND "${Python3_EXECUTABLE}" -B
        "${CMAKE_CURRENT_SOURCE_DIR}/integration.py" "$<TARGET_FILE:egregore_engine_probe>")
    add_executable(egregore_armada_probe probe.cpp ../engine.cpp ../engine.h)
    target_compile_features(egregore_armada_probe PRIVATE cxx_std_20)
    target_compile_definitions(egregore_armada_probe PRIVATE EGREGORE_ENGINE_TEST EGREGORE_TEST_ARMADA)
    target_link_libraries(egregore_armada_probe PRIVATE Qt6::Core Qt6::Network OpenSSL::Crypto)
    add_test(NAME armada_https COMMAND "${Python3_EXECUTABLE}" -B
        "${CMAKE_CURRENT_SOURCE_DIR}/integration.py" "$<TARGET_FILE:egregore_armada_probe>" --armada)
    add_test(NAME armada_setup COMMAND "${Python3_EXECUTABLE}" -B
        "${CMAKE_CURRENT_SOURCE_DIR}/armada_setup.py")
    set_tests_properties(bootstrap_pack bootstrap_https armada_https armada_setup PROPERTIES TIMEOUT 240)
endif()
