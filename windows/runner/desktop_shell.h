#ifndef RUNNER_DESKTOP_SHELL_H_
#define RUNNER_DESKTOP_SHELL_H_

#include <flutter/flutter_engine.h>
#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>
#include <shellapi.h>
#include <windows.h>

#include <memory>
#include <optional>
#include <string>

class DesktopShell {
 public:
  DesktopShell();
  ~DesktopShell();

  void Attach(HWND hwnd, flutter::FlutterEngine* engine, bool start_hidden);
  void Detach();

  bool ShouldStartHidden() const { return start_hidden_; }

  std::optional<LRESULT> HandleWindowMessage(HWND hwnd, UINT message,
                                             WPARAM wparam,
                                             LPARAM lparam) noexcept;

  void RestoreWindow();
  void QuitApplication();

 private:
  void EnsureTrayIcon();
  void RemoveTrayIcon();
  void UpdateTrayTooltip(const std::wstring& tooltip);
  void ShowBalloonNotification(const std::wstring& title,
                               const std::wstring& body);
  void ShowTrayContextMenu();

  static bool IsStartupEnabled();
  static bool SetStartupEnabled(bool enabled);

  HWND hwnd_ = nullptr;
  HICON icon_ = nullptr;
  bool tray_added_ = false;
  bool background_tray_enabled_ = true;
  bool allow_exit_ = false;
  bool start_hidden_ = false;
  UINT wm_taskbar_created_ = 0;
  UINT wm_show_existing_ = 0;
  UINT wm_quit_existing_ = 0;

  std::wstring tooltip_ = L"CNT";
  std::wstring show_label_ = L"Open CNT";
  std::wstring quit_label_ = L"Quit";

  std::shared_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
};

#endif  // RUNNER_DESKTOP_SHELL_H_
