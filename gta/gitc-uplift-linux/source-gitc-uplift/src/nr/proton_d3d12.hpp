#pragma once

#include <Windows.h>
#include <d3d12.h>
#include <wrl/client.h>

#include "nr/log.hpp"

namespace uplift::nr::proton {
using Microsoft::WRL::ComPtr;

inline bool Wine() {
  static const bool wine = GetProcAddress(GetModuleHandleW(L"ntdll.dll"), "wine_get_version") != nullptr;
  return wine;
}

// ReShade 6.8 stores this non-owning private pointer on the native device.
// See source/d3d12/d3d12_device.{hpp,cpp}. Only use it while the ReShade
// device is alive. Acquire an owned COM reference before handing it to NGX.
inline ComPtr<ID3D12Device> Proxy(ID3D12Device* native) {
  constexpr GUID id = {0x2523aff4, 0x978b, 0x4939, {0xba, 0x16, 0x8e, 0xe8, 0x76, 0xa4, 0xcb, 0x2a}};
  ID3D12Device* borrowed = nullptr;
  UINT bytes = sizeof(borrowed);
  ComPtr<ID3D12Device> proxy;
  if (native && SUCCEEDED(native->GetPrivateData(id, &bytes, &borrowed)) && bytes == sizeof(borrowed)
      && borrowed && SUCCEEDED(borrowed->QueryInterface(IID_PPV_ARGS(&proxy)))
      && proxy.Get() == borrowed) {
    return proxy;
  }
  return {};
}

// True when `device` is ReShade's D3D12Device proxy rather than the native
// vkd3d device. ReShade's GetPrivateData forwards to the native device, whose
// private slot holds the proxy pointer, so the proxy sees itself here.
inline bool IsProxy(ID3D12Device* device) {
  constexpr GUID id = {0x2523aff4, 0x978b, 0x4939, {0xba, 0x16, 0x8e, 0xe8, 0x76, 0xa4, 0xcb, 0x2a}};
  ID3D12Device* borrowed = nullptr;
  UINT bytes = sizeof(borrowed);
  return device != nullptr && SUCCEEDED(device->GetPrivateData(id, &bytes, &borrowed)) && bytes == sizeof(borrowed)
         && borrowed == device;
}

// True when `list` is ReShade's COM proxy command list (its GetDevice is the
// ReShade device proxy), not a native command list.
inline bool IsProxyList(ID3D12GraphicsCommandList* list) {
  if (list == nullptr) return false;
  ComPtr<ID3D12Device> device;
  return SUCCEEDED(list->GetDevice(IID_PPV_ARGS(&device))) && IsProxy(device.Get());
}

// Keep GITC's own shaders on their native objects. Only the model sees
// this borrowed proxy for the very same recording. Never cache a game list.
struct Recording {
  inline static thread_local const Recording* current = nullptr;
  const Recording* previous = current;
  ID3D12GraphicsCommandList* raw;
  ID3D12GraphicsCommandList* wrapped;  // null when the recording has no ReShade proxy list (On Present)

  Recording(ID3D12GraphicsCommandList* native, ID3D12GraphicsCommandList* proxy)
      : raw(native), wrapped(proxy) { current = this; }
  ~Recording() { current = previous; }
  Recording(const Recording&) = delete;
  Recording& operator=(const Recording&) = delete;

  // On Wine with ReShade's proxy device bound to NGX, NGX must record through
  // the ReShade command-list proxy that wraps the same native list so ReShade
  // converts the descriptor handles of heaps NGX made through its proxy device.
  // On Present ReShade's immediate list has no COM proxy wrapper; keep the
  // native list there (the proxy device still fixes the descriptor heap owner).
  static ID3D12GraphicsCommandList* Resolve(ID3D12Device* bound, ID3D12GraphicsCommandList* list, bool create) {
    const auto* r = current;
    if (!r || !list || list != r->raw) {
      Log(LogLevel::ERR, "Proton NR: missing or mismatched recording for NGX call, refusing");
      return nullptr;
    }
    if (!r->wrapped) {
      if (create) {
        Logf(LogLevel::INFO, "Proton NR: recording list {} with proxy device {} (no separate ReShade wrapper)",
             static_cast<void*>(list), static_cast<void*>(bound));
      }
      return list;
    }
    ComPtr<ID3D12Device> owner;
    if (r->wrapped == list || FAILED(r->wrapped->GetDevice(IID_PPV_ARGS(&owner))) || owner.Get() != bound) {
      Logf(LogLevel::ERR, "Proton NR: ReShade command list {} does not belong to proxy device {}, refusing",
           static_cast<void*>(r->wrapped), static_cast<void*>(bound));
      return nullptr;
    }
    if (create) {
      Logf(LogLevel::INFO, "Proton NR: native list {}, wrapped list {}, owner {}",
           static_cast<void*>(list), static_cast<void*>(r->wrapped), static_cast<void*>(bound));
    }
    return r->wrapped;
  }
};

// ReShade's immediate command list (and the Present path's recording list) is
// created directly on the native device and has no COM proxy object. NGX needs
// a ReShade proxy command list: it asks the list for its device and uses it,
// so a native list would lead NGX back to the native device and descriptor
// heaps that ReShade's hook cannot convert.
//
// On Wine with ReShade, Present records on this dedicated proxy command list
// (created through the ReShade device proxy). It wraps its own native list and
// is submitted on the present queue at the point ReShade flushes its immediate
// list: before the game's command lists of the next ExecuteCommandLists call.
class ProtonPresentList {
 public:
  static constexpr UINT kRing = 3u;

  explicit ProtonPresentList(ID3D12Device* native) : proxy_device_(Proxy(native)) {}
  ~ProtonPresentList() { Release(); }
  ProtonPresentList(const ProtonPresentList&) = delete;
  ProtonPresentList& operator=(const ProtonPresentList&) = delete;

  // True when a ReShade proxy device was found (the Present list applies).
  [[nodiscard]] bool Applicable() const { return proxy_device_ != nullptr; }

  bool Initialize() {
    if (!proxy_device_) return true;
    constexpr GUID unwrapped = {0x7f2c9a11, 0x3b4e, 0x4d6a, {0x81, 0x2f, 0x5e, 0x9c, 0xd3, 0x7a, 0x1b, 0x42}};
    for (UINT i = 0u; i < kRing; ++i) {
      if (FAILED(proxy_device_->CreateCommandAllocator(D3D12_COMMAND_LIST_TYPE_DIRECT, IID_PPV_ARGS(&alloc_[i])))) {
        Log(LogLevel::ERR, "Proton Present: CreateCommandAllocator failed");
        return false;
      }
    }
    if (FAILED(proxy_device_->CreateFence(0u, D3D12_FENCE_FLAG_NONE, IID_PPV_ARGS(&fence_)))) {
      Log(LogLevel::ERR, "Proton Present: CreateFence failed");
      return false;
    }
    event_ = CreateEventW(nullptr, FALSE, FALSE, nullptr);
    if (event_ == nullptr) {
      Log(LogLevel::ERR, "Proton Present: CreateEvent failed");
      return false;
    }
    if (FAILED(proxy_device_->CreateCommandList(0u, D3D12_COMMAND_LIST_TYPE_DIRECT, alloc_[0].Get(), nullptr,
                                               IID_PPV_ARGS(&list_)))) {
      Log(LogLevel::ERR, "Proton Present: CreateCommandList failed");
      return false;
    }
    ID3D12GraphicsCommandList* unwrapped_list = nullptr;
    if (FAILED(list_->QueryInterface(unwrapped, reinterpret_cast<void**>(&unwrapped_list))) || unwrapped_list == nullptr) {
      Log(LogLevel::ERR, "Proton Present: could not unwrap the ReShade command list");
      return false;
    }
    native_list_.Attach(unwrapped_list);
    initialized_ = true;
    Logf(LogLevel::INFO, "Proton Present: recording list {} (proxy device {})", static_cast<void*>(list_.Get()),
         static_cast<void*>(proxy_device_.Get()));
    return true;
  }

  [[nodiscard]] ID3D12GraphicsCommandList* List() const { return initialized_ ? list_.Get() : nullptr; }
  void MarkDirty() { if (initialized_) dirty_ = true; }
  [[nodiscard]] bool Pending() const { return initialized_ && dirty_; }

  // Close and submit the current list on `queue`. With no work recorded this
  // is a no-op and the open list stays ready for recording.
  bool FlushPending(ID3D12CommandQueue* queue) {
    if (!initialized_ || !dirty_) return true;
    if (queue == nullptr) return false;
    dirty_ = false;
    // Native Close/Reset: the proxy list is only recorded into through its COM
    // methods while our recording guard is active. Going through the proxy here
    // would raise add-on events while the add-on lock is held (present path).
    if (FAILED(native_list_->Close())) {
      Log(LogLevel::ERR, "Proton Present: Close failed");
      return false;
    }
    ID3D12CommandList* const lists[] = {native_list_.Get()};
    queue->ExecuteCommandLists(1u, lists);
    const UINT64 value = ++fence_value_[index_];
    if (FAILED(queue->Signal(fence_.Get(), value))) {
      Log(LogLevel::ERR, "Proton Present: Signal failed");
    }
    index_ = (index_ + 1u) % kRing;
    if (fence_value_[index_] != 0u && fence_->GetCompletedValue() < fence_value_[index_]) {
      if (FAILED(fence_->SetEventOnCompletion(fence_value_[index_], event_))
          || WaitForSingleObject(event_, INFINITE) != WAIT_OBJECT_0) {
        Log(LogLevel::ERR, "Proton Present: waiting for the previous allocator failed");
        return false;
      }
    }
    if (FAILED(alloc_[index_]->Reset())) {
      Log(LogLevel::ERR, "Proton Present: allocator Reset failed");
      return false;
    }
    if (FAILED(native_list_->Reset(alloc_[index_].Get(), nullptr))) {
      Log(LogLevel::ERR, "Proton Present: command list Reset failed");
      return false;
    }
    return true;
  }

  void Release() {
    initialized_ = false;
    dirty_ = false;
    native_list_.Reset();
    list_.Reset();
    fence_.Reset();
    for (UINT i = 0u; i < kRing; ++i) alloc_[i].Reset();
    if (event_ != nullptr) {
      CloseHandle(event_);
      event_ = nullptr;
    }
  }

 private:
  ComPtr<ID3D12Device> proxy_device_;
  ComPtr<ID3D12CommandAllocator> alloc_[kRing];
  ComPtr<ID3D12GraphicsCommandList> list_;
  ComPtr<ID3D12GraphicsCommandList> native_list_;
  ComPtr<ID3D12Fence> fence_;
  UINT64 fence_value_[kRing] = {};
  HANDLE event_ = nullptr;
  UINT index_ = 0u;
  bool initialized_ = false;
  bool dirty_ = false;
};
}  // namespace uplift::nr::proton
