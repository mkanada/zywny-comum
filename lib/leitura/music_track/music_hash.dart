// LP06 — o resumo do conteúdo de uma música.
//
// A música é identificada pelo que tem dentro, não pelo nome: o aluno
// renomeia o arquivo e o progresso fica (LP00, "As palavras").

import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// O resumo de uma música: identifica o arquivo pelo conteúdo. SHA-1 em
/// hexadecimal, 40 letras.
String musicHash(Uint8List bytes) => sha1.convert(bytes).toString();
