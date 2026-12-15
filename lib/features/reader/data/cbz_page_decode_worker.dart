import 'dart:async';
import 'dart:developer' as developer;
import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:archive/archive_io.dart';
import 'package:image/image.dart' as image;

/// Keeps one ZIP directory and its file stream alive for the duration of a
/// reader session. Page requests are sent to this worker instead of reopening
/// and reparsing the entire archive for every page.
class CbzPageDecodeWorker {
  CbzPageDecodeWorker._({
    required this._isolate,
    required this._commandPort,
    required this._responsePort,
    required this._errorPort,
    required this._exitPort,
  }) {
    _responsePort.listen(_handleResponse);
    _errorPort.listen((error) {
      _failPending(StateError('CBZ page decoder failed: $error'));
    });
    _exitPort.listen((_) {
      if (!_closed) {
        _failPending(StateError('CBZ page decoder stopped unexpectedly.'));
      }
    });
  }

  final Isolate _isolate;
  final SendPort _commandPort;
  final ReceivePort _responsePort;
  final ReceivePort _errorPort;
  final ReceivePort _exitPort;
  final Map<int, Completer<Uint8List>> _pending = {};
  int _nextRequestId = 0;
  bool _closed = false;
  Completer<void>? _closeCompleter;

  static Future<CbzPageDecodeWorker> open({required String archivePath}) async {
    final readyPort = ReceivePort();
    final responsePort = ReceivePort();
    final errorPort = ReceivePort();
    final exitPort = ReceivePort();
    final isolate = await Isolate.spawn(
      _cbzPageDecoderEntry,
      <Object>[readyPort.sendPort, archivePath],
      onError: errorPort.sendPort,
      onExit: exitPort.sendPort,
      debugName: 'ComicShelf CBZ archive reader',
    );

    final ready = await readyPort.first;
    readyPort.close();
    if (ready is! SendPort) {
      isolate.kill(priority: Isolate.immediate);
      responsePort.close();
      errorPort.close();
      exitPort.close();
      final message = ready is Map ? ready['error'] : ready;
      throw FormatException('Could not open the comic archive: $message');
    }

    return CbzPageDecodeWorker._(
      isolate: isolate,
      commandPort: ready,
      responsePort: responsePort,
      errorPort: errorPort,
      exitPort: exitPort,
    );
  }

  Future<Uint8List> loadPage({
    required String entryName,
    required int pageIndex,
    required int targetWidth,
    required int targetHeight,
    required int maximumPageBytes,
    required int maximumDecodedPixels,
  }) {
    if (_closed) {
      return Future.error(StateError('The CBZ page decoder is closed.'));
    }

    final id = _nextRequestId++;
    final completer = Completer<Uint8List>();
    _pending[id] = completer;
    _commandPort.send({
      'id': id,
      'entryName': entryName,
      'pageIndex': pageIndex,
      'targetWidth': targetWidth,
      'targetHeight': targetHeight,
      'maximumPageBytes': maximumPageBytes,
      'maximumDecodedPixels': maximumDecodedPixels,
      'replyTo': _responsePort.sendPort,
    });
    return completer.future;
  }

  void _handleResponse(dynamic message) {
    if (message is! Map) return;
    if (message['closed'] == true) {
      final completer = _closeCompleter;
      if (completer != null && !completer.isCompleted) {
        completer.complete();
      }
      return;
    }

    final id = message['id'];
    if (id is! int) return;
    final completer = _pending.remove(id);
    if (completer == null || completer.isCompleted) return;

    final transferable = message['bytes'];
    if (transferable is TransferableTypedData) {
      completer.complete(transferable.materialize().asUint8List());
    } else {
      completer.completeError(
        FormatException(
          message['error']?.toString() ?? 'The page could not be decoded.',
        ),
      );
    }
  }

  void _failPending(Object error) {
    final pending = _pending.values.toList(growable: false);
    _pending.clear();
    for (final completer in pending) {
      if (!completer.isCompleted) completer.completeError(error);
    }
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    final completer = Completer<void>();
    _closeCompleter = completer;
    _commandPort.send({'close': true, 'replyTo': _responsePort.sendPort});

    try {
      await completer.future.timeout(const Duration(seconds: 2));
    } catch (_) {
      _isolate.kill(priority: Isolate.immediate);
    } finally {
      _responsePort.close();
      _errorPort.close();
      _exitPort.close();
      _isolate.kill(priority: Isolate.immediate);
    }
  }
}

void _cbzPageDecoderEntry(List<Object> arguments) {
  final readyPort = arguments[0] as SendPort;
  final archivePath = arguments[1] as String;
  final commands = ReceivePort();
  InputFileStream? input;

  try {
    final entries = developer.Timeline.timeSync(
      'ComicShelf.reader.archive.open_index',
      () {
        input = InputFileStream(archivePath);
        final archive = ZipDecoder().decodeStream(input!, verify: true);
        final indexedEntries = <String, ArchiveFile>{};
        for (final entry in archive.files) {
          if (entry.isFile) {
            indexedEntries.putIfAbsent(entry.name, () => entry);
          }
        }
        return indexedEntries;
      },
      arguments: const {'format': 'cbz'},
    );
    developer.Timeline.instantSync(
      'ComicShelf.reader.archive.indexed',
      arguments: {'entryCount': '${entries.length}'},
    );

    readyPort.send(commands.sendPort);
    commands.listen((dynamic message) {
      if (message is! Map) return;
      final replyTo = message['replyTo'];
      if (replyTo is! SendPort) return;

      if (message['close'] == true) {
        input?.closeSync();
        commands.close();
        replyTo.send({'closed': true});
        return;
      }

      final id = message['id'];
      if (id is! int) return;
      try {
        final pageIndex = message['pageIndex']! as int;
        final entryName = message['entryName']! as String;
        final selected = entries[entryName];
        if (selected == null) {
          throw FormatException(
            'Page "$entryName" is missing from the archive.',
          );
        }

        final maximumPageBytes = message['maximumPageBytes']! as int;
        if (selected.size <= 0 || selected.size > maximumPageBytes) {
          throw const FormatException(
            'This page exceeds the supported 128 MiB page limit.',
          );
        }

        final bytes = developer.Timeline.timeSync(
          'ComicShelf.reader.page.extract',
          selected.readBytes,
          arguments: {'pageIndex': '$pageIndex'},
        );
        if (bytes == null ||
            bytes.isEmpty ||
            bytes.lengthInBytes > maximumPageBytes) {
          throw const FormatException(
            'The page data is empty, damaged or too large.',
          );
        }

        image.Decoder.defaultMaxPixels =
            message['maximumDecodedPixels']! as int;
        final decoded = developer.Timeline.timeSync(
          'ComicShelf.reader.image.decode',
          () => image.decodeImage(bytes, frame: 0),
          arguments: {'pageIndex': '$pageIndex'},
        );
        if (decoded == null) {
          throw const FormatException(
            'This page is not a supported or valid image.',
          );
        }

        final width = message['targetWidth']! as int;
        final height = message['targetHeight']! as int;
        final output = developer.Timeline.timeSync(
          'ComicShelf.reader.image.resize',
          () => decoded.width > width || decoded.height > height
              ? image.copyResize(
                  decoded,
                  width: width,
                  height: height,
                  maintainAspect: true,
                  interpolation: image.Interpolation.linear,
                )
              : decoded,
          arguments: {'pageIndex': '$pageIndex'},
        );
        final encoded = developer.Timeline.timeSync(
          'ComicShelf.reader.image.encode',
          () => output.hasAlpha
              ? Uint8List.fromList(image.encodePng(output))
              : Uint8List.fromList(image.encodeJpg(output, quality: 92)),
          arguments: {'pageIndex': '$pageIndex'},
        );

        replyTo.send({
          'id': id,
          'bytes': TransferableTypedData.fromList([encoded]),
        });
      } catch (error) {
        replyTo.send({'id': id, 'error': error.toString()});
      }
    });
  } catch (error) {
    try {
      input?.closeSync();
    } catch (_) {
      // The stream may already have been closed by the decoder.
    }
    readyPort.send({'error': error.toString()});
    commands.close();
  }
}
