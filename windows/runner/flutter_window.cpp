#include "flutter_window.h"

#include <windows.h>
#include <mmsystem.h>

#include <algorithm>
#include <chrono>
#include <cstring>
#include <cwctype>
#include <optional>
#include <string>
#include <utility>
#include <vector>

#include <flutter/standard_method_codec.h>

#include "flutter/generated_plugin_registrant.h"

namespace {

constexpr UINT kWmAlarmFinished = WM_APP + 101;

struct CuratedAlarmSound {
  const wchar_t* file_name;
  const char* display_name;
};

constexpr CuratedAlarmSound kCuratedAlarmSounds[] = {
    {L"Alarm01.wav", "Alarm 01"},
    {L"Alarm02.wav", "Alarm 02"},
    {L"Alarm03.wav", "Alarm 03"},
    {L"Alarm04.wav", "Alarm 04"},
    {L"Alarm05.wav", "Alarm 05"},
    {L"Alarm06.wav", "Alarm 06"},
    {L"Alarm07.wav", "Alarm 07"},
    {L"Alarm08.wav", "Alarm 08"},
    {L"Alarm09.wav", "Alarm 09"},
    {L"Alarm10.wav", "Alarm 10"},
    {L"Ring01.wav", "Ring 01"},
    {L"Ring02.wav", "Ring 02"},
    {L"Ring03.wav", "Ring 03"},
    {L"Ring04.wav", "Ring 04"},
    {L"Ring05.wav", "Ring 05"},
    {L"Ring06.wav", "Ring 06"},
    {L"chimes.wav", "Chimes"},
    {L"tada.wav", "Tada"},
    {L"notify.wav", "Notify"},
};

std::wstring GetWindowsMediaDir() {
  wchar_t dir_buf[MAX_PATH] = {};
  const UINT len = GetWindowsDirectoryW(dir_buf, MAX_PATH);
  if (len == 0 || len >= MAX_PATH) {
    return L"C:\\Windows\\Media\\";
  }
  std::wstring dir(dir_buf, len);
  if (!dir.empty() && dir.back() != L'\\') {
    dir.push_back(L'\\');
  }
  return dir + L"Media\\";
}

std::wstring ToLowerWide(const std::wstring& input) {
  std::wstring out;
  out.reserve(input.size());
  for (wchar_t ch : input) {
    out.push_back(static_cast<wchar_t>(std::towlower(static_cast<wint_t>(ch))));
  }
  return out;
}

bool FileExistsOnDisk(const std::wstring& path) {
  const DWORD attrs = GetFileAttributesW(path.c_str());
  return attrs != INVALID_FILE_ATTRIBUTES &&
         (attrs & FILE_ATTRIBUTE_DIRECTORY) == 0;
}

bool ReadExact(HANDLE file, void* buffer, DWORD length) {
  unsigned char* dst = static_cast<unsigned char*>(buffer);
  DWORD total_read = 0;
  while (total_read < length) {
    DWORD bytes_read = 0;
    if (!ReadFile(file, dst + total_read, length - total_read, &bytes_read,
                  nullptr) ||
        bytes_read == 0) {
      return false;
    }
    total_read += bytes_read;
  }
  return true;
}

uint32_t ReadWavDurationMs(const std::wstring& path) {
  constexpr uint32_t kFallbackDurationMs = 3000U;
  constexpr uint32_t kMinDurationMs = 400U;
  constexpr uint32_t kMaxDurationMs = 15000U;
  constexpr int kMaxChunks = 256;

  HANDLE file = CreateFileW(path.c_str(), GENERIC_READ,
                            FILE_SHARE_READ | FILE_SHARE_WRITE, nullptr,
                            OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, nullptr);
  if (file == INVALID_HANDLE_VALUE) {
    return kFallbackDurationMs;
  }

  LARGE_INTEGER file_size_li{};
  if (!GetFileSizeEx(file, &file_size_li) || file_size_li.QuadPart < 12) {
    CloseHandle(file);
    return kFallbackDurationMs;
  }
  const uint64_t file_size = static_cast<uint64_t>(file_size_li.QuadPart);

  unsigned char riff_header[12] = {};
  if (!ReadExact(file, riff_header, sizeof(riff_header)) ||
      std::memcmp(riff_header, "RIFF", 4) != 0 ||
      std::memcmp(riff_header + 8, "WAVE", 4) != 0) {
    CloseHandle(file);
    return kFallbackDurationMs;
  }

  uint32_t avg_bytes_per_sec = 0;
  uint64_t data_size = 0;
  uint64_t offset = 12;

  for (int chunk_index = 0;
       chunk_index < kMaxChunks && file_size - offset >= 8; ++chunk_index) {
    LARGE_INTEGER seek_pos{};
    seek_pos.QuadPart = static_cast<LONGLONG>(offset);
    if (!SetFilePointerEx(file, seek_pos, nullptr, FILE_BEGIN)) {
      break;
    }

    unsigned char chunk_header[8] = {};
    if (!ReadExact(file, chunk_header, sizeof(chunk_header))) {
      break;
    }

    uint32_t chunk_size = 0;
    std::memcpy(&chunk_size, chunk_header + 4, sizeof(chunk_size));

    const uint64_t payload_offset = offset + 8;
    const uint64_t remaining = file_size - payload_offset;
    const uint64_t safe_chunk_size =
        (std::min)(static_cast<uint64_t>(chunk_size), remaining);

    if (std::memcmp(chunk_header, "fmt ", 4) == 0 && safe_chunk_size >= 12) {
      LARGE_INTEGER fmt_pos{};
      fmt_pos.QuadPart = static_cast<LONGLONG>(payload_offset + 8);
      unsigned char avg_bytes[4] = {};
      if (SetFilePointerEx(file, fmt_pos, nullptr, FILE_BEGIN) &&
          ReadExact(file, avg_bytes, sizeof(avg_bytes))) {
        std::memcpy(&avg_bytes_per_sec, avg_bytes, sizeof(avg_bytes_per_sec));
      }
    } else if (std::memcmp(chunk_header, "data", 4) == 0) {
      data_size = safe_chunk_size;
    }

    if (avg_bytes_per_sec > 0 && data_size > 0) {
      break;
    }

    const uint64_t padded_size = static_cast<uint64_t>(chunk_size) +
                                 (static_cast<uint64_t>(chunk_size) & 1ULL);
    if (padded_size > remaining) {
      break;
    }
    offset = payload_offset + padded_size;
  }

  CloseHandle(file);

  if (avg_bytes_per_sec == 0 || data_size == 0) {
    return kFallbackDurationMs;
  }
  if (data_size > (UINT64_MAX / 1000ULL)) {
    return kMaxDurationMs;
  }
  const uint64_t raw_ms =
      (data_size * 1000ULL) / static_cast<uint64_t>(avg_bytes_per_sec);
  if (raw_ms > kMaxDurationMs) {
    return kMaxDurationMs;
  }
  if (raw_ms < kMinDurationMs) {
    return kMinDurationMs;
  }
  return static_cast<uint32_t>(raw_ms);
}

bool IsValidMediaWavPath(const std::wstring& path) {
  if (path.empty()) {
    return false;
  }
  if (path.find(L"..") != std::wstring::npos ||
      path.find(L'/') != std::wstring::npos) {
    return false;
  }
  const std::wstring lower_path = ToLowerWide(path);
  const std::wstring lower_media_dir = ToLowerWide(GetWindowsMediaDir());
  if (lower_path.size() <= lower_media_dir.size() + 4) {
    return false;
  }
  if (lower_path.compare(0, lower_media_dir.size(), lower_media_dir) != 0) {
    return false;
  }
  const std::wstring ext = L".wav";
  if (lower_path.compare(lower_path.size() - ext.size(), ext.size(), ext) !=
      0) {
    return false;
  }
  return FileExistsOnDisk(path);
}

std::string WideToUtf8(const std::wstring& wide) {
  if (wide.empty()) {
    return {};
  }
  const int size_needed = WideCharToMultiByte(
      CP_UTF8, 0, wide.c_str(), static_cast<int>(wide.size()), nullptr, 0,
      nullptr, nullptr);
  if (size_needed <= 0) {
    return {};
  }
  std::string out(static_cast<size_t>(size_needed), '\0');
  WideCharToMultiByte(CP_UTF8, 0, wide.c_str(), static_cast<int>(wide.size()),
                      out.data(), size_needed, nullptr, nullptr);
  return out;
}

std::wstring Utf8ToWide(const std::string& utf8) {
  if (utf8.empty()) {
    return {};
  }
  const int size_needed = MultiByteToWideChar(
      CP_UTF8, 0, utf8.c_str(), static_cast<int>(utf8.size()), nullptr, 0);
  if (size_needed <= 0) {
    return {};
  }
  std::wstring out(static_cast<size_t>(size_needed), L'\0');
  MultiByteToWideChar(CP_UTF8, 0, utf8.c_str(), static_cast<int>(utf8.size()),
                      out.data(), size_needed);
  return out;
}

flutter::EncodableList ListExistingAlarmSounds() {
  const std::wstring media_dir = GetWindowsMediaDir();
  flutter::EncodableList result;
  for (const auto& entry : kCuratedAlarmSounds) {
    const std::wstring full_path = media_dir + entry.file_name;
    if (FileExistsOnDisk(full_path)) {
      flutter::EncodableMap item;
      item[flutter::EncodableValue("name")] =
          flutter::EncodableValue(std::string(entry.display_name));
      item[flutter::EncodableValue("path")] =
          flutter::EncodableValue(WideToUtf8(full_path));
      result.push_back(flutter::EncodableValue(item));
    }
  }
  return result;
}

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {
  ShutdownAlarmWorker();
}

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
  RegisterAlertsChannel();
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

void FlutterWindow::RegisterAlertsChannel() {
  alerts_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(), "desky/windows_alerts",
          &flutter::StandardMethodCodec::GetInstance());

  alerts_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        const std::string& method = call.method_name();
        if (method == "listAlarmSounds") {
          result->Success(flutter::EncodableValue(ListExistingAlarmSounds()));
          return;
        }
        if (method == "playAlarm") {
          std::wstring wide_path;
          int repeat = 3;
          bool fallback_beep = true;

          if (const auto* args =
                  std::get_if<flutter::EncodableMap>(call.arguments())) {
            const auto path_it = args->find(flutter::EncodableValue("path"));
            if (path_it != args->end()) {
              if (const auto* path_str =
                      std::get_if<std::string>(&path_it->second)) {
                const std::wstring candidate = Utf8ToWide(*path_str);
                if (IsValidMediaWavPath(candidate)) {
                  wide_path = candidate;
                }
              }
            }
            const auto repeat_it =
                args->find(flutter::EncodableValue("repeat"));
            if (repeat_it != args->end()) {
              if (const auto* rep32 = std::get_if<int32_t>(&repeat_it->second)) {
                repeat = *rep32;
              } else if (const auto* rep64 =
                             std::get_if<int64_t>(&repeat_it->second)) {
                repeat = static_cast<int>(*rep64);
              }
            }
            const auto beep_it =
                args->find(flutter::EncodableValue("fallbackBeep"));
            if (beep_it != args->end()) {
              if (const auto* beep_val = std::get_if<bool>(&beep_it->second)) {
                fallback_beep = *beep_val;
              }
            }
          }

          if (repeat < 1) {
            repeat = 1;
          } else if (repeat > 5) {
            repeat = 5;
          }

          QueueAlarmPlayback(wide_path, repeat, fallback_beep);
          result->Success(flutter::EncodableValue(true));
          return;
        }
        if (method == "stopAlarm") {
          RequestStopAlarm();
          result->Success(flutter::EncodableValue(true));
          return;
        }
        if (method == "flashTaskbar") {
          HWND hwnd = GetHandle();
          if (hwnd != nullptr &&
              (GetForegroundWindow() != hwnd || IsIconic(hwnd))) {
            FLASHWINFO fi{};
            fi.cbSize = sizeof(FLASHWINFO);
            fi.hwnd = hwnd;
            fi.dwFlags = FLASHW_ALL | FLASHW_TIMERNOFG;
            fi.uCount = 0;
            fi.dwTimeout = 0;
            FlashWindowEx(&fi);
            is_flashing_.store(true, std::memory_order_release);
          }
          result->Success(flutter::EncodableValue(true));
          return;
        }
        if (method == "stopFlash") {
          StopTaskbarFlash(GetHandle());
          result->Success(flutter::EncodableValue(true));
          return;
        }
        result->NotImplemented();
      });
}

void FlutterWindow::QueueAlarmPlayback(const std::wstring& wide_path,
                                       int repeat, bool fallback_beep) {
  const HWND hwnd = GetHandle();
  {
    std::lock_guard<std::mutex> lock(alarm_mutex_);
    const uint64_t generation =
        alarm_gen_.fetch_add(1, std::memory_order_acq_rel) + 1;
    pending_job_.wide_path = wide_path;
    pending_job_.repeat = repeat;
    pending_job_.fallback_beep = fallback_beep;
    pending_job_.generation = generation;
    has_pending_job_ = true;
    alarm_stop_requested_ = true;
    worker_shutdown_ = false;
    if (!alarm_thread_.joinable()) {
      alarm_thread_ = std::thread(&FlutterWindow::AlarmWorkerLoop, this, hwnd);
    }
  }
  alarm_cv_.notify_all();
}

void FlutterWindow::RequestStopAlarm() {
  {
    std::lock_guard<std::mutex> lock(alarm_mutex_);
    has_pending_job_ = false;
    alarm_stop_requested_ = true;
    alarm_gen_.fetch_add(1, std::memory_order_acq_rel);
  }
  alarm_cv_.notify_all();
}

void FlutterWindow::ShutdownAlarmWorker() {
  if (!alarm_thread_.joinable()) {
    return;
  }
  {
    std::lock_guard<std::mutex> lock(alarm_mutex_);
    worker_shutdown_ = true;
    has_pending_job_ = false;
    alarm_stop_requested_ = true;
    alarm_gen_.fetch_add(1, std::memory_order_acq_rel);
  }
  alarm_cv_.notify_all();
  alarm_thread_.join();
}

void FlutterWindow::AlarmWorkerLoop(HWND hwnd) {
  bool sound_active = false;
  for (;;) {
    AlarmJob job;
    {
      std::unique_lock<std::mutex> lock(alarm_mutex_);
      alarm_cv_.wait(
          lock, [this]() { return worker_shutdown_ || has_pending_job_; });
      if (worker_shutdown_) {
        break;
      }
      job = std::move(pending_job_);
      has_pending_job_ = false;
      alarm_stop_requested_ = false;
    }

    if (sound_active) {
      PlaySoundW(nullptr, nullptr, 0);
      sound_active = false;
    }

    const uint32_t duration_ms =
        job.wide_path.empty() ? 0U : ReadWavDurationMs(job.wide_path);

    bool cancelled = false;
    for (int i = 0; i < job.repeat; ++i) {
      {
        std::lock_guard<std::mutex> lock(alarm_mutex_);
        if (worker_shutdown_ || alarm_stop_requested_ || has_pending_job_ ||
            alarm_gen_.load(std::memory_order_acquire) != job.generation) {
          cancelled = true;
          break;
        }
      }

      BOOL played = FALSE;
      if (!job.wide_path.empty()) {
        played = PlaySoundW(job.wide_path.c_str(), nullptr,
                            SND_FILENAME | SND_ASYNC | SND_NODEFAULT);
      }

      uint32_t wait_ms = 0U;
      if (played) {
        sound_active = true;
        wait_ms = duration_ms + (i + 1 < job.repeat ? 350U : 0U);
      } else if (job.fallback_beep) {
        MessageBeep(MB_ICONEXCLAMATION);
        wait_ms = 600U;
      }

      if (wait_ms > 0U) {
        std::unique_lock<std::mutex> lock(alarm_mutex_);
        const bool stopped = alarm_cv_.wait_for(
            lock, std::chrono::milliseconds(wait_ms), [this, &job]() {
              return worker_shutdown_ || alarm_stop_requested_ ||
                     has_pending_job_ ||
                     alarm_gen_.load(std::memory_order_acquire) !=
                         job.generation;
            });
        if (stopped) {
          cancelled = true;
          break;
        }
      }
    }

    if (cancelled) {
      if (sound_active) {
        PlaySoundW(nullptr, nullptr, 0);
        sound_active = false;
      }
      continue;
    }

    sound_active = false;
    if (hwnd != nullptr &&
        alarm_gen_.load(std::memory_order_acquire) == job.generation) {
      PostMessageW(hwnd, kWmAlarmFinished, static_cast<WPARAM>(job.generation),
                   0);
    }
  }

  if (sound_active) {
    PlaySoundW(nullptr, nullptr, 0);
  }
}

void FlutterWindow::StopTaskbarFlash(HWND hwnd) noexcept {
  if (hwnd == nullptr ||
      !is_flashing_.exchange(false, std::memory_order_acq_rel)) {
    return;
  }
  FLASHWINFO fi{};
  fi.cbSize = sizeof(FLASHWINFO);
  fi.hwnd = hwnd;
  fi.dwFlags = FLASHW_STOP;
  fi.uCount = 0;
  fi.dwTimeout = 0;
  FlashWindowEx(&fi);
}

void FlutterWindow::OnDestroy() {
  StopTaskbarFlash(GetHandle());
  ShutdownAlarmWorker();
  alerts_channel_.reset();

  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  if (message == WM_SIZE && wparam == SIZE_MINIMIZED) {
    SetProcessWorkingSetSize(GetCurrentProcess(), static_cast<SIZE_T>(-1),
                             static_cast<SIZE_T>(-1));
  } else if (message == kWmAlarmFinished) {
    if (alerts_channel_ &&
        static_cast<uint64_t>(wparam) ==
            alarm_gen_.load(std::memory_order_acquire)) {
      alerts_channel_->InvokeMethod("onAlarmFinished", nullptr);
    }
    return 0;
  }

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
