import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../models/operation_context.dart';

String _encodeForegroundBody((String model, Uint8List image) args) {
  return jsonEncode({
    'version': 1,
    'model': args.$1,
    'image': base64Encode(args.$2),
  });
}

Map<String, dynamic> _decodeJsonResponse(Uint8List bytes) {
  final decoded = jsonDecode(utf8.decode(bytes));
  if (decoded is! Map<String, dynamic> || decoded['version'] != 1) {
    throw const FormatException('Unsupported image processing response');
  }
  return decoded;
}

Uint8List _decodeForegroundResponse(Uint8List bytes) {
  final json = _decodeJsonResponse(bytes);
  if (json['mime_type'] != 'image/png' ||
      json['coordinate_frame'] != 'exif_normalized_pixels') {
    throw const FormatException(
      'AI image has an unsupported format or coordinate frame',
    );
  }
  return base64Decode(json['image'] as String);
}

class AiImageService {
  AiImageService({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;
  void dispose() => _client.close();

  Future<http.Response> _send(
    String server,
    String endpoint, {
    String? encodedBody,
  }) async {
    OperationContext.check();
    final request = http.AbortableRequest(
      encodedBody == null ? 'GET' : 'POST',
      Uri.parse(
        '${server.replaceFirst(RegExp(r'/+$'), '')}/v1/imageprocessing/$endpoint',
      ),
      abortTrigger: OperationContext.current?.cancelSignal,
    );
    if (encodedBody != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = encodedBody;
    }
    final response = await _client
        .send(request)
        .then(http.Response.fromStream)
        .timeout(Duration(seconds: encodedBody == null ? 10 : 300));
    OperationContext.check();
    if (response.statusCode != 200) {
      final text = utf8.decode(response.bodyBytes, allowMalformed: true);
      throw StateError(
        'AI image server returned ${response.statusCode}: ${text.substring(0, text.length.clamp(0, 500))}',
      );
    }
    return response;
  }

  Future<List<String>> models(String server) async {
    final response = await _send(server, 'capabilities');
    final bytes = response.bodyBytes;
    final json = bytes.length >= 65536
        ? await Isolate.run(() => _decodeJsonResponse(bytes))
        : _decodeJsonResponse(bytes);
    return (json['foreground_models'] as List).cast<String>();
  }

  Future<Uint8List> foreground(
    String server,
    String model,
    Uint8List image,
  ) async {
    final args = (model, image);
    final encodedBody = image.length >= 65536
        ? await Isolate.run(() => _encodeForegroundBody(args))
        : _encodeForegroundBody(args);
    final response = await _send(
      server,
      'foreground',
      encodedBody: encodedBody,
    );
    final bytes = response.bodyBytes;
    return bytes.length >= 65536
        ? await Isolate.run(() => _decodeForegroundResponse(bytes))
        : _decodeForegroundResponse(bytes);
  }
}
