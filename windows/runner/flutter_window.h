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
  struct AlarmJob {
    std::wstring wide_path;
    int repeat = 1;
    bool fallback_beep = true;
    uint64_t generation = 0;
  };

  void RegisterAlertsChannel();
  void QueueAlarmPlayback(const std::wstring& wide_path, int repeat,
                          bool fallback_beep);
  void RequestStopAlarm();
  void ShutdownAlarmWorker();
  void AlarmWorkerLoop(HWND hwnd);
  void StopTaskbarFlash(HWND hwnd) noexcept;

  // The project to run.
  flutter::DartProject project_;

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;

  // Native Windows sound & taskbar-flash channel.
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
      alerts_channel_;

  // Single lazy worker thread and non-blocking cancellation state.
  std::mutex alarm_mutex_;
  std::condition_variable alarm_cv_;
  AlarmJob pending_job_;
  bool has_pending_job_ = false;
  bool alarm_stop_requested_ = false;
  bool worker_shutdown_ = false;
  std::atomic<uint64_t> alarm_gen_{0};
  std::atomic<bool> is_playing_sound_{false};
  std::atomic<bool> is_flashing_{false};
  std::thread alarm_thread_;
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
