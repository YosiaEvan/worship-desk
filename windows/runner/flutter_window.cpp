#include "flutter_window.h"

#include <memory>
#include <mutex>
#include <optional>
#include <unordered_map>
#include <variant>
#include <vector>
#include <windows.h>

#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>
#include "flutter/generated_plugin_registrant.h"
#include "desktop_multi_window/desktop_multi_window_plugin.h"

namespace {

struct WindowFullscreenState {
  LONG_PTR style = 0;
  LONG_PTR ex_style = 0;
  WINDOWPLACEMENT placement{};
  bool is_fullscreen = false;
};

std::unordered_map<HWND, WindowFullscreenState> g_window_states;
std::mutex g_window_states_mutex;
std::vector<std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>>
    g_window_channels;
std::mutex g_window_channels_mutex;

void RegisterWindowControlChannel(flutter::FlutterEngine* engine, HWND window) {
  if (engine == nullptr || window == nullptr) return;
  auto channel = std::make_unique<
      flutter::MethodChannel<flutter::EncodableValue>>(
      engine->messenger(), "worshipdesk/window",
      &flutter::StandardMethodCodec::GetInstance());
  channel->SetMethodCallHandler(
      [window](const flutter::MethodCall<flutter::EncodableValue>& call,
               std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                   result) {
        std::lock_guard<std::mutex> lock(g_window_states_mutex);
        auto& state = g_window_states[window];
        bool enter_fullscreen = state.is_fullscreen;
        if (call.method_name() == "toggleFullscreen") {
          enter_fullscreen = !state.is_fullscreen;
        } else if (call.method_name() == "setFullscreen") {
          const auto* value = std::get_if<bool>(call.arguments());
          if (value == nullptr) {
            result->Error("invalid_argument", "setFullscreen expects bool");
            return;
          }
          enter_fullscreen = *value;
        } else {
          result->NotImplemented();
          return;
        }

        if (enter_fullscreen && !state.is_fullscreen) {
          state.placement.length = sizeof(WINDOWPLACEMENT);
          GetWindowPlacement(window, &state.placement);
          state.style = GetWindowLongPtr(window, GWL_STYLE);
          state.ex_style = GetWindowLongPtr(window, GWL_EXSTYLE);
          const HMONITOR monitor =
              MonitorFromWindow(window, MONITOR_DEFAULTTONEAREST);
          MONITORINFO monitor_info{};
          monitor_info.cbSize = sizeof(MONITORINFO);
          if (GetMonitorInfo(monitor, &monitor_info)) {
            SetWindowLongPtr(window, GWL_STYLE,
                             (state.style & ~WS_OVERLAPPEDWINDOW) | WS_POPUP);
            SetWindowPos(window, HWND_TOP, monitor_info.rcMonitor.left,
                         monitor_info.rcMonitor.top,
                         monitor_info.rcMonitor.right -
                             monitor_info.rcMonitor.left,
                         monitor_info.rcMonitor.bottom -
                             monitor_info.rcMonitor.top,
                         SWP_FRAMECHANGED | SWP_NOOWNERZORDER);
            state.is_fullscreen = true;
          }
        } else if (!enter_fullscreen && state.is_fullscreen) {
          SetWindowLongPtr(window, GWL_STYLE, state.style);
          SetWindowLongPtr(window, GWL_EXSTYLE, state.ex_style);
          SetWindowPlacement(window, &state.placement);
          SetWindowPos(window, nullptr, 0, 0, 0, 0,
                       SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE |
                           SWP_FRAMECHANGED);
          state.is_fullscreen = false;
        }
        result->Success(flutter::EncodableValue(state.is_fullscreen));
      });
  std::lock_guard<std::mutex> lock(g_window_channels_mutex);
  g_window_channels.push_back(std::move(channel));
}

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  RegisterWindowControlChannel(flutter_controller_->engine(), GetHandle());
  DesktopMultiWindowSetWindowCreatedCallback([](void* controller) {
    auto* view_controller =
        reinterpret_cast<flutter::FlutterViewController*>(controller);
    RegisterPlugins(view_controller->engine());
    const HWND top_level =
        GetAncestor(view_controller->view()->GetNativeWindow(), GA_ROOT);
    RegisterWindowControlChannel(view_controller->engine(), top_level);
  });
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
