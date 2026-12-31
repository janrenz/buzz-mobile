import 'link_normalizer.dart';
import 'preview_text.dart';

/// What a voice should read of Markdown [content], one entry per line, so
/// the voice pauses between paragraphs and list items.
///
/// Formatting marks are dropped, links are read by their label (a bare
/// address by its host), and code blocks, images and videos are left out.
List<String> speakableText(String content) {
  final prose = content.replaceAll(_codeBlock, '\n');
  final pieces = messagePreviewPieces(
    normalizeBareLinks(prose),
    maxLines: _maxLines,
    links: true,
  );
  return [
    for (final line in pieces.map(_spoken).join().split('\n'))
      if (_readable.hasMatch(line)) line.trim(),
  ];
}

String _spoken(PreviewPiece piece) => switch (piece) {
  PreviewText(:final text) => text,
  PreviewMention(:final label) => label,
  PreviewChannel(:final name) => name,
  PreviewLink(:final label, :final url) =>
    label == url ? Uri.tryParse(url)?.host ?? '' : label,
  PreviewMessageLink() || PreviewEmoji() || PreviewMedia() => '',
};

/// More lines than the preview scan can reach.
const _maxLines = 100000;

/// A fenced block, also one the message never closes.
final _codeBlock = RegExp(
  r'^[ \t]*(`{3,}|~{3,})[^\n]*\n[\s\S]*?(?:^[ \t]*\1[`~]*[ \t]*$|(?![\s\S]))',
  multiLine: true,
);
final _readable = RegExp(r'[\p{L}\p{N}]', unicode: true);
