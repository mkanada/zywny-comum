import 'dart:convert';
import 'dart:typed_data';

import 'package:zywny_course_format/course_model.dart';

/// Os campos do cabeçalho que [abcSource] escreve antes do corpo: a unidade de
/// nota (`L:`), a fórmula (`M:`, se houver) e a armadura e a clave (`K:`).
class AbcHeader {
  const AbcHeader({
    this.unit = '1/4',
    this.time,
    this.key,
    this.clef = Clef.treble,
  });

  final String unit;
  final String? time;
  final String? key;
  final Clef clef;
}

/// ABC pronto para o Verovio. Um [body] que começa com `X:` é ABC completo
/// e passa intacto; senão é só o corpo das notas e o app monta o cabeçalho:
///
/// ```
/// X:1
/// T:lesson
/// L:1/4            ← cada letra sem número vale uma semínima
/// M:<time>         ← omitido sem `time`: sem fórmula de compasso na pauta
/// K:<key> clef=<treble|bass>
/// <body>
/// ```
///
/// Não existe `M:none`: o Verovio desenha um "0" no lugar da fórmula; sem a
/// linha `M:` a pauta sai limpa e o `midi.json` sai igual.
/// O `T:` evita o aviso "Title field missing" (o título não aparece: o
/// bridge liga o cabeçalho em `none`).
///
/// O leitor de ABC do fork **não** faz várias vozes ou pautas juntas (as
/// vozes saem uma depois da outra), por isso `clef: grand` não existe aqui:
/// duas pautas só por `.musicxml` ou pelos sorteios.
String abcSource(String body, {AbcHeader header = const AbcHeader()}) {
  final AbcHeader(:clef, :key, :time, :unit) = header;
  if (abcIsComplete(body)) return body;
  if (clef == Clef.grand) {
    throw ArgumentError.value(
      clef,
      'clef',
      'o ABC não desenha duas pautas; use um .musicxml',
    );
  }
  final lines = StringBuffer()
    ..writeln('X:1')
    ..writeln('T:lesson')
    ..writeln('L:$unit');
  if (time != null) lines.writeln('M:$time');
  lines.writeln('K:${key ?? 'C'} clef=${clef.wire}');
  var text = body.trim();
  // O leitor de ABC do Verovio só emite notas de compassos fechados: sem a
  // barra final, a pauta sai vazia e o MIDI vazio (medido no I12). O corpo
  // é um fragmento, não uma peça com barras do autor — fecha o último
  // compasso. ABC completo (`X:`) passa intacto: lá a responsabilidade é
  // do autor (o `--render` cobra).
  if (text.isNotEmpty &&
      !text.endsWith('|') &&
      !text.endsWith(']') &&
      !text.endsWith(':')) {
    text = '$text|';
  }
  return '$lines$text\n';
}

/// Os bytes (UTF-8) de um texto (ABC ou MusicXML), para o
/// `ScoreRenderRequest`.
Uint8List utf8Bytes(String abc) => Uint8List.fromList(utf8.encode(abc));
