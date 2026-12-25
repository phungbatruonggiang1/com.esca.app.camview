// Camera frames from esca-camerad's shared-memory ring, in pure Dart.
//
// Every source of esca-camerad is also a camera of the ring at a small CPU
// size (640 × 360 NV12 by default, SDD-31 FR05): Camera1 Open, StartCamera
// and GetBufferInfo name the ring under /dev/shm. The ring is a header, one
// small record per slot, then the slots; the writer publishes the newest
// complete frame's sequence number, and a reader takes that slot, checking
// the slot still holds the same frame after copying it.
//
//   Header   u32 magic 'ESCA', version, width, height, stride, fourcc, fps,
//            slot_count, slot_size, reserved; u64 latest_seq     (48 bytes)
//   SlotMeta u64 seq, u64 timestamp_ns, u32 bytes_used, reserved (24 bytes)
//
// Frames are read a few times a second for the screen; the pipeline itself
// gets them zero-copy from Camera1.OpenStream and never goes through here.

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dbus/dbus.dart';

import 'kit/kit.dart';

const kRingMagic = 0x45534341;
const kNv12 = 0x3231564E;
const kHeaderBytes = 48;
const kSlotMetaBytes = 24;

/// What a ring holds, from its header.
class RingFormat {
  const RingFormat(this.width, this.height, this.stride, this.fourcc, this.slots, this.slotSize);

  final int width, height, stride, fourcc, slots, slotSize;
}

/// One frame copied out of the ring.
class RawFrame {
  const RawFrame(this.sequence, this.timestampNs, this.bytes, this.format);

  final int sequence, timestampNs;
  final Uint8List bytes;
  final RingFormat format;
}

/// Reads a ring by its file (/dev/shm/<name>).
class RingReader {
  RingReader(this.path);

  final String path;
  RandomAccessFile? _f;
  RingFormat? format;
  int _last = 0;

  Future<bool> open() async {
    try {
      _f = await File(path).open();
      final h = ByteData.sublistView(await _f!.read(kHeaderBytes));
      if (h.lengthInBytes < kHeaderBytes || h.getUint32(0, Endian.little) != kRingMagic) {
        await close();
        return false;
      }
      int u(int i) => h.getUint32(i * 4, Endian.little);
      format = RingFormat(u(2), u(3), u(4), u(5), u(7), u(8));
      return true;
    } catch (_) {
      await close();
      return false;
    }
  }

  /// The newest frame, or null when there is none newer than the last read
  /// (or the writer overwrote it while it was being copied).
  Future<RawFrame?> next() async {
    final f = _f, fmt = format;
    if (f == null || fmt == null || fmt.slots == 0) return null;
    await f.setPosition(40);
    final latest = ByteData.sublistView(await f.read(8)).getUint64(0, Endian.little);
    if (latest == 0 || latest == _last) return null;
    final index = latest % fmt.slots;
    final metaAt = kHeaderBytes + kSlotMetaBytes * index;
    await f.setPosition(metaAt);
    final meta = ByteData.sublistView(await f.read(kSlotMetaBytes));
    if (meta.getUint64(0, Endian.little) != latest) return null;
    final ts = meta.getUint64(8, Endian.little);
    final used = meta.getUint32(16, Endian.little);
    if (used > fmt.slotSize) return null;
    await f.setPosition(kHeaderBytes + kSlotMetaBytes * fmt.slots + index * fmt.slotSize);
    final bytes = await f.read(used);
    await f.setPosition(metaAt);
    final after = ByteData.sublistView(await f.read(8)).getUint64(0, Endian.little);
    if (after != latest) return null; // torn: take the next one
    _last = latest;
    return RawFrame(latest, ts, bytes, fmt);
  }

  Future<void> close() async {
    await _f?.close();
    _f = null;
  }
}

/// NV12 (a Y plane, then interleaved U and V at half size) to RGBA, BT.601
/// limited range, as the decoders produce it.
Uint8List nv12ToRgba(Uint8List src, int width, int height, int stride) {
  final out = Uint8List(width * height * 4);
  final uvBase = stride * height;
  for (var y = 0; y < height; y++) {
    final row = y * stride;
    final uvRow = uvBase + (y >> 1) * stride;
    var o = y * width * 4;
    for (var x = 0; x < width; x++) {
      final yy = src[row + x] - 16;
      final uvAt = uvRow + (x & ~1);
      final u = uvAt + 1 < src.length ? src[uvAt] - 128 : 0;
      final v = uvAt + 1 < src.length ? src[uvAt + 1] - 128 : 0;
      final c = 298 * (yy < 0 ? 0 : yy);
      final r = (c + 409 * v + 128) >> 8;
      final g = (c - 100 * u - 208 * v + 128) >> 8;
      final b = (c + 516 * u + 128) >> 8;
      out[o++] = r < 0 ? 0 : (r > 255 ? 255 : r);
      out[o++] = g < 0 ? 0 : (g > 255 ? 255 : g);
      out[o++] = b < 0 ? 0 : (b > 255 ? 255 : b);
      out[o++] = 255;
    }
  }
  return out;
}

/// Frames ready to draw.
abstract interface class FrameSource {
  /// Starts [source] and delivers its frames until [stop].
  Stream<ui.Image> start(String source);
  Future<void> stop();
}

/// Camera1 legacy face (Open, StartCamera, GetBufferInfo) plus the ring.
class CameraRingSource implements FrameSource {
  CameraRingSource(this._c, {this.fps = 12, this.shmDir = '/dev/shm'});

  final DBusClient _c;
  final double fps;
  final String shmDir;
  static const _cam = 'vn.sparc.esca.Camera1';

  int? _handle;
  RingReader? _ring;
  Timer? _timer;
  StreamController<ui.Image>? _out;
  bool _busy = false;

  @override
  Stream<ui.Image> start(String source) {
    unawaited(stop());
    final out = StreamController<ui.Image>();
    _out = out;
    unawaited(_open(source, out));
    return out.stream;
  }

  Future<void> _open(String source, StreamController<ui.Image> out) async {
    try {
      final h = (await escaCall(_c, _cam, 'Open', [DBusString(source)])).first.asInt32();
      if (h < 0) throw EscaCallException('vn.sparc.esca.Error.Unavailable', 'camera $source cannot be opened');
      if (_out != out) {
        // Stopped while opening: give the camera back.
        await _release(null, h, null);
        return;
      }
      _handle = h;
      await escaCall(_c, _cam, 'StartCamera', [DBusInt32(h)]);
      String? name;
      for (var i = 0; i < 50 && (name == null || name.isEmpty); i++) {
        final info = await escaCall(_c, _cam, 'GetBufferInfo', [DBusInt32(h)]);
        name = (info.first as DBusStruct).children.first.asString();
        if (name.isEmpty) await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      if (name == null || name.isEmpty) throw const EscaCallException('vn.sparc.esca.Error.Unavailable', 'camera is not streaming');
      final ring = RingReader('$shmDir/$name');
      if (!await ring.open()) throw EscaCallException('vn.sparc.esca.Error.Unavailable', 'cannot read $name');
      if (_out != out) {
        await ring.close();
        return;
      }
      _ring = ring;
      _timer = Timer.periodic(Duration(microseconds: (1e6 / fps).round()), (_) => _tick(out));
    } catch (e) {
      if (!out.isClosed) out.addError(e);
    }
  }

  Future<void> _tick(StreamController<ui.Image> out) async {
    if (_busy || out.isClosed) return;
    _busy = true;
    try {
      final f = await _ring?.next();
      if (f != null && f.format.fourcc == kNv12) {
        final rgba = nv12ToRgba(f.bytes, f.format.width, f.format.height, f.format.stride);
        final done = Completer<ui.Image>();
        ui.decodeImageFromPixels(rgba, f.format.width, f.format.height, ui.PixelFormat.rgba8888, done.complete);
        final img = await done.future;
        if (!out.isClosed) {
          out.add(img);
        } else {
          img.dispose();
        }
      }
    } catch (_) {
      // A frame lost; the next tick tries again.
    } finally {
      _busy = false;
    }
  }

  @override
  Future<void> stop() {
    // Take what is running now, synchronously, so a start() right after
    // this call is not undone by the rest of it.
    _timer?.cancel();
    _timer = null;
    final ring = _ring, h = _handle, out = _out;
    _ring = null;
    _handle = null;
    _out = null;
    return _release(ring, h, out);
  }

  Future<void> _release(RingReader? ring, int? h, StreamController<ui.Image>? out) async {
    await ring?.close();
    if (h != null) {
      try {
        await escaCall(_c, _cam, 'StopCamera', [DBusInt32(h), const DBusBoolean(false)]);
        await escaCall(_c, _cam, 'Close', [DBusInt32(h)]);
      } catch (_) {}
    }
    await out?.close();
  }
}
