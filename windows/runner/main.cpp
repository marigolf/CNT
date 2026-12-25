#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include "flutter_window.h"
#include "utils.h"

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  bool start_hidden = false;
  bool quit_existing = false;
  for (const auto& arg : command_line_arguments) {
    if (arg == "--minimized" || arg == "--tray") {
      start_hidden = true;
    } else if (arg == "--quit") {
      quit_existing = true;
    }
  }

  if (quit_existing) {
    HWND existing = ::FindWindowW(L"FLUTTER_RUNNER_WIN32_WINDOW", L"CNT");
    if (existing != nullptr) {
      UINT quit_msg = ::RegisterWindowMessageW(L"CNT_DESKTOP_QUIT_EXISTING");
      if (quit_msg != 0) {
        ::SendMessageTimeoutW(existing, quit_msg, 0, 0, SMTO_ABORTIFHUNG, 3000,
                              nullptr);
      }
    }
    ::CoUninitialize();
    return EXIT_SUCCESS;
  }

  // Single-instance check: if CNT is already running (e.g. in tray),
  // wake the existing window instead of opening a second background copy.
  HANDLE instance_mutex =
      ::CreateMutexW(nullptr, TRUE, L"Local\\CNTDesktopSingleInstanceMutex");
  if (instance_mutex != nullptr && ::GetLastError() == ERROR_ALREADY_EXISTS) {
    HWND existing = ::FindWindowW(L"FLUTTER_RUNNER_WIN32_WINDOW", L"CNT");
    if (existing != nullptr && !start_hidden) {
      UINT wake_msg = ::RegisterWindowMessageW(L"CNT_DESKTOP_SHOW_EXISTING");
      if (wake_msg != 0) {
        ::PostMessageW(existing, wake_msg, 0, 0);
      }
    }
    ::CloseHandle(instance_mutex);
    return EXIT_SUCCESS;
  }

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project, start_hidden);
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(440, 840);
  if (!window.Create(L"CNT", origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  if (instance_mutex != nullptr) {
    ::CloseHandle(instance_mutex);
  }
  ::CoUninitialize();
  return EXIT_SUCCESS;
}
