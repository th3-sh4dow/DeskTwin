#include "remote_channel.h"

#include <windows.h>
#include <objidl.h>
#include <gdiplus.h>

#include <algorithm>
#include <cstdint>
#include <memory>
#include <string>
#include <vector>

#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

#pragma comment(lib, "gdiplus.lib")

namespace {

using flutter::EncodableMap;
using flutter::EncodableValue;

ULONG_PTR g_gdiplus_token = 0;
CLSID g_jpeg_clsid = {};
bool g_jpeg_clsid_ready = false;

void EnsureGdiPlus() {
  if (g_gdiplus_token != 0) return;
  Gdiplus::GdiplusStartupInput input;
  if (Gdiplus::GdiplusStartup(&g_gdiplus_token, &input, nullptr) != Gdiplus::Ok) {
    return;
  }
  UINT num = 0;
  UINT size = 0;
  Gdiplus::GetImageEncodersSize(&num, &size);
  if (size == 0) return;
  std::vector<uint8_t> buf(size);
  auto* info = reinterpret_cast<Gdiplus::ImageCodecInfo*>(buf.data());
  Gdiplus::GetImageEncoders(num, size, info);
  for (UINT i = 0; i < num; ++i) {
    if (wcscmp(info[i].MimeType, L"image/jpeg") == 0) {
      g_jpeg_clsid = info[i].Clsid;
      g_jpeg_clsid_ready = true;
      break;
    }
  }
}

bool CaptureScreenJpeg(int max_width, int quality, std::vector<uint8_t>* out_jpeg,
                       int* out_w, int* out_h) {
  EnsureGdiPlus();
  if (!g_jpeg_clsid_ready) return false;

  const int src_x = GetSystemMetrics(SM_XVIRTUALSCREEN);
  const int src_y = GetSystemMetrics(SM_YVIRTUALSCREEN);
  const int src_w = GetSystemMetrics(SM_CXSCREEN);
  const int src_h = GetSystemMetrics(SM_CYSCREEN);
  if (src_w <= 0 || src_h <= 0) return false;

  int dst_w = src_w;
  int dst_h = src_h;
  if (max_width > 0 && src_w > max_width) {
    dst_w = max_width;
    dst_h = std::max(1, (src_h * max_width) / src_w);
  }

  HDC screen_dc = GetDC(nullptr);
  if (!screen_dc) return false;
  HDC mem_dc = CreateCompatibleDC(screen_dc);
  if (!mem_dc) {
    ReleaseDC(nullptr, screen_dc);
    return false;
  }

  HBITMAP bmp = CreateCompatibleBitmap(screen_dc, dst_w, dst_h);
  if (!bmp) {
    DeleteDC(mem_dc);
    ReleaseDC(nullptr, screen_dc);
    return false;
  }

  HGDIOBJ old_obj = SelectObject(mem_dc, bmp);
  if (dst_w == src_w && dst_h == src_h) {
    BitBlt(mem_dc, 0, 0, dst_w, dst_h, screen_dc, 0, 0, SRCCOPY | CAPTUREBLT);
  } else {
    SetStretchBltMode(mem_dc, HALFTONE);
    SetBrushOrgEx(mem_dc, 0, 0, nullptr);
    StretchBlt(mem_dc, 0, 0, dst_w, dst_h, screen_dc, 0, 0, src_w, src_h,
               SRCCOPY | CAPTUREBLT);
  }

  // Draw the mouse cursor onto the captured frame so remote control feels sharp!
  CURSORINFO ci = {};
  ci.cbSize = sizeof(ci);
  if (GetCursorInfo(&ci) && (ci.flags & CURSOR_SHOWING)) {
    const int cx = ((ci.ptScreenPos.x - src_x) * dst_w) / src_w;
    const int cy = ((ci.ptScreenPos.y - src_y) * dst_h) / src_h;
    if (cx >= 0 && cy >= 0 && cx < dst_w && cy < dst_h) {
      DrawIconEx(mem_dc, cx, cy, ci.hCursor, 0, 0, 0, nullptr, DI_NORMAL);
    }
  }

  Gdiplus::Bitmap gdip_bmp(bmp, nullptr);
  IStream* stream = nullptr;
  bool ok = false;
  if (SUCCEEDED(CreateStreamOnHGlobal(nullptr, TRUE, &stream))) {
    ULONG q = static_cast<ULONG>(std::clamp(quality, 20, 92));
    Gdiplus::EncoderParameters params = {};
    params.Count = 1;
    params.Parameter[0].Guid = Gdiplus::EncoderQuality;
    params.Parameter[0].Type = Gdiplus::EncoderParameterValueTypeLong;
    params.Parameter[0].NumberOfValues = 1;
    params.Parameter[0].Value = &q;

    if (gdip_bmp.Save(stream, &g_jpeg_clsid, &params) == Gdiplus::Ok) {
      STATSTG stat = {};
      if (SUCCEEDED(stream->Stat(&stat, STATFLAG_NONAME)) &&
          stat.cbSize.QuadPart > 0 && stat.cbSize.QuadPart < 4 * 1024 * 1024) {
        const size_t len = static_cast<size_t>(stat.cbSize.QuadPart);
        out_jpeg->resize(len);
        LARGE_INTEGER zero = {};
        stream->Seek(zero, STREAM_SEEK_SET, nullptr);
        ULONG read = 0;
        if (SUCCEEDED(stream->Read(out_jpeg->data(), static_cast<ULONG>(len),
                                   &read)) &&
            read == len) {
          *out_w = dst_w;
          *out_h = dst_h;
          ok = true;
        }
      }
    }
    stream->Release();
  }

  SelectObject(mem_dc, old_obj);
  DeleteObject(bmp);
  DeleteDC(mem_dc);
  ReleaseDC(nullptr, screen_dc);
  return ok;
}

void SendKeyTap(WORD vk) {
  INPUT inputs[2] = {};
  inputs[0].type = INPUT_KEYBOARD;
  inputs[0].ki.wVk = vk;
  inputs[1].type = INPUT_KEYBOARD;
  inputs[1].ki.wVk = vk;
  inputs[1].ki.dwFlags = KEYEVENTF_KEYUP;
  SendInput(2, inputs, sizeof(INPUT));
}

void SendKeyCombo(WORD mod, WORD vk) {
  INPUT inputs[4] = {};
  inputs[0].type = INPUT_KEYBOARD;
  inputs[0].ki.wVk = mod;
  inputs[1].type = INPUT_KEYBOARD;
  inputs[1].ki.wVk = vk;
  inputs[2].type = INPUT_KEYBOARD;
  inputs[2].ki.wVk = vk;
  inputs[2].ki.dwFlags = KEYEVENTF_KEYUP;
  inputs[3].type = INPUT_KEYBOARD;
  inputs[3].ki.wVk = mod;
  inputs[3].ki.dwFlags = KEYEVENTF_KEYUP;
  SendInput(4, inputs, sizeof(INPUT));
}

void SendUnicodeText(const std::string& utf8) {
  if (utf8.empty()) return;
  const int wlen = MultiByteToWideChar(CP_UTF8, 0, utf8.c_str(),
                                       static_cast<int>(utf8.size()), nullptr, 0);
  if (wlen <= 0) return;
  std::wstring wide(wlen, L'\0');
  MultiByteToWideChar(CP_UTF8, 0, utf8.c_str(), static_cast<int>(utf8.size()),
                      &wide[0], wlen);
  for (wchar_t ch : wide) {
    INPUT inputs[2] = {};
    inputs[0].type = INPUT_KEYBOARD;
    inputs[0].ki.wScan = ch;
    inputs[0].ki.dwFlags = KEYEVENTF_UNICODE;
    inputs[1].type = INPUT_KEYBOARD;
    inputs[1].ki.wScan = ch;
    inputs[1].ki.dwFlags = KEYEVENTF_UNICODE | KEYEVENTF_KEYUP;
    SendInput(2, inputs, sizeof(INPUT));
  }
}

void MoveCursorNormalized(double nx, double ny) {
  const int w = GetSystemMetrics(SM_CXSCREEN);
  const int h = GetSystemMetrics(SM_CYSCREEN);
  const int x = static_cast<int>(std::clamp(nx, 0.0, 1.0) * (w - 1));
  const int y = static_cast<int>(std::clamp(ny, 0.0, 1.0) * (h - 1));
  SetCursorPos(x, y);
}

void SendMouseButton(DWORD down_flag, DWORD up_flag, bool double_click = false) {
  INPUT inputs[2] = {};
  inputs[0].type = INPUT_MOUSE;
  inputs[0].mi.dwFlags = down_flag;
  inputs[1].type = INPUT_MOUSE;
  inputs[1].mi.dwFlags = up_flag;
  SendInput(2, inputs, sizeof(INPUT));
  if (double_click) {
    SendInput(2, inputs, sizeof(INPUT));
  }
}

double GetDouble(const EncodableMap& map, const char* key, double fallback = 0.0) {
  auto it = map.find(EncodableValue(key));
  if (it == map.end()) return fallback;
  if (const auto* d = std::get_if<double>(&it->second)) return *d;
  if (const auto* i = std::get_if<int32_t>(&it->second)) return static_cast<double>(*i);
  if (const auto* l = std::get_if<int64_t>(&it->second)) return static_cast<double>(*l);
  return fallback;
}

int GetInt(const EncodableMap& map, const char* key, int fallback = 0) {
  auto it = map.find(EncodableValue(key));
  if (it == map.end()) return fallback;
  if (const auto* i = std::get_if<int32_t>(&it->second)) return *i;
  if (const auto* l = std::get_if<int64_t>(&it->second)) return static_cast<int>(*l);
  if (const auto* d = std::get_if<double>(&it->second)) return static_cast<int>(*d);
  return fallback;
}

std::string GetString(const EncodableMap& map, const char* key) {
  auto it = map.find(EncodableValue(key));
  if (it == map.end()) return "";
  if (const auto* s = std::get_if<std::string>(&it->second)) return *s;
  return "";
}

void HandleInjectInput(const EncodableMap& args) {
  const std::string action = GetString(args, "action");
  if (action == "move") {
    MoveCursorNormalized(GetDouble(args, "x"), GetDouble(args, "y"));
  } else if (action == "move_rel") {
    POINT pt = {};
    GetCursorPos(&pt);
    const int dx = static_cast<int>(GetDouble(args, "dx"));
    const int dy = static_cast<int>(GetDouble(args, "dy"));
    SetCursorPos(pt.x + dx, pt.y + dy);
  } else if (action == "tap") {
    if (args.find(EncodableValue("x")) != args.end()) {
      MoveCursorNormalized(GetDouble(args, "x"), GetDouble(args, "y"));
    }
    SendMouseButton(MOUSEEVENTF_LEFTDOWN, MOUSEEVENTF_LEFTUP, false);
  } else if (action == "double_tap") {
    if (args.find(EncodableValue("x")) != args.end()) {
      MoveCursorNormalized(GetDouble(args, "x"), GetDouble(args, "y"));
    }
    SendMouseButton(MOUSEEVENTF_LEFTDOWN, MOUSEEVENTF_LEFTUP, true);
  } else if (action == "right_click") {
    if (args.find(EncodableValue("x")) != args.end()) {
      MoveCursorNormalized(GetDouble(args, "x"), GetDouble(args, "y"));
    }
    SendMouseButton(MOUSEEVENTF_RIGHTDOWN, MOUSEEVENTF_RIGHTUP, false);
  } else if (action == "scroll") {
    INPUT input = {};
    input.type = INPUT_MOUSE;
    input.mi.dwFlags = MOUSEEVENTF_WHEEL;
    input.mi.mouseData = static_cast<DWORD>(static_cast<int>(GetDouble(args, "dy")));
    SendInput(1, &input, sizeof(INPUT));
  } else if (action == "text") {
    SendUnicodeText(GetString(args, "text"));
  } else if (action == "key") {
    const std::string key = GetString(args, "key");
    if (key == "enter") SendKeyTap(VK_RETURN);
    else if (key == "backspace") SendKeyTap(VK_BACK);
    else if (key == "tab") SendKeyTap(VK_TAB);
    else if (key == "esc") SendKeyTap(VK_ESCAPE);
    else if (key == "space") SendKeyTap(VK_SPACE);
    else if (key == "win") SendKeyTap(VK_LWIN);
    else if (key == "up") SendKeyTap(VK_UP);
    else if (key == "down") SendKeyTap(VK_DOWN);
    else if (key == "left") SendKeyTap(VK_LEFT);
    else if (key == "right") SendKeyTap(VK_RIGHT);
    else if (key == "delete") SendKeyTap(VK_DELETE);
    else if (key == "ctrl_c") SendKeyCombo(VK_CONTROL, 'C');
    else if (key == "ctrl_v") SendKeyCombo(VK_CONTROL, 'V');
    else if (key == "ctrl_a") SendKeyCombo(VK_CONTROL, 'A');
    else if (key == "ctrl_z") SendKeyCombo(VK_CONTROL, 'Z');
    else if (key == "alt_tab") SendKeyCombo(VK_MENU, VK_TAB);
    else if (key == "alt_f4") SendKeyCombo(VK_MENU, VK_F4);
    else if (key == "win_d") SendKeyCombo(VK_LWIN, 'D');
  }
}

}  // namespace

void RegisterRemoteControlChannel(flutter::FlutterEngine* engine) {
  auto channel = std::make_unique<flutter::MethodChannel<EncodableValue>>(
      engine->messenger(), "com.bicky.bickysync/remote",
      &flutter::StandardMethodCodec::GetInstance());

  channel->SetMethodCallHandler(
      [](const flutter::MethodCall<EncodableValue>& call,
         std::unique_ptr<flutter::MethodResult<EncodableValue>> result) {
        if (call.method_name() == "captureFrame") {
          int max_width = 960;
          int quality = 55;
          if (const auto* map = std::get_if<EncodableMap>(call.arguments())) {
            max_width = GetInt(*map, "maxWidth", 960);
            quality = GetInt(*map, "quality", 55);
          }
          std::vector<uint8_t> jpeg;
          int w = 0;
          int h = 0;
          if (CaptureScreenJpeg(max_width, quality, &jpeg, &w, &h)) {
            EncodableMap resp;
            resp[EncodableValue("bytes")] = EncodableValue(jpeg);
            resp[EncodableValue("width")] = EncodableValue(w);
            resp[EncodableValue("height")] = EncodableValue(h);
            result->Success(EncodableValue(resp));
          } else {
            result->Success(EncodableValue());
          }
        } else if (call.method_name() == "injectInput") {
          if (const auto* map = std::get_if<EncodableMap>(call.arguments())) {
            HandleInjectInput(*map);
          }
          result->Success(EncodableValue(true));
        } else {
          result->NotImplemented();
        }
      });

  // Keep the channel alive for the process lifetime.
  static std::vector<std::unique_ptr<flutter::MethodChannel<EncodableValue>>>
      s_channels;
  s_channels.push_back(std::move(channel));
}
