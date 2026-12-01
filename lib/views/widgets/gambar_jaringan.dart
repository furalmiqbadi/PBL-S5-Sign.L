import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:koni_jxl_flutter/koni_jxl_flutter.dart';
import 'package:material_ui/material_ui.dart';

ImageProvider gambarJaringan(String url, {int? cacheWidth}) {
  final uri = Uri.parse(url);
  if (uri.path.toLowerCase().endsWith('.jxl')) {
    return _JxlNetworkImage(uri, cacheWidth);
  }
  return ResizeImage.resizeIfNeeded(cacheWidth, null, NetworkImage(url));
}

class _JxlNetworkImage extends ImageProvider<_JxlNetworkImage> {
  const _JxlNetworkImage(this.uri, this.cacheWidth);

  final Uri uri;
  final int? cacheWidth;

  @override
  Future<_JxlNetworkImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    _JxlNetworkImage key,
    ImageDecoderCallback decode,
  ) => MultiFrameImageStreamCompleter(
    codec: NetworkAssetBundle(uri)
        .load(uri.toString())
        .then(
          (data) => decodeJxlToUiCodec(
            data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
            cacheWidth: cacheWidth,
          ),
        ),
    scale: 1,
  );

  @override
  bool operator ==(Object other) =>
      other is _JxlNetworkImage &&
      other.uri == uri &&
      other.cacheWidth == cacheWidth;

  @override
  int get hashCode => Object.hash(uri, cacheWidth);
}
