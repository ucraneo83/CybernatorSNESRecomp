cmake_minimum_required(VERSION 3.20)
project(CybernatorSNESRecomp C CXX)

set(CMAKE_C_STANDARD 11)

# Release pin for lobby matching. Release builds stamp the VERSION file so two
# peers can prove they are the same build; everything else stamps "dev".
file(READ "${CMAKE_CURRENT_SOURCE_DIR}/VERSION" _GAME_VER_RAW)
string(STRIP "${_GAME_VER_RAW}" GAME_RELEASE_VERSION)
set(SNESRECOMP_BUILD_VERSION "" CACHE STRING
    "Lobby release pin (empty = Release uses VERSION, else dev)")
if(SNESRECOMP_BUILD_VERSION STREQUAL "")
    get_property(_is_multi GLOBAL PROPERTY GENERATOR_IS_MULTI_CONFIG)
    if(_is_multi)
        set(SNESRECOMP_BUILD_VERSION "$<IF:$<CONFIG:Release>,${GAME_RELEASE_VERSION},dev>")
    elseif(CMAKE_BUILD_TYPE STREQUAL "Release")
        set(SNESRECOMP_BUILD_VERSION "${GAME_RELEASE_VERSION}")
    else()
        set(SNESRECOMP_BUILD_VERSION "dev")
    endif()
endif()

set(SNESRECOMP_ROOT "${CMAKE_SOURCE_DIR}/snesrecomp" CACHE PATH
    "Path to the snesrecomp checkout used by this game")
if(NOT EXISTS "${SNESRECOMP_ROOT}/runner/runner.cmake")
    message(FATAL_ERROR
        "snesrecomp missing at ${SNESRECOMP_ROOT}.\n"
        "Run: bash scripts/framework.sh")
endif()
# Mod packages are part of every project, not an option. The launcher's Mods
# page, the .snesmod loader, the trusted-plugin registry and netplay's mod-set
# gate all hang off this one switch; a build without it cannot exchange mods
# with a peer that has them, and the framework says so at every lobby init.
# Must precede the include: runner.cmake reads it to add the loader sources.
set(SNESRECOMP_ENABLE_MODS ON CACHE BOOL
    "Mod package loader + trusted plugins (required for every title)" FORCE)
# The ROM may be in a zip under any name: rom_zip.h finds it there by its checksum.
file(STRINGS "${CMAKE_SOURCE_DIR}/rom_identity.txt" CYB_ROM_CRC32 REGEX "^expected_crc32")
string(REGEX REPLACE "^expected_crc32[ \t]*=[ \t]*([0-9a-fA-F]+).*$" "\\1" CYB_ROM_CRC32 "${CYB_ROM_CRC32}")
add_compile_definitions(ROM_ZIP_CRC32=0x${CYB_ROM_CRC32}u)
include(${SNESRECOMP_ROOT}/runner/runner.cmake)

set(CYB_SOURCES
    ${SNESRECOMP_RUNNER_SOURCES}
    src/main.c
    src/host_contract.c
    src/game_rtl.c
    src/gen_stubs.c
    src/reduced_flashing.c
    src/quintet_menu.c
    src/god_mode.c
    src/widescreen_view.c
    src/pad_extras.c
)
# QM_OPEN and QM_SCRIPT in the environment work the menu; scripts/try_options.sh uses them on the packages.
set_source_files_properties(src/quintet_menu.c PROPERTIES COMPILE_DEFINITIONS QM_TEST_HOOKS)
option(CYB_PAD_TEST "Test only: a virtual controller works the game and the menu (scripts/verify_controller.sh)" OFF)
if(CYB_PAD_TEST)
    list(APPEND CYB_SOURCES src/pad_test.c)
    set_source_files_properties(src/main.c src/pad_extras.c PROPERTIES COMPILE_DEFINITIONS CYB_PAD_TEST)
    set_source_files_properties(${SNESRECOMP_ROOT}/runner/src/desktop/host_main.c
        PROPERTIES COMPILE_DEFINITIONS SNESRECOMP_WEAK_PADS)
endif()
if(ANDROID)
    # SDL's activity loads the game as libmain.so (android/, scripts/build_android.sh).
    add_library(CybernatorSNESRecomp SHARED ${CYB_SOURCES} src/android_shell.c src/android_no_codegen.c)
    set_target_properties(CybernatorSNESRecomp PROPERTIES OUTPUT_NAME main)
    target_link_libraries(CybernatorSNESRecomp PRIVATE android log)
    # recomp-ui still calls one SDL2 name here, which SDL3 turns into this marker.
    target_compile_definitions(CybernatorSNESRecomp PRIVATE
        SDL_AndroidGetInternalStoragePath_renamed_SDL_GetAndroidInternalStoragePath=SDL_GetAndroidInternalStoragePath)
else()
    add_executable(CybernatorSNESRecomp ${CYB_SOURCES})
endif()

# ROM identity. rom_identity.txt is the one place the digests live: the build
# turns it into snesrecomp_rom_identity.h (SNESRECOMP_ROM_EXPECTED_SHA256 and
# friends) for src/main.c, and tools/regen.sh and
# the release workflow read the same file. A revision bump is one edit there.
snesrecomp_rom_identity(CybernatorSNESRecomp ${CMAKE_SOURCE_DIR}/rom_identity.txt)

# Generated recompiler output. Not committed: it is derived from a copyrighted
# ROM, so every developer regenerates it locally from their own copy -- and a
# release does not ship it either. With -DSNESRECOMP_SETUP_HOST=ON and an empty
# src/gen/, this builds the SETUP HOST instead: the same executable minus the
# recompiled code, whose only path is the launcher's Generate & rebuild wizard.
# That is what release zips contain; the player's machine produces the
# playable binary from their own ROM. Without the option an empty src/gen/ is
# still a hard error (the framework owns the message).
snesrecomp_target_generated_code(CybernatorSNESRecomp ${CMAKE_SOURCE_DIR}/src/gen)

# The mod catalog. This names WHERE the packages are; the framework owns the
# layout they are staged into beside the executable, and stages them on every
# build OF THE EXECUTABLE -- including the launcher's own Generate & rebuild on
# a player's machine, which builds only this target and would skip a sibling
# ALL target. mods/preloaded/packages/ holds reviewed, default-disabled
# packages; players install .snesmod archives through the launcher.
# snesrecomp/docs/MOD_PACKAGES.md.
#
# It used to be `snesrecomp_target_stage_dir(... ${CMAKE_SOURCE_DIR}/mods mods)`
# -- the destination spelled per title, which is how three ports in the same
# workspace ended up shipping an empty Mods page and nothing said so. Declaring
# it is now also enforced: a project with packages that never calls this fails
# to configure.
snesrecomp_target_mod_catalog(CybernatorSNESRecomp ${CMAKE_SOURCE_DIR}/mods/preloaded)
# Any other directory the game reads exe-relative (a translations/ table, ...)
# is staged with snesrecomp_target_stage_dir, never with a separate ALL target.

target_include_directories(CybernatorSNESRecomp PRIVATE
    ${SNESRECOMP_RUNNER_INCLUDE_DIRS}
    # common_rtl.c includes "config.h": the desktop key-map / Config contract
    # the framework host supplies (snesrecomp_target_desktop_host below).
    ${SNESRECOMP_ROOT}/runner/src/desktop
    ${CMAKE_SOURCE_DIR}/src
    ${CMAKE_SOURCE_DIR}/recomp
)
target_link_libraries(CybernatorSNESRecomp PRIVATE ${SNESRECOMP_RUNNER_LIBRARIES})
target_compile_definitions(CybernatorSNESRecomp PRIVATE
    SNES_GAME_VERSION="${SNESRECOMP_BUILD_VERSION}"
    SNES_GAME_TITLE="Cybernator"
)
snesrecomp_target_sdl(CybernatorSNESRecomp)

# The desktop host: launcher flow, ROM resolution, config.ini + [KeyMap],
# window + SDL/OpenGL presenters, audio, gamepads, the save-state browser and
# rewind filmstrip, the pacing clock, crash handlers and the post-mortem
# report. src/main.c is the shim that names this title and supplies its
# hooks; the host is the framework's and improves on a submodule pull.
# Add TIER2 once this port reads the interpreter-gap manifest after each run.
snesrecomp_target_desktop_host(CybernatorSNESRecomp)
# rom.cfg (the ROM the wizard set this project up from; git-ignored) is
# staged beside the executable when none is there yet, so the first launch
# opens on that dump rather than asking for one.
snesrecomp_target_rom_cache(CybernatorSNESRecomp)

# Shared Dear ImGui pre-boot launcher (ROM picker, verification, display /
# audio / input settings). Self-contained: it brings its own ImGui, GL link and
# staged assets, and defines RECOMP_LAUNCHER so src/main.c compiles its GUI path.
set(RECOMP_UI_ROOT "${CMAKE_SOURCE_DIR}/recomp-ui" CACHE PATH
    "Root directory of the recomp-ui launcher repo" FORCE)
if(NOT EXISTS "${RECOMP_UI_ROOT}/recomp_ui.cmake")
    message(FATAL_ERROR
        "recomp-ui missing at ${RECOMP_UI_ROOT}.\n"
        "Run: bash scripts/framework.sh")
endif()
include(${RECOMP_UI_ROOT}/recomp_ui.cmake)
# No BOXART: the start window draws a cartridge, with the label in the colour of the theme (patches/recomp-ui-cartridge.patch).
recomp_target_launcher_ui(CybernatorSNESRecomp CONSOLE snes
    BRAND "${CMAKE_SOURCE_DIR}/launcher_assets/img/brand_game.tga"
    THEME "${CMAKE_SOURCE_DIR}/launcher_assets/theme_game.ini")
# The controller drawing without the console's lettering, and no console logo beside the program.
add_custom_command(TARGET CybernatorSNESRecomp POST_BUILD
    COMMAND ${CMAKE_COMMAND} -E copy "${CMAKE_SOURCE_DIR}/launcher_assets/img/pad.tga" "$<TARGET_FILE_DIR:CybernatorSNESRecomp>/assets/img/pad.tga"
    COMMAND ${CMAKE_COMMAND} -E rm -f "$<TARGET_FILE_DIR:CybernatorSNESRecomp>/assets/img/brand_mark.tga")

# Generate & rebuild from inside the launcher: pick ROM -> recompile locally
# -> cmake --build -> relaunch. The implementation is the framework's; this
# project contributes no configuration (snesrecomp_codegen_host_autowire in
# src/main.c). recomp-ui/src is on the include path because the host speaks
# RecompLauncherCGameInfo.
if(NOT ANDROID)
    target_sources(CybernatorSNESRecomp PRIVATE
        ${SNESRECOMP_ROOT}/host/snesrecomp_codegen_host.c)
endif()
target_include_directories(CybernatorSNESRecomp PRIVATE
    ${SNESRECOMP_ROOT}/host
    ${RECOMP_UI_ROOT}/src)

# Netplay is not built into this target.
# No multitap: two seats, one controller per port.
