#include "desktop_shell.h"

#include "resource.h"

namespace {

constexpr UINT kTrayIconId = 1;
constexpr UINT kWmTrayCallback = WM_APP + 41;
constexpr UINT kWmDeferredHide = WM_APP + 42;
constexpr UINT_PTR kCmdTrayShow = 5001;
constexpr UINT_PTR kCmdTrayQuit = 5002;

constexpr const wchar_t kStartupRunKey[] =
    L"Software\\Microsoft\\Windows\\CurrentVersion\\Run";
constexpr const wchar_t kStartupValueName[] = L"CNTDesktop";
constexpr const wchar_t kLegacyStartupValueName[] = L"YPTDesktop";

std::wstring Utf8ToWideStr(const std::string& s) {
  if (s.empty()) return std::wstring();
  int n = MultiByteToWideChar(CP_UTF8, 0, s.data(),
                              static_cast<int>(s.size()), nullptr, 0);
  if (n <= 0) return std::wstring();
  std::wstring w(static_cast<size_t>(n), 0);
  MultiByteToWideChar(CP_UTF8, 0, s.data(), static_cast<int>(s.size()),
                      w.data(), n);
  return w;
}

std::string LookupStringArg(const flutter::EncodableMap* args,
                            const char* key) {
  if (args == nullptr) return std::string();
  auto it = args->find(flutter::EncodableValue(key));
  if (it == args->end()) return std::string();
  if (const auto* s = std::get_if<std::string>(&it->second)) return *s;
  return std::string();
}

bool LookupBoolArg(const flutter::EncodableMap* args, const char* key,
                   bool fallback) {
  if (args == nullptr) return fallback;
  auto it = args->find(flutter::EncodableValue(key));
  if (it == args->end()) return fallback;
  if (const auto* b = std::get_if<bool>(&it->second)) return *b;
  return fallback;
}

}  // namespace

DesktopShell::DesktopShell() {
  wm_taskbar_created_ = RegisterWindowMessageW(L"TaskbarCreated");
  wm_show_existing_ = RegisterWindowMessageW(L"CNT_DESKTOP_SHOW_EXISTING");
  wm_quit_existing_ = RegisterWindowMessageW(L"CNT_DESKTOP_QUIT_EXISTING");
}

DesktopShell::~DesktopShell() { Detach(); }

void DesktopShell::Attach(HWND hwnd, flutter::FlutterEngine* engine,
                          bool start_hidden) {
  hwnd_ = hwnd;
  start_hidden_ = start_hidden;
  icon_ = LoadIconW(GetModuleHandleW(nullptr), MAKEINTRESOURCEW(IDI_APP_ICON));
  EnsureTrayIcon();

  channel_ = std::make_shared<flutter::MethodChannel<flutter::EncodableValue>>(
      engine->messenger(), "ypt/desktop_shell",
      &flutter::StandardMethodCodec::GetInstance());

  channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        const auto* args =
            std::get_if<flutter::EncodableMap>(call.arguments());
        const std::string& method = call.method_name();

        if (method == "getSettings") {
          flutter::EncodableMap out;
          out[flutter::EncodableValue("backgroundTray")] =
              flutter::EncodableValue(background_tray_enabled_);
          out[flutter::EncodableValue("launchAtStartup")] =
              flutter::EncodableValue(IsStartupEnabled());
          result->Success(flutter::EncodableValue(out));
          return;
        }
        if (method == "setBackgroundTray") {
          background_tray_enabled_ =
              LookupBoolArg(args, "enabled", background_tray_enabled_);
          result->Success(flutter::EncodableValue(background_tray_enabled_));
          return;
        }
        if (method == "setLaunchAtStartup") {
          bool enabled = LookupBoolArg(args, "enabled", false);
          bool ok = SetStartupEnabled(enabled);
          result->Success(flutter::EncodableValue(ok && IsStartupEnabled()));
          return;
        }
        if (method == "updateTrayLabels") {
          std::string tip = LookupStringArg(args, "tooltip");
          std::string show = LookupStringArg(args, "showLabel");
          std::string quit = LookupStringArg(args, "quitLabel");
          if (!show.empty()) show_label_ = Utf8ToWideStr(show);
          if (!quit.empty()) quit_label_ = Utf8ToWideStr(quit);
          if (!tip.empty()) UpdateTrayTooltip(Utf8ToWideStr(tip));
          result->Success(flutter::EncodableValue(true));
          return;
        }
        if (method == "showNotification") {
          std::wstring title = Utf8ToWideStr(LookupStringArg(args, "title"));
          std::wstring body = Utf8ToWideStr(LookupStringArg(args, "body"));
          ShowBalloonNotification(title, body);
          result->Success(flutter::EncodableValue(true));
          return;
        }
        if (method == "showWindow") {
          RestoreWindow();
          result->Success(flutter::EncodableValue(true));
          return;
        }
        if (method == "quitApp") {
          result->Success(flutter::EncodableValue(true));
          QuitApplication();
          return;
        }
        result->NotImplemented();
      });
}

void DesktopShell::Detach() {
  if (channel_) {
    channel_->SetMethodCallHandler(nullptr);
    channel_.reset();
  }
  RemoveTrayIcon();
  hwnd_ = nullptr;
}

void DesktopShell::EnsureTrayIcon() {
  if (hwnd_ == nullptr) return;
  NOTIFYICONDATAW nid = {};
  nid.cbSize = sizeof(NOTIFYICONDATAW);
  nid.hWnd = hwnd_;
  nid.uID = kTrayIconId;
  nid.uFlags = NIF_MESSAGE | NIF_ICON | NIF_TIP;
  nid.uCallbackMessage = kWmTrayCallback;
  nid.hIcon = icon_ != nullptr ? icon_ : LoadIconW(nullptr, IDI_APPLICATION);
  wcsncpy_s(nid.szTip, ARRAYSIZE(nid.szTip), tooltip_.c_str(), _TRUNCATE);

  if (tray_added_) {
    Shell_NotifyIconW(NIM_MODIFY, &nid);
  } else {
    tray_added_ = Shell_NotifyIconW(NIM_ADD, &nid) == TRUE;
  }
}

void DesktopShell::RemoveTrayIcon() {
  if (!tray_added_ || hwnd_ == nullptr) return;
  NOTIFYICONDATAW nid = {};
  nid.cbSize = sizeof(NOTIFYICONDATAW);
  nid.hWnd = hwnd_;
  nid.uID = kTrayIconId;
  Shell_NotifyIconW(NIM_DELETE, &nid);
  tray_added_ = false;
}

void DesktopShell::UpdateTrayTooltip(const std::wstring& tooltip) {
  tooltip_ = tooltip;
  if (!tray_added_ || hwnd_ == nullptr) return;
  NOTIFYICONDATAW nid = {};
  nid.cbSize = sizeof(NOTIFYICONDATAW);
  nid.hWnd = hwnd_;
  nid.uID = kTrayIconId;
  nid.uFlags = NIF_TIP;
  wcsncpy_s(nid.szTip, ARRAYSIZE(nid.szTip), tooltip_.c_str(), _TRUNCATE);
  Shell_NotifyIconW(NIM_MODIFY, &nid);
}

void DesktopShell::ShowBalloonNotification(const std::wstring& title,
                                           const std::wstring& body) {
  if (hwnd_ == nullptr || body.empty()) return;
  if (!tray_added_) EnsureTrayIcon();
  NOTIFYICONDATAW nid = {};
  nid.cbSize = sizeof(NOTIFYICONDATAW);
  nid.hWnd = hwnd_;
  nid.uID = kTrayIconId;
  nid.uFlags = NIF_INFO;
  nid.dwInfoFlags = NIIF_INFO;
  const std::wstring& effective_title =
      title.empty() ? tooltip_ : title;
  wcsncpy_s(nid.szInfoTitle, ARRAYSIZE(nid.szInfoTitle),
            effective_title.c_str(), _TRUNCATE);
  wcsncpy_s(nid.szInfo, ARRAYSIZE(nid.szInfo), body.c_str(), _TRUNCATE);
  Shell_NotifyIconW(NIM_MODIFY, &nid);
}

void DesktopShell::RestoreWindow() {
  if (hwnd_ == nullptr) return;
  ShowWindow(hwnd_, SW_SHOW);
  if (IsIconic(hwnd_)) {
    ShowWindow(hwnd_, SW_RESTORE);
  }
  SetForegroundWindow(hwnd_);
}

void DesktopShell::QuitApplication() {
  allow_exit_ = true;
  RemoveTrayIcon();
  if (hwnd_ != nullptr) {
    DestroyWindow(hwnd_);
  }
}

void DesktopShell::ShowTrayContextMenu() {
  if (hwnd_ == nullptr) return;
  HMENU menu = CreatePopupMenu();
  if (menu == nullptr) return;
  AppendMenuW(menu, MF_STRING, kCmdTrayShow, show_label_.c_str());
  AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);
  AppendMenuW(menu, MF_STRING, kCmdTrayQuit, quit_label_.c_str());

  POINT pt = {};
  GetCursorPos(&pt);
  SetForegroundWindow(hwnd_);
  UINT cmd = TrackPopupMenu(menu, TPM_RIGHTBUTTON | TPM_RETURNCMD, pt.x, pt.y,
                            0, hwnd_, nullptr);
  PostMessageW(hwnd_, WM_NULL, 0, 0);
  DestroyMenu(menu);

  if (cmd == kCmdTrayShow) {
    RestoreWindow();
  } else if (cmd == kCmdTrayQuit) {
    QuitApplication();
  }
}

std::optional<LRESULT> DesktopShell::HandleWindowMessage(
    HWND hwnd, UINT message, WPARAM wparam, LPARAM lparam) noexcept {
  if (wm_taskbar_created_ != 0 && message == wm_taskbar_created_) {
    tray_added_ = false;
    EnsureTrayIcon();
    return 0;
  }
  if (wm_show_existing_ != 0 && message == wm_show_existing_) {
    RestoreWindow();
    return 0;
  }
  if (wm_quit_existing_ != 0 && message == wm_quit_existing_) {
    QuitApplication();
    return 0;
  }

  switch (message) {
    case WM_QUERYENDSESSION:
      allow_exit_ = true;
      return TRUE;

    case WM_ENDSESSION:
      if (wparam != FALSE) {
        allow_exit_ = true;
        RemoveTrayIcon();
      }
      break;

    case WM_CLOSE:
      if (background_tray_enabled_ && !allow_exit_) {
        EnsureTrayIcon();
        ShowWindow(hwnd, SW_HIDE);
        return 0;
      }
      RemoveTrayIcon();
      break;

    case WM_SIZE:
      if (wparam == SIZE_MINIMIZED && background_tray_enabled_ &&
          !allow_exit_) {
        EnsureTrayIcon();
        PostMessageW(hwnd, kWmDeferredHide, 0, 0);
      }
      break;

    case kWmDeferredHide:
      if (background_tray_enabled_ && !allow_exit_ && IsIconic(hwnd)) {
        ShowWindow(hwnd, SW_HIDE);
      }
      return 0;

    case kWmTrayCallback: {
      const UINT event = LOWORD(lparam);
      if (event == WM_LBUTTONUP || event == WM_LBUTTONDBLCLK) {
        RestoreWindow();
      } else if (event == WM_RBUTTONUP || event == WM_CONTEXTMENU) {
        ShowTrayContextMenu();
      } else if (event == NIN_BALLOONUSERCLICK) {
        RestoreWindow();
        if (channel_) {
          channel_->InvokeMethod("onNotificationClicked", nullptr);
        }
      }
      return 0;
    }
  }
  return std::nullopt;
}

bool DesktopShell::IsStartupEnabled() {
  wchar_t buffer[MAX_PATH * 2] = {};
  DWORD size = sizeof(buffer);
  LSTATUS status =
      RegGetValueW(HKEY_CURRENT_USER, kStartupRunKey, kStartupValueName,
                   RRF_RT_REG_SZ, nullptr, buffer, &size);
  if (status == ERROR_SUCCESS && buffer[0] != L'\0') return true;
  size = sizeof(buffer);
  status = RegGetValueW(HKEY_CURRENT_USER, kStartupRunKey,
                        kLegacyStartupValueName, RRF_RT_REG_SZ, nullptr, buffer,
                        &size);
  return status == ERROR_SUCCESS && buffer[0] != L'\0';
}

bool DesktopShell::SetStartupEnabled(bool enabled) {
  HKEY key = nullptr;
  LSTATUS open_status = RegOpenKeyExW(HKEY_CURRENT_USER, kStartupRunKey, 0,
                                      KEY_SET_VALUE, &key);
  if (open_status != ERROR_SUCCESS || key == nullptr) {
    return false;
  }

  // Always remove legacy startup value name if present.
  RegDeleteValueW(key, kLegacyStartupValueName);

  bool ok = false;
  if (!enabled) {
    LSTATUS del_status = RegDeleteValueW(key, kStartupValueName);
    ok = (del_status == ERROR_SUCCESS || del_status == ERROR_FILE_NOT_FOUND);
  } else {
    wchar_t exe_path[MAX_PATH] = {};
    DWORD len = GetModuleFileNameW(nullptr, exe_path, MAX_PATH);
    if (len > 0 && len < MAX_PATH) {
      std::wstring cmd = L"\"";
      cmd += exe_path;
      cmd += L"\" --minimized";
      const DWORD byte_len =
          static_cast<DWORD>((cmd.size() + 1) * sizeof(wchar_t));
      LSTATUS set_status = RegSetValueExW(
          key, kStartupValueName, 0, REG_SZ,
          reinterpret_cast<const BYTE*>(cmd.c_str()), byte_len);
      ok = (set_status == ERROR_SUCCESS);
    }
  }

  RegCloseKey(key);
  return ok;
}
