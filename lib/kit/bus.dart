// The bus every ESCA application talks over, and the few helpers they share.
//
// On the board this is the system bus. `ESCA_BUS=session` puts a whole
// application on the session bus instead, so it can run on a development
// host against services started with `--session`.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dbus/dbus.dart';

/// A new connection to the bus the ESCA services are on.
DBusClient escaBus() =>
    Platform.environment['ESCA_BUS'] == 'session' ? DBusClient.session() : DBusClient.system();

/// The object path the ESCA services use for a bus name:
/// vn.sparc.esca.Health1 is at /vn/sparc/esca/Health1.
DBusObjectPath escaPath(String name) => DBusObjectPath('/${name.replaceAll('.', '/')}');

/// A service's object, at its usual path.
DBusRemoteObject escaObject(DBusClient client, String name, {String? path}) =>
    DBusRemoteObject(client, name: name, path: path == null ? escaPath(name) : DBusObjectPath(path));

/// What a refused call says, in the service's own words.
class EscaCallException implements Exception {
  const EscaCallException(this.name, this.message);

  /// The D-Bus error name, such as vn.sparc.esca.Error.Denied.
  final String name;
  final String message;

  bool get denied => name.endsWith('.Denied') || name.endsWith('.AccessDenied');
  bool get unavailable =>
      name.endsWith('.Unavailable') || name.endsWith('.ServiceUnknown') || name.endsWith('.NameHasNoOwner');

  @override
  String toString() => message.isEmpty ? name : message;
}

/// Calls [method] on [iface] of service [name] and returns its values.
/// Errors come back as [EscaCallException] so screens can show the reason.
Future<List<DBusValue>> escaCall(
  DBusClient client,
  String name,
  String method,
  List<DBusValue> args, {
  String? iface,
  String? path,
  Duration? timeout,
}) async {
  final object = escaObject(client, name, path: path);
  try {
    final call = object.callMethod(iface ?? name, method, args, noAutoStart: true);
    final reply = timeout == null ? await call : await call.timeout(timeout);
    return reply.values;
  } on DBusMethodResponseException catch (e) {
    final r = e.response;
    final text = r.values.isNotEmpty && r.values.first is DBusString ? r.values.first.asString() : '';
    throw EscaCallException(r.errorName, text);
  } on TimeoutException {
    throw EscaCallException('vn.sparc.esca.Error.Timeout', '$name did not answer');
  }
}

/// Like [escaCall], but null when the service is not there or refuses:
/// for reads where an absent value is drawn as absent.
Future<List<DBusValue>?> escaTry(DBusClient client, String name, String method,
    [List<DBusValue> args = const [], String? iface, String? path]) async {
  try {
    return await escaCall(client, name, method, args, iface: iface, path: path, timeout: const Duration(seconds: 5));
  } catch (_) {
    return null;
  }
}

/// Signals of one service, whoever sends them.
Stream<DBusSignal> escaSignals(DBusClient client, String name, String signal, {String? iface}) =>
    DBusSignalStream(client, sender: name, interface: iface ?? name, name: signal);

// --- turning D-Bus values into Dart ------------------------------------------

/// A plain Dart value: String, int, double, bool, List or Map.
Object? escaPlain(DBusValue v) {
  if (v is DBusVariant) return escaPlain(v.value);
  if (v is DBusString) return v.value;
  if (v is DBusObjectPath) return v.value;
  if (v is DBusBoolean) return v.value;
  if (v is DBusDouble) return v.value;
  if (v is DBusByte) return v.value;
  if (v is DBusInt16) return v.value;
  if (v is DBusUint16) return v.value;
  if (v is DBusInt32) return v.value;
  if (v is DBusUint32) return v.value;
  if (v is DBusInt64) return v.value;
  if (v is DBusUint64) return v.value;
  if (v is DBusStruct) return v.children.map(escaPlain).toList();
  if (v is DBusArray) return v.children.map(escaPlain).toList();
  if (v is DBusDict) {
    return {for (final e in v.children.entries) '${escaPlain(e.key)}': escaPlain(e.value)};
  }
  return null;
}

/// a{sv} as a Dart map.
Map<String, Object?> escaDict(DBusValue v) => (escaPlain(v) as Map?)?.cast<String, Object?>() ?? const {};

/// A JSON text a service returned, decoded; null when it is not JSON.
Object? escaJson(DBusValue v) {
  try {
    return jsonDecode(v.asString());
  } catch (_) {
    return null;
  }
}

/// a{sv} from a Dart map of plain values.
DBusDict escaVariants(Map<String, Object?> m) => DBusDict.stringVariant({
      for (final e in m.entries)
        if (e.value != null) e.key: _toValue(e.value!),
    });

DBusValue _toValue(Object v) {
  if (v is DBusValue) return v;
  if (v is String) return DBusString(v);
  if (v is bool) return DBusBoolean(v);
  if (v is int) return v >= 0 ? DBusUint32(v) : DBusInt32(v);
  if (v is double) return DBusDouble(v);
  if (v is List<String>) return DBusArray.string(v);
  return DBusString(jsonEncode(v));
}

double? asDouble(Object? v) => v is num ? v.toDouble() : null;
int? asInt(Object? v) => v is num ? v.toInt() : null;
