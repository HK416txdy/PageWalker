#include "flutter_window.h"

#include <optional>
#include <commdlg.h>
#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>
#include <vector>
#include <string>

#include "flutter/generated_plugin_registrant.h"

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
  using Value = flutter::EncodableValue;
  flutter::MethodChannel<Value> channel(flutter_controller_->engine()->messenger(),
      "pagewalker/host", &flutter::StandardMethodCodec::GetInstance());
  channel.SetMethodCallHandler([this](const auto& call, auto result) {
    HWND window = GetHandle();
    if (call.method_name() == "openText") {
      std::vector<wchar_t> path(32768);
      OPENFILENAMEW dialog{};
      dialog.lStructSize = sizeof(dialog);
      dialog.hwndOwner = window;
      dialog.lpstrFilter = L"UTF-8 text (*.txt)\0*.txt\0\0";
      dialog.lpstrFile = path.data();
      dialog.nMaxFile = static_cast<DWORD>(path.size());
      dialog.Flags = OFN_FILEMUSTEXIST | OFN_PATHMUSTEXIST | OFN_NOCHANGEDIR;
      if (!GetOpenFileNameW(&dialog)) {
        result->Success();
        return;
      }
      int count = WideCharToMultiByte(CP_UTF8, 0, path.data(), -1, nullptr, 0, nullptr, nullptr);
      std::string utf8(count, '\0');
      WideCharToMultiByte(CP_UTF8, 0, path.data(), -1, utf8.data(), count, nullptr, nullptr);
      utf8.pop_back();
      result->Success(Value(utf8));
    } else if (call.method_name() == "compact") {
      bool compact = std::get<bool>(*call.arguments());
      if (compact) {
        saved_.length = sizeof(saved_);
        GetWindowPlacement(window, &saved_);
        MONITORINFO info{};
        info.cbSize = sizeof(info);
        GetMonitorInfo(MonitorFromWindow(window, MONITOR_DEFAULTTONEAREST), &info);
        if (IsZoomed(window)) ShowWindow(window, SW_RESTORE);
        const int dpi = static_cast<int>(GetDpiForWindow(window));
        const int width = MulDiv(412, dpi, 96);
        const int height = MulDiv(364, dpi, 96);
        SetWindowPos(window, HWND_TOPMOST, info.rcWork.right - width - 16,
            info.rcWork.bottom - height - 16, width, height, SWP_NOACTIVATE);
      } else {
        SetWindowPos(window, HWND_NOTOPMOST, 0, 0, 0, 0, SWP_NOSIZE | SWP_NOMOVE);
        if (saved_.length) SetWindowPlacement(window, &saved_);
      }
      result->Success();
    } else {
      result->NotImplemented();
    }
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
