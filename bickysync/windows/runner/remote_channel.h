#ifndef RUNNER_REMOTE_CHANNEL_H_
#define RUNNER_REMOTE_CHANNEL_H_

#include <flutter/flutter_engine.h>

// Registers the native Windows screen capture (GDI+ JPEG) and input injection
// (SendInput) MethodChannel ("com.bicky.bickysync/remote").
void RegisterRemoteControlChannel(flutter::FlutterEngine* engine);

#endif  // RUNNER_REMOTE_CHANNEL_H_
