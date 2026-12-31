#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/encodable_value.h>
#include <flutter/flutter_view_controller.h>
#include <flutter/method_channel.h>

#include <atomic>
#include <condition_variable>
#include <cstdint>
#include <memory>
#include <mutex>
#include <string>
#include <thread>

#include "win32_window.h"

// A window that does nothing but host a Flutter view.
class FlutterWindow : public Win32Window {
 public:
  // Creates a new FlutterWindow hosting a Flutter view running |project|.
  explicit FlutterWindow(const flutter::DartProject& project);
  virtual ~FlutterWindow();

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  void RegisterAlertsChannel();
  void StopAlarmPlayback();
  void StartAlarmPlayback(const std::wstring& wide_path, int repeat,
                          bool fallback_beep);
  void StopTaskbarFlash(HWND hwnd) noexcept;

  // The project to run.
  flutter::DartProject project_;

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;

  // Native Windows sound & taskbar-flash channel.
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
      alerts_channel_;

  // Worker thread and cancellation primitives for alarm playback.
  std::mutex alarm_mutex_;
  std::condition_variable alarm_cv_;
  bool alarm_stop_requested_ = false;
  std::atomic<uint64_t> alarm_gen_{0};
  std::thread alarm_thread_;
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
