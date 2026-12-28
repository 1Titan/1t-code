#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include "flutter_window.h"
#include "utils.h"

namespace {

// 窗口标题与初始/最小尺寸（逻辑像素，按窗口 DPI 折算）。
constexpr wchar_t kWindowTitle[] = L"1t-code";
constexpr unsigned int kDefaultWidth = 1280;
constexpr unsigned int kDefaultHeight = 860;
constexpr unsigned int kMinWidth = 960;
constexpr unsigned int kMinHeight = 640;

WNDPROC g_original_window_proc = nullptr;

// 把逻辑像素按窗口 DPI 折算为物理像素。
LONG ScaleForWindow(HWND window, unsigned int value) {
  UINT dpi = 96;
  if (window != nullptr) {
    const UINT window_dpi = GetDpiForWindow(window);
    if (window_dpi != 0) {
      dpi = window_dpi;
    }
  }
  return MulDiv(static_cast<int>(value), static_cast<int>(dpi), 96);
}

// 子类化窗口过程以限制最小尺寸；其余消息交回原窗口过程。
LRESULT CALLBACK MinSizeWindowProc(HWND window,
                                   UINT message,
                                   WPARAM wparam,
                                   LPARAM lparam) {
  if (message == WM_GETMINMAXINFO) {
    auto* info = reinterpret_cast<MINMAXINFO*>(lparam);
    info->ptMinTrackSize.x = ScaleForWindow(window, kMinWidth);
    info->ptMinTrackSize.y = ScaleForWindow(window, kMinHeight);
    return 0;
  }
  if (g_original_window_proc != nullptr) {
    return CallWindowProc(g_original_window_proc, window, message, wparam,
                          lparam);
  }
  return DefWindowProc(window, message, wparam, lparam);
}

}  // namespace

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

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(kDefaultWidth, kDefaultHeight);
  if (!window.Create(kWindowTitle, origin, size)) {
    return EXIT_FAILURE;
  }
  if (HWND hwnd = window.GetHandle(); hwnd != nullptr) {
    g_original_window_proc = reinterpret_cast<WNDPROC>(
        SetWindowLongPtr(hwnd, GWLP_WNDPROC,
                         reinterpret_cast<LONG_PTR>(MinSizeWindowProc)));
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
