#include "remote_channel.h"

#include <windows.h>
#include <windowsx.h>
#include <objidl.h>
#include <gdiplus.h>

#include <algorithm>
#include <cmath>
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

// ============================================================================
// Native Win32 scrcpy-style Floating Phone Mirror Window
// ============================================================================
// Zero second Flutter engine (~2 MB RAM, instant open), exact phone screen
// aspect ratio (locked during resize via WM_SIZING), flicker-free double
// buffered GDI+ rendering, and direct mouse/wheel/keyboard forwarding!

flutter::MethodChannel<EncodableValue>* g_remote_channel = nullptr;
HWND g_scrcpy_hwnd = nullptr;
bool g_scrcpy_class_registered = false;
bool g_closing_from_dart = false;
int g_scrcpy_src_w = 720;
int g_scrcpy_src_h = 1600;
double g_scrcpy_aspect = 720.0 / 1600.0;
std::unique_ptr<Gdiplus::Bitmap> g_scrcpy_bitmap;
bool g_scrcpy_dragging = false;
POINT g_scrcpy_down_pt = {};
constexpr int kScrcpyNavHeight = 42;
int g_scrcpy_hover_btn = -1;  // 0=Back, 1=Home, 2=Recents, -1=none

void EnableDarkTitleBar(HWND hwnd) {
  HMODULE dwm = LoadLibraryW(L"dwmapi.dll");
  if (!dwm) return;
  using DwmSetAttrFn = HRESULT(WINAPI*)(HWND, DWORD, LPCVOID, DWORD);
  auto fn = reinterpret_cast<DwmSetAttrFn>(
      GetProcAddress(dwm, "DwmSetWindowAttribute"));
  if (fn) {
    BOOL dark = TRUE;
    constexpr DWORD kUseImmersiveDarkMode = 20;
    fn(hwnd, kUseImmersiveDarkMode, &dark, sizeof(dark));
  }
  FreeLibrary(dwm);
}

std::wstring Utf8ToWide(const std::string& utf8) {
  if (utf8.empty()) return L"";
  const int len = MultiByteToWideChar(
      CP_UTF8, 0, utf8.c_str(), static_cast<int>(utf8.size()), nullptr, 0);
  if (len <= 0) return L"";
  std::wstring out(static_cast<size_t>(len), L'\0');
  MultiByteToWideChar(CP_UTF8, 0, utf8.c_str(), static_cast<int>(utf8.size()),
                      &out[0], len);
  return out;
}

void EmitScrcpyInput(const EncodableMap& payload) {
  if (!g_remote_channel) return;
  g_remote_channel->InvokeMethod(
      "onScrcpyInput", std::make_unique<EncodableValue>(payload));
}

void EmitScrcpyClosed() {
  if (!g_remote_channel) return;
  g_remote_channel->InvokeMethod("onScrcpyClosed", nullptr);
}

SIZE ComputeFittedClientSize(HWND hwnd, int src_w, int src_h,
                             double max_height_fraction = 0.82) {
  HMONITOR mon = MonitorFromWindow(hwnd ? hwnd : GetDesktopWindow(),
                                   MONITOR_DEFAULTTOPRIMARY);
  MONITORINFO mi = {};
  mi.cbSize = sizeof(mi);
  GetMonitorInfoW(mon, &mi);
  const int work_w = mi.rcWork.right - mi.rcWork.left;
  const int work_h = mi.rcWork.bottom - mi.rcWork.top;

  const double max_w = std::max(260.0, work_w * 0.82);
  const double max_h = std::max(320.0, work_h * max_height_fraction);
  const double aspect = (src_h > 0) ? (static_cast<double>(src_w) / src_h) : 0.45;

  double dst_h = std::max(280.0, max_h - kScrcpyNavHeight);
  double dst_w = dst_h * aspect;
  if (dst_w > max_w) {
    dst_w = max_w;
    dst_h = dst_w / aspect;
  }
  return SIZE{static_cast<LONG>(std::round(dst_w)),
              static_cast<LONG>(std::round(dst_h)) + kScrcpyNavHeight};
}

void ResizeScrcpyWindowToAspect(HWND hwnd, int src_w, int src_h, bool center) {
  if (!hwnd || src_w <= 0 || src_h <= 0) return;
  g_scrcpy_src_w = src_w;
  g_scrcpy_src_h = src_h;
  g_scrcpy_aspect = static_cast<double>(src_w) / static_cast<double>(src_h);

  const DWORD style = static_cast<DWORD>(GetWindowLongPtrW(hwnd, GWL_STYLE));
  const DWORD ex_style =
      static_cast<DWORD>(GetWindowLongPtrW(hwnd, GWL_EXSTYLE));
  const SIZE client = ComputeFittedClientSize(hwnd, src_w, src_h);
  RECT rc = {0, 0, client.cx, client.cy};
  AdjustWindowRectEx(&rc, style, FALSE, ex_style);
  const int win_w = rc.right - rc.left;
  const int win_h = rc.bottom - rc.top;

  int x = 0;
  int y = 0;
  UINT flags = SWP_NOZORDER | SWP_NOACTIVATE;
  if (center) {
    HMONITOR mon = MonitorFromWindow(GetDesktopWindow(), MONITOR_DEFAULTTOPRIMARY);
    MONITORINFO mi = {};
    mi.cbSize = sizeof(mi);
    GetMonitorInfoW(mon, &mi);
    x = mi.rcWork.left + (mi.rcWork.right - mi.rcWork.left - win_w) / 2;
    y = mi.rcWork.top + (mi.rcWork.bottom - mi.rcWork.top - win_h) / 2;
  } else {
    flags |= SWP_NOMOVE;
  }
  SetWindowPos(hwnd, nullptr, x, y, win_w, win_h, flags);
}

std::unique_ptr<Gdiplus::Bitmap> DecodeJpegToOwnedBitmap(
    const std::vector<uint8_t>& jpeg) {
  if (jpeg.empty()) return nullptr;
  EnsureGdiPlus();
  HGLOBAL hmem = GlobalAlloc(GMEM_MOVEABLE, jpeg.size());
  if (!hmem) return nullptr;
  void* ptr = GlobalLock(hmem);
  if (!ptr) {
    GlobalFree(hmem);
    return nullptr;
  }
  memcpy(ptr, jpeg.data(), jpeg.size());
  GlobalUnlock(hmem);

  IStream* stream = nullptr;
  if (FAILED(CreateStreamOnHGlobal(hmem, TRUE, &stream))) {
    GlobalFree(hmem);
    return nullptr;
  }

  std::unique_ptr<Gdiplus::Bitmap> owned;
  {
    std::unique_ptr<Gdiplus::Bitmap> decoded(
        Gdiplus::Bitmap::FromStream(stream, FALSE));
    if (decoded && decoded->GetLastStatus() == Gdiplus::Ok) {
      const UINT w = decoded->GetWidth();
      const UINT h = decoded->GetHeight();
      if (w > 0 && h > 0) {
        owned = std::make_unique<Gdiplus::Bitmap>(
            static_cast<INT>(w), static_cast<INT>(h), PixelFormat32bppPARGB);
        Gdiplus::Graphics g(owned.get());
        g.DrawImage(decoded.get(), 0, 0, static_cast<INT>(w),
                    static_cast<INT>(h));
      }
    }
  }
  stream->Release();
  return owned;
}

void GetNormalizedClientPt(HWND hwnd, int px, int py, double* nx, double* ny) {
  RECT rc = {};
  GetClientRect(hwnd, &rc);
  const int w = std::max<int>(1, rc.right - rc.left);
  const int video_h = std::max<int>(1, (rc.bottom - rc.top) - kScrcpyNavHeight);
  *nx = std::clamp(static_cast<double>(px) / static_cast<double>(w), 0.0, 1.0);
  *ny = std::clamp(static_cast<double>(py) / static_cast<double>(video_h), 0.0,
                   1.0);
}

int HitTestNavButton(HWND hwnd, int px, int py) {
  RECT rc = {};
  GetClientRect(hwnd, &rc);
  const int w = std::max<int>(1, rc.right - rc.left);
  const int h = rc.bottom - rc.top;
  if (py < h - kScrcpyNavHeight || py > h) return -1;
  const int seg = (px * 3) / w;
  return std::clamp(seg, 0, 2);
}

void EmitAndroidNavKey(int btn) {
  EncodableMap m;
  m[EncodableValue("action")] = EncodableValue("key");
  if (btn == 0) m[EncodableValue("key")] = EncodableValue("back");
  else if (btn == 1) m[EncodableValue("key")] = EncodableValue("home");
  else if (btn == 2) m[EncodableValue("key")] = EncodableValue("recents");
  else return;
  EmitScrcpyInput(m);
}

LRESULT CALLBACK ScrcpyWndProc(HWND hwnd, UINT msg, WPARAM wparam,
                               LPARAM lparam) {
  switch (msg) {
    case WM_ERASEBKGND:
      return 1;  // Double-buffered WM_PAINT prevents any flicker!

    case WM_SIZING: {
      // Strictly preserve phone screen aspect ratio while resizing, like scrcpy!
      auto* rect = reinterpret_cast<RECT*>(lparam);
      RECT wr = {};
      RECT cr = {};
      GetWindowRect(hwnd, &wr);
      GetClientRect(hwnd, &cr);
      const int chrome_w = (wr.right - wr.left) - (cr.right - cr.left);
      const int chrome_h =
          ((wr.bottom - wr.top) - (cr.bottom - cr.top)) + kScrcpyNavHeight;
      const int cur_w = std::max(180, static_cast<int>(rect->right - rect->left) - chrome_w);
      const int cur_h = std::max(240, static_cast<int>(rect->bottom - rect->top) - chrome_h);

      if (wparam == WMSZ_LEFT || wparam == WMSZ_RIGHT) {
        const int target_h = static_cast<int>(std::round(cur_w / g_scrcpy_aspect)) + chrome_h;
        rect->bottom = rect->top + target_h;
      } else {
        const int target_w = static_cast<int>(std::round(cur_h * g_scrcpy_aspect)) + chrome_w;
        if (wparam == WMSZ_TOPLEFT || wparam == WMSZ_BOTTOMLEFT) {
          rect->left = rect->right - target_w;
        } else {
          rect->right = rect->left + target_w;
        }
      }
      return TRUE;
    }

    case WM_PAINT: {
      PAINTSTRUCT ps = {};
      HDC hdc = BeginPaint(hwnd, &ps);
      RECT rc = {};
      GetClientRect(hwnd, &rc);
      const int w = std::max<int>(1, rc.right - rc.left);
      const int h = std::max<int>(1, rc.bottom - rc.top);
      const int video_h = std::max<int>(1, h - kScrcpyNavHeight);

      HDC mem_dc = CreateCompatibleDC(hdc);
      HBITMAP mem_bmp = CreateCompatibleBitmap(hdc, w, h);
      HGDIOBJ old_bmp = SelectObject(mem_dc, mem_bmp);

      {
        Gdiplus::Graphics g(mem_dc);
        g.SetSmoothingMode(Gdiplus::SmoothingModeAntiAlias);
        g.Clear(Gdiplus::Color(255, 11, 16, 20));
        if (g_scrcpy_bitmap) {
          g.SetInterpolationMode(Gdiplus::InterpolationModeHighQualityBilinear);
          g.DrawImage(g_scrcpy_bitmap.get(), 0, 0, w, video_h);
        }

        // Sleek dark Android navigation bar (Back / Home / Recents)
        Gdiplus::SolidBrush nav_bg(Gdiplus::Color(255, 16, 22, 28));
        g.FillRectangle(&nav_bg, 0, video_h, w, kScrcpyNavHeight);
        Gdiplus::Pen divider(Gdiplus::Color(255, 40, 50, 62), 1.0f);
        g.DrawLine(&divider, 0, video_h, w, video_h);

        const float btn_w = static_cast<float>(w) / 3.0f;
        if (g_scrcpy_hover_btn >= 0 && g_scrcpy_hover_btn <= 2) {
          Gdiplus::SolidBrush hover_bg(Gdiplus::Color(255, 34, 46, 58));
          g.FillRectangle(&hover_bg, g_scrcpy_hover_btn * btn_w + 4.0f,
                          static_cast<float>(video_h + 4), btn_w - 8.0f,
                          static_cast<float>(kScrcpyNavHeight - 8));
        }

        Gdiplus::Pen icon_pen(Gdiplus::Color(255, 220, 228, 236), 1.9f);
        icon_pen.SetLineJoin(Gdiplus::LineJoinRound);
        const float cy = static_cast<float>(video_h) + kScrcpyNavHeight * 0.5f;

        // Back (triangle)
        const float bx = btn_w * 0.5f;
        Gdiplus::PointF tri[3] = {
            Gdiplus::PointF(bx - 6.0f, cy),
            Gdiplus::PointF(bx + 5.0f, cy - 6.5f),
            Gdiplus::PointF(bx + 5.0f, cy + 6.5f),
        };
        g.DrawPolygon(&icon_pen, tri, 3);

        // Home (circle)
        const float hx = btn_w * 1.5f;
        g.DrawEllipse(&icon_pen, hx - 6.5f, cy - 6.5f, 13.0f, 13.0f);

        // Recents (rounded square)
        const float rx = btn_w * 2.5f;
        g.DrawRectangle(&icon_pen, rx - 6.0f, cy - 6.0f, 12.0f, 12.0f);
      }

      BitBlt(hdc, 0, 0, w, h, mem_dc, 0, 0, SRCCOPY);
      SelectObject(mem_dc, old_bmp);
      DeleteObject(mem_bmp);
      DeleteDC(mem_dc);
      EndPaint(hwnd, &ps);
      return 0;
    }

    case WM_MOUSEMOVE: {
      const int hover = HitTestNavButton(hwnd, GET_X_LPARAM(lparam),
                                         GET_Y_LPARAM(lparam));
      if (hover != g_scrcpy_hover_btn) {
        g_scrcpy_hover_btn = hover;
        InvalidateRect(hwnd, nullptr, FALSE);
      }
      return 0;
    }

    case WM_LBUTTONDOWN: {
      SetFocus(hwnd);
      const int px = GET_X_LPARAM(lparam);
      const int py = GET_Y_LPARAM(lparam);
      const int nav_btn = HitTestNavButton(hwnd, px, py);
      if (nav_btn >= 0) {
        EmitAndroidNavKey(nav_btn);
        return 0;
      }
      SetCapture(hwnd);
      g_scrcpy_dragging = true;
      g_scrcpy_down_pt.x = px;
      g_scrcpy_down_pt.y = py;
      return 0;
    }

    case WM_LBUTTONUP: {
      if (!g_scrcpy_dragging) return 0;
      g_scrcpy_dragging = false;
      ReleaseCapture();
      const int ux = GET_X_LPARAM(lparam);
      const int uy = GET_Y_LPARAM(lparam);
      const int dx = ux - g_scrcpy_down_pt.x;
      const int dy = uy - g_scrcpy_down_pt.y;
      if (dx * dx + dy * dy < 14 * 14) {
        double nx = 0.5, ny = 0.5;
        GetNormalizedClientPt(hwnd, ux, uy, &nx, &ny);
        EncodableMap m;
        m[EncodableValue("action")] = EncodableValue("tap");
        m[EncodableValue("x")] = EncodableValue(nx);
        m[EncodableValue("y")] = EncodableValue(ny);
        EmitScrcpyInput(m);
      } else {
        double x1 = 0.5, y1 = 0.5, x2 = 0.5, y2 = 0.5;
        GetNormalizedClientPt(hwnd, g_scrcpy_down_pt.x, g_scrcpy_down_pt.y,
                              &x1, &y1);
        GetNormalizedClientPt(hwnd, ux, uy, &x2, &y2);
        EncodableMap m;
        m[EncodableValue("action")] = EncodableValue("swipe");
        m[EncodableValue("x")] = EncodableValue(x1);
        m[EncodableValue("y")] = EncodableValue(y1);
        m[EncodableValue("x2")] = EncodableValue(x2);
        m[EncodableValue("y2")] = EncodableValue(y2);
        EmitScrcpyInput(m);
      }
      return 0;
    }

    case WM_RBUTTONUP: {
      // Just like scrcpy: right-click sends Android Back!
      EncodableMap m;
      m[EncodableValue("action")] = EncodableValue("key");
      m[EncodableValue("key")] = EncodableValue("back");
      EmitScrcpyInput(m);
      return 0;
    }

    case WM_MBUTTONUP: {
      // Just like scrcpy: middle-click sends Android Home!
      EncodableMap m;
      m[EncodableValue("action")] = EncodableValue("key");
      m[EncodableValue("key")] = EncodableValue("home");
      EmitScrcpyInput(m);
      return 0;
    }

    case WM_MOUSEWHEEL: {
      const int delta = GET_WHEEL_DELTA_WPARAM(wparam);
      POINT pt = {GET_X_LPARAM(lparam), GET_Y_LPARAM(lparam)};
      ScreenToClient(hwnd, &pt);
      double nx = 0.5, ny = 0.5;
      GetNormalizedClientPt(hwnd, pt.x, pt.y, &nx, &ny);
      const double y1 = delta > 0 ? 0.30 : 0.72;
      const double y2 = delta > 0 ? 0.72 : 0.30;
      EncodableMap m;
      m[EncodableValue("action")] = EncodableValue("swipe");
      m[EncodableValue("x")] = EncodableValue(nx);
      m[EncodableValue("y")] = EncodableValue(y1);
      m[EncodableValue("x2")] = EncodableValue(nx);
      m[EncodableValue("y2")] = EncodableValue(y2);
      EmitScrcpyInput(m);
      return 0;
    }

    case WM_KEYDOWN: {
      if (wparam == VK_ESCAPE) {
        EncodableMap m;
        m[EncodableValue("action")] = EncodableValue("key");
        m[EncodableValue("key")] = EncodableValue("back");
        EmitScrcpyInput(m);
        return 0;
      } else if (wparam == VK_HOME) {
        EncodableMap m;
        m[EncodableValue("action")] = EncodableValue("key");
        m[EncodableValue("key")] = EncodableValue("home");
        EmitScrcpyInput(m);
        return 0;
      } else if (wparam == VK_APPS) {
        EncodableMap m;
        m[EncodableValue("action")] = EncodableValue("key");
        m[EncodableValue("key")] = EncodableValue("recents");
        EmitScrcpyInput(m);
        return 0;
      }
      break;
    }

    case WM_CLOSE: {
      const bool from_dart = g_closing_from_dart;
      g_scrcpy_bitmap.reset();
      g_scrcpy_hwnd = nullptr;
      DestroyWindow(hwnd);
      if (!from_dart) {
        EmitScrcpyClosed();
      }
      return 0;
    }
  }
  return DefWindowProcW(hwnd, msg, wparam, lparam);
}

void OpenOrUpdateScrcpyWindow(const std::string& title, int src_w, int src_h,
                              bool always_on_top) {
  EnsureGdiPlus();
  const HINSTANCE hinst = GetModuleHandleW(nullptr);
  if (!g_scrcpy_class_registered) {
    WNDCLASSEXW wc = {};
    wc.cbSize = sizeof(wc);
    wc.style = CS_HREDRAW | CS_VREDRAW | CS_DBLCLKS;
    wc.lpfnWndProc = ScrcpyWndProc;
    wc.hInstance = hinst;
    wc.hCursor = LoadCursorW(nullptr, IDC_ARROW);
    wc.lpszClassName = L"BickySyncScrcpyWindow";
    RegisterClassExW(&wc);
    g_scrcpy_class_registered = true;
  }

  const std::wstring wtitle = Utf8ToWide(title.empty() ? "BickySync Phone" : title);
  if (!g_scrcpy_hwnd) {
    const DWORD style = WS_OVERLAPPEDWINDOW;
    const DWORD ex_style = always_on_top ? WS_EX_TOPMOST : 0;
    g_scrcpy_hwnd = CreateWindowExW(
        ex_style, L"BickySyncScrcpyWindow", wtitle.c_str(), style,
        CW_USEDEFAULT, CW_USEDEFAULT, 400, 860, nullptr, nullptr, hinst,
        nullptr);
    if (!g_scrcpy_hwnd) return;
    EnableDarkTitleBar(g_scrcpy_hwnd);
    ResizeScrcpyWindowToAspect(g_scrcpy_hwnd, src_w, src_h, true);
    ShowWindow(g_scrcpy_hwnd, SW_SHOW);
    UpdateWindow(g_scrcpy_hwnd);
  } else {
    SetWindowTextW(g_scrcpy_hwnd, wtitle.c_str());
    SetWindowPos(g_scrcpy_hwnd, always_on_top ? HWND_TOPMOST : HWND_NOTOPMOST,
                 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE);
    ShowWindow(g_scrcpy_hwnd, SW_RESTORE);
    SetForegroundWindow(g_scrcpy_hwnd);
  }
}

void CloseScrcpyWindow() {
  if (g_scrcpy_hwnd) {
    g_closing_from_dart = true;
    SendMessageW(g_scrcpy_hwnd, WM_CLOSE, 0, 0);
    g_closing_from_dart = false;
  }
  g_scrcpy_bitmap.reset();
}

}  // namespace

void RegisterRemoteControlChannel(flutter::FlutterEngine* engine) {
  auto channel = std::make_unique<flutter::MethodChannel<EncodableValue>>(
      engine->messenger(), "com.bicky.bickysync/remote",
      &flutter::StandardMethodCodec::GetInstance());
  g_remote_channel = channel.get();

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
        } else if (call.method_name() == "openScrcpyWindow") {
          std::string title = "BickySync Phone";
          int w = 720;
          int h = 1600;
          bool top = false;
          if (const auto* map = std::get_if<EncodableMap>(call.arguments())) {
            const auto t = GetString(*map, "title");
            if (!t.empty()) title = t;
            w = GetInt(*map, "width", 720);
            h = GetInt(*map, "height", 1600);
            auto it = map->find(EncodableValue("alwaysOnTop"));
            if (it != map->end()) {
              if (const auto* b = std::get_if<bool>(&it->second)) top = *b;
            }
          }
          OpenOrUpdateScrcpyWindow(title, w, h, top);
          result->Success(EncodableValue(true));
        } else if (call.method_name() == "updateScrcpyFrame") {
          if (const auto* map = std::get_if<EncodableMap>(call.arguments())) {
            auto bit = map->find(EncodableValue("bytes"));
            const int w = GetInt(*map, "width", 0);
            const int h = GetInt(*map, "height", 0);
            if (bit != map->end()) {
              if (const auto* vec =
                      std::get_if<std::vector<uint8_t>>(&bit->second)) {
                auto bmp = DecodeJpegToOwnedBitmap(*vec);
                if (bmp) {
                  const int fw = w > 0 ? w : static_cast<int>(bmp->GetWidth());
                  const int fh = h > 0 ? h : static_cast<int>(bmp->GetHeight());
                  const double new_aspect =
                      fh > 0 ? static_cast<double>(fw) / fh : g_scrcpy_aspect;
                  const bool orientation_changed =
                      std::abs(new_aspect - g_scrcpy_aspect) > 0.12;
                  g_scrcpy_bitmap = std::move(bmp);
                  if (!g_scrcpy_hwnd) {
                    OpenOrUpdateScrcpyWindow("BickySync Phone", fw, fh, false);
                  } else if (orientation_changed) {
                    ResizeScrcpyWindowToAspect(g_scrcpy_hwnd, fw, fh, false);
                  }
                  if (g_scrcpy_hwnd) {
                    InvalidateRect(g_scrcpy_hwnd, nullptr, FALSE);
                  }
                }
              }
            }
          }
          result->Success(EncodableValue(true));
        } else if (call.method_name() == "closeScrcpyWindow") {
          CloseScrcpyWindow();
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
